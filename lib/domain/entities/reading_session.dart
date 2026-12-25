part of 'entities.dart';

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
