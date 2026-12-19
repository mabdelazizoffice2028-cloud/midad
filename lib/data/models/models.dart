import '../../core/strings/app_strings.dart';

// Data models for Midad. All models are plain Dart with JSON
// (de)serialization so the whole library can be stored locally as one
// JSON document and exported/imported as a backup.

enum BookStatus { owned, wishlist, reading, finished }

extension BookStatusLabel on BookStatus {
  String get label => switch (this) {
    BookStatus.owned => AppStrings.statusOwned,
    BookStatus.wishlist => AppStrings.statusWishlist,
    BookStatus.reading => AppStrings.statusReading,
    BookStatus.finished => AppStrings.statusFinished,
  };

  static BookStatus fromName(String? name) => BookStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => BookStatus.owned,
  );
}

int _idCounter = 0;
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_idCounter++).toRadixString(36)}';

DateTime? _dateOrNull(Object? v) => v is String ? DateTime.tryParse(v) : null;
String _str(Object? v) => v is String ? v : '';
int _int(Object? v) => v is num ? v.toInt() : 0;
double _double(Object? v) => v is num ? v.toDouble() : 0;

class Book {
  String id;
  String title;
  String author;
  int pages;
  int currentPage;
  BookStatus status;
  String notes;
  String category;
  String format; // paper | digital
  double rating; // 0..5, half stars
  bool favorite;
  String isbn;
  String publisher;
  int year;
  DateTime addedAt;
  DateTime? startedAt;
  DateTime? finishedAt;
  DateTime? lastOpenedAt;

  Book({
    String? id,
    required this.title,
    this.author = '',
    this.pages = 0,
    this.currentPage = 0,
    this.status = BookStatus.owned,
    this.notes = '',
    this.category = '',
    this.format = 'paper',
    this.rating = 0,
    this.favorite = false,
    this.isbn = '',
    this.publisher = '',
    this.year = 0,
    DateTime? addedAt,
    this.startedAt,
    this.finishedAt,
    this.lastOpenedAt,
  }) : id = id ?? newId(),
       addedAt = addedAt ?? DateTime.now();

  /// Reading progress in [0, 1]. Finished books are always complete.
  double get progress {
    if (status == BookStatus.finished) return 1;
    if (pages <= 0) return 0;
    return (currentPage / pages).clamp(0, 1).toDouble();
  }

  int get progressPercent => (progress * 100).round();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'pages': pages,
    'currentPage': currentPage,
    'status': status.name,
    'notes': notes,
    'category': category,
    'format': format,
    'rating': rating,
    'favorite': favorite,
    'isbn': isbn,
    'publisher': publisher,
    'year': year,
    'addedAt': addedAt.toIso8601String(),
    'startedAt': startedAt?.toIso8601String(),
    'finishedAt': finishedAt?.toIso8601String(),
    'lastOpenedAt': lastOpenedAt?.toIso8601String(),
  };

  factory Book.fromJson(Map<String, dynamic> j) => Book(
    id: j['id'] as String?,
    title: _str(j['title']),
    author: _str(j['author']),
    pages: _int(j['pages']),
    currentPage: _int(j['currentPage']),
    status: BookStatusLabel.fromName(j['status'] as String?),
    notes: _str(j['notes']),
    category: _str(j['category']),
    format: _str(j['format']).isEmpty ? 'paper' : _str(j['format']),
    rating: _double(j['rating']).clamp(0, 5).toDouble(),
    favorite: j['favorite'] == true,
    isbn: _str(j['isbn']),
    publisher: _str(j['publisher']),
    year: _int(j['year']),
    addedAt: _dateOrNull(j['addedAt']),
    startedAt: _dateOrNull(j['startedAt']),
    finishedAt: _dateOrNull(j['finishedAt']),
    lastOpenedAt: _dateOrNull(j['lastOpenedAt']),
  );
}

class ReadingSession {
  String id;

  /// Linked book id, or null for a free-text session.
  String? bookId;
  String bookTitle;
  DateTime date;
  int minutes;
  int pagesRead;
  String note;

  ReadingSession({
    String? id,
    this.bookId,
    required this.bookTitle,
    DateTime? date,
    this.minutes = 0,
    this.pagesRead = 0,
    this.note = '',
  }) : id = id ?? newId(),
       date = date ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'date': date.toIso8601String(),
    'minutes': minutes,
    'pagesRead': pagesRead,
    'note': note,
  };

  factory ReadingSession.fromJson(Map<String, dynamic> j) => ReadingSession(
    id: j['id'] as String?,
    bookId: j['bookId'] as String?,
    bookTitle: _str(j['bookTitle']),
    date: _dateOrNull(j['date']) ?? DateTime.now(),
    minutes: _int(j['minutes']),
    pagesRead: _int(j['pagesRead']),
    note: _str(j['note']),
  );
}

class Quote {
  String id;
  String text;
  String author;
  String source; // book / work it came from
  String? bookId;
  int page;
  bool favorite;
  String note;
  DateTime createdAt;

