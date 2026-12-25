part of 'entities.dart';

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
