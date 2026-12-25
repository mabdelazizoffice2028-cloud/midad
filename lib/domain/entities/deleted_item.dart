part of 'entities.dart';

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
