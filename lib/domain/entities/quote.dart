part of 'entities.dart';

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
