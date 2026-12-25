import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Streaming ZIP/ZIP64 writer extracted verbatim (PRD Phase 5).

/// Polled between streamed chunks; returning true aborts the export.
typedef ExportCancellation = bool Function();

/// The export was cancelled/interrupted by request. No final file was
/// produced and the partial temporary file was removed.
class AssetExportCancelled implements Exception {
  const AssetExportCancelled();
  @override
  String toString() => 'Asset export cancelled.';
}

class _CollectSink implements Sink<List<int>> {
  final List<List<int>> chunks;
  _CollectSink(this.chunks);
  @override
  void add(List<int> data) => chunks.add(data);
  @override
  void close() {}
}

/// destination that cannot be written.
class StreamingZipWriteFailure implements Exception {
  final FileSystemException cause;
  const StreamingZipWriteFailure(this.cause);
  @override
  String toString() => 'ZIP export write failed: $cause';
}

class _ZipEntryRecord {
  final List<int> nameBytes;
  final int method;
  final int crc;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
  final int dosTime;
  final int dosDate;
  final bool zip64;
  const _ZipEntryRecord({
    required this.nameBytes,
    required this.method,
    required this.crc,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
    required this.dosTime,
    required this.dosDate,
    required this.zip64,
  });
}

/// Minimal streaming ZIP writer (FIX-04).
///
/// Entries are written chunk by chunk with data descriptors, so neither
/// an entry's bytes nor its compressed form are ever held in memory,
/// and the caller can verify a checksum in the same pass and roll a
/// bad entry back by truncation. ZIP64 records are emitted when an
/// entry, the package offset, or the entry count requires them, so
/// large packages stay valid instead of silently overflowing 32-bit
/// fields.
class StreamingZipWriter {
  final RandomAccessFile _out;
  int offset = 0;
  final List<_ZipEntryRecord> _entries = [];

  StreamingZipWriter(this._out);

  static const _flagDataDescriptor = 0x08;
  static const _flagUtf8 = 0x800;
  static const _zip64Threshold = 0xFFFFFF00;

  Future<void> _write(List<int> bytes) async {
    if (bytes.isEmpty) return;
    try {
      await _out.writeFrom(bytes);
    } on FileSystemException catch (e) {
      throw StreamingZipWriteFailure(e);
    }
    offset += bytes.length;
  }

  /// Removes everything written at or after [position], including any
  /// entry record that started there (corrupt/vanished source rollback).
  Future<void> truncateTo(int position) async {
    try {
      await _out.truncate(position);
      await _out.setPosition(position);
    } on FileSystemException catch (e) {
      throw StreamingZipWriteFailure(e);
    }
    offset = position;
    _entries.removeWhere((e) => e.localHeaderOffset >= position);
  }

