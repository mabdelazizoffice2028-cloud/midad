import 'dart:async';
import 'dart:convert';

/// Visible save state for an editor (BRD §29.1). A failed save must
/// never be represented as [saved].
enum SaveState { saving, saved, failed }

/// Injected key-value storage callbacks. The reliability module owns
/// no platform channel of its own: the app wires these to its
/// existing persistence (e.g. SharedPreferences) at integration time,
/// and tests wire them to an in-memory map.
typedef KeyValueRead = Future<String?> Function(String key);
typedef KeyValueWrite = Future<void> Function(String key, String value);
typedef KeyValueDelete = Future<void> Function(String key);

/// A recoverable draft, kept distinct from the last confirmed saved
/// version until the save transaction completes (BRD §29.1).
class DraftCheckpoint {
  /// Stable ID of the record this draft belongs to. Recovery must
  /// never apply a draft to a different entry.
  final String recordId;
  final String recordKind;
  final String title;
  final String body;

  /// When this checkpoint was written (UTC).
  final DateTime checkpointAt;

  /// When the record was last confirmed saved, if known. A draft is
  /// only offered for recovery when it is newer than this.
  final DateTime? baseSavedAt;

  const DraftCheckpoint({
    required this.recordId,
    required this.recordKind,
    required this.title,
    required this.body,
    required this.checkpointAt,
    this.baseSavedAt,
  });

  bool isNewerThan(DateTime? savedAt) {
    final base = savedAt ?? baseSavedAt;
    if (base == null) return true;
    return checkpointAt.isAfter(base.toUtc());
  }

  Map<String, dynamic> toJson() => {
    'recordId': recordId,
    'recordKind': recordKind,
    'title': title,
    'body': body,
    'checkpointAt': checkpointAt.toUtc().toIso8601String(),
    'baseSavedAt': baseSavedAt?.toUtc().toIso8601String(),
  };

  /// Returns null for corrupt payloads or a payload whose record ID
  /// does not match [expectedRecordId] when one is given.
  static DraftCheckpoint? tryFromJson(Object? raw, {String? expectedRecordId}) {
    if (raw is! Map) return null;
    final recordId = raw['recordId'];
    if (recordId is! String || recordId.isEmpty) return null;
    if (expectedRecordId != null && recordId != expectedRecordId) {
      return null;
    }
    final at = DateTime.tryParse('${raw['checkpointAt'] ?? ''}');
    if (at == null) return null;
    return DraftCheckpoint(
      recordId: recordId,
      recordKind: raw['recordKind'] is String
          ? raw['recordKind'] as String
          : 'writing',
      title: raw['title'] is String ? raw['title'] as String : '',
      body: raw['body'] is String ? raw['body'] as String : '',
      checkpointAt: at.toUtc(),
      baseSavedAt: DateTime.tryParse('${raw['baseSavedAt'] ?? ''}')?.toUtc(),
    );
  }

  String encode() => jsonEncode(toJson());

  static DraftCheckpoint? tryDecode(String? raw, {String? expectedRecordId}) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return tryFromJson(jsonDecode(raw), expectedRecordId: expectedRecordId);
    } catch (_) {
      return null;
    }
  }
}

/// Result of one checkpoint write attempt. Failures are reported,
/// never thrown into the editor, and the previous checkpoint (the
/// last known-good draft) is left intact (§29.1).
class DraftSaveResult {
  final SaveState state;

  /// Stable technical code for diagnostics, e.g. `draft_write_failed`.
  /// Contains no user content.
  final String? errorCode;
  final DraftCheckpoint? checkpoint;

  const DraftSaveResult({required this.state, this.errorCode, this.checkpoint});

  bool get ok => state == SaveState.saved;
}