  Quote({
    String? id,
    required this.text,
    this.author = '',
    this.source = '',
    this.bookId,
    this.page = 0,
    this.favorite = false,
    this.note = '',
    DateTime? createdAt,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'author': author,
    'source': source,
    'bookId': bookId,
    'page': page,
    'favorite': favorite,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
    id: j['id'] as String?,
    text: _str(j['text']),
    author: _str(j['author']),
    source: _str(j['source']),
    bookId: j['bookId'] as String?,
    page: _int(j['page']),
    favorite: j['favorite'] == true,
    note: _str(j['note']),
    createdAt: _dateOrNull(j['createdAt']),
  );
}

enum WritingKind { entry, spark }

extension WritingKindLabel on WritingKind {
  String get label =>
      this == WritingKind.entry ? AppStrings.kindEntry : AppStrings.kindSpark;
}

class WritingEntry {
  String id;
  String title;
  String body;
  WritingKind kind;
  bool pinned;
  String category;
  String status; // draft | complete
  DateTime createdAt;
  DateTime updatedAt;

  WritingEntry({
    String? id,
    required this.title,
    required this.body,
    this.kind = WritingKind.entry,
    this.pinned = false,
    this.category = '',
    this.status = 'draft',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'kind': kind.name,
    'pinned': pinned,
    'category': category,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory WritingEntry.fromJson(Map<String, dynamic> j) => WritingEntry(
    id: j['id'] as String?,
    title: _str(j['title']),
    body: _str(j['body']),
    kind: WritingKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => WritingKind.entry,
    ),
    pinned: j['pinned'] == true,
    category: _str(j['category']),
    status: _str(j['status']).isEmpty ? 'draft' : _str(j['status']),
    createdAt: _dateOrNull(j['createdAt']),
    updatedAt: _dateOrNull(j['updatedAt']),
  );
}

/// A draft topic for the literary salon. Drafts stay on the device;
/// nothing is ever published automatically.
class SalonDraft {
  String id;
  String title;
  String body;
  DateTime createdAt;
  String status; // preparing | ready | held | archived
  String summary;

  SalonDraft({
    String? id,
    required this.title,
    this.body = '',
    DateTime? createdAt,
    this.status = 'preparing',
    this.summary = '',
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    'summary': summary,
  };

  factory SalonDraft.fromJson(Map<String, dynamic> j) => SalonDraft(
    id: j['id'] as String?,
    title: _str(j['title']),
    body: _str(j['body']),
    createdAt:
        DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
  );
}

/// User preferences, persisted with the library.
class MidadPreferences {
  String theme; // light | sepia | dark
  double fontScale;
  int dailyGoalMinutes;
  int yearlyGoalBooks;
  String nextPlan;
  DateTime? nextPlanDate;
  MidadPreferences({
    this.theme = 'light',
    this.fontScale = 1,
    this.dailyGoalMinutes = 20,
    this.yearlyGoalBooks = 12,
    this.nextPlan = '',
    this.nextPlanDate,
  });
  Map<String, dynamic> toJson() => {
    'theme': theme,
    'fontScale': fontScale,
    'dailyGoalMinutes': dailyGoalMinutes,
    'yearlyGoalBooks': yearlyGoalBooks,
    'nextPlan': nextPlan,
    'nextPlanDate': nextPlanDate?.toIso8601String(),
  };
  factory MidadPreferences.fromJson(Map<String, dynamic> j) => MidadPreferences(
    theme: _str(j['theme']).isEmpty ? 'light' : _str(j['theme']),
    fontScale: _double(j['fontScale']) == 0
        ? 1
        : _double(j['fontScale']).clamp(0.85, 1.4).toDouble(),
    dailyGoalMinutes: _int(j['dailyGoalMinutes']) <= 0
        ? 20
        : _int(j['dailyGoalMinutes']),
    yearlyGoalBooks: _int(j['yearlyGoalBooks']) <= 0
        ? 12
        : _int(j['yearlyGoalBooks']),
    nextPlan: _str(j['nextPlan']),
    nextPlanDate: _dateOrNull(j['nextPlanDate']),
  );
}

/// A curated world-literature author (static catalogue, not user data).
class WorldAuthor {
  final String name;
  final String country;
  final String era;
  final String knownWork;
  final String whyRead;

  const WorldAuthor(
    this.name,
    this.country,
    this.era,
    this.knownWork,
    this.whyRead,
  );
}

/// A curated Ahl al-Sunnah book (static catalogue, not user data).
class SunnahBook {
  final String title;
  final String author;
  final String era; // salaf | classical | contemporary
  final String field;
  final String level;
  final String note;
  const SunnahBook(
    this.title,
    this.author,
    this.era,
    this.field,
    this.level,
    this.note,
  );
}

extension WritingStats on WritingEntry {
  int get wordCount =>
      body.trim().isEmpty ? 0 : body.trim().split(RegExp(r'\s+')).length;
  int get readingMinutes => (wordCount / 180).ceil();
}

extension BookStats on Book {
  int get pagesLeft => pages > currentPage ? pages - currentPage : 0;
}
