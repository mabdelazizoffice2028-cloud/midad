part of 'entities.dart';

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
