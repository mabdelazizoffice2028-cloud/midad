/// Managed-asset storage service (BRD §3.8, §11.1, §12.3.1, §26.4–26.10,
/// §29.3).
///
/// Imports copy files into app-private managed storage with a streaming
/// copy and an incremental SHA-256, so large files are never loaded fully
/// into memory and attachments survive the original being moved/deleted.
/// A record is only created after the managed copy is fully written and
/// validated; interrupted/failed imports leave no broken records and no
/// orphaned temporary files (§26.6.3). The user's original file is never
/// modified or deleted.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'asset_validation.dart';
import 'managed_asset.dart';

/// What to do when imported bytes exactly match an existing asset
/// (BRD §29.3). Exact duplicates are decided by SHA-256 only; visually
/// similar images are never merged or deleted automatically.
enum DuplicateDecision { skip, keepSeparate, reuseExisting }

/// Asked before a duplicate is skipped/re-imported/reused (§26.6.3).
/// [existing] shows where the asset is already used via its links.
typedef DuplicateResolver = Future<DuplicateDecision> Function(
  ManagedAsset existing,
  String candidateName,
);

/// Per-file import progress (bytes copied so far / total when known).
typedef ImportProgress = void Function(
  String filename,
  int copiedBytes,
  int totalBytes,
);

/// Export progress (FIX-04): [copiedBytes] is cumulative source bytes
/// processed across the whole export, [totalBytes] the sum of the
/// source sizes known before starting, so a UI can show one honest
/// overall fraction even for a single very large attachment.
typedef ExportProgress = void Function(
  String filename,
  int copiedBytes,
  int totalBytes,
);

/// Polled between streamed chunks; returning true aborts the export.
typedef ExportCancellation = bool Function();

/// The export was cancelled/interrupted by request. No final file was
/// produced and the partial temporary file was removed.
class AssetExportCancelled implements Exception {
  const AssetExportCancelled();
  @override
  String toString() => 'Asset export cancelled.';
}

/// A single-attachment export could not be completed honestly (the
/// managed copy is missing or fails its recorded checksum).
class AssetExportFailure implements Exception {
  final String filename;

  /// Arabic, actionable reason.
  final String reason;
  const AssetExportFailure(this.filename, this.reason);
  @override
  String toString() => 'Asset export failed for $filename: $reason';
}

class AssetImportFailure {
  final String filename;

  /// Arabic, actionable reason (unsupported, oversized, unreadable…).
  final String reason;
  const AssetImportFailure(this.filename, this.reason);
}

/// Per-file outcome of a batch import (§26.6.2 step 9): successes are
/// kept even when later items fail; nothing is rolled back wholesale.
class AssetImportResult {
  final List<ManagedAsset> imported;
  final List<ManagedAsset> reused;
  final List<String> skippedDuplicates;
  final List<AssetImportFailure> failures;

  /// True when the user cancelled the picker (nothing was selected).
  final bool cancelled;

  const AssetImportResult({
    this.imported = const [],
    this.reused = const [],
    this.skippedDuplicates = const [],
    this.failures = const [],
    this.cancelled = false,
  });

  bool get hasFailures => failures.isNotEmpty;
}

/// Storage accounting (BRD §26.7.1). Bundled assets are reported as a
/// separate informational category and never counted as user storage.
class AssetStorageStats {
  final int totalUserBytes;
  final int totalUserCount;
  final Map<AssetKind, int> bytesByKind;
  final Map<AssetKind, int> countByKind;
  final int coverBytes;
  final int recentlyDeletedBytes;
  final int recentlyDeletedCount;
  final int exportsBytes;
  final int cacheBytes;
  final int bundledBytes;
  final List<ManagedAsset> largest;

  const AssetStorageStats({
    required this.totalUserBytes,
    required this.totalUserCount,
    required this.bytesByKind,
    required this.countByKind,
    required this.coverBytes,
    required this.recentlyDeletedBytes,
    required this.recentlyDeletedCount,
    required this.exportsBytes,
    required this.cacheBytes,
    required this.bundledBytes,
    required this.largest,
  });
}

class AssetService {
  /// Provisional per-file limit, shown before import (BRD §12.3.1, §26.10).
  static const defaultMaxFileBytes = 50 * 1024 * 1024; // 50 MB

