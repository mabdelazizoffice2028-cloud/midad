import 'dart:typed_data';

/// Shared, persistence-friendly models for the integrated readers
/// (BRD v1.4 §5.7.1–§5.7.2). The screens only emit these values through
/// callbacks; storing them (position, bookmarks, notes, backup/restore)
/// stays with the host app so no duplicate book record is created here.

int? _bookmarkInt(Object? value) => switch (value) {
  num n => n.toInt(),
  String s => int.tryParse(s.trim()),
  _ => null,
};

DateTime _bookmarkDate(Map<String, Object?> json) =>
    // Current records use `createdAt`; records saved by earlier builds in
    // the book's bookmark list used `at`. Both must restore (FIX-01).
    DateTime.tryParse('${json['createdAt'] ?? json['at'] ?? ''}') ??
    DateTime.fromMillisecondsSinceEpoch(0);

/// A bookmark inside a PDF. [page] is 1-based, matching the page numbers
/// shown to the reader and stored as reading progress.
class PdfReaderBookmark {
  const PdfReaderBookmark({
    required this.page,
    required this.label,
    required this.createdAt,
  });

  final int page;
  final String label;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'page': page,
    'label': label,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PdfReaderBookmark.fromJson(Map<String, Object?> json) {
    final page = _bookmarkInt(json['page']) ?? 1;
    final label = (json['label'] as String? ?? '').trim();
    return PdfReaderBookmark(
      page: page < 1 ? 1 : page,
      label: label.isEmpty ? 'صفحة ${page < 1 ? 1 : page}' : label,
      createdAt: _bookmarkDate(json),
    );
  }

  /// Record as stored in the host book's mixed bookmark list. `at` is kept
  /// alongside `createdAt` so older builds and the book-details list, which
  /// read that key, keep working unchanged.
  Map<String, dynamic> toBookRecord() => {
    'type': 'pdf',
    'page': page,
    'label': label,
    'createdAt': createdAt.toIso8601String(),
    'at': createdAt.toIso8601String(),
  };

  /// Saved PDF bookmarks from a book record, in page order. Records of the
  /// other format and records without a valid page are ignored; when older
  /// builds saved the same page more than once, the latest record wins.
  static List<PdfReaderBookmark> listFromBookBookmarks(
    Iterable<Map<String, dynamic>> records,
  ) {
    final byPage = <int, PdfReaderBookmark>{};
    for (final record in records) {
      if (record['type'] != 'pdf') continue;
      final page = _bookmarkInt(record['page']);
      if (page == null || page < 1) continue;
      byPage[page] = PdfReaderBookmark.fromJson(record);
    }
    return byPage.values.toList()..sort((a, b) => a.page.compareTo(b.page));
  }

  /// Inserts [bookmark] into a book record, replacing any saved bookmark
  /// for the same page so creation never duplicates a page.
  static void upsertInBookBookmarks(
    List<Map<String, dynamic>> records,
    PdfReaderBookmark bookmark,
  ) {
    records.removeWhere(
      (r) => r['type'] == 'pdf' && _bookmarkInt(r['page']) == bookmark.page,
    );
    records.add(bookmark.toBookRecord());
  }

