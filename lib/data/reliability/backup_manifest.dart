/// Backup manifest and version-compatibility helpers
/// (BRD §29.8, §29.10; BACKUP-001, PORT-001).
///
/// Four version identifiers stay separate (§29.10): app version,
/// database schema version, backup format version, and bundled
/// asset-library version. Every backup carries a [formatId] and a
/// [formatVersion] independent of the app version, so a package can
/// be identified, validated, and migrated — or rejected safely —
/// without touching current data.
///
/// Unknown top-level fields from a newer backup are preserved in
/// [unknownFields] and written back on [toJson]; they are never
/// silently discarded (§29.8).
class BackupManifest {
  /// Stable format identifier for Midad backup packages.
  static const String midadFormatId = 'midad.backup';

  /// Backup format version this build writes.
  static const int currentFormatVersion = 1;

  /// Oldest backup format version this build can still restore
  /// (directly or through the migration path).
  static const int minSupportedFormatVersion = 1;

  final String formatId;
  final int formatVersion;

  /// Database schema version of the exported data (independent of
  /// [formatVersion] and of the app version).
  final int schemaVersion;
  final String appVersion;
  final DateTime createdAt; // UTC

  /// Record counts by family, e.g. `{'books': 12, 'writings': 30}`.
  final Map<String, int> recordCounts;
  final int attachmentCount;

  /// Whether version history (§29.2) is inside this package. The
  /// user must be told when history is excluded.
  final bool includesVersionHistory;
  final bool includesAttachments;

  /// Integrity checksums by package part, e.g. `{'payload': '…'}`.
  /// Values are opaque strings produced by the backup writer.
  final Map<String, String> checksums;

  /// Unrecognized top-level fields, preserved verbatim.
  final Map<String, Object?> unknownFields;

  const BackupManifest({
    this.formatId = midadFormatId,
    this.formatVersion = currentFormatVersion,
    required this.schemaVersion,
    this.appVersion = '',
    required this.createdAt,
    this.recordCounts = const {},
    this.attachmentCount = 0,
    this.includesVersionHistory = false,
    this.includesAttachments = false,
    this.checksums = const {},
    this.unknownFields = const {},
  });

  int get totalRecords => recordCounts.values.fold<int>(0, (s, n) => s + n);

  static const Set<String> _knownKeys = {
    'formatId',
    'formatVersion',
    'schemaVersion',
    'appVersion',
    'createdAt',
    'recordCounts',
    'attachmentCount',
    'includesVersionHistory',
    'includesAttachments',
    'checksums',
  };

  Map<String, dynamic> toJson() => {
    ...unknownFields,
    'formatId': formatId,
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'recordCounts': recordCounts,
    'attachmentCount': attachmentCount,
    'includesVersionHistory': includesVersionHistory,
    'includesAttachments': includesAttachments,
    'checksums': checksums,
  };

