import 'content_version.dart';

/// Outcome of a safe restore (BRD §29.2).
class RestoreResult {
  /// The version that is now current (a new [ContentVersion] whose
  /// content equals the restored snapshot).
  final ContentVersion restored;

  /// Snapshot of the previously-current content, retained so the
  /// restore never destroys it. Null only when the displaced content
  /// was identical to the restored content.
  final ContentVersion? preservedCurrent;

  const RestoreResult({required this.restored, this.preservedCurrent});
}

/// Bounded, in-memory version history for user-authored records
/// (BRD §29.2, WRITE-002).
///
/// Retention policy: at most [maxVersionsPerRecord] versions per
/// record, and optionally none older than [maxAge]. Autosave
/// checkpoints merge within [minCheckpointInterval] (5 minutes by
/// default), so the retained history spans editing sessions rather
/// than the last few pauses in typing. The newest
/// version of a record is never pruned by age, so a record always
/// keeps at least its latest checkpoint. Identical consecutive
/// checkpoints are de-duplicated, and checkpoints closer together
/// than [minCheckpointInterval] with the autosave reason are merged
/// into the latest one — history is never created per keystroke.
///
/// Persistence is the caller's job: [toJson]/[VersionHistoryService.fromJson]
/// round-trip the whole history so it can ride inside the app's
/// existing store and backup/export packages (§29.2, §29.8).
class VersionHistoryService {
  final int maxVersionsPerRecord;
  final Duration? maxAge;
  final Duration minCheckpointInterval;
  final DateTime Function() _now;
  final String Function() _newId;

  final Map<String, List<ContentVersion>> _byRecord = {};
  int _counter = 0;

  VersionHistoryService({
    this.maxVersionsPerRecord = 20,
    this.maxAge,
    this.minCheckpointInterval = const Duration(minutes: 5),
    DateTime Function()? now,
    String Function()? newId,
  }) : _now = now ?? (() => DateTime.now().toUtc()),
       _newId = newId ?? (() => '') {
    assert(maxVersionsPerRecord > 0, 'history bound must be positive');
  }

  String _id() {
    final supplied = _newId();
    if (supplied.isNotEmpty) return supplied;
    return 'v${_now().microsecondsSinceEpoch.toRadixString(36)}'
        '-${(_counter++).toRadixString(36)}';
  }

  /// Versions of [recordId], newest first.
  List<ContentVersion> versionsFor(String recordId) {
    final list = List<ContentVersion>.of(_byRecord[recordId] ?? const []);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(list);
  }

  ContentVersion? latestFor(String recordId) {
    final list = versionsFor(recordId);
    return list.isEmpty ? null : list.first;
  }

  int countFor(String recordId) => _byRecord[recordId]?.length ?? 0;

  int get totalVersions =>
      _byRecord.values.fold<int>(0, (s, l) => s + l.length);

  /// Approximate bytes used by retained history (§29.2 accounting).
  int get storageBytes => _byRecord.values
      .expand((l) => l)
      .fold<int>(0, (s, v) => s + v.storageBytes);

  int storageBytesFor(String recordId) => (_byRecord[recordId] ?? const [])
      .fold<int>(0, (s, v) => s + v.storageBytes);

  /// Records a checkpoint. Returns the retained version, or the
  /// existing latest version when the checkpoint was de-duplicated
  /// (identical content) or merged (autosave inside
  /// [minCheckpointInterval] replaces the previous autosave).
  ContentVersion recordCheckpoint({
    required String recordId,
    required String recordKind,
    required String title,
    required String body,
    ContentVersionReason reason = ContentVersionReason.autosaveCheckpoint,
    DateTime? at,
  }) {
    final when = (at ?? _now()).toUtc();
    final latest = latestFor(recordId);
    if (latest != null && latest.hasSameContentAs(title, body)) {
      return latest;
    }
    final version = ContentVersion(
      id: _id(),
      recordId: recordId,
      recordKind: recordKind,
      title: title,
      body: body,
      createdAt: when,
      reason: reason,
    );
    final list = _byRecord.putIfAbsent(recordId, () => []);
    // Merge rapid autosaves: replace a very recent autosave checkpoint
    // instead of growing history on every pause in typing.
    if (reason == ContentVersionReason.autosaveCheckpoint &&
        latest != null &&
        latest.reason == ContentVersionReason.autosaveCheckpoint &&
        when.difference(latest.createdAt) < minCheckpointInterval &&
        !when.isBefore(latest.createdAt)) {
      list.removeWhere((v) => v.id == latest.id);
    }
    list.add(version);
    _prune(recordId, when);
    return version;
  }