  final int maxFileBytes;
  final Directory? _rootOverride;
  final Future<Directory> Function()? _rootProvider;
  Directory? _root;
  final _random = Random.secure();

  /// [rootOverride]/[rootProvider] exist for tests and for a future
  /// user-chosen location; production uses the app-private documents
  /// directory via path_provider.
  AssetService({
    this.maxFileBytes = defaultMaxFileBytes,
    this._rootOverride,
    this._rootProvider,
  });

  /// Managed root: `<appDocuments>/midad_assets` with `files/`, `trash/`
  /// (Recently Deleted), `tmp/` (derived/import scratch), `exports/`.
  Future<Directory> root() async {
    if (_root != null) return _root!;
    final Directory base;
    if (_rootOverride != null) {
      base = _rootOverride;
    } else if (_rootProvider != null) {
      base = await _rootProvider();
    } else {
      final docs = await getApplicationDocumentsDirectory();
      base = Directory('${docs.path}/midad_assets');
    }
    for (final sub in const ['files', 'trash', 'tmp', 'exports']) {
      await Directory('${base.path}/$sub').create(recursive: true);
    }
    return _root = base;
  }

  Future<File> fileFor(ManagedAsset asset) async {
    final r = await root();
    return File('${r.path}/${asset.relativePath}');
  }

  Future<bool> fileExists(ManagedAsset asset) async =>
      asset.relativePath.isNotEmpty && await (await fileFor(asset)).exists();

  String _newAssetId() {
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = List.generate(
      6,
      (_) => _random.nextInt(36).toRadixString(36),
    ).join();
    return 'asset-$time-$rand';
  }

  /// Picks files through the Android scoped pickers — Photo Picker for
  /// images, Storage Access Framework for documents (§3.8, §12.3.1); no
  /// broad storage permission is requested — then imports them.
  Future<AssetImportResult> importFiles({
    required String parentType,
    required String parentId,
    String parentTitle = '',
    AssetRole role = AssetRole.attachment,
    bool allowMultiple = true,
    bool imagesOnly = false,
    List<ManagedAsset> existingAssets = const [],
    DuplicateResolver? onDuplicate,
    ImportProgress? onProgress,
  }) async {
    final picked = await FilePicker.pickFiles(
      // Images go through the system photo picker; documents through the
      // Storage Access Framework with an extension filter (§3.8). The
      // signature validation still rejects any unsupported image type.
      type: imagesOnly ? FileType.image : FileType.custom,
      allowedExtensions: imagesOnly ? null : supportedAssetExtensions,
      allowMultiple: allowMultiple,
      withReadStream: true,
    );
    if (picked == null || picked.files.isEmpty) {
      return const AssetImportResult(cancelled: true);
    }
    final sources = <_ImportSource>[
      for (final f in picked.files)
        _ImportSource(
          name: f.name,
          size: f.size,
          path: f.path,
          stream: f.path == null ? f.readStream : null,
          bytes: f.path == null && f.readStream == null ? f.bytes : null,
        ),
    ];
    return _importSources(
      sources,
      parentType: parentType,
      parentId: parentId,
      parentTitle: parentTitle,
      role: role,
      imagesOnly: imagesOnly,
      source: imagesOnly ? 'photoPicker' : 'documentPicker',
      existingAssets: existingAssets,
      onDuplicate: onDuplicate,
      onProgress: onProgress,
    );
  }

  /// Imports already-known file [paths] (batch import entry points,
  /// §26.6.1). Sequential processing keeps memory bounded (§26.10).
  Future<AssetImportResult> importFromPaths(
    List<String> paths, {
    required String parentType,
    required String parentId,
    String parentTitle = '',
    AssetRole role = AssetRole.attachment,
    bool imagesOnly = false,
    List<ManagedAsset> existingAssets = const [],
    DuplicateResolver? onDuplicate,
    ImportProgress? onProgress,
  }) async {
    final sources = <_ImportSource>[];
    for (final path in paths) {
      final file = File(path);
      sources.add(
        _ImportSource(
          name: path.split(Platform.pathSeparator).last,
          size: await file.exists() ? await file.length() : 0,
          path: path,
        ),
      );
    }
    return _importSources(
      sources,
      parentType: parentType,
      parentId: parentId,
      parentTitle: parentTitle,
      role: role,
      imagesOnly: imagesOnly,
      source: 'documentPicker',
      existingAssets: existingAssets,
      onDuplicate: onDuplicate,
      onProgress: onProgress,
    );
  }