  Future<void> addStream({
    required String name,
    required Stream<List<int>> source,
    required int expectedLength,
    required bool deflate,
    required DateTime modified,
    ExportCancellation? isCancelled,
    void Function(List<int> chunk)? onChunk,
  }) async {
    final nameBytes = utf8.encode(name);
    final method = deflate ? 8 : 0;
    final localHeaderOffset = offset;
    final zip64 =
        expectedLength >= _zip64Threshold || offset >= _zip64Threshold;
    final (dosTime, dosDate) = _dosDateTime(modified);

    final header = ByteData(30);
    header.setUint32(0, 0x04034b50, Endian.little);
    header.setUint16(4, zip64 ? 45 : 20, Endian.little);
    header.setUint16(6, _flagDataDescriptor | _flagUtf8, Endian.little);
    header.setUint16(8, method, Endian.little);
    header.setUint16(10, dosTime, Endian.little);
    header.setUint16(12, dosDate, Endian.little);
    // CRC and sizes are zero here and carried by the data descriptor
    // after the entry data (or 0xFFFFFFFF + ZIP64 extra when zip64).
    header.setUint32(14, 0, Endian.little);
    header.setUint32(18, zip64 ? 0xFFFFFFFF : 0, Endian.little);
    header.setUint32(22, zip64 ? 0xFFFFFFFF : 0, Endian.little);
    header.setUint16(26, nameBytes.length, Endian.little);
    header.setUint16(28, zip64 ? 20 : 0, Endian.little);
    await _write(header.buffer.asUint8List());
    await _write(nameBytes);
    if (zip64) {
      final extra = ByteData(20);
      extra.setUint16(0, 0x0001, Endian.little);
      extra.setUint16(2, 16, Endian.little);
      // Both sizes zero in the local header when a data descriptor is
      // used; the descriptor carries the real 64-bit values.
      extra.setUint64(4, 0, Endian.little);
      extra.setUint64(12, 0, Endian.little);
      await _write(extra.buffer.asUint8List());
    }

    var crc = 0xFFFFFFFF;
    var uncompressed = 0;
    var compressed = 0;
    final deflateOutput = <List<int>>[];
    final converter = deflate
        ? ZLibEncoder(
            raw: true,
            level: 6,
          ).startChunkedConversion(_CollectSink(deflateOutput))
        : null;
    await for (final chunk in source) {
      if (isCancelled?.call() ?? false) {
        throw const AssetExportCancelled();
      }
      onChunk?.call(chunk);
      crc = _crc32Update(crc, chunk);
      uncompressed += chunk.length;
      if (converter != null) {
        converter.add(chunk);
        for (final outChunk in deflateOutput) {
          compressed += outChunk.length;
          await _write(outChunk);
        }
        deflateOutput.clear();
      } else {
        compressed += chunk.length;
        await _write(chunk);
      }
    }
    if (converter != null) {
      converter.close();
      for (final outChunk in deflateOutput) {
        compressed += outChunk.length;
        await _write(outChunk);
      }
      deflateOutput.clear();
    }
    crc ^= 0xFFFFFFFF;

    if (zip64) {
      final descriptor = ByteData(24);
      descriptor.setUint32(0, 0x08074b50, Endian.little);
      descriptor.setUint32(4, crc, Endian.little);
      descriptor.setUint64(8, compressed, Endian.little);
      descriptor.setUint64(16, uncompressed, Endian.little);
      await _write(descriptor.buffer.asUint8List());
    } else {
      final descriptor = ByteData(16);
      descriptor.setUint32(0, 0x08074b50, Endian.little);
      descriptor.setUint32(4, crc, Endian.little);
      descriptor.setUint32(8, compressed, Endian.little);
      descriptor.setUint32(12, uncompressed, Endian.little);
      await _write(descriptor.buffer.asUint8List());
    }

    _entries.add(
      _ZipEntryRecord(
        nameBytes: nameBytes,
        method: method,
        crc: crc,
        compressedSize: compressed,
        uncompressedSize: uncompressed,
        localHeaderOffset: localHeaderOffset,
        dosTime: dosTime,
        dosDate: dosDate,
        zip64: zip64,
      ),
    );
  }

