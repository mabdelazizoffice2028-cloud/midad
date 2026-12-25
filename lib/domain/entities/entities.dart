/// Domain entities, split by entity. Schema 4 serialization keys and
/// legacy migrations are preserved exactly in each entity file.
library;

import '../enums/enums.dart';
import '../id_generator.dart';

export '../enums/enums.dart' show OwnershipStatus, ReadingStatus, WritingKind;

part 'book.dart';
part 'reading_session.dart';
part 'quote.dart';
part 'book_note.dart';
part 'writing_entry.dart';
part 'quick_idea.dart';
part 'salon_session.dart';
part 'deleted_item.dart';
part 'midad_preferences.dart';
part 'world_author.dart';
part 'sunnah_book.dart';

String newId() => IdGenerator.next();

DateTime? _dateOrNull(Object? v) => v is String ? DateTime.tryParse(v) : null;
String _str(Object? v) => v is String ? v : '';
int _int(Object? v) => v is num ? v.toInt() : 0;
double _double(Object? v) => v is num ? v.toDouble() : 0;
List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : <String>[];
