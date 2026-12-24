import 'diagnostic_event.dart';

/// Bounded local diagnostic log (BRD §29.4, DIAG-001/DIAG-002).
///
/// Local only: nothing here uploads, phones home, or includes user
/// content. Export is a user-initiated plain-text report whose scope
/// is disclosed in its own header, ready to preview before sharing.
class DiagnosticLog {
  final int maxEvents;
  final String appVersion;
  final DateTime Function() _now;
  final List<DiagnosticEvent> _events = [];
  int _counter = 0;

  DiagnosticLog({
    this.maxEvents = 200,
    this.appVersion = '',
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc()) {
    assert(maxEvents > 0, 'diagnostic bound must be positive');
  }

  /// All retained events, oldest first.
  List<DiagnosticEvent> get events => List.unmodifiable(_events);

  /// Retained events, newest first (for display).
  List<DiagnosticEvent> get newestFirst => List.unmodifiable(_events.reversed);

  int get length => _events.length;
  bool get isEmpty => _events.isEmpty;

  DiagnosticEvent record(
    String code, {
    DiagnosticSeverity severity = DiagnosticSeverity.info,
    String? operationId,
    OperationState? operationState,
    Map<String, Object?> context = const {},
    DateTime? at,
  }) {
    final event = DiagnosticEvent(
      id:
          'd${_now().microsecondsSinceEpoch.toRadixString(36)}'
          '-${(_counter++).toRadixString(36)}',
      code: code,
      timestamp: (at ?? _now()).toUtc(),
      severity: severity,
      operationId: operationId,
      operationState: operationState,
      appVersion: appVersion,
      context: context,
    );
    _events.add(event);
    if (_events.length > maxEvents) {
      _events.removeRange(0, _events.length - maxEvents);
    }
    return event;
  }

  /// Latest known state per operation ID.
  Map<String, OperationState> latestOperationStates() {
    final states = <String, OperationState>{};
    for (final e in _events) {
      if (e.operationId != null && e.operationState != null) {
        states[e.operationId!] = e.operationState!;
      }
    }
    return states;
  }

  /// Operation IDs that started but never finished — detected on
  /// restart so they can be resumed, rolled back, or surfaced as a
  /// recovery action instead of being reported as success (§29.4).
  List<String> incompleteOperationIds() => latestOperationStates().entries
      .where((e) => e.value.needsReconciliation)
      .map((e) => e.key)
      .toList();

  /// On restart, marks every incomplete operation as a recoverable
  /// interruption. Returns the affected operation IDs.
  List<String> markRecoverableInterruptions() {
    final incomplete = incompleteOperationIds();
    for (final op in incomplete) {
      record(
        'operation_interrupted',
        severity: DiagnosticSeverity.warning,
        operationId: op,
        operationState: OperationState.recoverableInterruption,
      );
    }
    return incomplete;
  }

  void clear() => _events.clear();

  /// User-initiated, privacy-safe plain-text report (§29.4). The
  /// header discloses exactly what is included so the user can
  /// preview it before sharing; event lines contain technical codes
  /// only, never user-authored content.
  String exportText({DateTime? generatedAt}) {
    final when = (generatedAt ?? _now()).toUtc();
    final buffer = StringBuffer()
      ..writeln('Midad diagnostic report')
      ..writeln('Generated: ${when.toIso8601String()}')
      ..writeln('App version: ${appVersion.isEmpty ? 'unknown' : appVersion}')
      ..writeln('Events: ${_events.length} (bounded local log, max $maxEvents)')
      ..writeln(
        'Scope: technical event codes, timestamps, operation IDs/states '
        'and counts only. No writing text, notes, file contents, '
        'passwords, PINs or tokens are included. '
        'This report was generated locally and is shared only by the user.',
      )
      ..writeln('---');
    if (_events.isEmpty) {
      buffer.writeln('(no diagnostic events recorded)');
    } else {
      for (final e in _events) {
        buffer.writeln(e.toExportLine());
      }
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
    'maxEvents': maxEvents,
    'events': _events.map((e) => e.toJson()).toList(),
  };

  /// Loads a stored log, re-sanitizing every event and re-applying
  /// the bound (newest events win).
  factory DiagnosticLog.fromJson(
    Map<String, dynamic> json, {
    int maxEvents = 200,
    String appVersion = '',
    DateTime Function()? now,
  }) {
    final log = DiagnosticLog(
      maxEvents: maxEvents,
      appVersion: appVersion,
      now: now,
    );
    final raw = json['events'];
    if (raw is List) {
      for (final entry in raw) {
        final e = DiagnosticEvent.tryFromJson(entry);
        if (e != null) log._events.add(e);
      }
      if (log._events.length > maxEvents) {
        log._events.removeRange(0, log._events.length - maxEvents);
      }
    }
    return log;
  }
}
