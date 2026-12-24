import '../../core/strings/app_strings.dart';

/// Data models (schema 4; schema 3 and earlier migrate in store). Ownership and reading status are independent
/// fields (BRD §5.3); legacy schema-2 `status` migrates in [Book.fromJson].

enum OwnershipStatus { owned, wishlist, borrowed, other }

enum ReadingStatus { notStarted, reading, finished }

extension OwnershipLabel on OwnershipStatus {
  String get label => switch (this) {
    OwnershipStatus.owned => AppStrings.statusOwned,
    OwnershipStatus.wishlist => AppStrings.statusWishlist,
    OwnershipStatus.borrowed => AppStrings.ownershipBorrowed,
    OwnershipStatus.other => AppStrings.ownershipOther,
  };
  static OwnershipStatus fromName(String? n) => OwnershipStatus.values
      .firstWhere((e) => e.name == n, orElse: () => OwnershipStatus.owned);
}

extension ReadingLabel on ReadingStatus {
  String get label => switch (this) {
    ReadingStatus.notStarted => AppStrings.readingNotStarted,
    ReadingStatus.reading => AppStrings.readingNow,
    ReadingStatus.finished => AppStrings.readingFinished,
  };
  static ReadingStatus fromName(String? n) => ReadingStatus.values.firstWhere(
    (e) => e.name == n,
    orElse: () => ReadingStatus.notStarted,
  );
}

int _idCounter = 0;
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_idCounter++).toRadixString(36)}';

DateTime? _dateOrNull(Object? v) => v is String ? DateTime.tryParse(v) : null;
String _str(Object? v) => v is String ? v : '';
int _int(Object? v) => v is num ? v.toInt() : 0;
double _double(Object? v) => v is num ? v.toDouble() : 0;
List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : <String>[];

class Book {
  String id;
  String title;
  String author;
  int pages;
  int currentPage;
  OwnershipStatus ownership;
  ReadingStatus readingStatus;
  String notes; // legacy free notes kept; personal notes are BookNote records
  String category;
  List<String> tags;
  String format; // paper | digital | other
  double rating;
  bool favorite;
  String isbn;
  String publisher;
  int year;
  int coverColor; // index into cover palette (no fabricated cover images)
  String coverPath; // optional local cover asset path, may be empty
  DateTime? acquisitionDate;
  String finalImpression;
  DateTime addedAt;
  DateTime? startedAt;
  DateTime? finishedAt;
  DateTime? lastOpenedAt;
  String translator;
  String edition;
  String language;
  String sourceNote;
  String description;
  DateTime? updatedAt;
  String digitalAssetId;
  String coverAssetId;
  String bundledCoverId;
  Map<String, dynamic> coverTransform;
  int pdfPage;
  int pdfPageCount;
  String epubLocation;
  double epubProgress;
  List<Map<String, dynamic>> bookmarks;
  Map<String, dynamic> readerPrefs;

  Book({
    String? id,
    required this.title,
    this.author = '',
    this.pages = 0,
    this.currentPage = 0,
    this.ownership = OwnershipStatus.owned,
    this.readingStatus = ReadingStatus.notStarted,
    this.notes = '',
    this.category = '',
    List<String>? tags,
    this.format = 'paper',
    this.rating = 0,
    this.favorite = false,
    this.isbn = '',
    this.publisher = '',
    this.year = 0,
    this.coverColor = 0,
    this.coverPath = '',
    this.acquisitionDate,
    this.finalImpression = '',
    DateTime? addedAt,
    this.startedAt,
    this.finishedAt,
    this.lastOpenedAt,
    this.translator = '',
    this.edition = '',
    this.language = '',
    this.sourceNote = '',
    this.description = '',
    this.updatedAt,
    this.digitalAssetId = '',
    this.coverAssetId = '',
    this.bundledCoverId = '',
    Map<String, dynamic>? coverTransform,
    this.pdfPage = 0,
    this.pdfPageCount = 0,
    this.epubLocation = '',
    this.epubProgress = 0,
    List<Map<String, dynamic>>? bookmarks,
    Map<String, dynamic>? readerPrefs,
  }) : coverTransform = coverTransform ?? {},
       bookmarks = bookmarks ?? [],
       readerPrefs = readerPrefs ?? {},
       id = id ?? newId(),
       tags = tags ?? <String>[],
       addedAt = addedAt ?? DateTime.now();

