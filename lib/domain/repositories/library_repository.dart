import '../../data/models/models.dart';

/// Repository contract independent of SharedPreferences/JSON layout.
abstract interface class LibraryRepository {
  List<Book> get books;
  Book? bookById(String? id);
  bool isDuplicate(Book candidate);
  void upsertBook(Book book);
  void deleteBook(String id, {bool includeRelated = false});
  void setProgress(Book book, int page);
  String exportJson();
  Future<bool> importJsonSafe(String raw);
}
