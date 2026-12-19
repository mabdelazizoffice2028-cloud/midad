import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/utils/format.dart';
import '../models/models.dart';

/// Local, offline persistence for Midad.
///
/// The whole library is stored as a single JSON document in Android
/// SharedPreferences through a tiny platform channel implemented in
/// `MainActivity.kt` (channel `midad/prefs`). This avoids any third-party
/// plugin and any network access: the app declares no INTERNET permission.
///
/// In tests (or on unsupported platforms) the channel simply fails and the
/// store works in memory; pass `useChannel: false` to make that explicit.
class MidadStore extends ChangeNotifier {
  MidadStore({this.useChannel = true});

  final bool useChannel;
  static const MethodChannel _channel = MethodChannel('midad/prefs');
  static const String _key = 'midad_data_v1';

  bool loaded = false;
  bool saveFailed = false;
  String? loadWarning;
  MidadPreferences prefs = MidadPreferences();
  static const int schemaVersion = 2;
  final List<Book> books = [];
  final List<ReadingSession> sessions = [];
  final List<Quote> quotes = [];
  final List<WritingEntry> writings = [];
  final List<SalonDraft> salonDrafts = [];

  // ---------- lifecycle ----------

  Future<void> load() async {
    String? raw;
    if (useChannel) {
      try {
        raw = await _channel.invokeMethod<String>('get', {'key': _key});
      } catch (_) {
        raw = null; // not on Android / channel unavailable: start fresh
      }
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic> || !_looksLikeMidad(decoded)) {
          throw const FormatException('not midad data');
        }
        _applyJson(decoded);
      } catch (_) {
        // Preserve the unreadable payload under a side key instead of
        // silently overwriting the only copy on the next save.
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
    salonDrafts.clear();
    writings
      ..clear()
      ..add(
        WritingEntry(
          id: 'seed-pinned-writing',
          title: AppStrings.pinnedWritingTitle,
          body: AppStrings.pinnedWritingBody,
          kind: WritingKind.entry,
          pinned: true,
        ),
      );
  }

  /// Wipe everything back to the first-launch seed.
  Future<void> resetAll() async {
    _seed();
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    if (!useChannel) return;
    try {
      await _channel.invokeMethod('set', {'key': _key, 'value': exportJson()});
      if (saveFailed) {
        saveFailed = false;
        notifyListeners();
      }
    } catch (_) {
      // Surface it instead of pretending the data is safe.
      saveFailed = true;
      notifyListeners();
    }
  }

  void updatePrefs(void Function(MidadPreferences) change) {
    change(prefs);
    _changed();
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  // ---------- backup ----------

  Map<String, dynamic> _payload() => {
    'books': books.map((b) => b.toJson()).toList(),
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'quotes': quotes.map((q) => q.toJson()).toList(),
    'writings': writings.map((w) => w.toJson()).toList(),
    'salonDrafts': salonDrafts.map((d) => d.toJson()).toList(),
    'prefs': prefs.toJson(),
  };

  static String checksumOf(Object? payload) {
    // FNV-1a over the canonical JSON: enough to catch truncation/edits.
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

  bool _looksLikeMidad(Map<String, dynamic> j) =>
      j['books'] is List ||
      j['sessions'] is List ||
      j['quotes'] is List ||
      j['writings'] is List ||
      j['salonDrafts'] is List;

  /// Counts a backup would bring in, or null if it is not a valid backup.
  /// Used to preview a restore before it replaces anything.
  Map<String, int>? previewBackup(String raw) {
    final j = _decodeValidBackup(raw);
    if (j == null) return null;
    int n(String k) => (j[k] as List?)?.length ?? 0;
    return {
      'books': n('books'),
      'sessions': n('sessions'),
      'quotes': n('quotes'),
      'writings': n('writings'),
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
          for (final k in [
            'books',
            'sessions',
            'quotes',
            'writings',
            'salonDrafts',
            'prefs',
          ])
            if (decoded.containsKey(k)) k: decoded[k],
        };
        // Older backups have no prefs key; only verify what was exported.
        if (checksumOf(payload) != checksum) {
          final legacy = Map<String, dynamic>.from(payload)..remove('prefs');
          if (checksumOf(legacy) != checksum) return null;
        }
      }
      // Dry-run parse everything before touching live data.
      _parseAll(decoded);
      return decoded;
    } catch (_) {
      return null;
    }
  }

