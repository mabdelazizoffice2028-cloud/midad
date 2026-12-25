import '../../data/models/models.dart';
import '../repositories/library_repository.dart';

/// Records independent reading progress through the repository contract;
/// clamping/status rules remain the store's single implementation.
class RecordReadingProgress {
  final LibraryRepository repository;
  const RecordReadingProgress(this.repository);
  void call(Book book, int page) => repository.setProgress(book, page);
}