  Future<AssetImportResult> _importSources(
    List<_ImportSource> sources, {
    required String parentType,
    required String parentId,
    required String parentTitle,
    required AssetRole role,
    required bool imagesOnly,
    required String source,
    required List<ManagedAsset> existingAssets,
    DuplicateResolver? onDuplicate,
    ImportProgress? onProgress,
  }) async {
    final imported = <ManagedAsset>[];
    final reused = <ManagedAsset>[];
    final skipped = <String>[];
    final failures = <AssetImportFailure>[];
    // Known checksums grow as the batch succeeds, so duplicates inside
    // the same batch are detected too (§26.6.2).
    final known = <String, ManagedAsset>{
      for (final a in existingAssets)
        if (a.sha256.isNotEmpty && !a.isDeleted) a.sha256: a,
    };
    final link = AssetLink(
      parentType: parentType,
      parentId: parentId,
      parentTitle: parentTitle,
      role: role,
    );

    for (final candidate in sources) {
      try {
        if (candidate.size > maxFileBytes) {
          failures.add(
            AssetImportFailure(
              candidate.name,
              'حجم الملف ${formatAssetBytes(candidate.size)} يتجاوز الحد '
              'الأقصى ${formatAssetBytes(maxFileBytes)} لكل ملف. '
              'اختر نسخة أصغر ثم حاول مرة أخرى.',
            ),
          );
          continue;
        }
        final staged = await _stage(candidate, onProgress);
        final validation = validateAsset(
          filename: candidate.name,
          head: staged.head,
          imagesOnly: imagesOnly,
        );
        if (!validation.isValid) {
          await staged.tempFile.delete().catchError((_) => staged.tempFile);
          failures.add(AssetImportFailure(candidate.name, validation.error!));
          continue;
        }
        final duplicate = known[staged.sha256];
        if (duplicate != null) {
          final decision =
              await onDuplicate?.call(duplicate, candidate.name) ??
              DuplicateDecision.skip;
          if (decision == DuplicateDecision.skip) {
            await staged.tempFile.delete().catchError((_) => staged.tempFile);
            skipped.add(candidate.name);
            continue;
          }
          if (decision == DuplicateDecision.reuseExisting) {
            await staged.tempFile.delete().catchError((_) => staged.tempFile);
            duplicate.addLink(link);
            reused.add(duplicate);
            continue;
          }
          // keepSeparate: fall through and store a second physical copy.
        }
        final asset = await _commit(
          staged,
          candidate.name,
          validation.type!,
          source,
          link,
        );
        imported.add(asset);
        known.putIfAbsent(asset.sha256, () => asset);
      } on _OversizedException {
        failures.add(
          AssetImportFailure(
            candidate.name,
            'حجم الملف يتجاوز الحد الأقصى '
            '${formatAssetBytes(maxFileBytes)} لكل ملف. '
            'اختر نسخة أصغر ثم حاول مرة أخرى.',
          ),
        );
      } catch (_) {
        failures.add(
          AssetImportFailure(
            candidate.name,
            'تعذّرت قراءة الملف أو نسخه. تأكد أن الملف ما زال موجودًا '
            'وأن هناك مساحة كافية، ثم حاول مرة أخرى.',
          ),
        );
      }
    }
    return AssetImportResult(
      imported: imported,
      reused: reused,
      skippedDuplicates: skipped,
      failures: failures,
    );
  }

  /// Streams one candidate into `tmp/` while hashing it and sampling the
  /// head bytes for signature validation. Enforces the size limit during
  /// the copy as well, in case the reported size was wrong.
  Future<_StagedFile> _stage(
    _ImportSource candidate,
    ImportProgress? onProgress,
  ) async {
    final r = await root();
    final temp = File('${r.path}/tmp/import-${_newAssetId()}.part');
    final sink = temp.openWrite();
    final digestSink = _DigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    final head = <int>[];
    var copied = 0;
    try {
      final Stream<List<int>> stream;
      if (candidate.path != null) {
        stream = File(candidate.path!).openRead();
      } else if (candidate.stream != null) {
        stream = candidate.stream!;
      } else if (candidate.bytes != null) {
        stream = Stream.value(candidate.bytes!);
      } else {
        throw const FileSystemException('No readable source');
      }
      await for (final chunk in stream) {
        copied += chunk.length;
        if (copied > maxFileBytes) {
          throw _OversizedException(candidate.name);
        }
        if (head.length < 512) {
          head.addAll(chunk.take(512 - head.length));
        }
        hashInput.add(chunk);
        sink.add(chunk);
        onProgress?.call(candidate.name, copied, candidate.size);
      }
      await sink.flush();
      await sink.close();
      hashInput.close();
    } catch (_) {
      await sink.close().catchError((_) {});
      await temp.delete().catchError((_) => temp);
      rethrow;
    }
    return _StagedFile(
      tempFile: temp,
      head: head,
      sizeBytes: copied,
      sha256: digestSink.digest.toString(),
    );
  }

