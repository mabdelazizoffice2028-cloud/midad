/// Privacy-safe diagnostic event (BRD §29.4, §29.5).
///
/// A diagnostic event carries only a technical [code], a timestamp,
/// an optional operation ID/state, the app version, and a sanitized
/// context map. It must never contain writing text, private notes,
/// file contents, passwords, PINs, tokens, or unnecessary personal
/// metadata. Sanitization is enforced at construction and again on
/// decode, so even a hand-edited stored log cannot smuggle content
/// into an export.
enum DiagnosticSeverity { info, warning, error }

/// Explicit states for critical operations (BRD §29.4): batch
/// import, export, backup/restore, migration, attachment changes,
/// autosave/recovery.
enum OperationState {
  pending,
  running,
  completed,
  failed,
  cancelled,
  recoverableInterruption,
}

extension OperationStateName on OperationState {
  static OperationState? fromName(String? name) {
    for (final e in OperationState.values) {
      if (e.name == name) return e;
    }
    return null;
  }

  bool get isTerminal =>
      this == OperationState.completed ||
      this == OperationState.failed ||
      this == OperationState.cancelled;

  /// Started but never reached a terminal state: on restart this
  /// must be resumed, rolled back, or offered as a recovery action.
  bool get needsReconciliation =>
      this == OperationState.pending ||
      this == OperationState.running ||
      this == OperationState.recoverableInterruption;
}

class DiagnosticEvent {
  final String id;

  /// Stable technical code, e.g. `backup_restore_failed`.
  /// Normalized to `[a-z0-9_.-]`; anything else becomes `unknown`.
  final String code;
  final DateTime timestamp; // UTC
  final DiagnosticSeverity severity;
  final String? operationId;
  final OperationState? operationState;
  final String appVersion;

  /// Sanitized technical context only (counts, sizes, version
  /// numbers, short codes). See [sanitizeContext].
  final Map<String, Object?> context;

  DiagnosticEvent({
    required this.id,
    required String code,
    required this.timestamp,
    this.severity = DiagnosticSeverity.info,
    this.operationId,
    this.operationState,
    this.appVersion = '',
    Map<String, Object?> context = const {},
  }) : code = normalizeCode(code),
       context = Map.unmodifiable(sanitizeContext(context));

  static final RegExp _codePattern = RegExp(r'^[a-z0-9][a-z0-9_.\-]*$');

  static String normalizeCode(String raw) {
    final c = raw.trim().toLowerCase();
    if (c.isEmpty || c.length > 80 || !_codePattern.hasMatch(c)) {
      return 'unknown';
    }
    return c;
  }

  /// Context keys that may never be logged, matched as substrings of
  /// the lower-cased key.
  static const List<String> forbiddenKeyParts = [
    'password',
    'passwd',
    'pin',
    'token',
    'secret',
    'credential',
    'body',
    'text',
    'note',
    'content',
    'title',
    'email',
    'phone',
    'path',
    'uri',
    'name',
    'author',
    'quote',
  ];

  /// Keeps only privacy-safe context: numbers, booleans, and short
  /// code-like strings under non-forbidden keys. Free text (spaces,
  /// Arabic prose, long strings) is dropped, never truncated into
  /// the log, so user content cannot leak by accident.
  static Map<String, Object?> sanitizeContext(Map<String, Object?> raw) {
    final out = <String, Object?>{};
    for (final entry in raw.entries) {
      final key = entry.key.trim();
      if (key.isEmpty || key.length > 40) continue;
      final lower = key.toLowerCase();
      if (forbiddenKeyParts.any(lower.contains)) continue;
      final value = entry.value;
      if (value is num || value is bool) {
        out[key] = value;
      } else if (value is String) {
        final v = value.trim();
        // Only short machine codes survive (e.g. `schema_v3`, `1.1.0`).
        if (v.isNotEmpty &&
            v.length <= 32 &&
            _codePattern.hasMatch(v.toLowerCase())) {
          out[key] = v;
        }
      }
      // Maps, lists, nulls and everything else are dropped.
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'timestamp': timestamp.toUtc().toIso8601String(),
    'severity': severity.name,
    'operationId': operationId,
    'operationState': operationState?.name,
    'appVersion': appVersion,
    'context': context,
  };

  static DiagnosticEvent? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final ts = DateTime.tryParse('${raw['timestamp'] ?? ''}');
    final rawContext = raw['context'];
    return DiagnosticEvent(
      id: id,
      code: raw['code'] is String ? raw['code'] as String : 'unknown',
      timestamp: (ts ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc(),
      severity: DiagnosticSeverity.values.firstWhere(
        (e) => e.name == raw['severity'],
        orElse: () => DiagnosticSeverity.info,
      ),
      operationId: raw['operationId'] is String
          ? raw['operationId'] as String
          : null,
      operationState: OperationStateName.fromName(
        raw['operationState'] is String
            ? raw['operationState'] as String
            : null,
      ),
      appVersion: raw['appVersion'] is String
          ? raw['appVersion'] as String
          : '',
      context: rawContext is Map
          ? rawContext.map((k, v) => MapEntry('$k', v))
          : const {},
    );
  }

  /// One privacy-safe line for the exportable report.
  String toExportLine() {
    final parts = <String>[
      timestamp.toUtc().toIso8601String(),
      severity.name.toUpperCase(),
      code,
      if (operationId != null) 'op=$operationId',
      if (operationState != null) 'state=${operationState!.name}',
      if (appVersion.isNotEmpty) 'app=$appVersion',
      for (final e in context.entries) '${e.key}=${e.value}',
    ];
    return parts.join(' ');
  }
}