  /// Writes the central directory and end records.
  Future<void> finish() async {
    final centralStart = offset;
    for (final entry in _entries) {
      final zip64Extra = <int>[];
      int field(int value) {
        if (value >= 0xFFFFFFFF) {
          zip64Extra.add(value);
          return 0xFFFFFFFF;
        }
        return value;
      }

      // ZIP64 extra values appear in this fixed order, only for the
      // central fields saturated at 0xFFFFFFFF.
      final uncompressedField = field(entry.uncompressedSize);
      final compressedField = field(entry.compressedSize);
      final offsetField = field(entry.localHeaderOffset);
      final extra = ByteData(
        zip64Extra.isEmpty ? 0 : 4 + zip64Extra.length * 8,
      );
      if (zip64Extra.isNotEmpty) {
        extra.setUint16(0, 0x0001, Endian.little);
        extra.setUint16(2, zip64Extra.length * 8, Endian.little);
        for (var i = 0; i < zip64Extra.length; i++) {
          extra.setUint64(4 + i * 8, zip64Extra[i], Endian.little);
        }
      }

      final central = ByteData(46);
      central.setUint32(0, 0x02014b50, Endian.little);
      central.setUint16(4, entry.zip64 ? 45 : 20, Endian.little);
      central.setUint16(6, entry.zip64 ? 45 : 20, Endian.little);
      central.setUint16(8, _flagDataDescriptor | _flagUtf8, Endian.little);
      central.setUint16(10, entry.method, Endian.little);
      central.setUint16(12, entry.dosTime, Endian.little);
      central.setUint16(14, entry.dosDate, Endian.little);
      central.setUint32(16, entry.crc, Endian.little);
      central.setUint32(20, compressedField, Endian.little);
      central.setUint32(24, uncompressedField, Endian.little);
      central.setUint16(28, entry.nameBytes.length, Endian.little);
      central.setUint16(30, extra.lengthInBytes, Endian.little);
      central.setUint16(32, 0, Endian.little); // comment length
      central.setUint16(34, 0, Endian.little); // disk number start
      central.setUint16(36, 0, Endian.little); // internal attributes
      central.setUint32(38, 0, Endian.little); // external attributes
      central.setUint32(42, offsetField, Endian.little);
      await _write(central.buffer.asUint8List());
      await _write(entry.nameBytes);
      if (extra.lengthInBytes > 0) await _write(extra.buffer.asUint8List());
    }
    final centralSize = offset - centralStart;
    final count = _entries.length;
    final needsZip64End =
        count >= 0xFFFF ||
        centralSize >= 0xFFFFFFFF ||
        centralStart >= 0xFFFFFFFF;
    if (needsZip64End) {
      final zip64EndOffset = offset;
      final zip64End = ByteData(56);
      zip64End.setUint32(0, 0x06064b50, Endian.little);
      zip64End.setUint64(4, 44, Endian.little);
      zip64End.setUint16(12, 45, Endian.little);
      zip64End.setUint16(14, 45, Endian.little);
      zip64End.setUint32(16, 0, Endian.little);
      zip64End.setUint32(20, 0, Endian.little);
      zip64End.setUint64(24, count, Endian.little);
      zip64End.setUint64(32, count, Endian.little);
      zip64End.setUint64(40, centralSize, Endian.little);
      zip64End.setUint64(48, centralStart, Endian.little);
      await _write(zip64End.buffer.asUint8List());

      final locator = ByteData(20);
      locator.setUint32(0, 0x07064b50, Endian.little);
      locator.setUint32(4, 0, Endian.little);
      locator.setUint64(8, zip64EndOffset, Endian.little);
      locator.setUint32(16, 1, Endian.little);
      await _write(locator.buffer.asUint8List());
    }
    final end = ByteData(22);
    end.setUint32(0, 0x06054b50, Endian.little);
    end.setUint16(4, 0, Endian.little);
    end.setUint16(6, 0, Endian.little);
    end.setUint16(8, count >= 0xFFFF ? 0xFFFF : count, Endian.little);
    end.setUint16(10, count >= 0xFFFF ? 0xFFFF : count, Endian.little);
    end.setUint32(
      12,
      centralSize >= 0xFFFFFFFF ? 0xFFFFFFFF : centralSize,
      Endian.little,
    );
    end.setUint32(
      16,
      centralStart >= 0xFFFFFFFF ? 0xFFFFFFFF : centralStart,
      Endian.little,
    );
    end.setUint16(20, 0, Endian.little);
    await _write(end.buffer.asUint8List());
  }

  static (int, int) _dosDateTime(DateTime value) {
    final year = value.year.clamp(1980, 2107);
    final dosTime =
        (value.hour << 11) | (value.minute << 5) | (value.second ~/ 2);
    final dosDate = ((year - 1980) << 9) | (value.month << 5) | value.day;
    return (dosTime, dosDate);
  }

  static final List<int> _crcTable = () {
    final table = List<int>.filled(256, 0);
    for (var n = 0; n < 256; n++) {
      var c = n;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
      }
      table[n] = c;
    }
    return table;
  }();

  static int _crc32Update(int crc, List<int> chunk) {
    var c = crc;
    for (final byte in chunk) {
      c = _crcTable[(c ^ byte) & 0xFF] ^ (c >> 8);
    }
    return c;
  }
}
