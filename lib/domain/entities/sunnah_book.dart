part of 'entities.dart';

class SunnahBook {
  final String title;
  final String author;
  final String era;
  final String field;
  final String level;
  final String note;
  const SunnahBook(
    this.title,
    this.author,
    this.era,
    this.field,
    this.level,
    this.note,
  );
}

extension WritingStats on WritingEntry {
  int get wordCount =>
      body.trim().isEmpty ? 0 : body.trim().split(RegExp(r'\s+')).length;
  int get readingMinutes => (wordCount / 180).ceil();
}

extension BookStats on Book {
  int get pagesLeft => pages > currentPage ? pages - currentPage : 0;
}
