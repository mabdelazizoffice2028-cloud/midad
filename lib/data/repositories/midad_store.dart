import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/utils/format.dart';
import '../models/models.dart';
import '../security/backup_crypto.dart';
import '../security/pin_attempts.dart';
import '../../domain/repositories/library_repository.dart';

/// One preserved copy of data that failed validation on load (review
/// item 2-4). The raw text stays in SharedPreferences under [key] (or in
/// memory in tests) until the owner exports it from Settings.
class CorruptBackupInfo {
  final String key;
  final DateTime? savedAt;
  final int bytes;
  final String sha256;
  const CorruptBackupInfo({
    required this.key,
    required this.savedAt,
    required this.bytes,
    required this.sha256,
  });

  Map<String, dynamic> toJson() => {
    'key': key,
    'savedAt': savedAt?.toIso8601String(),
    'bytes': bytes,
    'sha256': sha256,
  };

  static CorruptBackupInfo? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['key'];
    if (key is! String || key.isEmpty) return null;
    return CorruptBackupInfo(
      key: key,
      savedAt: DateTime.tryParse('${raw['savedAt'] ?? ''}'),
      bytes: raw['bytes'] is num ? (raw['bytes'] as num).toInt() : 0,
      sha256: '${raw['sha256'] ?? ''}',
    );
  }
}

/// Local, offline persistence (schema 4). Single JSON document in Android
/// SharedPreferences via channel `midad/prefs`; no INTERNET permission.
class MidadStore extends ChangeNotifier implements LibraryRepository {
  MidadStore({this.useChannel = true});
  final bool useChannel;
  static const MethodChannel _channel = MethodChannel('midad/prefs');
  static const String _key = 'midad_data_v1';
  static const String _safetyKey = 'midad_safety_backup';
  static const String _corruptLegacyKey = '${_key}_corrupt_backup';
  static const String _corruptIndexKey = '${_key}_corrupt_index';
  static const int maxCorruptBackups = 3;
  static const String _pinAttemptsKey = 'midad_pin_failed_attempts';
  static const String _pinLockedUntilKey = 'midad_pin_locked_until_ms';
  static const int schemaVersion = 4;
  static const String backupFormat = 'midad-backup';
  static const int backupFormatVersion = 2;

  bool loaded = false;
  bool saveFailed = false;

  /// Last persistence failure, kept until a write succeeds so the UI can
  /// surface *why* saving failed instead of only that it did (FIX-05).
  Object? lastSaveError;
  String? loadWarning;
  bool hadExistingData = false;

  /// True when reading the saved document itself failed (review item
  /// 2-3). This is never treated as a first launch: nothing is seeded
  /// or saved, and the UI offers a retry instead of the library.
  bool loadFailed = false;
  Object? loadError;

  /// True while saving is forbidden because the on-disk document is
  /// corrupt/unreadable and must not be overwritten (items 2-3/2-4).
  /// Cleared only by a successful restore or by the owner explicitly
  /// choosing to start fresh after the corrupt copy was preserved.
  bool persistenceBlocked = false;
  bool corruptDataPreserved = false;
  List<CorruptBackupInfo> corruptBackups = [];
  final Map<String, String> _corruptRawCache = {};

  /// Consecutive wrong PIN entries and the escalating wait they caused
  /// (item 3-5). Kept in separate preference keys, outside the backup
  /// payload, so restoring an old backup cannot reset the delay and a
  /// restart cannot clear it.
  int pinFailedAttempts = 0;
  DateTime? pinLockedUntil;

