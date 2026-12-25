part of 'entities.dart';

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
