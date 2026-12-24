import 'dart:convert';

import 'package:flutter/services.dart';

/// Wall-clock reading-session timer (report items 3-2 and 3-3).
///
/// Elapsed time is always derived from timestamps — accumulated
/// manual-pause-excluded time plus `now - runningSince` — never from
/// counting timer ticks. Turning the screen off, backgrounding the
/// app or the OS suspending timers therefore does not stop the
/// clock while the user reads a paper book; only an explicit manual
/// pause does. The full state round-trips through JSON so it can be
/// persisted and restored if the system kills the app mid-session.
class ReadingSessionClock {
  ReadingSessionClock({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  Duration _accumulated = Duration.zero;
  DateTime? _runningSince;

  bool get running => _runningSince != null;

  Duration get elapsed {
    final since = _runningSince;
    if (since == null) return _accumulated;
    final live = _now().difference(since);
    // A clock moved backwards must never produce negative time.
    return _accumulated + (live.isNegative ? Duration.zero : live);
  }

  int get elapsedSeconds => elapsed.inSeconds;

  /// Starts (or resumes) counting. [at] defaults to now; the editor
  /// passes the page-open time so the brief restore check at start
  /// does not lose the first moments of the session.
  void start({DateTime? at}) {
    _runningSince ??= at ?? _now();
  }

  /// Manual pause only. Lifecycle changes must not call this.
  void pause() {
    if (_runningSince == null) return;
    _accumulated = elapsed;
    _runningSince = null;
  }

  void resume() => start();

  Map<String, dynamic> toJson() => {
    'accumulatedMs': _accumulated.inMilliseconds,
    'runningSince': _runningSince?.toUtc().toIso8601String(),
  };

  static ReadingSessionClock fromJson(
    Map<String, dynamic> json, {
    DateTime Function()? now,
  }) {
    final clock = ReadingSessionClock(now: now);
    final accumulatedMs = json['accumulatedMs'];
    if (accumulatedMs is num && accumulatedMs > 0) {
      clock._accumulated = Duration(milliseconds: accumulatedMs.toInt());
    }
    clock._runningSince = DateTime.tryParse('${json['runningSince'] ?? ''}')
        ?.toLocal();
    return clock;
  }
}

/// A live (unfinished) reading session, persisted outside the main
/// library document so it survives the process being killed while
/// the screen is off (report item 3-2).
class ActiveReadingSession {
  final String bookId;
  final String bookTitle;
  final DateTime startAt;
  final int startPage;
  final ReadingSessionClock clock;

  const ActiveReadingSession({
    required this.bookId,
    required this.bookTitle,
    required this.startAt,
    required this.startPage,
    required this.clock,
  });

  Map<String, dynamic> toJson() => {
    'bookId': bookId,
    'bookTitle': bookTitle,
    'startAt': startAt.toUtc().toIso8601String(),
    'startPage': startPage,
    'clock': clock.toJson(),
  };

  static ActiveReadingSession? tryFromJson(
    Object? raw, {
    DateTime Function()? now,
  }) {
    if (raw is! Map) return null;
    final bookId = raw['bookId'];
    final startAt = DateTime.tryParse('${raw['startAt'] ?? ''}');
    final clockJson = raw['clock'];
    if (bookId is! String || bookId.isEmpty || startAt == null) return null;
    if (clockJson is! Map) return null;
    return ActiveReadingSession(
      bookId: bookId,
      bookTitle: raw['bookTitle'] is String ? raw['bookTitle'] as String : '',
      startAt: startAt.toLocal(),
      startPage: raw['startPage'] is num
          ? (raw['startPage'] as num).toInt()
          : 0,
      clock: ReadingSessionClock.fromJson(
        Map<String, dynamic>.from(clockJson),
        now: now,
      ),
    );
  }
}

/// Persists the single active session under its own small
/// SharedPreferences key through the existing `midad/prefs`
/// channel. Writes happen only on start/pause/resume/lifecycle
/// transitions — elapsed time itself is derived from timestamps,
/// so there is no per-second writing. A finished or discarded
/// session clears the key (empty string), so it can never be
/// resurrected or double-counted.
class ActiveSessionStore {
  ActiveSessionStore({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('midad/prefs');

  static const String storageKey = 'midad_active_reading_session';

  final MethodChannel _channel;

  Future<ActiveReadingSession?> load({DateTime Function()? now}) async {
    try {
      final raw = await _channel.invokeMethod<String>('get', {
        'key': storageKey,
      });
      if (raw == null || raw.isEmpty) return null;
      return ActiveReadingSession.tryFromJson(jsonDecode(raw), now: now);
    } catch (_) {
      // A corrupt or unavailable record must not block starting a
      // new session; it is overwritten on the next save.
      return null;
    }
  }

  Future<void> save(ActiveReadingSession session) async {
    try {
      await _channel.invokeMethod('set', {
        'key': storageKey,
        'value': jsonEncode(session.toJson()),
      });
    } catch (_) {
      // Best effort: the in-memory clock keeps running honestly;
      // only kill-recovery would be unavailable.
    }
  }

  Future<void> clear() async {
    try {
      await _channel.invokeMethod('set', {'key': storageKey, 'value': ''});
    } catch (_) {
      // Same best-effort reasoning as [save].
    }
  }
}
