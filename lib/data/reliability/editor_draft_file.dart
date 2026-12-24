import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// One writing-editor draft kept in its own small file (report item
/// 3-1), instead of inside the whole-library JSON document.
///
/// Typing therefore never serialises, hashes or rewrites the entire
/// library: the editor debounces, then writes only this record. The
/// canonical library save still happens (debounced, and on exit), and
/// the draft file is deleted once that save is confirmed.
///
/// [baseSha256]/[baseLength] bind the draft to the exact confirmed
/// content it diverged from, so a stale draft can never silently
/// overwrite a document that changed underneath it.
class EditorDraft {
  final String recordId;
  final String title;
  final String body;
  final String category;
  final List<String> tags;
  final String status;
  final String baseSha256;
  final int baseLength;
  final String sessionId;
  final DateTime at;

  const EditorDraft({
    required this.recordId,
    required this.title,
    required this.body,
    required this.category,
    required this.tags,
    required this.status,
    required this.baseSha256,
    required this.baseLength,
    required this.sessionId,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
    'recordId': recordId,
    'title': title,
    'body': body,
    'category': category,
    'tags': tags,
    'status': status,
    'baseSha256': baseSha256,
    'baseLength': baseLength,
    'sessionId': sessionId,
    'at': at.toUtc().toIso8601String(),
  };

  static EditorDraft? tryFromJson(Object? raw, {String? expectedRecordId}) {
    if (raw is! Map) return null;
    final recordId = raw['recordId'];
    if (recordId is! String || recordId.isEmpty) return null;
    if (expectedRecordId != null && recordId != expectedRecordId) return null;
    final at = DateTime.tryParse('${raw['at'] ?? ''}');
    if (at == null) return null;
    final tags = raw['tags'];
    return EditorDraft(
      recordId: recordId,
      title: raw['title'] is String ? raw['title'] as String : '',
      body: raw['body'] is String ? raw['body'] as String : '',
      category: raw['category'] is String ? raw['category'] as String : '',
      tags: tags is List ? tags.whereType<String>().toList() : const <String>[],
      status: raw['status'] is String ? raw['status'] as String : 'draft',
      baseSha256: raw['baseSha256'] is String
          ? raw['baseSha256'] as String
          : '',
      baseLength: raw['baseLength'] is num
          ? (raw['baseLength'] as num).toInt()
          : 0,
      sessionId: raw['sessionId'] is String ? raw['sessionId'] as String : '',
      at: at.toUtc(),
    );
  }
}

/// Atomic per-record draft files under `<documents>/midad_drafts/`.
///
/// Writes go to a temporary file in the same directory and are then
/// renamed over the previous draft, so a process kill mid-write can
/// never leave a truncated draft behind: either the old draft or the
/// new one is whole. Writes for one record are serialised through a
/// queue so an older write can never land after a newer one.
///
/// The directory provider is injectable for tests; production uses
/// the application documents directory (app-private storage).
class EditorDraftFileStore {
  EditorDraftFileStore({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? _defaultDirectory;

  final Future<Directory> Function() _directoryProvider;
  final Map<String, Future<void>> _queues = {};

  static Future<Directory> _defaultDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/midad_drafts');
  }

  String _fileName(String recordId) => '${Uri.encodeComponent(recordId)}.json';

  Future<File> _fileFor(String recordId) async {
    final dir = await _directoryProvider();
    return File('${dir.path}/${_fileName(recordId)}');
  }

  Future<void> _enqueue(String recordId, Future<void> Function() op) {
    final previous = _queues[recordId] ?? Future<void>.value();
    final next = previous.then((_) => op()).catchError((Object _) {
      // A failed draft write must not poison the queue or crash the
      // editor; the canonical debounced save is still pending and
      // its failure is what the save indicator reports.
    });
    _queues[recordId] = next;
    return next;
  }

  /// Persists [draft] atomically. Resolves when this write (or a
  /// newer queued one covering it) has landed; failures are
  /// swallowed here and surfaced through the canonical save state.
  Future<void> write(EditorDraft draft) {
    return _enqueue(draft.recordId, () async {
      final file = await _fileFor(draft.recordId);
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(draft.toJson()), flush: true);
      await temp.rename(file.path);
    });
  }

  /// The stored draft for [recordId], or null when none exists, it
  /// is corrupt, or it belongs to a different record. A leftover
  /// temporary file from an interrupted write is tried as a
  /// fallback only when the main file is missing/corrupt.
  Future<EditorDraft?> read(String recordId) async {
    // Wait for queued writes so a just-written draft is visible.
    await _queues[recordId];
    final file = await _fileFor(recordId);
    for (final candidate in [file, File('${file.path}.tmp')]) {
      try {
        if (!await candidate.exists()) continue;
        final decoded = jsonDecode(await candidate.readAsString());
        final draft = EditorDraft.tryFromJson(
          decoded,
          expectedRecordId: recordId,
        );
        if (draft != null) return draft;
      } catch (_) {
        // Corrupt candidate: try the next one, then give up quietly.
      }
    }
    return null;
  }

  /// Deletes the draft after a confirmed canonical save or an
  /// explicit discard. Queued behind pending writes so a delete can
  /// never be undone by an older write landing afterwards.
  Future<void> delete(String recordId) {
    return _enqueue(recordId, () async {
      final file = await _fileFor(recordId);
      for (final candidate in [file, File('${file.path}.tmp')]) {
        try {
          if (await candidate.exists()) await candidate.delete();
        } catch (_) {
          // A leftover draft is filtered by its base binding on the
          // next open, so a failed delete cannot resurrect content.
        }
      }
    });
  }
}
