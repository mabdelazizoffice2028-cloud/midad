/// Integrated PDF/EPUB readers (BRD v1.4 §5.7.1–§5.7.2).
///
/// Host integration: open [PdfReaderScreen] / [EpubReaderScreen] from the
/// book detail "Read Now / اقرأ الآن" action with the managed local file
/// path, restore the saved page/location, and persist every callback
/// value with the existing book record (no duplicate record is created).
library;

export '../../data/reader/epub_parser.dart';
export '../../data/reader/reader_models.dart';
export 'epub_reader_screen.dart';
export 'pdf_reader_screen.dart';