  /// Removes [bookmark]'s page from a book record, so a deletion made in
  /// the reader stays deleted after the book is reopened.
  static void removeFromBookBookmarks(
    List<Map<String, dynamic>> records,
    PdfReaderBookmark bookmark,
  ) {
    records.removeWhere(
      (r) => r['type'] == 'pdf' && _bookmarkInt(r['page']) == bookmark.page,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PdfReaderBookmark &&
      other.page == page &&
      other.label == label &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(page, label, createdAt);
}

/// A note or saved quotation anchored to a PDF page. [selectedText] is null
/// for a manual note (for example on a scanned page with no text layer).
/// [isQuote] keeps saved quotations distinct from personal notes.
class PdfReaderNote {
  const PdfReaderNote({
    required this.page,
    required this.note,
    required this.isQuote,
    required this.createdAt,
    this.selectedText,
  });

  final int page;
  final String note;
  final bool isQuote;
  final DateTime createdAt;
  final String? selectedText;

  Map<String, Object?> toJson() => {
    'page': page,
    'note': note,
    'isQuote': isQuote,
    'selectedText': selectedText,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PdfReaderNote.fromJson(Map<String, Object?> json) => PdfReaderNote(
    page: (json['page'] as num?)?.toInt() ?? 1,
    note: json['note'] as String? ?? '',
    isQuote: json['isQuote'] as bool? ?? false,
    selectedText: json['selectedText'] as String?,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Stable EPUB reading location.
///
/// It anchors to a chapter and a block inside that chapter rather than to a
/// pixel offset, so restoring stays accurate when font size, line spacing,
/// margins or screen size change (BRD §5.7.2). [encode] produces the compact
/// string the host app can persist; [tryDecode] reads it back and returns
/// null for anything unrecognised instead of silently resetting progress.
class EpubLocation {
  const EpubLocation({
    required this.chapterIndex,
    this.blockIndex = 0,
    this.fragment,
  });

  final int chapterIndex;
  final int blockIndex;

  /// Optional in-document anchor id the location came from (TOC target).
  final String? fragment;

  String encode() {
    final base = 'v1:$chapterIndex:$blockIndex';
    final f = fragment;
    return (f == null || f.isEmpty) ? base : '$base:${Uri.encodeComponent(f)}';
  }

  static EpubLocation? tryDecode(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split(':');
    if (parts.length < 3 || parts[0] != 'v1') return null;
    final chapter = int.tryParse(parts[1]);
    final block = int.tryParse(parts[2]);
    if (chapter == null || block == null || chapter < 0 || block < 0) {
      return null;
    }
    String? fragment;
    if (parts.length > 3 && parts[3].isNotEmpty) {
      try {
        fragment = Uri.decodeComponent(parts.sublist(3).join(':'));
      } catch (_) {
        fragment = null;
      }
    }
    return EpubLocation(
      chapterIndex: chapter,
      blockIndex: block,
      fragment: fragment,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EpubLocation &&
      other.chapterIndex == chapterIndex &&
      other.blockIndex == blockIndex &&
      other.fragment == fragment;

  @override
  int get hashCode => Object.hash(chapterIndex, blockIndex, fragment);

  @override
  String toString() => encode();
}

/// A bookmark inside an EPUB, anchored by its stable [location] string.
class EpubReaderBookmark {
  const EpubReaderBookmark({
    required this.location,
    required this.chapterIndex,
    required this.chapterTitle,
    required this.label,
    required this.createdAt,
  });

  final String location;
  final int chapterIndex;
  final String chapterTitle;
  final String label;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'location': location,
    'chapterIndex': chapterIndex,
    'chapterTitle': chapterTitle,
    'label': label,
    'createdAt': createdAt.toIso8601String(),
  };

  factory EpubReaderBookmark.fromJson(Map<String, Object?> json) {
    final location = json['location'] as String? ?? '';
    // Earlier builds saved only location/label/at, without the chapter
    // fields; the chapter index is recoverable from the location itself
    // and the label then stands in for the chapter title.
    final chapterIndex =
        _bookmarkInt(json['chapterIndex']) ??
        EpubLocation.tryDecode(location)?.chapterIndex ??
        0;
    final label = (json['label'] as String? ?? '').trim();
    final chapterTitle = (json['chapterTitle'] as String? ?? '').trim();
    return EpubReaderBookmark(
      location: location,
      chapterIndex: chapterIndex < 0 ? 0 : chapterIndex,
      chapterTitle: chapterTitle.isEmpty ? label : chapterTitle,
      label: label.isEmpty ? chapterTitle : label,
      createdAt: _bookmarkDate(json),
    );
  }

  /// Record as stored in the host book's mixed bookmark list. `at` is kept
  /// alongside `createdAt` so older builds and the book-details list, which
  /// read that key, keep working unchanged.
  Map<String, dynamic> toBookRecord() => {
    'type': 'epub',
    'location': location,
    'chapterIndex': chapterIndex,
    'chapterTitle': chapterTitle,
    'label': label,
    'createdAt': createdAt.toIso8601String(),
    'at': createdAt.toIso8601String(),
  };

  /// Saved EPUB bookmarks from a book record, in reading order. Records of
  /// the other format and records whose location cannot be decoded are
  /// ignored; when older builds saved the same location more than once,
  /// the latest record wins.
  static List<EpubReaderBookmark> listFromBookBookmarks(
    Iterable<Map<String, dynamic>> records,
  ) {
    final byLocation = <String, EpubReaderBookmark>{};
    for (final record in records) {
      if (record['type'] != 'epub') continue;
      final bookmark = EpubReaderBookmark.fromJson(record);
      if (EpubLocation.tryDecode(bookmark.location) == null) continue;
      byLocation[bookmark.location] = bookmark;
    }
    return byLocation.values.toList()..sort((a, b) {
      final byChapter = a.chapterIndex.compareTo(b.chapterIndex);
      if (byChapter != 0) return byChapter;
      final blockA = EpubLocation.tryDecode(a.location)?.blockIndex ?? 0;
      final blockB = EpubLocation.tryDecode(b.location)?.blockIndex ?? 0;
      return blockA.compareTo(blockB);
    });
  }

  /// Inserts [bookmark] into a book record, replacing any saved bookmark
  /// for the same location so creation never duplicates a location.
  static void upsertInBookBookmarks(
    List<Map<String, dynamic>> records,
    EpubReaderBookmark bookmark,
  ) {
    records.removeWhere(
      (r) => r['type'] == 'epub' && r['location'] == bookmark.location,
    );
    records.add(bookmark.toBookRecord());
  }

  /// Removes [bookmark]'s location from a book record, so a deletion made
  /// in the reader stays deleted after the book is reopened.
  static void removeFromBookBookmarks(
    List<Map<String, dynamic>> records,
    EpubReaderBookmark bookmark,
  ) {
    records.removeWhere(
      (r) => r['type'] == 'epub' && r['location'] == bookmark.location,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EpubReaderBookmark &&
      other.location == location &&
      other.chapterIndex == chapterIndex &&
      other.chapterTitle == chapterTitle &&
      other.label == label &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(location, chapterIndex, chapterTitle, label, createdAt);
}

/// A note or saved quotation anchored to an EPUB [location].
/// [selectedText] is null for a manual note at the current location.
class EpubReaderNote {
  const EpubReaderNote({
    required this.location,
    required this.chapterIndex,
    required this.chapterTitle,
    required this.note,
    required this.isQuote,
    required this.createdAt,
    this.selectedText,
  });

  final String location;
  final int chapterIndex;
  final String chapterTitle;
  final String note;
  final bool isQuote;
  final DateTime createdAt;
  final String? selectedText;

  Map<String, Object?> toJson() => {
    'location': location,
    'chapterIndex': chapterIndex,
    'chapterTitle': chapterTitle,
    'note': note,
    'isQuote': isQuote,
    'selectedText': selectedText,
    'createdAt': createdAt.toIso8601String(),
  };

  factory EpubReaderNote.fromJson(Map<String, Object?> json) => EpubReaderNote(
    location: json['location'] as String? ?? '',
    chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
    chapterTitle: json['chapterTitle'] as String? ?? '',
    note: json['note'] as String? ?? '',
    isQuote: json['isQuote'] as bool? ?? false,
    selectedText: json['selectedText'] as String?,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Kind of a rendered EPUB content block.
enum EpubBlockType { heading, paragraph, quote, listItem, image, separator }

/// One reflowable content block extracted from a chapter document.
/// Scripts and styles are never carried into blocks; only text and
/// validated embedded images are.
class EpubBlock {
  const EpubBlock({
    required this.type,
    this.text = '',
    this.level = 0,
    this.imagePath,
    this.altText,
    this.anchorId,
  });

  final EpubBlockType type;
  final String text;

  /// Heading level 1–6 for [EpubBlockType.heading], otherwise 0.
  final int level;

  /// Normalised in-archive path for [EpubBlockType.image].
  final String? imagePath;
  final String? altText;

  /// In-document id this block answers to, for TOC fragment navigation.
  final String? anchorId;
}

/// A validated embedded image. [bytes] are the raw in-archive bytes; the
/// reader renders them with a bounded decode size and never executes
/// anything from the file. SVG is reported but not rasterised.
class EpubImage {
  const EpubImage({
    required this.path,
    required this.bytes,
    required this.mediaType,
  });

  final String path;
  final Uint8List bytes;
  final String mediaType;

  bool get isRaster =>
      mediaType == 'image/jpeg' ||
      mediaType == 'image/png' ||
      mediaType == 'image/gif' ||
      mediaType == 'image/webp';
}

/// One spine chapter, already reduced to safe reflowable [blocks].
class EpubChapter {
  const EpubChapter({
    required this.index,
    required this.id,
    required this.href,
    required this.title,
    required this.blocks,
    required this.isRtl,
  });

  final int index;
  final String id;

  /// Normalised in-archive path of the chapter document.
  final String href;
  final String title;
  final List<EpubBlock> blocks;
  final bool isRtl;

  String get plainText =>
      blocks.where((b) => b.text.isNotEmpty).map((b) => b.text).join('\n\n');

  /// Block index answering to [fragment], or null when unknown.
  int? blockIndexForFragment(String? fragment) {
    if (fragment == null || fragment.isEmpty) return null;
    for (var i = 0; i < blocks.length; i++) {
      if (blocks[i].anchorId == fragment) return i;
    }
    return null;
  }
}

/// One table-of-contents entry, flattened with its nesting [depth].
class EpubTocEntry {
  const EpubTocEntry({
    required this.title,
    required this.href,
    required this.depth,
    this.chapterIndex,
    this.fragment,
  });

  final String title;

  /// Normalised in-archive path the entry points at.
  final String href;
  final int depth;

  /// Spine chapter the entry resolves to, when it is a readable chapter.
  final int? chapterIndex;
  final String? fragment;
}

/// A fully parsed EPUB: metadata, chapters in spine order, table of
/// contents and validated images keyed by normalised in-archive path.
class EpubBook {
  const EpubBook({
    required this.title,
    required this.chapters,
    required this.toc,
    required this.images,
    required this.isRtl,
    this.author,
    this.language,
    this.coverImagePath,
  });

  final String title;
  final String? author;
  final String? language;
  final List<EpubChapter> chapters;
  final List<EpubTocEntry> toc;
  final Map<String, EpubImage> images;
  final bool isRtl;
  final String? coverImagePath;

  EpubImage? get coverImage =>
      coverImagePath == null ? null : images[coverImagePath];
}

/// Why an EPUB could not be opened. Every kind carries a clear Arabic
/// explanation; DRM is reported, never bypassed (BRD §5.7.2).
enum EpubErrorKind {
  fileNotFound,
  malformed,
  drmProtected,
  unsupported,
  tooLarge,
  unsafeArchive,
}

class EpubParseException implements Exception {
  const EpubParseException(this.kind, this.message);

  final EpubErrorKind kind;

  /// User-facing Arabic explanation.
  final String message;

  @override
  String toString() => message;
}