  Future<ManagedAsset> _commit(
    _StagedFile staged,
    String originalName,
    AssetTypeInfo type,
    String source,
    AssetLink link,
  ) async {
    final r = await root();
    final id = _newAssetId();
    final relative = 'files/$id.${type.extension}';
    await staged.tempFile.rename('${r.path}/$relative');
    final now = DateTime.now();
    return ManagedAsset(
      id: id,
      kind: type.kind,
      mimeType: type.mimeType,
      originalName: originalName,
      relativePath: relative,
      sizeBytes: staged.sizeBytes,
      sha256: staged.sha256,
      source: source,
      createdAt: now,
      modifiedAt: now,
      links: [link],
    );
  }

  /// Moves the managed copy to Recently Deleted (§12.3.1, §26.4.3).
  /// Bundled assets are never eligible; the user's original file on the
  /// device is never touched.
  Future<ManagedAsset> deleteFile(ManagedAsset asset) async {
    if (asset.isBundled) {
      throw StateError('Bundled assets cannot be deleted.');
    }
    final r = await root();
    final file = await fileFor(asset);
    var relative = asset.relativePath;
    if (await file.exists()) {
      final name = relative.split('/').last;
      relative = 'trash/$name';
      await file.rename('${r.path}/$relative');
    }
    return asset.copyWith(
      relativePath: relative,
      deletedAt: DateTime.now(),
      availability: AssetAvailability.deleted,
    );
  }

  /// Restores a Recently-Deleted asset back into managed storage.
  Future<ManagedAsset> restoreFile(ManagedAsset asset) async {
    final r = await root();
    final file = await fileFor(asset);
    var relative = asset.relativePath;
    if (await file.exists() && relative.startsWith('trash/')) {
      relative = 'files/${relative.split('/').last}';
      await file.rename('${r.path}/$relative');
    }
    final exists = await File('${r.path}/$relative').exists();
    return asset.copyWith(
      relativePath: relative,
      clearDeletedAt: true,
      availability: exists
          ? AssetAvailability.available
          : AssetAvailability.missing,
    );
  }

  /// Permanently deletes the managed copy. Callers must confirm with the
  /// user and check relationships first (§26.7.3, §29.3); this method
  /// refuses while active links remain unless [force] is explicit.
  Future<void> permanentlyDelete(
    ManagedAsset asset, {
    bool force = false,
  }) async {
    if (asset.isBundled) {
      throw StateError('Bundled assets cannot be deleted.');
    }
    if (!force && asset.links.isNotEmpty && !asset.isDeleted) {
      throw StateError('Asset still has active relationships.');
    }
    final file = await fileFor(asset);
    if (await file.exists()) await file.delete();
  }

  /// Recomputes the checksum streaming and reports the availability
  /// state (available / missing / corrupt) without crashing (§29.6).
  Future<AssetAvailability> verifyAsset(ManagedAsset asset) async {
    final file = await fileFor(asset);
    if (!await file.exists()) return AssetAvailability.missing;
    if (asset.sha256.isEmpty) return AssetAvailability.available;
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString() == asset.sha256
        ? AssetAvailability.available
        : AssetAvailability.corrupt;
  }