/// Safe-write draft checkpoint service (BRD §29.1, WRITE-001).
///
/// Write strategy: serialize to a temporary key, then write the main
/// key, then delete the temporary key. If any step fails, the main
/// key still holds the previous known-good checkpoint; if the main
/// key is ever corrupt, a surviving temporary copy is recovered.
/// Only the single record being edited is serialized — never the
/// whole dataset — so autosave stays incremental and bounded.
class DraftCheckpointService {
  /// Injected storage callbacks (see typedefs above).
  final KeyValueRead read;
  final KeyValueWrite write;
  final KeyValueDelete delete;
  final String keyPrefix;
  final DateTime Function() _now;

  SaveState _state = SaveState.saved;
  String? _lastErrorCode;

  DraftCheckpointService({
    required this.read,
    required this.write,
    required this.delete,
    this.keyPrefix = 'midad_draft_',
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  SaveState get state => _state;
  String? get lastErrorCode => _lastErrorCode;

  String _key(String recordId) => '$keyPrefix${Uri.encodeComponent(recordId)}';
  String _tempKey(String recordId) => '${_key(recordId)}.tmp';

  /// Writes [title]/[body] as the recoverable draft for [recordId].
  /// Safe to call again after a failure (the retry path, §29.1).
  Future<DraftSaveResult> saveCheckpoint({
    required String recordId,
    required String recordKind,
    required String title,
    required String body,
    DateTime? baseSavedAt,
    DateTime? at,
  }) async {
    final checkpoint = DraftCheckpoint(
      recordId: recordId,
      recordKind: recordKind,
      title: title,
      body: body,
      checkpointAt: (at ?? _now()).toUtc(),
      baseSavedAt: baseSavedAt?.toUtc(),
    );
    _state = SaveState.saving;
    final encoded = checkpoint.encode();
    try {
      await write(_tempKey(recordId), encoded);
      await write(_key(recordId), encoded);
      // Best-effort temp cleanup; a leftover temp copy is harmless
      // because the main key is authoritative when it decodes.
      try {
        await delete(_tempKey(recordId));
      } catch (_) {
        // Ignored: main checkpoint already committed.
      }
      _state = SaveState.saved;
      _lastErrorCode = null;
      return DraftSaveResult(state: SaveState.saved, checkpoint: checkpoint);
    } catch (_) {
      _state = SaveState.failed;
      _lastErrorCode = 'draft_write_failed';
      return const DraftSaveResult(
        state: SaveState.failed,
        errorCode: 'draft_write_failed',
      );
    }
  }

  /// Loads the recoverable draft for [recordId], or null when none
  /// exists, it is corrupt beyond the temp copy, or it belongs to a
  /// different record.
  Future<DraftCheckpoint?> loadCheckpoint(String recordId) async {
    String? main;
    try {
      main = await read(_key(recordId));
    } catch (_) {
      main = null;
    }
    final decoded = DraftCheckpoint.tryDecode(main, expectedRecordId: recordId);
    if (decoded != null) return decoded;
    // Main copy missing/corrupt: fall back to the temp copy left by
    // an interrupted write.
    try {
      final temp = await read(_tempKey(recordId));
      return DraftCheckpoint.tryDecode(temp, expectedRecordId: recordId);
    } catch (_) {
      return null;
    }
  }

  /// The draft to offer for recovery: present only when it is newer
  /// than the last confirmed save ([lastSavedAt]).
  Future<DraftCheckpoint?> recoverableDraft(
    String recordId, {
    DateTime? lastSavedAt,
  }) async {
    final draft = await loadCheckpoint(recordId);
    if (draft == null) return null;
    return draft.isNewerThan(lastSavedAt) ? draft : null;
  }

  /// Removes the draft after a confirmed save or an explicit user
  /// discard. Never touches the saved record itself.
  Future<void> clearCheckpoint(String recordId) async {
    try {
      await delete(_key(recordId));
    } catch (_) {
      // A stale draft is filtered by its timestamp on recovery.
    }
    try {
      await delete(_tempKey(recordId));
    } catch (_) {
      // Same as above.
    }
  }
}
