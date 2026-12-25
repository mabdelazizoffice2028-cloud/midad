part of 'entities.dart';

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
    var ownership = OwnershipStatusName.fromName(j['ownership'] as String?);
    var reading = ReadingStatusName.fromName(j['readingStatus'] as String?);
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