  /// Storage breakdown from asset records plus on-disk exports/cache
  /// (§26.7.1). Counts reconcile with the managed files on disk.
  Future<AssetStorageStats> storageStats(List<ManagedAsset> assets) async {
    final r = await root();
    final bytesByKind = <AssetKind, int>{};
    final countByKind = <AssetKind, int>{};
    var total = 0, count = 0, cover = 0, trashBytes = 0, trashCount = 0;
    var bundled = 0;
    final active = <ManagedAsset>[];
    for (final a in assets) {
      if (a.isBundled) {
        bundled += a.sizeBytes;
        continue;
      }
      if (a.assetClass == AssetClass.derived) continue;
      if (a.isDeleted) {
        trashBytes += a.sizeBytes;
        trashCount++;
        continue;
      }
      active.add(a);
      total += a.sizeBytes;
      count++;
      bytesByKind[a.kind] = (bytesByKind[a.kind] ?? 0) + a.sizeBytes;
      countByKind[a.kind] = (countByKind[a.kind] ?? 0) + 1;
      if (a.isCover) cover += a.sizeBytes;
    }
    active.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    return AssetStorageStats(
      totalUserBytes: total,
      totalUserCount: count,
      bytesByKind: bytesByKind,
      countByKind: countByKind,
      coverBytes: cover,
      recentlyDeletedBytes: trashBytes,
      recentlyDeletedCount: trashCount,
      exportsBytes: await _directoryBytes(Directory('${r.path}/exports')),
      cacheBytes: await _directoryBytes(Directory('${r.path}/tmp')),
      bundledBytes: bundled,
      largest: active.take(10).toList(),
    );
  }