  /// Tolerant decode preserving unknown fields. Missing/invalid
  /// identity fields decode to sentinel values that
  /// [validateManifest] and [checkCompatibility] reject explicitly —
  /// decoding alone never declares a backup usable.
  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    int asInt(Object? v, int fallback) => v is num ? v.toInt() : fallback;
    final counts = <String, int>{};
    final rawCounts = json['recordCounts'];
    if (rawCounts is Map) {
      rawCounts.forEach((k, v) {
        if (v is num) counts['$k'] = v.toInt();
      });
    }
    final sums = <String, String>{};
    final rawSums = json['checksums'];
    if (rawSums is Map) {
      rawSums.forEach((k, v) {
        if (v is String) sums['$k'] = v;
      });
    }
    return BackupManifest(
      formatId: json['formatId'] is String ? json['formatId'] as String : '',
      formatVersion: asInt(json['formatVersion'], 0),
      schemaVersion: asInt(json['schemaVersion'], 0),
      appVersion: json['appVersion'] is String
          ? json['appVersion'] as String
          : '',
      createdAt:
          DateTime.tryParse('${json['createdAt'] ?? ''}')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      recordCounts: counts,
      attachmentCount: asInt(json['attachmentCount'], 0),
      includesVersionHistory: json['includesVersionHistory'] == true,
      includesAttachments: json['includesAttachments'] == true,
      checksums: sums,
      unknownFields: {
        for (final e in json.entries)
          if (!_knownKeys.contains(e.key)) e.key: e.value,
      },
    );
  }

  /// Structural validation of required manifest fields (§29.8).
  /// Returns stable error codes; empty means structurally valid.
  /// Compatibility with this build is a separate check
  /// ([checkCompatibility]).
  static List<String> validateManifest(Map<String, dynamic> json) {
    final errors = <String>[];
    if (json['formatId'] != midadFormatId) {
      errors.add('unknown_format_id');
    }
    final formatVersion = json['formatVersion'];
    if (formatVersion is! num || formatVersion.toInt() < 1) {
      errors.add('missing_format_version');
    }
    final schemaVersion = json['schemaVersion'];
    if (schemaVersion is! num || schemaVersion.toInt() < 1) {
      errors.add('missing_schema_version');
    }
    if (DateTime.tryParse('${json['createdAt'] ?? ''}') == null) {
      errors.add('missing_created_at');
    }
    final counts = json['recordCounts'];
    if (counts != null && counts is! Map) {
      errors.add('invalid_record_counts');
    }
    final sums = json['checksums'];
    if (sums != null && sums is! Map) {
      errors.add('invalid_checksums');
    }
    return errors;
  }

  /// Compatibility of this manifest with a build that writes
  /// [supportedFormatVersion] and database schema
  /// [supportedSchemaVersion] (defaults: this module's format
  /// version; pass the store's schema version at integration).
  BackupCompatibilityResult checkCompatibility({
    int supportedFormatVersion = currentFormatVersion,
    int minFormatVersion = minSupportedFormatVersion,
    int? supportedSchemaVersion,
  }) {
    if (formatId != midadFormatId) {
      return const BackupCompatibilityResult(
        status: BackupCompatibility.invalid,
        errorCode: 'unknown_format_id',
      );
    }
    if (formatVersion < 1 || schemaVersion < 1) {
      return const BackupCompatibilityResult(
        status: BackupCompatibility.invalid,
        errorCode: 'missing_version',
      );
    }
    if (formatVersion > supportedFormatVersion ||
        (supportedSchemaVersion != null &&
            schemaVersion > supportedSchemaVersion)) {
      // From a newer build: reject safely, never silently discard
      // unknown data (§29.8).
      return const BackupCompatibilityResult(
        status: BackupCompatibility.unsupportedTooNew,
        errorCode: 'backup_from_newer_version',
      );
    }
    if (formatVersion < minFormatVersion) {
      return const BackupCompatibilityResult(
        status: BackupCompatibility.unsupportedTooOld,
        errorCode: 'backup_format_too_old',
      );
    }
    if (formatVersion < supportedFormatVersion) {
      return BackupCompatibilityResult(
        status: BackupCompatibility.migratable,
        migrationPath: [
          for (var v = formatVersion + 1; v <= supportedFormatVersion; v++) v,
        ],
      );
    }
    return const BackupCompatibilityResult(
      status: BackupCompatibility.compatible,
    );
  }
}

enum BackupCompatibility {
  /// Same format version: restore directly after integrity checks.
  compatible,

  /// Older supported format: restore through [migrationPath].
  migratable,

  /// Newer than this build understands: reject without data loss.
  unsupportedTooNew,

  /// Older than the supported window: reject with a clear error.
  unsupportedTooOld,

  /// Not a recognizable Midad backup manifest.
  invalid,
}

class BackupCompatibilityResult {
  final BackupCompatibility status;

  /// Format versions to step through, in order, when
  /// [status] is [BackupCompatibility.migratable].
  final List<int> migrationPath;

  /// Stable technical code for diagnostics/user messaging.
  final String? errorCode;

  const BackupCompatibilityResult({
    required this.status,
    this.migrationPath = const [],
    this.errorCode,
  });

  /// True when a restore may proceed (directly or via migration),
  /// subject to integrity validation and staged rollback (§29.8).
  bool get canRestore =>
      status == BackupCompatibility.compatible ||
      status == BackupCompatibility.migratable;
}