  double get progress {
    if (readingStatus == ReadingStatus.finished) return 1;
    if (pages <= 0) return 0;
    return (currentPage / pages).clamp(0, 1).toDouble();
  }

  int get progressPercent => (progress * 100).round();
  DateTime get lastActivity => lastOpenedAt ?? addedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'pages': pages,
    'currentPage': currentPage,
    'ownership': ownership.name,
    'readingStatus': readingStatus.name,
    'notes': notes,
    'category': category,
    'tags': tags,
    'format': format,
    'rating': rating,
    'favorite': favorite,
    'isbn': isbn,
    'publisher': publisher,
    'year': year,
    'coverColor': coverColor,
    'coverPath': coverPath,
    'acquisitionDate': acquisitionDate?.toIso8601String(),
    'finalImpression': finalImpression,
    'addedAt': addedAt.toIso8601String(),
    'startedAt': startedAt?.toIso8601String(),
    'finishedAt': finishedAt?.toIso8601String(),
    'lastOpenedAt': lastOpenedAt?.toIso8601String(),
    'translator': translator,
    'edition': edition,
    'language': language,
    'sourceNote': sourceNote,
    'description': description,
    'updatedAt': updatedAt?.toIso8601String(),
    'digitalAssetId': digitalAssetId,
    'coverAssetId': coverAssetId,
    'bundledCoverId': bundledCoverId,
    'coverTransform': coverTransform,
    'pdfPage': pdfPage,
    'pdfPageCount': pdfPageCount,
    'epubLocation': epubLocation,
    'epubProgress': epubProgress,
    'bookmarks': bookmarks,
    'readerPrefs': readerPrefs,
  };

  factory Book.fromJson(Map<String, dynamic> j) {
    // Schema-2 migration: single `status` splits into two independent fields.
    var ownership = OwnershipLabel.fromName(j['ownership'] as String?);
    var reading = ReadingLabel.fromName(j['readingStatus'] as String?);
    if (j['ownership'] == null && j['readingStatus'] == null) {
      switch (j['status']) {
        case 'wishlist':
          ownership = OwnershipStatus.wishlist;
          reading = ReadingStatus.notStarted;
        case 'reading':
          ownership = OwnershipStatus.owned;
          reading = ReadingStatus.reading;
        case 'finished':
          ownership = OwnershipStatus.owned;
          reading = ReadingStatus.finished;
        default:
          ownership = OwnershipStatus.owned;
          reading = ReadingStatus.notStarted;
      }
    }
    return Book(
      id: j['id'] as String?,
      title: _str(j['title']),
      author: _str(j['author']),
      pages: _int(j['pages']),
      currentPage: _int(j['currentPage']),
      ownership: ownership,
      readingStatus: reading,
      notes: _str(j['notes']),
      category: _str(j['category']),
      tags: _strList(j['tags']),
      format: _str(j['format']).isEmpty ? 'paper' : _str(j['format']),
      rating: _double(j['rating']).clamp(0, 5).toDouble(),
      favorite: j['favorite'] == true,
      isbn: _str(j['isbn']),
      publisher: _str(j['publisher']),
      year: _int(j['year']),
      coverColor: _int(j['coverColor']),
      coverPath: _str(j['coverPath']),
      acquisitionDate: _dateOrNull(j['acquisitionDate']),
      finalImpression: _str(j['finalImpression']),
      addedAt: _dateOrNull(j['addedAt']),
      startedAt: _dateOrNull(j['startedAt']),
      finishedAt: _dateOrNull(j['finishedAt']),
      lastOpenedAt: _dateOrNull(j['lastOpenedAt']),
      translator: _str(j['translator']),
      edition: _str(j['edition']),
      language: _str(j['language']),
      sourceNote: _str(j['sourceNote']),
      description: _str(j['description']),
      updatedAt: _dateOrNull(j['updatedAt']),
      digitalAssetId: _str(j['digitalAssetId']),
      coverAssetId: _str(j['coverAssetId']),
      bundledCoverId: _str(j['bundledCoverId']),
      coverTransform: j['coverTransform'] is Map
          ? Map<String, dynamic>.from(j['coverTransform'] as Map)
          : {},
      pdfPage: _int(j['pdfPage']),
      pdfPageCount: _int(j['pdfPageCount']),
      epubLocation: _str(j['epubLocation']),
      epubProgress: _double(j['epubProgress']).clamp(0, 1).toDouble(),
      bookmarks: j['bookmarks'] is List
          ? (j['bookmarks'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : [],
      readerPrefs: j['readerPrefs'] is Map
          ? Map<String, dynamic>.from(j['readerPrefs'] as Map)
          : {},
    );
  }
}

class ReadingSession {
  String id;
  String? bookId;
  String bookTitle;
  DateTime date;
  DateTime? startAt;
  DateTime? endAt;
  int minutes;
  int pagesRead;
  int? startPage;
  int? endPage;
  String note;
  ReadingSession({
    String? id,
    this.bookId,
    required this.bookTitle,
    DateTime? date,
    this.startAt,
    this.endAt,
    this.minutes = 0,
    this.pagesRead = 0,
    this.startPage,
    this.endPage,
    this.note = '',
  }) : id = id ?? newId(),
       date = date ?? DateTime.now();
  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'date': date.toIso8601String(),
    'startAt': startAt?.toIso8601String(),
    'endAt': endAt?.toIso8601String(),
    'minutes': minutes,
    'pagesRead': pagesRead,
    'startPage': startPage,
    'endPage': endPage,
    'note': note,
  };
  factory ReadingSession.fromJson(Map<String, dynamic> j) => ReadingSession(
    id: j['id'] as String?,
    bookId: j['bookId'] as String?,
    bookTitle: _str(j['bookTitle']),
    date: _dateOrNull(j['date']) ?? DateTime.now(),
    startAt: _dateOrNull(j['startAt']),
    endAt: _dateOrNull(j['endAt']),
    minutes: _int(j['minutes']),
    pagesRead: _int(j['pagesRead']),
    startPage: j['startPage'] is num ? _int(j['startPage']) : null,
    endPage: j['endPage'] is num ? _int(j['endPage']) : null,
    note: _str(j['note']),
  );
}

