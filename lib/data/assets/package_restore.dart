/// Streaming reader for a full-backup ZIP package (review item 3-9).
///
/// The package is opened from its file path through a buffered
/// [InputFileStream]; entries are decompressed straight to staged files
/// through [OutputFileStream]. Neither the whole ZIP nor any single
/// attachment is ever loaded into memory, so restoring a large package
/// cannot run out of RAM at the worst possible moment. Only
/// `manifest.json` is read into memory, because it carries the backup
/// document itself, which the store validates as one JSON value.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;

class PackageRestoreReader {
  final Archive _archive;
  final InputFileStream _input;

  PackageRestoreReader._(this._archive, this._input);

  /// Opens the ZIP at [path] without reading it into memory.
  factory PackageRestoreReader.open(String path) {
    final input = InputFileStream(path);
    try {
      return PackageRestoreReader._(ZipDecoder().decodeStream(input), input);
    } catch (_) {
      input.closeSync();
      rethrow;
    }
  }

  ArchiveFile? entry(String packagePath) => _archive.findFile(packagePath);

  /// Decoded `manifest.json`, or null when absent/not a JSON object.
  Map<String, dynamic>? manifest() {
    final file = _archive.findFile('manifest.json');
    if (file == null || !file.isFile) return null;
    final decoded = jsonDecode(utf8.decode(file.content));
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// Decompresses [entry] directly into [target] in bounded chunks and
  /// returns its size and SHA-256, computed by streaming the staged
  /// file back. Throws [FormatException] when the staged size does not
  /// match the entry's declared size.
  Future<({int size, String sha256})> extractTo(
    ArchiveFile entry,
    File target,
  ) async {
    await target.parent.create(recursive: true);
    final output = OutputFileStream(target.path);
    try {
      entry.writeContent(output);
    } finally {
      await output.close();
    }
    final size = await target.length();
    if (size != entry.size) {
      throw const FormatException('staged asset incomplete');
    }
    final digest = await crypto.sha256.bind(target.openRead()).first;
    return (size: size, sha256: digest.toString());
  }

  Future<void> close() async {
    await _archive.clear();
    await _input.close();
  }
}
