import 'dart:convert';

/// Why a [ContentVersion] checkpoint was retained (BRD §29.2).
enum ContentVersionReason {
  /// Periodic checkpoint taken while editing (never per keystroke).
  autosaveCheckpoint,

  /// Restore point the user created explicitly.
  manualRestorePoint,

  /// Snapshot of the displaced current content, taken before a restore
  /// so restoring can never silently destroy the current version.
  preRestoreSnapshot,

  /// New current version created by restoring an older one.
  restored,

  /// Version that arrived through backup/import.
  imported,
}

extension ContentVersionReasonName on ContentVersionReason {
  static ContentVersionReason fromName(String? name) =>
      ContentVersionReason.values.firstWhere(
        (e) => e.name == name,
        orElse: () => ContentVersionReason.autosaveCheckpoint,
      );
}

/// One retained snapshot of a user-authored record (BRD §29.2):
/// a writing entry, a book note/annotation, a salon record, or any
/// other long-form record identified by a stable [recordId].
///
/// Timestamps are stored in UTC and converted to local time only for
/// display (BRD §29.9).
class ContentVersion {
  final String id;

  /// Stable ID of the record this version belongs to. A version must
  /// never be applied to a different record.
  final String recordId;

  /// Record family, e.g. `writing`, `bookNote`, `salon`.
  final String recordKind;
  final String title;
  final String body;
  final DateTime createdAt; // UTC
  final ContentVersionReason reason;

  const ContentVersion({
    required this.id,
    required this.recordId,
    required this.recordKind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.reason,
  });

  /// Deterministic content fingerprint (FNV-1a over UTF-8). Used only
  /// to detect "nothing changed" checkpoints; it is not a cryptographic
  /// checksum and must not be used for security decisions.
  String get fingerprint => contentFingerprint(title, body);

  static String contentFingerprint(String title, String body) {
    var hash = 0x811c9dc5;
    for (final b in utf8.encode('$title\u0000$body')) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// Approximate storage footprint, for storage accounting (§29.2).
  int get storageBytes =>
      utf8.encode(title).length + utf8.encode(body).length + 128;

  bool hasSameContentAs(String otherTitle, String otherBody) =>
      fingerprint == contentFingerprint(otherTitle, otherBody);

  ContentVersion copyWith({
    String? title,
    String? body,
    DateTime? createdAt,
    ContentVersionReason? reason,
  }) => ContentVersion(
    id: id,
    recordId: recordId,
    recordKind: recordKind,
    title: title ?? this.title,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
    reason: reason ?? this.reason,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'recordId': recordId,
    'recordKind': recordKind,
    'title': title,
    'body': body,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'reason': reason.name,
  };

  /// Tolerant decode: returns null for entries missing the identity
  /// fields, so one corrupt history entry cannot break the record.
  static ContentVersion? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final recordId = raw['recordId'];
    if (id is! String || id.isEmpty) return null;
    if (recordId is! String || recordId.isEmpty) return null;
    final created = DateTime.tryParse('${raw['createdAt'] ?? ''}');
    return ContentVersion(
      id: id,
      recordId: recordId,
      recordKind: raw['recordKind'] is String
          ? raw['recordKind'] as String
          : 'writing',
      title: raw['title'] is String ? raw['title'] as String : '',
      body: raw['body'] is String ? raw['body'] as String : '',
      createdAt: (created ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc(),
      reason: ContentVersionReasonName.fromName(
        raw['reason'] is String ? raw['reason'] as String : null,
      ),
    );
  }

  factory ContentVersion.fromJson(Map<String, dynamic> json) {
    final v = tryFromJson(json);
    if (v == null) {
      throw const FormatException('ContentVersion missing id/recordId');
    }
    return v;
  }

  @override
  bool operator ==(Object other) =>
      other is ContentVersion &&
      other.id == id &&
      other.recordId == recordId &&
      other.recordKind == recordKind &&
      other.title == title &&
      other.body == body &&
      other.createdAt == createdAt &&
      other.reason == reason;

  @override
  int get hashCode =>
      Object.hash(id, recordId, recordKind, title, body, createdAt, reason);
}

/// Simple line-level comparison summary for previewing a version
/// against the current content (BRD §29.2: full word diff optional).
class VersionComparison {
  final bool identical;
  final int addedLines;
  final int removedLines;
  final int unchangedLines;

  const VersionComparison({
    required this.identical,
    required this.addedLines,
    required this.removedLines,
    required this.unchangedLines,
  });

  /// Compares [older] to [newer] by whole lines (multiset difference).
  static VersionComparison compare(String older, String newer) {
    List<String> lines(String s) =>
        s.isEmpty ? const [] : s.split('\n').map((l) => l.trimRight()).toList();
    final a = lines(older);
    final b = lines(newer);
    final remaining = <String, int>{};
    for (final l in a) {
      remaining[l] = (remaining[l] ?? 0) + 1;
    }
    var unchanged = 0;
    var added = 0;
    for (final l in b) {
      final n = remaining[l] ?? 0;
      if (n > 0) {
        remaining[l] = n - 1;
        unchanged++;
      } else {
        added++;
      }
    }
    final removed = remaining.values.fold<int>(0, (s, n) => s + n);
    return VersionComparison(
      identical: added == 0 && removed == 0,
      addedLines: added,
      removedLines: removed,
      unchangedLines: unchanged,
    );
  }
}