  void _prune(String recordId, DateTime now) {
    final list = _byRecord[recordId];
    if (list == null) return;
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (maxAge != null && list.length > 1) {
      final cutoff = now.subtract(maxAge!);
      // Keep the newest even if it is older than the cutoff.
      final kept = <ContentVersion>[list.first];
      kept.addAll(list.skip(1).where((v) => !v.createdAt.isBefore(cutoff)));
      list
        ..clear()
        ..addAll(kept);
    }
    if (list.length > maxVersionsPerRecord) {
      list.removeRange(maxVersionsPerRecord, list.length);
    }
    if (list.isEmpty) _byRecord.remove(recordId);
  }

  /// Restores [versionId] of [recordId] safely (§29.2): the displaced
  /// current content ([currentTitle]/[currentBody]) is first retained
  /// as a pre-restore snapshot, then a new current version carrying
  /// the restored content is recorded. Returns null when the version
  /// does not exist or belongs to another record.
  RestoreResult? restore({
    required String recordId,
    required String versionId,
    required String currentTitle,
    required String currentBody,
    DateTime? at,
  }) {
    final target = (_byRecord[recordId] ?? const <ContentVersion>[])
        .where((v) => v.id == versionId)
        .firstOrNull;
    if (target == null) return null;
    final when = (at ?? _now()).toUtc();
    ContentVersion? preserved;
    if (!target.hasSameContentAs(currentTitle, currentBody)) {
      preserved = recordCheckpoint(
        recordId: recordId,
        recordKind: target.recordKind,
        title: currentTitle,
        body: currentBody,
        reason: ContentVersionReason.preRestoreSnapshot,
        at: when,
      );
    }
    // Record the restored content as the new current version. Bypass
    // de-duplication against the pre-restore snapshot by writing
    // directly when recordCheckpoint would merge/return another entry.
    var restored = recordCheckpoint(
      recordId: recordId,
      recordKind: target.recordKind,
      title: target.title,
      body: target.body,
      reason: ContentVersionReason.restored,
      at: when.add(const Duration(milliseconds: 1)),
    );
    if (restored.id == target.id) {
      // Content identical to the newest checkpoint: still mark a new
      // current version so the restore is visible in history.
      restored = ContentVersion(
        id: _id(),
        recordId: recordId,
        recordKind: target.recordKind,
        title: target.title,
        body: target.body,
        createdAt: when.add(const Duration(milliseconds: 1)),
        reason: ContentVersionReason.restored,
      );
      _byRecord.putIfAbsent(recordId, () => []).add(restored);
      _prune(recordId, restored.createdAt);
    }
    return RestoreResult(restored: restored, preservedCurrent: preserved);
  }

  /// Clears retained history for [recordId] after explicit user
  /// confirmation. The current record itself lives outside this
  /// service and is never touched (§29.2). Returns how many versions
  /// were removed.
  int clearHistory(String recordId) => _byRecord.remove(recordId)?.length ?? 0;

  /// Removes history for a permanently deleted record.
  void forgetRecord(String recordId) => _byRecord.remove(recordId);

  Map<String, dynamic> toJson() => {
    'maxVersionsPerRecord': maxVersionsPerRecord,
    'versions': _byRecord.values
        .expand((l) => l)
        .map((v) => v.toJson())
        .toList(),
  };

  /// Loads history, skipping corrupt entries and re-applying bounds.
  factory VersionHistoryService.fromJson(
    Map<String, dynamic> json, {
    int maxVersionsPerRecord = 20,
    Duration? maxAge,
    Duration minCheckpointInterval = const Duration(minutes: 5),
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final service = VersionHistoryService(
      maxVersionsPerRecord: maxVersionsPerRecord,
      maxAge: maxAge,
      minCheckpointInterval: minCheckpointInterval,
      now: now,
      newId: newId,
    );
    final raw = json['versions'];
    if (raw is List) {
      for (final entry in raw) {
        final v = ContentVersion.tryFromJson(entry);
        if (v == null) continue;
        service._byRecord.putIfAbsent(v.recordId, () => []).add(v);
      }
      for (final recordId in service._byRecord.keys.toList()) {
        service._prune(recordId, service._now());
      }
    }
    return service;
  }
}