  Future<int> _directoryBytes(Directory dir) async {
    if (!await dir.exists()) return 0;
    var sum = 0;
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File) sum += await entity.length();
    }
    return sum;
  }

  /// Clears only regenerable derived data (import scratch/thumbnails);
  /// originals, covers, attachments, and backups are never touched
  /// (§26.7.3). Returns bytes freed.
  Future<int> clearDerivedCache() async {
    final r = await root();
    final tmp = Directory('${r.path}/tmp');
    final freed = await _directoryBytes(tmp);
    if (await tmp.exists()) {
      await for (final entity in tmp.list()) {
        await entity.delete(recursive: true);
      }
    }
    return freed;
  }

  /// Streams one managed attachment to [destination] (default: the
  /// managed `exports/` directory) in bounded chunks (FIX-04), so
  /// exporting a large file never loads it into memory. The SHA-256 is
  /// verified in the same single pass; the copy is written to a unique
  /// temporary name and renamed only after the checksum matches, so a
  /// cancelled/interrupted/corrupt export leaves no final file and no
  /// partial file behind. An existing export is never overwritten.
  Future<File> exportAssetCopy(
    ManagedAsset asset, {
    Directory? destination,
    String? fileName,
    ExportProgress? onProgress,
    ExportCancellation? isCancelled,
  }) async {
    if (asset.isBundled) {
      throw StateError('Bundled assets cannot be exported as files.');
    }
    final r = await root();
    final dest = destination ?? Directory('${r.path}/exports');
    await dest.create(recursive: true);
    final source = await fileFor(asset);
    if (!await source.exists()) {
      throw AssetExportFailure(
        asset.originalName,
        'الملف غير موجود في تخزين مداد. استعده من نسخة احتياطية ثم حاول مرة أخرى.',
      );
    }
    final totalBytes = await source.length();
    final wanted = _sanitizeEntryName(fileName ?? asset.originalName);
    final dot = wanted.lastIndexOf('.');
    final baseName = dot > 0 ? wanted.substring(0, dot) : wanted;
    final extension = dot > 0 ? wanted.substring(dot) : '';
    final temp = File('${dest.path}/.$baseName-${_newAssetId()}.part');
    final digestSink = _DigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    RandomAccessFile? out;
    var copied = 0;
    try {
      out = await temp.open(mode: FileMode.write);
      await for (final chunk in source.openRead()) {
        if (isCancelled?.call() ?? false) {
          throw const AssetExportCancelled();
        }
        hashInput.add(chunk);
        await out.writeFrom(chunk);
        copied += chunk.length;
        onProgress?.call(asset.originalName, copied, totalBytes);
      }
      hashInput.close();
      await out.flush();
      await out.close();
      out = null;
      if (copied != totalBytes ||
          (asset.sha256.isNotEmpty &&
              digestSink.digest.toString() != asset.sha256)) {
        throw AssetExportFailure(
          asset.originalName,
          'الملف المخزّن لا يطابق بصمته المسجلة، فلم يُصدَّر حتى لا تخرج نسخة تالفة. '
          'استعده من نسخة احتياطية ثم حاول مرة أخرى.',
        );
      }
      return await _renameWithoutOverwrite(temp, dest, baseName, extension);
    } catch (_) {
      await out?.close().catchError((_) => out!);
      await temp.delete().catchError((_) => temp);
      rethrow;
    }
  }

  /// Renames [temp] into [dest] as `baseName + extension`, choosing a
  /// `-2`, `-3`, … suffix instead of ever overwriting an existing file.
  /// The existence check is repeated at rename time, so two exports
  /// finishing together do not clobber each other.
  Future<File> _renameWithoutOverwrite(
    File temp,
    Directory dest,
    String baseName,
    String extension,
  ) async {
    var candidate = File('${dest.path}/$baseName$extension');
    var suffix = 2;
    while (await candidate.exists()) {
      candidate = File('${dest.path}/$baseName-$suffix$extension');
      suffix++;
    }
    await temp.rename(candidate.path);
    return candidate;
  }

  /// Builds a versioned ZIP export/backup package (§11.1, §26.8.3):
  /// `manifest.json` (schema version, asset metadata, relationships,
  /// checksums, package-relative paths) plus the original binary files
  /// under `files/`.
  ///
  /// Streaming (FIX-04): each attachment is read once, in bounded
  /// chunks, while its SHA-256 and the ZIP CRC-32 are computed in the
  /// same pass — large attachments are never loaded into memory, never
  /// read twice, and the UI isolate yields between chunks. Already
  /// compressed attachment types (images, PDF, EPUB, Office) are stored
  /// uncompressed in the ZIP; text and the manifest are deflated.
  /// Written to a unique temporary name and renamed only after the
  /// whole package is finished; a cancelled/interrupted export leaves
  /// no final file and no partial file. An existing export is never
  /// overwritten. Missing or corrupt files are excluded and listed in
  /// the manifest, not silently dropped.
  Future<File> exportZipPackage({
    required List<ManagedAsset> assets,
    required String packageName,
    Map<String, dynamic> extraManifest = const {},
    Directory? destination,
    ExportProgress? onProgress,
    ExportCancellation? isCancelled,
  }) async {
    final r = await root();
    final dest = destination ?? Directory('${r.path}/exports');
    await dest.create(recursive: true);
    final safeName = packageName.replaceAll(RegExp(r'[^\w\- ]+'), '').trim();
    final baseName = safeName.isEmpty ? 'midad-export' : safeName;
    final temp = File('${dest.path}/.$baseName-${_newAssetId()}.part');

    final included = <Map<String, dynamic>>[];
    final missing = <String>[];
    final candidates = <(ManagedAsset, File, String, int)>[];
    var totalBytes = 0;
    for (final asset in assets) {
      if (asset.isBundled || asset.isDeleted) continue;
      final file = await fileFor(asset);
      if (!await file.exists()) {
        missing.add(asset.id);
        continue;
      }
      final length = await file.length();
      totalBytes += length;
      candidates.add((
        asset,
        file,
        'files/${asset.id}_${_sanitizeEntryName(asset.originalName)}',
        length,
      ));
    }

    RandomAccessFile? out;
    var processedBytes = 0;
    try {
      out = await temp.open(mode: FileMode.write);
      final zip = _StreamingZipWriter(out);
      for (final (asset, file, entryName, length) in candidates) {
        if (isCancelled?.call() ?? false) {
          throw const AssetExportCancelled();
        }
        final entryStart = zip.offset;
        final digestSink = _DigestSink();
        final hashInput = sha256.startChunkedConversion(digestSink);
        var entryBytes = 0;
        try {
          await zip.addStream(
            name: entryName,
            source: file.openRead(),
            expectedLength: length,
            // Text deflates well; binary attachments are already
            // compressed formats, so storing them keeps a large export
            // a pure streaming copy instead of burning CPU re-deflating.
            deflate: asset.kind == AssetKind.text,
            modified: asset.modifiedAt,
            isCancelled: isCancelled,
            onChunk: (chunk) {
              hashInput.add(chunk);
              entryBytes += chunk.length;
              processedBytes += chunk.length;
              onProgress?.call(asset.originalName, processedBytes, totalBytes);
            },
          );
        } on FileSystemException {
          // The source vanished or became unreadable mid-export: roll
          // the partial entry back and report it as missing, exactly
          // like a file that was already gone. Destination write
          // failures are rethrown by the writer as _ZipWriteFailure.
          hashInput.close();
          await zip.truncateTo(entryStart);
          missing.add(asset.id);
          continue;
        }
        hashInput.close();
        final corrupt =
            entryBytes != length ||
            (asset.sha256.isNotEmpty &&
                digestSink.digest.toString() != asset.sha256);
        if (corrupt) {
          // Single-pass verification failed: remove the entry just
          // written and list the asset as missing instead of shipping
          // bytes that do not match the recorded checksum.
          await zip.truncateTo(entryStart);
          missing.add(asset.id);
          continue;
        }
        included.add({...asset.toJson(), 'packagePath': entryName});
      }

      // Manifest last: only now are the included/missing lists final.
      // Encoded as a stream so a manifest carrying a full backup
      // payload is not materialised as one extra giant string/bytes.
      final manifest = <String, dynamic>{
        'schemaVersion': 1,
        'packageType': 'midad-asset-export',
        'exportedAt': DateTime.now().toIso8601String(),
        'assets': included,
        'missingAssetIds': missing,
        ...extraManifest,
      };
      await zip.addStream(
        name: 'manifest.json',
        source: _jsonUtf8Stream(manifest),
        expectedLength: 0,
        deflate: true,
        modified: DateTime.now(),
        isCancelled: isCancelled,
      );
      await zip.finish();
      await out.flush();
      await out.close();
      out = null;
      return await _renameWithoutOverwrite(temp, dest, baseName, '.zip');
    } catch (_) {
      await out?.close().catchError((_) => out!);
      await temp.delete().catchError((_) => temp);
      rethrow;
    }
  }

  /// Pretty-printed UTF-8 JSON as a chunk stream (same rendering the
  /// previous in-memory manifest used).
  Stream<List<int>> _jsonUtf8Stream(Map<String, dynamic> value) async* {
    final chunks = <List<int>>[];
    final sink = _CollectSink(chunks);
    final converter = JsonUtf8Encoder('  ').startChunkedConversion(sink);
    converter.add(value);
    converter.close();
    for (final chunk in chunks) {
      yield chunk;
    }
  }

  String _sanitizeEntryName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_').trim();
    return cleaned.isEmpty ? 'file' : cleaned;
  }
}

