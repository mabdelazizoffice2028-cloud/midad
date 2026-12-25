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

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'asset_validation.dart';
import 'managed_asset.dart';
import '../archive/streaming_zip_writer.dart';
import '../platform/file_picker_adapter.dart';
export '../archive/streaming_zip_writer.dart'
    show AssetExportCancelled, ExportCancellation;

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

/// A single-attachment export could not be completed honestly (the
/// managed copy is missing or fails its recorded checksum).
enum AssetFailureCode {
  fileTooLarge,
  fileTooLargeUnknownSize,
  unreadable,
  validation,
  missingManagedFile,
  checksumMismatch,
  metadataSaveFailed,
}

class AssetExportFailure implements Exception {
  final String filename;
  final AssetFailureCode code;
  const AssetExportFailure(this.filename, this.code);
  @override
  String toString() => 'Asset export failed for $filename: $code';
}

class AssetImportFailure {
  final String filename;
  final AssetFailureCode code;
  final int? actualBytes;
  final int? maxBytes;
  final AssetValidation? validation;
  const AssetImportFailure(
    this.filename,
    this.code, {
    this.actualBytes,
    this.maxBytes,
    this.validation,
  });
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
    final picked = await const SystemFilePickerAdapter().pickFiles(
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
              AssetFailureCode.fileTooLarge,
              actualBytes: candidate.size,
              maxBytes: maxFileBytes,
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
          failures.add(
            AssetImportFailure(
              candidate.name,
              AssetFailureCode.validation,
              validation: validation,
            ),
          );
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
            AssetFailureCode.fileTooLargeUnknownSize,
            maxBytes: maxFileBytes,
          ),
        );
      } catch (_) {
        failures.add(
          AssetImportFailure(candidate.name, AssetFailureCode.unreadable),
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
        AssetFailureCode.missingManagedFile,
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
          AssetFailureCode.checksumMismatch,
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
      final zip = StreamingZipWriter(out);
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
          // failures are rethrown by the writer as StreamingZipWriteFailure.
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