  Duration pinWaitRemaining([DateTime? now]) {
    final until = pinLockedUntil;
    if (until == null) return Duration.zero;
    final remaining = until.difference(now ?? DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  String? lastSafetyBackup;
  MidadPreferences prefs = MidadPreferences();
  @override
  final List<Book> books = [];
  final List<ReadingSession> sessions = [];
  final List<Quote> quotes = [];
  final List<BookNote> notes = [];
  final List<WritingEntry> writings = [];
  final List<QuickIdea> ideas = [];
  final List<SalonSession> salonDrafts = [];
  final List<DeletedItem> deletedItems = [];
  final List<Map<String, dynamic>> assets = [];
  final List<Map<String, dynamic>> assetLinks = [];
  final List<Map<String, dynamic>> contentVersions = [];
  final List<Map<String, dynamic>> draftCheckpoints = [];
  final List<Map<String, dynamic>> diagnostics = [];
  final List<Map<String, dynamic>> operations = [];

  // ---------- lifecycle ----------
  Future<void> load() async {
    loadFailed = false;
    loadError = null;
    String? raw;
    if (useChannel) {
      try {
        raw = await _channel.invokeMethod<String>('get', {'key': _key});
      } catch (error) {
        // Item 2-3: a failed read is not a first launch. Seed nothing,
        // save nothing; the UI shows a retry screen over everything.
        loadFailed = true;
        loadError = error;
        persistenceBlocked = true;
        loaded = false;
        notifyListeners();
        return;
      }
    }
    if (raw == null) {
      // Genuinely no saved document: first launch.
      persistenceBlocked = false;
      corruptDataPreserved = false;
      loadWarning = null;
      _seed();
      await _save();
    } else {
      // Item 2-4: validate exactly like a restore, including the
      // checksum, before trusting the saved document. Legacy documents
      // without a checksum, and legacy payload shapes, still load.
      final decoded = raw.isEmpty ? null : _decodeValidBackup(raw);
      if (decoded == null) {
        await _preserveCorrupt(raw);
        corruptDataPreserved = true;
        persistenceBlocked = true;
        loadWarning = AppStrings.loadWarning;
        _seed();
        // Deliberately no _save(): the corrupt document stays on disk,
        // preserved above, until the owner restores a valid backup or
        // explicitly starts fresh from Settings.
      } else {
        persistenceBlocked = false;
        corruptDataPreserved = false;
        loadWarning = null;
        _applyJson(decoded);
        hadExistingData = true;
        // Existing users are never forced through onboarding (BRD §14.4).
        if (!prefs.onboardingDone) prefs.onboardingDone = true;
        final deletedBeforePurge = deletedItems.length;
        purgeExpiredDeleted(notify: false);
        if (deletedItems.length != deletedBeforePurge) {
          // Persist the purge instead of leaving disk and memory diverged
          // until some unrelated later change happens to save (FIX-05).
          await _save();
        }
      }
    }
    await _loadAuxiliaryState();
    loaded = true;
    notifyListeners();
  }

  /// Corrupt-copy index and PIN attempt state. A failure here never
  /// discards the main document; for the PIN it fails closed with the
  /// first delay when a lock is configured.
  Future<void> _loadAuxiliaryState() async {
    if (!useChannel) return;
    try {
      final indexRaw = corruptBackups.isNotEmpty
          ? null
          : await _channel.invokeMethod<String>('get', {
              'key': _corruptIndexKey,
            });
      if (indexRaw != null && indexRaw.isNotEmpty) {
        final decoded = jsonDecode(indexRaw);
        if (decoded is List) {
          corruptBackups = decoded
              .map(CorruptBackupInfo.fromJson)
              .whereType<CorruptBackupInfo>()
              .take(maxCorruptBackups)
              .toList();
        }
      }
    } catch (_) {
      // Keep whatever _preserveCorrupt already recorded in memory.
    }
    if (corruptBackups.isEmpty) {
      // Surface a legacy single-slot copy from older builds even when
      // the current document is healthy, so it stays exportable.
      try {
        final legacy = await _channel.invokeMethod<String>('get', {
          'key': _corruptLegacyKey,
        });
        if (legacy != null && legacy.isNotEmpty) {
          final legacyBytes = utf8.encode(legacy);
          corruptBackups = [
            CorruptBackupInfo(
              key: _corruptLegacyKey,
              savedAt: null,
              bytes: legacyBytes.length,
              sha256: crypto.sha256.convert(legacyBytes).toString(),
            ),
          ];
        }
      } catch (_) {}
    }
    try {
      final attemptsRaw = await _channel.invokeMethod<String>('get', {
        'key': _pinAttemptsKey,
      });
      final untilRaw = await _channel.invokeMethod<String>('get', {
        'key': _pinLockedUntilKey,
      });
      pinFailedAttempts = int.tryParse(attemptsRaw ?? '') ?? 0;
      if (pinFailedAttempts < 0) pinFailedAttempts = 0;
      final untilMs = int.tryParse(untilRaw ?? '');
      pinLockedUntil = untilMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(untilMs);
    } catch (_) {
      if (prefs.lockEnabled && prefs.pinHash.isNotEmpty) {
        pinFailedAttempts = PinAttemptPolicy.freeAttempts + 1;
        pinLockedUntil = DateTime.now().add(PinAttemptPolicy.firstDelay);
      }
    }
  }

  /// Preserves [raw] as the newest of at most [maxCorruptBackups]
  /// dated corrupt copies (item 2-4). Re-launching over the same
  /// corrupt document does not rotate older, different copies away.
  Future<void> _preserveCorrupt(String raw) async {
    final bytes = utf8.encode(raw);
    final digest = crypto.sha256.convert(bytes).toString();
    final now = DateTime.now();
    if (!useChannel) {
      if (corruptBackups.isNotEmpty && corruptBackups.first.sha256 == digest) {
        return;
      }
      final key = 'memory-corrupt-${now.microsecondsSinceEpoch}';
      _corruptRawCache[key] = raw;
      corruptBackups = [
        CorruptBackupInfo(
          key: key,
          savedAt: now,
          bytes: bytes.length,
          sha256: digest,
        ),
        ...corruptBackups,
      ].take(maxCorruptBackups).toList();
      final kept = corruptBackups.map((e) => e.key).toSet();
      _corruptRawCache.removeWhere((k, _) => !kept.contains(k));
      return;
    }
    try {
      var entries = <CorruptBackupInfo>[];
      final indexRaw = await _channel.invokeMethod<String>('get', {
        'key': _corruptIndexKey,
      });
      if (indexRaw != null && indexRaw.isNotEmpty) {
        final decoded = jsonDecode(indexRaw);
        if (decoded is List) {
          entries = decoded
              .map(CorruptBackupInfo.fromJson)
              .whereType<CorruptBackupInfo>()
              .toList();
        }
      }
      // Adopt the single legacy copy written by older builds so it is
      // exportable and counts toward the rotation instead of being
      // silently overwritten.
      if (!entries.any((e) => e.key == _corruptLegacyKey)) {
        final legacy = await _channel.invokeMethod<String>('get', {
          'key': _corruptLegacyKey,
        });
        if (legacy != null && legacy.isNotEmpty) {
          final legacyBytes = utf8.encode(legacy);
          entries.add(
            CorruptBackupInfo(
              key: _corruptLegacyKey,
              savedAt: null,
              bytes: legacyBytes.length,
              sha256: crypto.sha256.convert(legacyBytes).toString(),
            ),
          );
        }
      }
      if (entries.isNotEmpty && entries.first.sha256 == digest) {
        corruptBackups = entries.take(maxCorruptBackups).toList();
        return;
      }
      final key = '${_key}_corrupt_backup_${now.microsecondsSinceEpoch}';
      final stored = await _channel.invokeMethod<bool>('set', {
        'key': key,
        'value': raw,
      });
      if (stored != true) throw StateError('corrupt copy not confirmed');
      entries = [
        CorruptBackupInfo(
          key: key,
          savedAt: now,
          bytes: bytes.length,
          sha256: digest,
        ),
        ...entries,
      ];
      final kept = entries.take(maxCorruptBackups).toList();
      for (final dropped in entries.skip(maxCorruptBackups)) {
        try {
          await _channel.invokeMethod('remove', {'key': dropped.key});
        } catch (_) {}
      }
      corruptBackups = kept;
      await _channel.invokeMethod('set', {
        'key': _corruptIndexKey,
        'value': jsonEncode(kept.map((e) => e.toJson()).toList()),
      });
    } catch (_) {
      // Last resort: the legacy single slot, exactly as older builds
      // behaved, plus an in-memory index entry for export this session.
      try {
        await _channel.invokeMethod('set', {
          'key': _corruptLegacyKey,
          'value': raw,
        });
      } catch (_) {}
      _corruptRawCache[_corruptLegacyKey] = raw;
      corruptBackups = [
        CorruptBackupInfo(
          key: _corruptLegacyKey,
          savedAt: now,
          bytes: bytes.length,
          sha256: digest,
        ),
      ];
    }
  }

  /// Raw text of one preserved corrupt copy, for export from Settings.
  Future<String?> corruptBackupRaw(CorruptBackupInfo info) async {
    final cached = _corruptRawCache[info.key];
    if (cached != null) return cached;
    if (!useChannel) return null;
    try {
      return await _channel.invokeMethod<String>('get', {'key': info.key});
    } catch (_) {
      return null;
    }
  }

  /// The owner's explicit decision, after a corrupt load, to replace
  /// the corrupt document with a fresh library. The preserved corrupt
  /// copies remain exportable. Returns false (and stays blocked) when
  /// the fresh document could not be confirmed on disk.
  Future<bool> discardCorruptAndStartFresh() async {
    if (loadFailed) return false;
    _seed();
    prefs.onboardingDone = true;
    persistenceBlocked = false;
    final ok = await _save();
    if (!ok) {
      persistenceBlocked = true;
      notifyListeners();
      return false;
    }
    corruptDataPreserved = false;
    loadWarning = null;
    notifyListeners();
    return true;
  }

  // ---------- PIN attempt delay (item 3-5) ----------
  Future<void> _persistPinAttemptState() async {
    if (!useChannel) return;
    try {
      await _channel.invokeMethod('set', {
        'key': _pinAttemptsKey,
        'value': '$pinFailedAttempts',
      });
      await _channel.invokeMethod('set', {
        'key': _pinLockedUntilKey,
        'value': '${pinLockedUntil?.millisecondsSinceEpoch ?? ''}',
      });
    } catch (_) {
      // The in-memory delay still applies for this session.
    }
  }

  /// Records one wrong PIN entry and returns the wait now imposed.
  Future<Duration> recordPinFailure({DateTime? now}) async {
    pinFailedAttempts++;
    final delay = PinAttemptPolicy.delayAfterFailures(pinFailedAttempts);
    pinLockedUntil = delay == Duration.zero
        ? null
        : (now ?? DateTime.now()).add(delay);
    await _persistPinAttemptState();
    return delay;
  }

  Future<void> resetPinAttempts() async {
    pinFailedAttempts = 0;
    pinLockedUntil = null;
    await _persistPinAttemptState();
  }

  void _seed() {
    prefs = MidadPreferences();
    books.clear();
    sessions.clear();
    quotes.clear();
    notes.clear();
    ideas.clear();
    salonDrafts.clear();
    deletedItems.clear();
    assets.clear();
    assetLinks.clear();
    contentVersions.clear();
    draftCheckpoints.clear();
    diagnostics.clear();
    operations.clear();
    writings
      ..clear()
      ..add(
        WritingEntry(
          id: 'seed-pinned-writing',
          title: AppStrings.pinnedWritingTitle,
          body: AppStrings.pinnedWritingBody,
          pinned: true,
        ),
      );
  }

  Future<void> resetAll() async {
    if (loadFailed) return;
    // An explicit wipe is the owner's decision even after a corrupt
    // load; preserved corrupt copies are not deleted by it.
    _seed();
    prefs.onboardingDone = true;
    final wasBlocked = persistenceBlocked;
    persistenceBlocked = false;
    final ok = await _save();
    if (!ok && wasBlocked) persistenceBlocked = true;
    if (ok) {
      corruptDataPreserved = false;
      loadWarning = null;
    }
    notifyListeners();
  }

  // ---------- queued / coalesced persistence (FIX-05) ----------
  // Every mutation registers a new save generation. A single writer
  // drains the queue: it snapshots the *latest* state, writes it, and
  // only writes again if the generation advanced while that write was
  // in flight. A synchronous burst of changes therefore coalesces into
  // one write, changes during a write coalesce into exactly one
  // follow-up write, and writes can never land out of order or be lost.
  // Each _save() future resolves only when a write covering its
  // generation has been confirmed (true) or has definitively failed
  // with no newer write to supersede it (false).
  int _pendingSaveGeneration = 0;
  int _persistedSaveGeneration = 0;
  int _lastFailedSaveGeneration = 0;
  int _persistedWriteCount = 0;
  bool _saveWriterActive = false;
  bool _disposed = false;
  final List<({int generation, Completer<bool> completer})> _saveWaiters = [];

  /// True while the newest state has not yet been confirmed on disk,
  /// including after a failed write that still needs a retry.
  bool get hasUnsavedChanges =>
      _pendingSaveGeneration > _persistedSaveGeneration;

  /// Number of confirmed persistence writes; makes coalescing
  /// observable in tests/profiling instead of a matter of faith.
  int get persistedWriteCount => _persistedWriteCount;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<bool> _save() {
    if (persistenceBlocked) {
      // Items 2-3/2-4: never overwrite an unreadable/corrupt document.
      saveFailed = true;
      lastSaveError = StateError(
        'Saving is blocked until the preserved data is dealt with.',
      );
      return Future.value(false);
    }
    final generation = ++_pendingSaveGeneration;
    final completer = Completer<bool>();
    _saveWaiters.add((generation: generation, completer: completer));
    _scheduleSaveWriter();
    return completer.future;
  }

  void _scheduleSaveWriter() {
    if (_saveWriterActive) return;
    _saveWriterActive = true;
    // A microtask (not a timer/debounce) lets a synchronous burst of
    // mutations coalesce into one snapshot without opening a window in
    // which a process kill could lose an acknowledged change.
    scheduleMicrotask(_drainSaveQueue);
  }

  void _completeSaveWaiters(int throughGeneration, bool ok) {
    final done = _saveWaiters
        .where((w) => w.generation <= throughGeneration)
        .toList();
    _saveWaiters.removeWhere((w) => w.generation <= throughGeneration);
    for (final waiter in done) {
      if (!waiter.completer.isCompleted) waiter.completer.complete(ok);
    }
  }

  Future<void> _drainSaveQueue() async {
    try {
      while (_pendingSaveGeneration > _persistedSaveGeneration) {
        final generation = _pendingSaveGeneration;
        try {
          if (useChannel) {
            final ok = await _channel.invokeMethod<bool>('set', {
              'key': _key,
              'value': _persistenceJson(),
            });
            // The Android side returns SharedPreferences.commit()'s
            // result; a false there is a real failure and must not be
            // reported as a successful save.
            if (ok != true) {
              throw StateError('Persistence commit was not confirmed.');
            }
          }
          _persistedSaveGeneration = generation;
          _persistedWriteCount++;
          lastSaveError = null;
          if (saveFailed) {
            saveFailed = false;
            _notify();
          }
          _completeSaveWaiters(generation, true);
        } catch (error) {
          lastSaveError = error;
          _lastFailedSaveGeneration = generation;
          saveFailed = true;
          _notify();
          if (_pendingSaveGeneration > generation) {
            // Newer state arrived during the failed write; give it its
            // own attempt. Earlier waiters stay pending because that
            // write, if it succeeds, also persists their changes.
            continue;
          }
          _completeSaveWaiters(generation, false);
          // Stop here rather than retrying in a hot loop. The state
          // stays dirty (hasUnsavedChanges) so the next mutation,
          // saveNow(), or flushPendingSaves() retries the latest data.
          break;
        }
      }
    } finally {
      _saveWriterActive = false;
      // A listener notified above may have mutated synchronously while
      // the writer was still marked active; do not strand that change.
      if (_pendingSaveGeneration > _persistedSaveGeneration &&
          _pendingSaveGeneration > _lastFailedSaveGeneration) {
        _scheduleSaveWriter();
      }
    }
  }

  /// Honest autosave: forces a write of the latest state and resolves
  /// true only after that write is confirmed.
  Future<bool> saveNow() => _save();

  /// Waits until every change made so far is confirmed on disk,
  /// retrying after an earlier failure. Unlike [saveNow] it does not
  /// write again when nothing is outstanding.
  Future<bool> flushPendingSaves() {
    if (!hasUnsavedChanges) return Future.value(!saveFailed);
    return _save();
  }

  void updatePrefs(void Function(MidadPreferences) change) {
    change(prefs);
    _changed();
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  void touch() => _changed();

  // ---------- backup / restore ----------
  Map<String, dynamic> _payload() => {
    'books': books.map((b) => b.toJson()).toList(),
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'quotes': quotes.map((q) => q.toJson()).toList(),
    'notes': notes.map((n) => n.toJson()).toList(),
    'writings': writings.map((w) => w.toJson()).toList(),
    'ideas': ideas.map((i) => i.toJson()).toList(),
    'salonDrafts': salonDrafts.map((d) => d.toJson()).toList(),
    'deletedItems': deletedItems.map((d) => d.toJson()).toList(),
    'assets': assets,
    'assetLinks': assetLinks,
    'contentVersions': contentVersions,
    'draftCheckpoints': draftCheckpoints,
    'diagnostics': diagnostics,
    'operations': operations,
    'prefs': prefs.toJson(),
  };

  static const _payloadKeys = [
    'books',
    'sessions',
    'quotes',
    'notes',
    'writings',
    'ideas',
    'salonDrafts',
    'deletedItems',
    'assets',
    'assetLinks',
    'contentVersions',
    'draftCheckpoints',
    'diagnostics',
    'operations',
    'prefs',
  ];

  /// Full SHA-256 plus encoded length for checkpoint/version binding.
  static ({String sha256, int length}) strongChecksumOf(Object? payload) {
    final bytes = utf8.encode(jsonEncode(payload));
    return (
      sha256: crypto.sha256.convert(bytes).toString(),
      length: bytes.length,
    );
  }

  /// Checksum written into new backups (FIX-06): full SHA-256 hex of the
  /// UTF-8 JSON payload. The `checksumAlgorithm` field in [exportJson]
  /// names it explicitly so the format is self-describing.
  static String checksumOf(Object? payload) => strongChecksumOf(payload).sha256;

  /// Legacy FNV-1a 32-bit checksum written by builds before 1.3.0.
  /// Kept only so older backups remain importable; never written anew.
  static String legacyChecksumOf(Object? payload) {
    final bytes = utf8.encode(jsonEncode(payload));
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// A stored checksum matches [payload] under exactly one algorithm,
  /// chosen by its shape: 64 hex chars = SHA-256 (current), 8 hex chars
  /// = legacy FNV-1a. Any other shape never matches.
  static bool _checksumMatches(Object? payload, String checksum) {
    final normalized = checksum.toLowerCase();
    if (RegExp(r'^[0-9a-f]{64}$').hasMatch(normalized)) {
      return checksumOf(payload) == normalized;
    }
    if (RegExp(r'^[0-9a-f]{8}$').hasMatch(normalized)) {
      return legacyChecksumOf(payload) == normalized;
    }
    return false;
  }

  /// Human-readable backup document; format and checksum unchanged.
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  String exportJson() => _encodeDocument(pretty: true);

  /// The same document without indentation for the on-device copy:
  /// identical fields/checksum, materially fewer bytes through the
  /// platform channel on every save of a large library (FIX-05).
  String _persistenceJson() => _encodeDocument(pretty: false);

  Map<String, dynamic> _document() {
    final payload = _payload();
    return {
      'app': AppStrings.appName,
      'owner': AppConfig.ownerName,
      'format': backupFormat,
      'formatVersion': backupFormatVersion,
      'schemaVersion': schemaVersion,
      'assetLibraryVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'checksumAlgorithm': 'SHA-256',
      'checksum': checksumOf(payload),
      ...payload,
    };
  }

  String _encodeDocument({required bool pretty}) {
    final document = _document();
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(document)
        : jsonEncode(document);
  }

  /// Streams the backup document to [file] in chunks (item 2-5), so
  /// exporting to a user-chosen file never builds one giant string for
  /// the clipboard. The document format and checksum are unchanged.
  Future<void> writeBackupToFile(File file) async {
    final byteSink = file.openWrite();
    try {
      const JsonEncoder.withIndent('  ')
          .startChunkedConversion(_Utf8ChunkSink(byteSink))
        ..add(_document())
        ..close();
      await byteSink.flush();
    } finally {
      await byteSink.close();
    }
  }

  String exportEncrypted(String password) =>
      BackupCrypto.encrypt(exportJson(), password);

  bool _looksLikeMidad(Map<String, dynamic> j) =>
      j['books'] is List ||
      j['sessions'] is List ||
      j['quotes'] is List ||
      j['writings'] is List ||
      j['salonDrafts'] is List;

  Map<String, int>? previewBackup(String raw) {
    final j = _decodeValidBackup(raw);
    if (j == null) return null;
    int n(String k) => (j[k] as List?)?.length ?? 0;
    return {
      'books': n('books'),
      'sessions': n('sessions'),
      'quotes': n('quotes'),
      'notes': n('notes'),
      'writings': n('writings'),
      'ideas': n('ideas'),
      'salonDrafts': n('salonDrafts'),
    };
  }

  Map<String, dynamic>? _decodeValidBackup(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (!_looksLikeMidad(decoded)) return null;
      final schema = decoded['schemaVersion'];
      if (schema is num && schema.toInt() > schemaVersion) return null;
      final checksum = decoded['checksum'];
      // A declared algorithm is authoritative: a backup claiming SHA-256
      // must carry a full-length SHA-256 checksum (no silent downgrade to
      // the legacy FNV-1a shape), and unknown algorithms are refused.
      // Backups from before 1.3.0 declare no algorithm and keep the
      // legacy shape-based check in [_checksumMatches].
      final algorithm = decoded['checksumAlgorithm'];
      if (algorithm != null &&
          (algorithm != 'SHA-256' ||
              checksum is! String ||
              checksum.length != 64)) {
        return null;
      }
      if (checksum is String) {
        final payload = <String, dynamic>{
          for (final k in _payloadKeys)
            if (decoded.containsKey(k)) k: decoded[k],
        };
        if (!_checksumMatches(payload, checksum)) {
          final schema3 = Map<String, dynamic>.from(payload)
            ..removeWhere(
              (k, _) => [
                'assets',
                'assetLinks',
                'contentVersions',
                'draftCheckpoints',
                'diagnostics',
                'operations',
              ].contains(k),
            );
          if (!_checksumMatches(schema3, checksum)) {
            // Legacy schema-2 payloads lack the new keys.
            final legacy = Map<String, dynamic>.from(payload)
              ..removeWhere(
                (k, _) => ![
                  'books',
                  'sessions',
                  'quotes',
                  'writings',
                  'salonDrafts',
                  'prefs',
                ].contains(k),
              );
            if (!_checksumMatches(legacy, checksum)) {
              final noPrefs = Map<String, dynamic>.from(legacy)
                ..remove('prefs');
              if (!_checksumMatches(noPrefs, checksum)) return null;
            }
          }
        }
      }
      _parseAll(decoded); // dry-run before touching live data
      return decoded;
    } catch (_) {
      return null;
    }
  }

  ({
    List<Book> books,
    List<ReadingSession> sessions,
    List<Quote> quotes,
    List<BookNote> notes,
    List<WritingEntry> writings,
    List<QuickIdea> ideas,
    List<SalonSession> salonDrafts,
    List<DeletedItem> deletedItems,
    List<Map<String, dynamic>> assets,
    List<Map<String, dynamic>> assetLinks,
    List<Map<String, dynamic>> contentVersions,
    List<Map<String, dynamic>> draftCheckpoints,
    List<Map<String, dynamic>> diagnostics,
    List<Map<String, dynamic>> operations,
    MidadPreferences prefs,
  })
  _parseAll(Map<String, dynamic> j) {
    List<T> parse<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(f)
            .toList();
    final parsedBooks = parse('books', Book.fromJson);
    for (final b in parsedBooks) {
      _normalizeBook(b);
    }
    final parsedSessions = parse('sessions', ReadingSession.fromJson);
    for (final s in parsedSessions) {
      if (s.minutes < 0) s.minutes = 0;
      if (s.pagesRead < 0) s.pagesRead = 0;
    }
    final parsedWritings = parse('writings', WritingEntry.fromJson);
    final parsedIdeas = parse('ideas', QuickIdea.fromJson);
    // Migration: legacy sparks become Quick Ideas, originals preserved.
    final entries = <WritingEntry>[];
    for (final w in parsedWritings) {
      if (w.kind == WritingKind.spark) {
        if (!parsedIdeas.any((i) => i.id == w.id)) {
          parsedIdeas.add(
            QuickIdea(
              id: w.id,
              text: w.title.isEmpty || w.title == AppStrings.untitledSpark
                  ? w.body
                  : '${w.title}\n${w.body}',
              createdAt: w.createdAt,
              updatedAt: w.updatedAt,
            ),
          );
        }
      } else {
        entries.add(w);
      }
    }
    return (
      books: parsedBooks,
      sessions: parsedSessions,
      quotes: parse('quotes', Quote.fromJson),
      notes: parse('notes', BookNote.fromJson),
      writings: entries,
      ideas: parsedIdeas,
      salonDrafts: parse('salonDrafts', SalonSession.fromJson),
      deletedItems: parse('deletedItems', DeletedItem.fromJson),
      assets: parse('assets', (j) => Map<String, dynamic>.from(j)),
      assetLinks: parse('assetLinks', (j) => Map<String, dynamic>.from(j)),
      contentVersions: parse(
        'contentVersions',
        (j) => Map<String, dynamic>.from(j),
      ),
      draftCheckpoints: parse(
        'draftCheckpoints',
        (j) => Map<String, dynamic>.from(j),
      ),
      diagnostics: parse('diagnostics', _sanitizeDiagnostic),
      operations: parse('operations', (j) => Map<String, dynamic>.from(j)),
      prefs: j['prefs'] is Map<String, dynamic>
          ? MidadPreferences.fromJson(j['prefs'] as Map<String, dynamic>)
          : MidadPreferences(),
    );
  }

  void _applyJson(Map<String, dynamic> j) {
    final p = _parseAll(j); // all-or-nothing
    books
      ..clear()
      ..addAll(p.books);
    sessions
      ..clear()
      ..addAll(p.sessions);
    quotes
      ..clear()
      ..addAll(p.quotes);
    notes
      ..clear()
      ..addAll(p.notes);
    writings
      ..clear()
      ..addAll(p.writings);
    ideas
      ..clear()
      ..addAll(p.ideas);
    salonDrafts
      ..clear()
      ..addAll(p.salonDrafts);
    deletedItems
      ..clear()
      ..addAll(p.deletedItems);
    assets
      ..clear()
      ..addAll(p.assets);
    assetLinks
      ..clear()
      ..addAll(p.assetLinks);
    contentVersions
      ..clear()
      ..addAll(p.contentVersions);
    draftCheckpoints
      ..clear()
      ..addAll(p.draftCheckpoints);
    diagnostics
      ..clear()
      ..addAll(p.diagnostics);
    operations
      ..clear()
      ..addAll(p.operations);
    prefs = p.prefs;
  }

  /// Restore with safety backup + rollback (BRD §11.3). Atomic in effect:
  /// data swaps only after full validation; a failed save rolls back.
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  Future<bool> importJsonSafe(String raw) async {
    final decoded = _decodeValidBackup(raw);
    if (decoded == null) return false;
    final safety = exportJson();
    lastSafetyBackup = safety;
    if (useChannel) {
      try {
        await _channel.invokeMethod('set', {
          'key': _safetyKey,
          'value': safety,
        });
      } catch (_) {}
    }
    final wasBlocked = persistenceBlocked;
    _applyJson(decoded);
    // A validated restore is an explicit way out of a corrupt load:
    // allow exactly this save, and re-block if it cannot be confirmed.
    persistenceBlocked = false;
    final ok = await _save();
    if (!ok) {
      persistenceBlocked = wasBlocked;
      final back = _decodeValidBackup(safety);
      if (back != null) _applyJson(back);
      notifyListeners();
      return false;
    }
    corruptDataPreserved = false;
    loadWarning = null;
    notifyListeners();
    return true;
  }

  bool importJson(String raw) {
    // The synchronous path cannot confirm the write, so it must not be
    // used to leave a blocked (corrupt-load) state; importJsonSafe can.
    if (persistenceBlocked) return false;
    final decoded = _decodeValidBackup(raw);
    if (decoded == null) return false;
    lastSafetyBackup = exportJson();
    _applyJson(decoded);
    _changed();
    return true;
  }

  Future<bool> importEncrypted(String raw, String password) async {
    final plain = BackupCrypto.decrypt(raw, password);
    if (plain == null) return false;
    return importJsonSafe(plain);
  }

  // ---------- books ----------
  List<Book> get readingBooks =>
      books.where((b) => b.readingStatus == ReadingStatus.reading).toList();

  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  Book? bookById(String? id) {
    for (final b in books) {
      if (b.id == id) return b;
    }
    return null;
  }

  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  bool isDuplicate(Book candidate) => books.any(
    (b) =>
        b.id != candidate.id &&
        normalizeArabic(b.title) == normalizeArabic(candidate.title) &&
        normalizeArabic(b.author) == normalizeArabic(candidate.author),
  );

  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  void upsertBook(Book book) {
    _normalizeBook(book);
    final i = books.indexWhere((b) => b.id == book.id);
    if (i >= 0) {
      books[i] = book;
    } else {
      books.insert(0, book);
    }
    _changed();
  }

  /// Book deletion choices (BRD §12.4): book only, or book + related.
  /// Everything goes to Recently Deleted; sessions are kept either way
  /// unless related deletion is chosen (then they move too via payload).
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  void deleteBook(String id, {bool includeRelated = false}) {
    final i = books.indexWhere((b) => b.id == id);
    if (i < 0) return;
    final book = books.removeAt(i);
    deletedItems.insert(0, DeletedItem(type: 'book', payload: book.toJson()));
    if (includeRelated) {
      for (final q in quotes.where((q) => q.bookId == id).toList()) {
        quotes.remove(q);
        deletedItems.insert(0, DeletedItem(type: 'quote', payload: q.toJson()));
      }
      for (final n in notes.where((n) => n.bookId == id).toList()) {
        notes.remove(n);
        deletedItems.insert(0, DeletedItem(type: 'note', payload: n.toJson()));
      }
    }
    _changed();
  }

  void undoDeleteBook() {
    final i = deletedItems.indexWhere((d) => d.type == 'book');
    if (i >= 0) restoreDeleted(deletedItems[i].id);
  }

  bool addCatalogBook(Book book) {
    if (isDuplicate(book)) return false;
    upsertBook(book);
    return true;
  }

  bool hasBook(String title, String author) => books.any(
    (b) =>
        normalizeArabic(b.title) == normalizeArabic(title) &&
        (author.isEmpty ||
            normalizeArabic(b.author) == normalizeArabic(author)),
  );

  void toggleFavorite(Book book) {
    book.favorite = !book.favorite;
    _changed();
  }

  void setRating(Book book, double rating) {
    book.rating = rating.clamp(0, 5).toDouble();
    _changed();
  }

  void bumpPage(Book book, int delta) {
    if (book.readingStatus == ReadingStatus.finished && delta < 0) {
      book.readingStatus = ReadingStatus.reading;
      book.finishedAt = null;
    }
    if (delta > 0 && book.readingStatus == ReadingStatus.notStarted) {
      book.readingStatus = ReadingStatus.reading;
    }
    book.currentPage += delta;
    book.lastOpenedAt = DateTime.now();
    _normalizeBook(book);
    _changed();
  }

  /// Independent progress update (BRD §5.8), no session required.
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  @override
  void setProgress(Book book, int page) {
    book.currentPage = page;
    book.lastOpenedAt = DateTime.now();
    if (page > 0 && book.readingStatus == ReadingStatus.notStarted) {
      book.readingStatus = ReadingStatus.reading;
    }
    _normalizeBook(book);
    _changed();
  }

  void _normalizeBook(Book b) {
    if (b.pages < 0) b.pages = 0;
    if (b.currentPage < 0) b.currentPage = 0;
    if (b.pages > 0 && b.currentPage > b.pages) b.currentPage = b.pages;
    b.rating = b.rating.clamp(0, 5).toDouble();
    if (b.readingStatus == ReadingStatus.finished) {
      if (b.pages > 0) b.currentPage = b.pages;
      b.finishedAt ??= DateTime.now();
    } else {
      b.finishedAt = null;
    }
    if (b.readingStatus == ReadingStatus.reading) {
      b.startedAt ??= DateTime.now();
      if (b.pages > 0 && b.currentPage >= b.pages) {
        b.readingStatus = ReadingStatus.finished;
        b.finishedAt ??= DateTime.now();
      }
    }
    if (b.readingStatus == ReadingStatus.finished &&
        b.pages > 0 &&
        b.currentPage < b.pages) {
      b.readingStatus = ReadingStatus.reading;
      b.finishedAt = null;
    }
  }

  // ---------- sessions ----------
  int get totalMinutes => sessions.fold(0, (s, e) => s + e.minutes);
  int get totalPagesRead => sessions.fold(0, (s, e) => s + e.pagesRead);
  int get finishedBooks =>
      books.where((b) => b.readingStatus == ReadingStatus.finished).length;

  int minutesOn(DateTime day) => sessions
      .where(
        (s) =>
            s.date.year == day.year &&
            s.date.month == day.month &&
            s.date.day == day.day,
      )
      .fold(0, (sum, s) => sum + s.minutes);

  void _clampSession(ReadingSession s) {
    if (s.minutes < 0) s.minutes = 0;
    if (s.pagesRead < 0) s.pagesRead = 0;
    final now = DateTime.now();
    if (s.date.isAfter(now)) s.date = now;
  }

  void _applySessionToBook(ReadingSession session, int sign) {
    final book = bookById(session.bookId);
    if (book == null || session.pagesRead == 0) return;
    if (sign < 0 && book.readingStatus == ReadingStatus.finished) {
      book.readingStatus = ReadingStatus.reading;
      book.finishedAt = null;
    }
    book.currentPage += sign * session.pagesRead;
    if (sign > 0 && book.readingStatus == ReadingStatus.notStarted) {
      book.readingStatus = ReadingStatus.reading;
    }
    book.lastOpenedAt = DateTime.now();
    _normalizeBook(book);
  }

  void addSession(ReadingSession session) {
    _clampSession(session);
    sessions.insert(0, session);
    sessions.sort((a, b) => b.date.compareTo(a.date));
    _applySessionToBook(session, 1);
    _changed();
  }

  void updateSession(ReadingSession updated) {
    final i = sessions.indexWhere((s) => s.id == updated.id);
    if (i < 0) return;
    _applySessionToBook(sessions[i], -1);
    _clampSession(updated);
    sessions[i] = updated;
    sessions.sort((a, b) => b.date.compareTo(a.date));
    _applySessionToBook(updated, 1);
    _changed();
  }

  ReadingSession? _lastDeletedSession;
  void deleteSession(String id) {
    final i = sessions.indexWhere((s) => s.id == id);
    if (i < 0) return;
    _lastDeletedSession = sessions.removeAt(i);
    _applySessionToBook(_lastDeletedSession!, -1);
    _changed();
  }

  void undoDeleteSession() {
    final s = _lastDeletedSession;
    if (s == null) return;
    sessions.insert(0, s);
    sessions.sort((a, b) => b.date.compareTo(a.date));
    _applySessionToBook(s, 1);
    _lastDeletedSession = null;
    _changed();
  }

  int minutesInMonth(DateTime month) => sessions
      .where((s) => s.date.year == month.year && s.date.month == month.month)
      .fold(0, (sum, s) => sum + s.minutes);

  List<int> lastDaysMinutes(int days) {
    final today = dayOnly(DateTime.now());
    return [
      for (var i = days - 1; i >= 0; i--)
        minutesOn(today.subtract(Duration(days: i))),
    ];
  }

  int get readingStreak {
    final days = sessions.map((s) => dayOnly(s.date)).toSet();
    var cursor = dayOnly(DateTime.now());
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(cursor)) return 0;
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get finishedThisYear {
    final y = DateTime.now().year;
    return books
        .where(
          (b) =>
              b.readingStatus == ReadingStatus.finished &&
              b.finishedAt?.year == y,
        )
        .length;
  }

  double get todayGoalProgress => prefs.dailyGoalMinutes <= 0
      ? 0
      : (minutesOn(DateTime.now()) / prefs.dailyGoalMinutes)
            .clamp(0, 1)
            .toDouble();

  int? estimatedDaysLeft(Book book) {
    if (book.pagesLeft <= 0) return 0;
    final weekPages = sessions
        .where(
          (s) =>
              s.date.isAfter(DateTime.now().subtract(const Duration(days: 14))),
        )
        .fold(0, (sum, s) => sum + s.pagesRead);
    if (weekPages <= 0) return null;
    return (book.pagesLeft / (weekPages / 14)).ceil();
  }

  List<ReadingSession> sessionsForBook(String bookId) =>
      sessions.where((s) => s.bookId == bookId).toList();
  List<Quote> quotesForBook(Book book) => quotes
      .where(
        (q) =>
            q.bookId == book.id ||
            normalizeArabic(q.source) == normalizeArabic(book.title),
      )
      .toList();
  List<BookNote> notesForBook(String bookId) =>
      notes.where((n) => n.bookId == bookId).toList();
  List<SalonSession> salonForBook(String bookId) => salonDrafts
      .where((d) => d.bookId == bookId || d.linkedBookIds.contains(bookId))
      .toList();

  /// Desk statistics from authoritative records, no double counting:
  /// finished = finished books; pages/time = session sums only.
  ({int finished, int pages, int minutes}) get deskStats =>
      (finished: finishedBooks, pages: totalPagesRead, minutes: totalMinutes);

  /// Stable quote of the calendar day (BRD §8.5).
  Quote? quoteOfDay([DateTime? day]) {
    if (quotes.isEmpty) return null;
    final d = day ?? DateTime.now();
    final sorted = [...quotes]..sort((a, b) => a.id.compareTo(b.id));
    final seed = d.year * 372 + d.month * 31 + d.day;
    return sorted[seed % sorted.length];
  }

  // ---------- quotes / notes ----------
  void upsertQuote(Quote quote) {
    final i = quotes.indexWhere((q) => q.id == quote.id);
    if (i >= 0) {
      quotes[i] = quote;
    } else {
      quotes.insert(0, quote);
    }
    _changed();
  }

  void deleteQuote(String id) {
    final i = quotes.indexWhere((q) => q.id == id);
    if (i < 0) return;
    deletedItems.insert(
      0,
      DeletedItem(type: 'quote', payload: quotes.removeAt(i).toJson()),
    );
    _changed();
  }

  void undoDeleteQuote() {
    final i = deletedItems.indexWhere((d) => d.type == 'quote');
    if (i >= 0) restoreDeleted(deletedItems[i].id);
  }

  void toggleQuoteFavorite(Quote q) {
    q.favorite = !q.favorite;
    _changed();
  }

  void upsertNote(BookNote note) {
    note.updatedAt = DateTime.now();
    final i = notes.indexWhere((n) => n.id == note.id);
    if (i >= 0) {
      notes[i] = note;
    } else {
      notes.insert(0, note);
    }
    _changed();
  }

  void deleteNote(String id) {
    final i = notes.indexWhere((n) => n.id == id);
    if (i < 0) return;
    deletedItems.insert(
      0,
      DeletedItem(type: 'note', payload: notes.removeAt(i).toJson()),
    );
    _changed();
  }

  // ---------- writing / ideas ----------
  List<WritingEntry> writingsOfKind(WritingKind kind) {
    final list = writings.where((w) => w.kind == kind).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return list;
  }

  void upsertWriting(WritingEntry entry) {
    entry.updatedAt = DateTime.now();
    final i = writings.indexWhere((w) => w.id == entry.id);
    if (i >= 0) {
      writings[i] = entry;
    } else {
      writings.insert(0, entry);
    }
    _changed();
  }

  /// Autosave with honest result for the editor state (BRD §6.4).
  Future<bool> autosaveWriting(WritingEntry entry) async {
    entry.updatedAt = DateTime.now();
    final i = writings.indexWhere((w) => w.id == entry.id);
    if (i >= 0) {
      writings[i] = entry;
    } else {
      writings.insert(0, entry);
    }
    final ok = await _save();
    notifyListeners();
    return ok;
  }

  void togglePin(WritingEntry entry) {
    entry.pinned = !entry.pinned;
    _changed();
  }

  void deleteWriting(String id) {
    final i = writings.indexWhere((w) => w.id == id);
    if (i < 0) return;
    deletedItems.insert(
      0,
      DeletedItem(type: 'writing', payload: writings.removeAt(i).toJson()),
    );
    _changed();
  }

  void undoDeleteWriting() {
    final i = deletedItems.indexWhere((d) => d.type == 'writing');
    if (i >= 0) restoreDeleted(deletedItems[i].id);
  }

  void upsertIdea(QuickIdea idea) {
    idea.updatedAt = DateTime.now();
    final i = ideas.indexWhere((e) => e.id == idea.id);
    if (i >= 0) {
      ideas[i] = idea;
    } else {
      ideas.insert(0, idea);
    }
    _changed();
  }

  void deleteIdea(String id) {
    final i = ideas.indexWhere((e) => e.id == id);
    if (i < 0) return;
    deletedItems.insert(
      0,
      DeletedItem(type: 'idea', payload: ideas.removeAt(i).toJson()),
    );
    _changed();
  }

  /// Convert preserves the original idea (BRD §6.5); returns the new entry.
  WritingEntry convertIdeaToEntry(QuickIdea idea) {
    final lines = idea.text.trim().split('\n');
    final entry = WritingEntry(
      title: lines.first.length > 60
          ? '${lines.first.substring(0, 60)}…'
          : lines.first,
      body: idea.text,
      sourceIdeaId: idea.id,
    );
    writings.insert(0, entry);
    idea.linkedWritingId = entry.id;
    _changed();
    return entry;
  }

  void linkIdeaToEntry(QuickIdea idea, WritingEntry entry) {
    idea.linkedWritingId = entry.id;
    _changed();
  }

  /// Legacy spark conversion kept for compatibility.
  void convertSparkToEntry(WritingEntry spark) {
    spark.kind = WritingKind.entry;
    spark.updatedAt = DateTime.now();
    _changed();
  }

  // ---------- salon ----------
  void upsertSalonDraft(SalonSession draft) {
    draft.updatedAt = DateTime.now();
    final i = salonDrafts.indexWhere((d) => d.id == draft.id);
    if (i >= 0) {
      salonDrafts[i] = draft;
    } else {
      salonDrafts.insert(0, draft);
    }
    _changed();
  }

  void deleteSalonDraft(String id) {
    final i = salonDrafts.indexWhere((d) => d.id == id);
    if (i < 0) return;
    deletedItems.insert(
      0,
      DeletedItem(type: 'salon', payload: salonDrafts.removeAt(i).toJson()),
    );
    _changed();
  }

  void undoDeleteSalon() {
    final i = deletedItems.indexWhere((d) => d.type == 'salon');
    if (i >= 0) restoreDeleted(deletedItems[i].id);
  }

  // ---------- recently deleted ----------
  void purgeExpiredDeleted({bool notify = true}) {
    final now = DateTime.now();
    final before = deletedItems.length;
    deletedItems.removeWhere((d) => d.expired(now));
    if (deletedItems.length != before && notify) _changed();
  }

  bool restoreDeleted(String deletedId) {
    final i = deletedItems.indexWhere((d) => d.id == deletedId);
    if (i < 0) return false;
    final item = deletedItems.removeAt(i);
    switch (item.type) {
      case 'book':
        books.insert(0, Book.fromJson(item.payload));
      case 'quote':
        quotes.insert(0, Quote.fromJson(item.payload));
      case 'note':
        notes.insert(0, BookNote.fromJson(item.payload));
      case 'writing':
        writings.insert(0, WritingEntry.fromJson(item.payload));
      case 'idea':
        ideas.insert(0, QuickIdea.fromJson(item.payload));
      case 'salon':
        salonDrafts.insert(0, SalonSession.fromJson(item.payload));
      default:
        deletedItems.insert(i, item);
        return false;
    }
    _changed();
    return true;
  }

  void restoreAllDeleted() {
    while (deletedItems.isNotEmpty) {
      if (!restoreDeleted(deletedItems.first.id)) break;
    }
  }

  void deleteForever(String deletedId) {
    deletedItems.removeWhere((d) => d.id == deletedId);
    _changed();
  }

  // ---------- v1.4 assets / reliability ----------
  void replaceAssets(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> links,
  ) {
    assets
      ..clear()
      ..addAll(a);
    assetLinks
      ..clear()
      ..addAll(links);
    _changed();
  }

  /// Metadata commit for managed files: callers must not treat an import
  /// as complete (or discard any staged/source copy) until this succeeds.
  /// On failure the previous in-memory asset index is restored.
  Future<bool> replaceAssetsAndSave(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> links,
  ) async {
    final previousAssets = assets
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final previousLinks = assetLinks
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    assets
      ..clear()
      ..addAll(a);
    assetLinks
      ..clear()
      ..addAll(links);
    final ok = await _save();
    if (!ok) {
      assets
        ..clear()
        ..addAll(previousAssets);
      assetLinks
        ..clear()
        ..addAll(previousLinks);
    }
    notifyListeners();
    return ok;
  }

  static Map<String, dynamic> _sanitizeDiagnostic(Map<String, dynamic> raw) {
    const codes = {
      'import_done',
      'import_partial',
      'restore_package_done',
      'restore_package_failed',
      'unknown',
    };
    const operations = {'batch_import', 'restore', 'unknown'};
    final code = '${raw['code'] ?? ''}';
    final operation = '${raw['operation'] ?? ''}';
    final at = DateTime.tryParse('${raw['at'] ?? ''}');
    final version = '${raw['appVersion'] ?? ''}';
    return {
      'id': '${raw['id'] ?? ''}'.length <= 80 ? '${raw['id'] ?? ''}' : '',
      'code': codes.contains(code) ? code : 'unknown',
      'operation': operations.contains(operation) ? operation : 'unknown',
      'at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      'appVersion': RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(version)
          ? version
          : AppConfig.version,
    };
  }

  void logDiagnostic(String code, String operation) {
    diagnostics.insert(
      0,
      _sanitizeDiagnostic({
        'id': newId(),
        'code': code,
        'operation': operation,
        'at': DateTime.now().toUtc().toIso8601String(),
        'appVersion': AppConfig.version,
      }),
    );
    if (diagnostics.length > 200) {
      diagnostics.removeRange(200, diagnostics.length);
    }
    _save();
  }

  void snapshotVersion(
    String recordType,
    String recordId,
    Map<String, dynamic> payload,
    String reason, {
    bool pinned = false,
  }) {
    final checksum = strongChecksumOf(payload);
    final latest = contentVersions
        .where(
          (v) => v['recordType'] == recordType && v['recordId'] == recordId,
        )
        .firstOrNull;
    if (latest != null &&
        latest['payloadSha256'] == checksum.sha256 &&
        latest['payloadLength'] == checksum.length &&
        latest['reason'] == reason) {
      return;
    }
    contentVersions.insert(0, {
      'id': newId(),
      'recordType': recordType,
      'recordId': recordId,
      'payload': payload,
      'payloadSha256': checksum.sha256,
      'payloadLength': checksum.length,
      'pinned': pinned,
      'reason': reason,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    _pruneContentVersions(recordType, recordId);
    _save();
  }

  void _pruneContentVersions(String recordType, String recordId) {
    final same = contentVersions
        .where(
          (v) => v['recordType'] == recordType && v['recordId'] == recordId,
        )
        .toList();
    if (same.length <= 20) return;
    bool isValid(Map<String, dynamic> version) {
      final payload = version['payload'];
      if (payload is! Map) return false;
      final expected = '${version['payloadSha256'] ?? ''}';
      final length = version['payloadLength'];
      if (expected.isEmpty || length is! num) return true;
      final actual = strongChecksumOf(Map<String, dynamic>.from(payload));
      return actual.sha256 == expected && actual.length == length.toInt();
    }

    final protected = <Map<String, dynamic>>{
      same.first,
      ...same.where((v) => v['pinned'] == true),
    };
    final lastValid = same.where(isValid).lastOrNull;
    if (lastValid != null) protected.add(lastValid);
    var remaining = same.length;
    for (final candidate in same.reversed) {
      if (remaining <= 20) break;
      if (protected.contains(candidate)) continue;
      contentVersions.remove(candidate);
      remaining--;
    }
  }

  void saveCheckpoint(
    String recordId,
    String title,
    String body, {
    String? baseTitle,
    String? baseBody,
    String sessionId = '',
  }) {
    final base = strongChecksumOf({
      'title': baseTitle ?? title,
      'body': baseBody ?? body,
    });
    final draft = strongChecksumOf({'title': title, 'body': body});
    draftCheckpoints.removeWhere((c) => c['recordId'] == recordId);
    draftCheckpoints.insert(0, {
      'recordId': recordId,
      'recordType': 'writing',
      'sessionId': sessionId,
      'title': title,
      'body': body,
      'baseSha256': base.sha256,
      'baseLength': base.length,
      'draftSha256': draft.sha256,
      'draftLength': draft.length,
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    _save();
  }

  Map<String, dynamic>? checkpointFor(String recordId) {
    for (final c in draftCheckpoints) {
      if (c['recordId'] == recordId) return c;
    }
    return null;
  }

  void clearCheckpoint(String recordId) {
    draftCheckpoints.removeWhere((c) => c['recordId'] == recordId);
    _save();
  }

  // ---------- global search (BRD §10) ----------
  List<SearchHit> globalSearch(String query, String filter) {
    final hits = <SearchHit>[];
    bool want(String f) => filter == 'all' || filter == f;
    if (want('books')) {
      for (final b in books) {
        if (matchesQuery(query, [
          b.title,
          b.author,
          b.category,
          b.translator,
          b.publisher,
          b.isbn,
          b.edition,
          b.language,
          b.description,
          b.notes,
          ...b.tags,
        ])) {
          hits.add(SearchHit('books', b.id, b.title, b.author));
        }
      }
    }
    if (want('quotes')) {
      for (final q in quotes) {
        if (matchesQuery(query, [
          q.text,
          q.author,
          q.source,
          q.note,
          ...q.tags,
        ])) {
          hits.add(SearchHit('quotes', q.id, q.text, q.author));
        }
      }
    }
    if (want('writing')) {
      for (final w in writings) {
        if (matchesQuery(query, [w.title, w.body, w.category, ...w.tags])) {
          hits.add(SearchHit('writing', w.id, w.title, w.category));
        }
      }
    }
    if (want('ideas')) {
      for (final idea in ideas) {
        if (matchesQuery(query, [idea.text])) {
          hits.add(SearchHit('ideas', idea.id, idea.text, ''));
        }
      }
    }
    if (want('salon')) {
      for (final d in salonDrafts) {
        if (matchesQuery(query, [
          d.title,
          d.body,
          d.question,
          d.summary,
          d.keyIdeas,
        ])) {
          hits.add(SearchHit('salon', d.id, d.title, d.type));
        }
      }
    }
    if (want('notes') || filter == 'all') {
      for (final n in notes) {
        if (matchesQuery(query, [n.text])) {
          hits.add(
            SearchHit('notes', n.id, n.text, bookById(n.bookId)?.title ?? ''),
          );
        }
      }
    }
    if (want('assets') || filter == 'all') {
      for (final a in assets) {
        if (matchesQuery(query, [
          '${a['displayName'] ?? ''}',
          '${a['originalName'] ?? ''}',
          '${a['caption'] ?? ''}',
          '${a['description'] ?? ''}',
        ])) {
          hits.add(
            SearchHit(
              'assets',
              '${a['id']}',
              '${a['displayName'] ?? a['originalName'] ?? ''}',
              '${a['mimeType'] ?? ''}',
            ),
          );
        }
      }
    }
    return hits;
  }

  // ---------- exports ----------
  String exportBooksCsv() {
    String cell(String v) => '"${v.replaceAll('"', '""')}"';
    final rows = <String>[
      'title,author,category,tags,ownership,readingStatus,format,pages,currentPage,rating,isbn,publisher,year,acquisitionDate',
      for (final b in books)
        [
          cell(b.title),
          cell(b.author),
          cell(b.category),
          cell(b.tags.join(';')),
          b.ownership.name,
          b.readingStatus.name,
          b.format,
          '${b.pages}',
          '${b.currentPage}',
          '${b.rating}',
          cell(b.isbn),
          cell(b.publisher),
          '${b.year}',
          b.acquisitionDate?.toIso8601String() ?? '',
        ].join(','),
    ];
    return rows.join('\n');
  }

  String exportQuotes({bool markdown = true}) {
    final buf = StringBuffer();
    if (markdown) buf.writeln('# ${AppStrings.quotes}\n');
    for (final q in quotes) {
      buf.writeln(
        markdown
            ? '- «${q.text}» — ${q.author}${q.source.isEmpty ? '' : '، ${q.source}'}${q.page > 0 ? '، ص ${q.page}' : ''}'
            : '«${q.text}» — ${q.author} ${q.source}',
      );
    }
    return buf.toString();
  }

  String exportWritings(List<WritingEntry> selected, {bool markdown = true}) {
    final buf = StringBuffer();
    for (final w in selected) {
      if (markdown) {
        buf
          ..writeln('# ${w.title}')
          ..writeln()
          ..writeln(w.body)
          ..writeln();
      } else {
        buf
          ..writeln(w.title)
          ..writeln(w.body.replaceAll(RegExp(r'[*#]'), ''))
          ..writeln();
      }
    }
    return buf.toString();
  }

  String exportMarkdown() {
    final buf = StringBuffer()
      ..writeln('# ${AppStrings.appName} — ${AppConfig.ownerName}')
      ..writeln();
    if (quotes.isNotEmpty) buf.writeln(exportQuotes());
    if (writings.isNotEmpty) {
      buf.writeln('## ${AppStrings.writingNotebook}');
      buf.write(exportWritings(writings));
    }
    return buf.toString();
  }

  List<String> get allCategories {
    final set = <String>{
      for (final b in books)
        if (b.category.isNotEmpty) b.category,
      for (final w in writings)
        if (w.category.isNotEmpty) w.category,
    };
    return set.toList()..sort();
  }

  List<String> get allTags {
    final set = <String>{
      for (final b in books) ...b.tags,
      for (final w in writings) ...w.tags,
      for (final q in quotes) ...q.tags,
    };
    return set.toList()..sort();
  }
}

class SearchHit {
  final String type; // books|quotes|writing|ideas|salon|notes
  final String id;
  final String title;
  final String subtitle;
  const SearchHit(this.type, this.id, this.title, this.subtitle);
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
  T? get lastOrNull => isEmpty ? null : last;
}

/// Sink that UTF-8 encodes each JSON chunk straight into the file, so
/// [MidadStore.writeBackupToFile] never holds the whole document as
/// one string.
class _Utf8ChunkSink implements Sink<String> {
  final IOSink _out;
  _Utf8ChunkSink(this._out);

  @override
  void add(String data) => _out.add(utf8.encode(data));

  @override
  void close() {}
}