class Quote {
  String id;
  String text;
  String author;
  String source;
  String? bookId;
  int page;
  bool favorite;
  String note;
  List<String> tags;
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
    List<String>? tags,
    DateTime? createdAt,
  }) : id = id ?? newId(),
       tags = tags ?? <String>[],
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
    'tags': tags,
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
    tags: _strList(j['tags']),
    createdAt: _dateOrNull(j['createdAt']),
  );
}

/// Personal book note — separate record type from quotes and from the
/// Writing Notebook (BRD §5.10, §6.1).
class BookNote {
  String id;
  String bookId;
  String text;
  int page;
  DateTime createdAt;
  DateTime updatedAt;
  BookNote({
    String? id,
    required this.bookId,
    required this.text,
    this.page = 0,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'text': text,
    'page': page,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory BookNote.fromJson(Map<String, dynamic> j) => BookNote(
    id: j['id'] as String?,
    bookId: _str(j['bookId']),
    text: _str(j['text']),
    page: _int(j['page']),
    createdAt: _dateOrNull(j['createdAt']),
    updatedAt: _dateOrNull(j['updatedAt']),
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
  String body; // markdown-style markers for heading/bold/italic/lists
  WritingKind kind;
  bool pinned;
  String category;
  List<String> tags;
  String status; // draft | complete
  String? sourceIdeaId;
  DateTime createdAt;
  DateTime updatedAt;
  WritingEntry({
    String? id,
    required this.title,
    required this.body,
    this.kind = WritingKind.entry,
    this.pinned = false,
    this.category = '',
    List<String>? tags,
    this.status = 'draft',
    this.sourceIdeaId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? newId(),
       tags = tags ?? <String>[],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'kind': kind.name,
    'pinned': pinned,
    'category': category,
    'tags': tags,
    'status': status,
    'sourceIdeaId': sourceIdeaId,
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
    tags: _strList(j['tags']),
    status: _str(j['status']).isEmpty ? 'draft' : _str(j['status']),
    sourceIdeaId: j['sourceIdeaId'] as String?,
    createdAt: _dateOrNull(j['createdAt']),
    updatedAt: _dateOrNull(j['updatedAt']),
  );
}

/// Quick Idea (فكرة عابرة) — its own record; conversion/linking preserves
/// the original (BRD §6.5). Legacy sparks migrate into ideas.
class QuickIdea {
  String id;
  String text;
  String? linkedWritingId;
  DateTime createdAt;
  DateTime updatedAt;
  QuickIdea({
    String? id,
    required this.text,
    this.linkedWritingId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'linkedWritingId': linkedWritingId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory QuickIdea.fromJson(Map<String, dynamic> j) => QuickIdea(
    id: j['id'] as String?,
    text: _str(j['text']),
    linkedWritingId: j['linkedWritingId'] as String?,
    createdAt: _dateOrNull(j['createdAt']),
    updatedAt: _dateOrNull(j['updatedAt']),
  );
}

/// Book Salon session: book-based, topic-based, or review/reflection.
/// Links are by stable ID only — never duplicated content (BRD §7).
class SalonSession {
  String id;
  String title;
  String type; // book | topic | review
  String body; // notes / reflections
  String question;
  String summary;
  String keyIdeas;
  String? bookId;
  String externalBookTitle;
  List<String> linkedBookIds;
  List<String> linkedQuoteIds;
  List<String> linkedWritingIds;
  DateTime? sessionDate;
  String status; // preparing | ready | held | archived | draft
  DateTime createdAt;
  DateTime updatedAt;
  SalonSession({
    String? id,
    required this.title,
    this.type = 'topic',
    this.body = '',
    this.question = '',
    this.summary = '',
    this.keyIdeas = '',
    this.bookId,
    this.externalBookTitle = '',
    List<String>? linkedBookIds,
    List<String>? linkedQuoteIds,
    List<String>? linkedWritingIds,
    this.sessionDate,
    this.status = 'preparing',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? newId(),
       linkedBookIds = linkedBookIds ?? <String>[],
       linkedQuoteIds = linkedQuoteIds ?? <String>[],
       linkedWritingIds = linkedWritingIds ?? <String>[],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'type': type,
    'body': body,
    'question': question,
    'summary': summary,
    'keyIdeas': keyIdeas,
    'bookId': bookId,
    'externalBookTitle': externalBookTitle,
    'linkedBookIds': linkedBookIds,
    'linkedQuoteIds': linkedQuoteIds,
    'linkedWritingIds': linkedWritingIds,
    'sessionDate': sessionDate?.toIso8601String(),
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory SalonSession.fromJson(Map<String, dynamic> j) => SalonSession(
    id: j['id'] as String?,
    title: _str(j['title']),
    type: _str(j['type']).isEmpty ? 'topic' : _str(j['type']),
    body: _str(j['body']),
    question: _str(j['question']),
    summary: _str(j['summary']),
    keyIdeas: _str(j['keyIdeas']),
    bookId: j['bookId'] as String?,
    externalBookTitle: _str(j['externalBookTitle']),
    linkedBookIds: _strList(j['linkedBookIds']),
    linkedQuoteIds: _strList(j['linkedQuoteIds']),
    linkedWritingIds: _strList(j['linkedWritingIds']),
    sessionDate: _dateOrNull(j['sessionDate']),
    status: _str(j['status']).isEmpty ? 'preparing' : _str(j['status']),
    createdAt: _dateOrNull(j['createdAt']),
    updatedAt: _dateOrNull(j['updatedAt']),
  );
}

typedef SalonDraft = SalonSession;

/// Recently Deleted entry (BRD §12.4): 30-day retention.
class DeletedItem {
  String id;
  String type; // book | quote | note | writing | idea | salon
  DateTime deletedAt;
  Map<String, dynamic> payload;
  DeletedItem({
    String? id,
    required this.type,
    DateTime? deletedAt,
    required this.payload,
  }) : id = id ?? newId(),
       deletedAt = deletedAt ?? DateTime.now();
  String get title => _str(payload['title']).isNotEmpty
      ? _str(payload['title'])
      : _str(payload['text']);
  int daysLeft(DateTime now) => 30 - now.difference(deletedAt).inDays;
  bool expired(DateTime now) => now.difference(deletedAt).inDays >= 30;
  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'deletedAt': deletedAt.toIso8601String(),
    'payload': payload,
  };
  factory DeletedItem.fromJson(Map<String, dynamic> j) => DeletedItem(
    id: j['id'] as String?,
    type: _str(j['type']),
    deletedAt: _dateOrNull(j['deletedAt']),
    payload: j['payload'] is Map<String, dynamic>
        ? j['payload'] as Map<String, dynamic>
        : <String, dynamic>{},
  );
}

class MidadPreferences {
  String theme; // light | dark | system (sepia migrates to light)
  String accent;
  double generalTextSize;
  double readingTextSize;
  double writingTextSize;
  bool libraryGrid;
  bool sounds;
  bool haptics;
  bool reducedMotion;
  bool autosaveIndicator;
  bool onboardingDone;
  bool lockEnabled;
  String pinHash; // salted PBKDF2 hash, never the PIN itself
  String pinSalt;
  int autoLockMinutes; // 0 = immediate
  bool notificationsEnabled;
  bool notifReading;
  bool notifWriting;
  bool notifQuote;
  bool notifData;
  bool notifPaused;
  bool notifPrivateContent;
  int notifHour;
  int notifMinute;
  List<int> notifDays; // 1=Mon..7=Sun
  int dailyGoalMinutes;
  int yearlyGoalBooks;
  String nextPlan;
  DateTime? nextPlanDate;
  String? planBookId;
  int planPageTarget;
  MidadPreferences({
    this.theme = 'light',
    this.accent = 'calmBlue',
    this.generalTextSize = 16,
    this.readingTextSize = 18,
    this.writingTextSize = 18,
    this.libraryGrid = true,
    this.sounds = true,
    this.haptics = true,
    this.reducedMotion = false,
    this.autosaveIndicator = true,
    this.onboardingDone = false,
    this.lockEnabled = false,
    this.pinHash = '',
    this.pinSalt = '',
    this.autoLockMinutes = 0,
    this.notificationsEnabled = false,
    this.notifReading = false,
    this.notifWriting = false,
    this.notifQuote = false,
    this.notifData = false,
    this.notifPaused = false,
    this.notifPrivateContent = false,
    this.notifHour = 20,
    this.notifMinute = 0,
    List<int>? notifDays,
    this.dailyGoalMinutes = 20,
    this.yearlyGoalBooks = 12,
    this.nextPlan = '',
    this.nextPlanDate,
    this.planBookId,
    this.planPageTarget = 0,
  }) : notifDays = notifDays ?? [1, 2, 3, 4, 5, 6, 7];

  // Legacy accessor used by older code paths.
  double get fontScale => generalTextSize / 16;

  Map<String, dynamic> toJson() => {
    'theme': theme,
    'accent': accent,
    'generalTextSize': generalTextSize,
    'readingTextSize': readingTextSize,
    'writingTextSize': writingTextSize,
    'libraryGrid': libraryGrid,
    'sounds': sounds,
    'haptics': haptics,
    'reducedMotion': reducedMotion,
    'autosaveIndicator': autosaveIndicator,
    'onboardingDone': onboardingDone,
    'lockEnabled': lockEnabled,
    'pinHash': pinHash,
    'pinSalt': pinSalt,
    'autoLockMinutes': autoLockMinutes,
    'notificationsEnabled': notificationsEnabled,
    'notifReading': notifReading,
    'notifWriting': notifWriting,
    'notifQuote': notifQuote,
    'notifData': notifData,
    'notifPaused': notifPaused,
    'notifPrivateContent': notifPrivateContent,
    'notifHour': notifHour,
    'notifMinute': notifMinute,
    'notifDays': notifDays,
    'dailyGoalMinutes': dailyGoalMinutes,
    'yearlyGoalBooks': yearlyGoalBooks,
    'nextPlan': nextPlan,
    'nextPlanDate': nextPlanDate?.toIso8601String(),
    'planBookId': planBookId,
    'planPageTarget': planPageTarget,
  };

  factory MidadPreferences.fromJson(Map<String, dynamic> j) {
    var theme = _str(j['theme']);
    if (theme == 'sepia' || theme.isEmpty) theme = 'light'; // BRD §18.1.1
    final legacyScale = _double(j['fontScale']);
    double size(Object? v, double dflt, double lo, double hi) {
      final d = _double(v);
      return d == 0 ? dflt : d.clamp(lo, hi).toDouble();
    }

    return MidadPreferences(
      theme: theme,
      accent: _str(j['accent']).isEmpty ? 'calmBlue' : _str(j['accent']),
      generalTextSize: j['generalTextSize'] == null && legacyScale > 0
          ? (16 * legacyScale).clamp(13, 22).toDouble()
          : size(j['generalTextSize'], 16, 13, 22),
      readingTextSize: size(j['readingTextSize'], 18, 16, 28),
      writingTextSize: size(j['writingTextSize'], 18, 16, 28),
      libraryGrid: j['libraryGrid'] != false,
      sounds: j['sounds'] != false,
      haptics: j['haptics'] != false,
      reducedMotion: j['reducedMotion'] == true,
      autosaveIndicator: j['autosaveIndicator'] != false,
      onboardingDone: j['onboardingDone'] == true,
      lockEnabled: j['lockEnabled'] == true,
      pinHash: _str(j['pinHash']),
      pinSalt: _str(j['pinSalt']),
      autoLockMinutes: _int(j['autoLockMinutes']),
      notificationsEnabled: j['notificationsEnabled'] == true,
      notifReading: j['notifReading'] == true,
      notifWriting: j['notifWriting'] == true,
      notifQuote: j['notifQuote'] == true,
      notifData: j['notifData'] == true,
      notifPaused: j['notifPaused'] == true,
      notifPrivateContent: j['notifPrivateContent'] == true,
      notifHour: j['notifHour'] is num ? _int(j['notifHour']) : 20,
      notifMinute: _int(j['notifMinute']),
      notifDays: j['notifDays'] is List
          ? (j['notifDays'] as List)
                .whereType<num>()
                .map((e) => e.toInt())
                .toList()
          : null,
      dailyGoalMinutes: _int(j['dailyGoalMinutes']) <= 0
          ? 20
          : _int(j['dailyGoalMinutes']),
      yearlyGoalBooks: _int(j['yearlyGoalBooks']) <= 0
          ? 12
          : _int(j['yearlyGoalBooks']),
      nextPlan: _str(j['nextPlan']),
      nextPlanDate: _dateOrNull(j['nextPlanDate']),
      planBookId: j['planBookId'] as String?,
      planPageTarget: _int(j['planPageTarget']),
    );
  }
}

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

class SunnahBook {
  final String title;
  final String author;
  final String era;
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
