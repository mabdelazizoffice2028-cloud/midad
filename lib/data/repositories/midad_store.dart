import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/utils/format.dart';
import '../models/models.dart';
import '../security/backup_crypto.dart';

/// Local, offline persistence (schema 3). Single JSON document in Android
/// SharedPreferences via channel `midad/prefs`; no INTERNET permission.
class MidadStore extends ChangeNotifier {
  MidadStore({this.useChannel = true});
  final bool useChannel;
  static const MethodChannel _channel = MethodChannel('midad/prefs');
  static const String _key = 'midad_data_v1';
  static const String _safetyKey = 'midad_safety_backup';
  static const int schemaVersion = 3;

  bool loaded = false;
  bool saveFailed = false;
  String? loadWarning;
  bool hadExistingData = false;
  String? lastSafetyBackup;
  MidadPreferences prefs = MidadPreferences();
  final List<Book> books = [];
  final List<ReadingSession> sessions = [];
  final List<Quote> quotes = [];
  final List<BookNote> notes = [];
  final List<WritingEntry> writings = [];
  final List<QuickIdea> ideas = [];
  final List<SalonSession> salonDrafts = [];
  final List<DeletedItem> deletedItems = [];

  // ---------- lifecycle ----------
  Future<void> load() async {
    String? raw;
    if (useChannel) {
      try {
        raw = await _channel.invokeMethod<String>('get', {'key': _key});
      } catch (_) {
        raw = null;
      }
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic> || !_looksLikeMidad(decoded)) {
          throw const FormatException('not midad data');
        }
        _applyJson(decoded);
        hadExistingData = true;
        // Existing users are never forced through onboarding (BRD §14.4).
        if (!prefs.onboardingDone) prefs.onboardingDone = true;
        purgeExpiredDeleted(notify: false);
      } catch (_) {
        loadWarning = AppStrings.loadWarning;
        if (useChannel) {
          try {
            await _channel.invokeMethod('set', {
              'key': '${_key}_corrupt_backup',
              'value': raw,
            });
          } catch (_) {}
        }
        _seed();
      }
    } else {
      _seed();
      await _save();
    }
    loaded = true;
    notifyListeners();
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
    _seed();
    prefs.onboardingDone = true;
    await _save();
    notifyListeners();
  }

  Future<bool> _save() async {
    if (!useChannel) return true;
    try {
      await _channel.invokeMethod('set', {'key': _key, 'value': exportJson()});
      if (saveFailed) {
        saveFailed = false;
        notifyListeners();
      }
      return true;
    } catch (_) {
      saveFailed = true;
      notifyListeners();
      return false;
    }
  }

  /// Honest autosave: resolves true only after the write is confirmed.
  Future<bool> saveNow() => _save();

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
    'prefs',
  ];

  static String checksumOf(Object? payload) {
    final bytes = utf8.encode(jsonEncode(payload));
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  String exportJson() {
    final payload = _payload();
    return const JsonEncoder.withIndent('  ').convert({
      'app': AppStrings.appName,
      'owner': AppConfig.ownerName,
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'checksum': checksumOf(payload),
      ...payload,
    });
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
      if (checksum is String) {
        final payload = <String, dynamic>{
          for (final k in _payloadKeys)
            if (decoded.containsKey(k)) k: decoded[k],
        };
        if (checksumOf(payload) != checksum) {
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
          if (checksumOf(legacy) != checksum) {
            final noPrefs = Map<String, dynamic>.from(legacy)..remove('prefs');
            if (checksumOf(noPrefs) != checksum) return null;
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
    prefs = p.prefs;
  }

  /// Restore with safety backup + rollback (BRD §11.3). Atomic in effect:
  /// data swaps only after full validation; a failed save rolls back.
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
    _applyJson(decoded);
    final ok = await _save();
    if (!ok) {
      final back = _decodeValidBackup(safety);
      if (back != null) _applyJson(back);
      notifyListeners();
      return false;
    }
    notifyListeners();
    return true;
  }

  bool importJson(String raw) {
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

  Book? bookById(String? id) {
    for (final b in books) {
      if (b.id == id) return b;
    }
    return null;
  }

  bool isDuplicate(Book candidate) => books.any(
    (b) =>
        b.id != candidate.id &&
        normalizeArabic(b.title) == normalizeArabic(candidate.title) &&
        normalizeArabic(b.author) == normalizeArabic(candidate.author),
  );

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