  ({
    List<Book> books,
    List<ReadingSession> sessions,
    List<Quote> quotes,
    List<WritingEntry> writings,
    List<SalonDraft> salonDrafts,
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
    return (
      books: parsedBooks,
      sessions: parsedSessions,
      quotes: parse('quotes', Quote.fromJson),
      writings: parse('writings', WritingEntry.fromJson),
      salonDrafts: parse('salonDrafts', SalonDraft.fromJson),
      prefs: j['prefs'] is Map<String, dynamic>
          ? MidadPreferences.fromJson(j['prefs'] as Map<String, dynamic>)
          : MidadPreferences(),
    );
  }

  void _applyJson(Map<String, dynamic> j) {
    final parsed = _parseAll(j); // all-or-nothing: parse before swapping
    books
      ..clear()
      ..addAll(parsed.books);
    sessions
      ..clear()
      ..addAll(parsed.sessions);
    quotes
      ..clear()
      ..addAll(parsed.quotes);
    writings
      ..clear()
      ..addAll(parsed.writings);
    salonDrafts
      ..clear()
      ..addAll(parsed.salonDrafts);
    prefs = parsed.prefs;
  }

  /// Restore from a backup JSON string. Returns false if it is not valid.
  bool importJson(String raw) {
    final decoded = _decodeValidBackup(raw);
    if (decoded == null) return false;
    _applyJson(decoded);
    _changed();
    return true;
  }

  // ---------- books ----------

  List<Book> get readingBooks =>
      books.where((b) => b.status == BookStatus.reading).toList();

  Book? bookById(String? id) {
    for (final b in books) {
      if (b.id == id) return b;
    }
    return null;
  }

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

  Book? _lastDeletedBook;
  void deleteBook(String id) {
    final i = books.indexWhere((b) => b.id == id);
    if (i < 0) return;
    _lastDeletedBook = books.removeAt(i);
    _changed();
  }

  void undoDeleteBook() {
    final b = _lastDeletedBook;
    if (b == null) return;
    books.insert(0, b);
    _lastDeletedBook = null;
    _changed();
  }

  /// Add from a catalogue without creating duplicates (title+author,
  /// Arabic-normalized). Returns true when a new book was added.
  bool addCatalogBook(Book book) {
    final exists = books.any(
      (b) =>
          normalizeArabic(b.title) == normalizeArabic(book.title) &&
          normalizeArabic(b.author) == normalizeArabic(book.author),
    );
    if (exists) return false;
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

  /// Move a book's current page by [delta], clamped to its page count.
  void bumpPage(Book book, int delta) {
    if (book.status == BookStatus.finished && delta < 0) {
      book.status = BookStatus.reading;
      book.finishedAt = null;
    }
    if (book.status == BookStatus.wishlist && delta > 0) {
      book.status = BookStatus.reading;
    }
    book.currentPage += delta;
    book.lastOpenedAt = DateTime.now();
    _normalizeBook(book);
    _changed();
  }

  void _normalizeBook(Book b) {
    if (b.pages < 0) b.pages = 0;
    if (b.currentPage < 0) b.currentPage = 0;
    if (b.pages > 0 && b.currentPage > b.pages) b.currentPage = b.pages;
    b.rating = b.rating.clamp(0, 5).toDouble();
    if (b.status == BookStatus.finished) {
      if (b.pages > 0) b.currentPage = b.pages;
      b.finishedAt ??= DateTime.now();
    } else {
      b.finishedAt = null;
    }
    if (b.status == BookStatus.reading) {
      b.startedAt ??= DateTime.now();
      if (b.pages > 0 && b.currentPage >= b.pages) {
        b.status = BookStatus.finished;
        b.finishedAt ??= DateTime.now();
      }
    }
    // Stepping back from the last page of a finished book reopens it.
    if (b.status == BookStatus.finished &&
        b.pages > 0 &&
        b.currentPage < b.pages) {
      b.status = BookStatus.reading;
      b.finishedAt = null;
    }
  }

  // ---------- reading sessions ----------

  int get totalMinutes => sessions.fold(0, (sum, s) => sum + s.minutes);
  int get totalPagesRead => sessions.fold(0, (sum, s) => sum + s.pagesRead);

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
    if (sign < 0 && book.status == BookStatus.finished) {
      book.status = BookStatus.reading;
      book.finishedAt = null;
    }
    book.currentPage += sign * session.pagesRead;
    if (sign > 0 &&
        (book.status == BookStatus.owned ||
            book.status == BookStatus.wishlist)) {
      book.status = BookStatus.reading;
    }
    book.lastOpenedAt = DateTime.now();
    _normalizeBook(book);
  }

  /// Add a session; if it is linked to a book, advance that book's page.
  void addSession(ReadingSession session) {
    _clampSession(session);
    sessions.insert(0, session);
    sessions.sort((a, b) => b.date.compareTo(a.date));
    _applySessionToBook(session, 1);
    _changed();
  }

  /// Edit a session, rolling its old page effect back before applying
  /// the new one, so book progress never double-counts.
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

  // ---------- reading statistics (real data only) ----------

  int minutesInMonth(DateTime month) => sessions
      .where((s) => s.date.year == month.year && s.date.month == month.month)
      .fold(0, (sum, s) => sum + s.minutes);

  /// Minutes for each of the last [days] days, oldest first.
  List<int> lastDaysMinutes(int days) {
    final today = dayOnly(DateTime.now());
    return [
      for (var i = days - 1; i >= 0; i--)
        minutesOn(today.subtract(Duration(days: i))),
    ];
  }

  /// Consecutive reading days ending today (or yesterday, so an
  /// unfinished today does not break the streak yet).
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
          (b) => b.status == BookStatus.finished && b.finishedAt?.year == y,
        )
        .length;
  }

  double get todayGoalProgress => prefs.dailyGoalMinutes <= 0
      ? 0
      : (minutesOn(DateTime.now()) / prefs.dailyGoalMinutes)
            .clamp(0, 1)
            .toDouble();

  /// Estimated days to finish [book] at the recent reading pace,
  /// or null when there is not enough data to say honestly.
  int? estimatedDaysLeft(Book book) {
    if (book.pagesLeft <= 0) return 0;
    final weekPages = sessions
        .where(
          (s) =>
              s.date.isAfter(DateTime.now().subtract(const Duration(days: 14))),
        )
        .fold(0, (sum, s) => sum + s.pagesRead);
    if (weekPages <= 0) return null;
    final perDay = weekPages / 14;
    return (book.pagesLeft / perDay).ceil();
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

  // ---------- quotes ----------

  void upsertQuote(Quote quote) {
    final i = quotes.indexWhere((q) => q.id == quote.id);
    if (i >= 0) {
      quotes[i] = quote;
    } else {
      quotes.insert(0, quote);
    }
    _changed();
  }

  Quote? _lastDeletedQuote;
  void deleteQuote(String id) {
    final i = quotes.indexWhere((q) => q.id == id);
    if (i < 0) return;
    _lastDeletedQuote = quotes.removeAt(i);
    _changed();
  }

  void undoDeleteQuote() {
    final q = _lastDeletedQuote;
    if (q == null) return;
    quotes.insert(0, q);
    _lastDeletedQuote = null;
    _changed();
  }

  void toggleQuoteFavorite(Quote q) {
    q.favorite = !q.favorite;
    _changed();
  }

  // ---------- writing ----------

  /// Pinned first, then newest first.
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

  void togglePin(WritingEntry entry) {
    entry.pinned = !entry.pinned;
    _changed();
  }

  WritingEntry? _lastDeletedWriting;
  void deleteWriting(String id) {
    final i = writings.indexWhere((w) => w.id == id);
    if (i < 0) return;
    _lastDeletedWriting = writings.removeAt(i);
    _changed();
  }

  void undoDeleteWriting() {
    final w = _lastDeletedWriting;
    if (w == null) return;
    writings.insert(0, w);
    _lastDeletedWriting = null;
    _changed();
  }

  /// Turn a spark into a full writing draft with one tap.
  void convertSparkToEntry(WritingEntry spark) {
    spark.kind = WritingKind.entry;
    spark.updatedAt = DateTime.now();
    _changed();
  }

  // ---------- salon drafts (local only, never auto-published) ----------

  void upsertSalonDraft(SalonDraft draft) {
    final i = salonDrafts.indexWhere((d) => d.id == draft.id);
    if (i >= 0) {
      salonDrafts[i] = draft;
    } else {
      salonDrafts.insert(0, draft);
    }
    _changed();
  }

  SalonDraft? _lastDeletedSalon;
  void deleteSalonDraft(String id) {
    final i = salonDrafts.indexWhere((d) => d.id == id);
    if (i < 0) return;
    _lastDeletedSalon = salonDrafts.removeAt(i);
    _changed();
  }

  void undoDeleteSalon() {
    final d = _lastDeletedSalon;
    if (d == null) return;
    salonDrafts.insert(0, d);
    _lastDeletedSalon = null;
    _changed();
  }

  // ---------- human-readable exports (separate from backup) ----------

  String exportBooksCsv() {
    String cell(String v) => '"${v.replaceAll('"', '""')}"';
    final rows = <String>[
      'title,author,category,status,pages,currentPage,rating,isbn,publisher,year',
      for (final b in books)
        [
          cell(b.title),
          cell(b.author),
          cell(b.category),
          b.status.name,
          '${b.pages}',
          '${b.currentPage}',
          '${b.rating}',
          cell(b.isbn),
          cell(b.publisher),
          '${b.year}',
        ].join(','),
    ];
    return rows.join('\n');
  }

  String exportMarkdown() {
    final buf = StringBuffer()
      ..writeln('# ${AppStrings.appName} — ${AppConfig.ownerName}')
      ..writeln();
    if (quotes.isNotEmpty) {
      buf.writeln('## ${AppStrings.quotes}');
      for (final q in quotes) {
        buf.writeln('- «${q.text}» — ${q.author} ${q.source}');
      }
      buf.writeln();
    }
    if (writings.isNotEmpty) {
      buf.writeln('## ${AppStrings.writingNotebook}');
      for (final w in writings) {
        buf
          ..writeln('### ${w.title}')
          ..writeln(w.body)
          ..writeln();
      }
    }
    return buf.toString();
  }
}