class _ImportSource {
  final String name;
  final int size;
  final String? path;
  final Stream<List<int>>? stream;
  final List<int>? bytes;
  const _ImportSource({
    required this.name,
    required this.size,
    this.path,
    this.stream,
    this.bytes,
  });
}

class _StagedFile {
  final File tempFile;
  final List<int> head;
  final int sizeBytes;
  final String sha256;
  const _StagedFile({
    required this.tempFile,
    required this.head,
    required this.sizeBytes,
    required this.sha256,
  });
}

class _OversizedException implements Exception {
  final String filename;
  const _OversizedException(this.filename);
  @override
  String toString() => 'Oversized file: $filename';
}

class _DigestSink implements Sink<Digest> {
  late Digest digest;
  @override
  void add(Digest data) => digest = data;
  @override
  void close() {}
}

/// Collects chunked-conversion output so it can be written to disk
/// asynchronously between input chunks (bounded memory).
class _CollectSink implements Sink<List<int>> {
  final List<List<int>> chunks;
  _CollectSink(this.chunks);
  @override
  void add(List<int> data) => chunks.add(data);
  @override
  void close() {}
}

/// Destination write failure, distinguished from a source read failure
/// so the exporter can roll back a vanished source but abort on a
/// destination that cannot be written.
class _ZipWriteFailure implements Exception {
  final FileSystemException cause;
  const _ZipWriteFailure(this.cause);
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
class _StreamingZipWriter {
  final RandomAccessFile _out;
  int offset = 0;
  final List<_ZipEntryRecord> _entries = [];

  _StreamingZipWriter(this._out);

  static const _flagDataDescriptor = 0x08;
  static const _flagUtf8 = 0x800;
  static const _zip64Threshold = 0xFFFFFF00;

  Future<void> _write(List<int> bytes) async {
    if (bytes.isEmpty) return;
    try {
      await _out.writeFrom(bytes);
    } on FileSystemException catch (e) {
      throw _ZipWriteFailure(e);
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
      throw _ZipWriteFailure(e);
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
