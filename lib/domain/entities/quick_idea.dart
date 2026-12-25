part of 'entities.dart';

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
