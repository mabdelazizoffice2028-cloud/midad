import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/theme/app_theme.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/reader/epub_parser.dart';
import 'package:midad/data/reader/reader_models.dart';
import 'package:midad/features/reader/epub_reader_screen.dart';
import 'package:midad/features/reader/pdf_reader_screen.dart';

Uint8List buildEpub(Map<String, Object> files) {
  final archive = Archive();
  files.forEach((name, content) {
    final bytes = content is String
        ? utf8.encode(content)
        : content as List<int>;
    archive.add(ArchiveFile.bytes(name, bytes));
  });
  return ZipEncoder().encodeBytes(archive);
}

const _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=';

Map<String, Object> sampleEpubFiles() => {
  'mimetype': 'application/epub+zip',
  'META-INF/container.xml': '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>''',
  'OEBPS/content.opf': '''
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" unique-identifier="id" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="id">urn:uuid:test</dc:identifier>
    <dc:title>كتاب الاختبار</dc:title>
    <dc:creator>مؤلف الاختبار</dc:creator>
    <dc:language>ar</dc:language>
    <meta name="cover" content="cover"/>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
    <item id="cover" href="images/cover.png" media-type="image/png"/>
    <item id="pic" href="images/pic.png" media-type="image/png"/>
  </manifest>
  <spine page-progression-direction="rtl">
    <itemref idref="ch1"/>
    <itemref idref="ch2"/>
  </spine>
</package>''',
  'OEBPS/nav.xhtml': '''
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" dir="rtl">
<body><nav epub:type="toc"><ol>
  <li><a href="ch1.xhtml">الفصل الأول</a>
    <ol><li><a href="ch1.xhtml#part2">الجزء الثاني</a></li></ol></li>
  <li><a href="ch2.xhtml">الفصل الثاني</a></li>
</ol></nav></body></html>''',
  'OEBPS/ch1.xhtml': '''
<html xmlns="http://www.w3.org/1999/xhtml" dir="rtl"><head><title>الفصل الأول</title>
<script>alert('x')</script></head>
<body>
  <h1>الفصل الأول</h1>
  <p>فقرة عربية أولى مع كلمة Latin في المنتصف.</p>
  <p><img src="images/pic.png" alt="صورة توضيحية"/></p>
  <h2 id="part2">الجزء الثاني</h2>
  <blockquote>اقتباس داخل الفصل</blockquote>
  <ul><li>عنصر قائمة</li></ul>
</body></html>''',
  'OEBPS/ch2.xhtml': '''
<html xmlns="http://www.w3.org/1999/xhtml" dir="rtl"><head><title>الفصل الثاني</title></head>
<body><h1>الفصل الثاني</h1><p>نص الفصل الثاني.</p></body></html>''',
  'OEBPS/images/cover.png': base64Decode(_png1x1),
  'OEBPS/images/pic.png': base64Decode(_png1x1),
};

void main() {
  group('EpubParser', () {
    test('parses metadata, TOC, chapters, text and images', () {
      final book = const EpubParser().parseBytes(buildEpub(sampleEpubFiles()));

      expect(book.title, 'كتاب الاختبار');
      expect(book.author, 'مؤلف الاختبار');
      expect(book.language, 'ar');
      expect(book.isRtl, isTrue);
      expect(book.chapters, hasLength(2));
      expect(book.chapters.first.title, 'الفصل الأول');
      expect(book.chapters.first.isRtl, isTrue);
      expect(book.chapters.first.plainText, contains('فقرة عربية أولى'));
      expect(book.chapters.first.plainText, isNot(contains('alert')));

      expect(book.toc, hasLength(3));
      expect(book.toc[0].chapterIndex, 0);
      expect(book.toc[1].depth, 1);
      expect(book.toc[1].fragment, 'part2');
      expect(book.toc[2].chapterIndex, 1);
      expect(book.chapters.first.blockIndexForFragment('part2'), isNotNull);

      final imageBlocks = book.chapters.first.blocks.where(
        (b) => b.type == EpubBlockType.image,
      );
      expect(imageBlocks, hasLength(1));
      expect(imageBlocks.single.altText, 'صورة توضيحية');
      expect(book.images[imageBlocks.single.imagePath]?.isRaster, isTrue);
      expect(book.coverImage, isNotNull);
    });

    test('rejects malformed bytes with an Arabic explanation', () {
      expect(
        () => const EpubParser().parseBytes(
          Uint8List.fromList(utf8.encode('not an epub')),
        ),
        throwsA(
          isA<EpubParseException>().having(
            (e) => e.kind,
            'kind',
            EpubErrorKind.malformed,
          ),
        ),
      );
    });

    test('reports DRM instead of bypassing it', () {
      final files = sampleEpubFiles()
        ..['META-INF/encryption.xml'] = '''
<?xml version="1.0"?>
<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"
  xmlns:enc="http://www.w3.org/2001/04/xmlenc#">
  <enc:EncryptedData>
    <enc:EncryptionMethod Algorithm="http://www.w3.org/2001/04/xmlenc#aes128-cbc"/>
  </enc:EncryptedData>
</encryption>''';
      expect(
        () => const EpubParser().parseBytes(buildEpub(files)),
        throwsA(
          isA<EpubParseException>().having(
            (e) => e.kind,
            'kind',
            EpubErrorKind.drmProtected,
          ),
        ),
      );
    });

    test('allows font obfuscation only', () {
      final files = sampleEpubFiles()
        ..['META-INF/encryption.xml'] = '''
<?xml version="1.0"?>
<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"
  xmlns:enc="http://www.w3.org/2001/04/xmlenc#">
  <enc:EncryptedData>
    <enc:EncryptionMethod Algorithm="http://www.idpf.org/2008/embedding"/>
  </enc:EncryptedData>
</encryption>''';
      final book = const EpubParser().parseBytes(buildEpub(files));
      expect(book.chapters, hasLength(2));
    });

    test('rejects archive path traversal', () {
      final files = sampleEpubFiles()..['../evil.txt'] = 'x';
      expect(
        () => const EpubParser().parseBytes(buildEpub(files)),
        throwsA(
          isA<EpubParseException>().having(
            (e) => e.kind,
            'kind',
            EpubErrorKind.unsafeArchive,
          ),
        ),
      );
    });

    test('missing file is a clear Arabic error', () async {
      await expectLater(
        const EpubParser().parseFile('/nonexistent/book.epub'),
        throwsA(
          isA<EpubParseException>().having(
            (e) => e.kind,
            'kind',
            EpubErrorKind.fileNotFound,
          ),
        ),
      );
    });
  });

  group('reader models', () {
    test('EPUB location round-trips and rejects garbage', () {
      const location = EpubLocation(
        chapterIndex: 3,
        blockIndex: 12,
        fragment: 'sec:1',
      );
      expect(EpubLocation.tryDecode(location.encode()), location);
      expect(EpubLocation.tryDecode(null), isNull);
      expect(EpubLocation.tryDecode('garbage'), isNull);
      expect(EpubLocation.tryDecode('v1:-1:0'), isNull);
    });

    test('bookmark and note JSON round-trip', () {
      final at = DateTime.utc(2026, 12, 23);
      final pdfBookmark = PdfReaderBookmark(
        page: 7,
        label: 'صفحة 7',
        createdAt: at,
      );
      expect(PdfReaderBookmark.fromJson(pdfBookmark.toJson()).page, 7);
      final epubNote = EpubReaderNote(
        location: 'v1:1:2',
        chapterIndex: 1,
        chapterTitle: 'الفصل الثاني',
        note: 'تعليق',
        isQuote: true,
        selectedText: 'نص مقتبس',
        createdAt: at,
      );
      final restored = EpubReaderNote.fromJson(epubNote.toJson());
      expect(restored.isQuote, isTrue);
      expect(restored.selectedText, 'نص مقتبس');
      expect(restored.location, 'v1:1:2');
    });

    test('screen widgets carry the required API', () {
      const pdf = PdfReaderScreen(
        filePath: '/tmp/book.pdf',
        title: 'كتاب',
        initialPage: 4,
      );
      expect(pdf.initialPage, 4);
      const epub = EpubReaderScreen(
        filePath: '/tmp/book.epub',
        title: 'كتاب',
        initialLocation: 'v1:1:0',
      );
      expect(epub.initialLocation, 'v1:1:0');
    });
  });

  testWidgets('EPUB screen renders chapter text and emits a bookmark', (
    tester,
  ) async {
    // Synchronous IO: testWidgets runs in a fake-async zone where awaited
    // real file IO would never complete.
    final dir = Directory.systemTemp.createTempSync('midad_reader_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/book.epub');
    file.writeAsBytesSync(buildEpub(sampleEpubFiles()));

    EpubReaderBookmark? bookmark;
    String? location;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: EpubReaderScreen(
          filePath: file.path,
          title: 'كتاب الاختبار',
          onBookmark: (value) => bookmark = value,
          onLocationChanged: (value) => location = value,
        ),
      ),
    );
    // Parsing runs in an isolate; let real async work complete, pumping
    // between waits until the chapter appears (bounded).
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.textContaining('فقرة عربية أولى').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.textContaining('فقرة عربية أولى'), findsWidgets);
    expect(find.text('الفصل الأول'), findsWidgets);

    await tester.tap(find.byTooltip('حفظ علامة مرجعية عند الموضع الحالي'));
    await tester.pump();
    expect(bookmark, isNotNull);
    expect(bookmark!.chapterIndex, 0);
    expect(EpubLocation.tryDecode(bookmark!.location), isNotNull);
    expect(location, isNull); // Bookmarking alone does not move position.
  });

  group('FIX-01 bookmark restore round-trip', () {
    // Simulates closing and reopening the app: the whole book record is
    // serialized to JSON (as the store persists it) and read back.
    Book reopenBook(Book book) => Book.fromJson(
      jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
    );

    test('PDF bookmarks survive book-record persistence and deletion', () {
      final at = DateTime.utc(2026, 12, 24, 9);
      final book = Book(title: 'كتاب PDF', format: 'digital');
      // Legacy record as earlier builds saved it (only type/page/label/at),
      // plus a duplicate page and an EPUB record that must be ignored.
      book.bookmarks.addAll([
        {
          'type': 'pdf',
          'page': 3,
          'label': 'صفحة 3',
          'at': at.toIso8601String(),
        },
        {
          'type': 'pdf',
          'page': 3,
          'label': 'صفحة 3',
          'at': at.toIso8601String(),
        },
        {'type': 'epub', 'location': 'v1:0:0', 'label': 'فصل'},
        {'type': 'pdf', 'page': 0, 'label': 'غير صالحة'},
      ]);
      PdfReaderBookmark.upsertInBookBookmarks(
        book.bookmarks,
        PdfReaderBookmark(page: 7, label: 'صفحة 7', createdAt: at),
      );
      // Re-creating the same page replaces it instead of duplicating it.
      PdfReaderBookmark.upsertInBookBookmarks(
        book.bookmarks,
        PdfReaderBookmark(page: 7, label: 'صفحة 7', createdAt: at),
      );

      final reopened = reopenBook(book);
      final restored = PdfReaderBookmark.listFromBookBookmarks(
        reopened.bookmarks,
      );
      expect(restored.map((b) => b.page), [3, 7]);
      expect(restored.last.label, 'صفحة 7');
      expect(restored.last.createdAt, at);
      expect(restored.first.createdAt, at); // legacy `at` restored too

      PdfReaderBookmark.removeFromBookBookmarks(
        reopened.bookmarks,
        restored.first,
      );
      final afterDelete = reopenBook(reopened);
      expect(
        PdfReaderBookmark.listFromBookBookmarks(afterDelete.bookmarks)
            .map((b) => b.page),
        [7],
      );
      // The other format's record was never touched.
      expect(
        EpubReaderBookmark.listFromBookBookmarks(afterDelete.bookmarks),
        hasLength(1),
      );
    });

    test('EPUB bookmarks survive book-record persistence and deletion', () {
      final at = DateTime.utc(2026, 12, 24, 9);
      final book = Book(title: 'كتاب EPUB', format: 'digital');
      // Legacy record as earlier builds saved it: no chapter fields.
      book.bookmarks.addAll([
        {
          'type': 'epub',
          'location': 'v1:1:2',
          'label': 'الفصل الثاني',
          'at': at.toIso8601String(),
        },
        {'type': 'epub', 'location': 'garbage', 'label': 'غير صالحة'},
        {'type': 'pdf', 'page': 5, 'label': 'صفحة 5'},
      ]);
      EpubReaderBookmark.upsertInBookBookmarks(
        book.bookmarks,
        EpubReaderBookmark(
          location: 'v1:0:4',
          chapterIndex: 0,
          chapterTitle: 'الفصل الأول',
          label: 'الفصل الأول',
          createdAt: at,
        ),
      );

      final reopened = reopenBook(book);
      final restored = EpubReaderBookmark.listFromBookBookmarks(
        reopened.bookmarks,
      );
      // Reading order, legacy chapter recovered from its location.
      expect(restored.map((b) => b.location), ['v1:0:4', 'v1:1:2']);
      expect(restored.last.chapterIndex, 1);
      expect(restored.last.chapterTitle, 'الفصل الثاني');
      expect(restored.last.createdAt, at);
      expect(restored.first.chapterTitle, 'الفصل الأول');

      EpubReaderBookmark.removeFromBookBookmarks(
        reopened.bookmarks,
        restored.last,
      );
      final afterDelete = reopenBook(reopened);
      expect(
        EpubReaderBookmark.listFromBookBookmarks(afterDelete.bookmarks)
            .map((b) => b.location),
        ['v1:0:4'],
      );
      expect(
        PdfReaderBookmark.listFromBookBookmarks(afterDelete.bookmarks),
        hasLength(1),
      );
    });

    test('reader widgets expose initialBookmarks', () {
      final at = DateTime.utc(2026, 12, 24);
      final pdf = PdfReaderScreen(
        filePath: '/tmp/book.pdf',
        title: 'كتاب',
        initialBookmarks: [
          PdfReaderBookmark(page: 7, label: 'صفحة 7', createdAt: at),
        ],
      );
      expect(pdf.initialBookmarks.single.page, 7);
      final epub = EpubReaderScreen(
        filePath: '/tmp/book.epub',
        title: 'كتاب',
        initialBookmarks: [
          EpubReaderBookmark(
            location: 'v1:1:0',
            chapterIndex: 1,
            chapterTitle: 'الفصل الثاني',
            label: 'الفصل الثاني',
            createdAt: at,
          ),
        ],
      );
      expect(epub.initialBookmarks.single.location, 'v1:1:0');
    });
  });

  testWidgets(
    'EPUB restored bookmark lists, navigates, deletes, and stays deleted '
    'after reopening',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('midad_reader_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/book.epub');
      file.writeAsBytesSync(buildEpub(sampleEpubFiles()));

      // The host book record, synchronized exactly as readBook does it.
      final book = Book(title: 'كتاب الاختبار', format: 'digital');
      EpubReaderBookmark.upsertInBookBookmarks(
        book.bookmarks,
        EpubReaderBookmark(
          location: 'v1:1:0',
          chapterIndex: 1,
          chapterTitle: 'الفصل الثاني',
          label: 'الفصل الثاني',
          createdAt: DateTime.utc(2026, 12, 24),
        ),
      );

      Future<void> pumpReader(Book host) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: EpubReaderScreen(
              // A fresh key per open, like a fresh navigation route.
              key: UniqueKey(),
              filePath: file.path,
              title: host.title,
              initialBookmarks: EpubReaderBookmark.listFromBookBookmarks(
                host.bookmarks,
              ),
              onBookmark: (b) {
                EpubReaderBookmark.upsertInBookBookmarks(host.bookmarks, b);
              },
              onBookmarkDeleted: (b) {
                EpubReaderBookmark.removeFromBookBookmarks(host.bookmarks, b);
              },
            ),
          ),
        );
        for (var i = 0; i < 50; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
          if (find.textContaining('فقرة عربية أولى').evaluate().isNotEmpty ||
              find.textContaining('نص الفصل الثاني').evaluate().isNotEmpty) {
            break;
          }
        }
      }

      Future<void> openBookmarksSheet() async {
        await tester.tap(find.byTooltip('خيارات القراءة'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('العلامات المرجعية'));
        await tester.pumpAndSettle();
      }

      // Reopen the book from its persisted record: bookmark is listed.
      final reopened = Book.fromJson(
        jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
      );
      await pumpReader(reopened);
      expect(find.textContaining('فقرة عربية أولى'), findsWidgets);
      await openBookmarksSheet();
      expect(find.text('الفصل الثاني'), findsWidgets);

      // Tapping it navigates to the saved chapter.
      await tester.tap(find.text('الفصل الثاني').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('نص الفصل الثاني'), findsWidgets);

      // Delete it from the sheet; the host record loses it immediately.
      await openBookmarksSheet();
      await tester.tap(find.byTooltip('حذف العلامة المرجعية'));
      await tester.pumpAndSettle();
      expect(find.textContaining('لا توجد علامات مرجعية'), findsOneWidget);
      expect(reopened.bookmarks, isEmpty);
      // Close the sheet.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Close/reopen again from the persisted record: still deleted.
      final reopenedAgain = Book.fromJson(
        jsonDecode(jsonEncode(reopened.toJson())) as Map<String, dynamic>,
      );
      await tester.pumpWidget(const SizedBox());
      await pumpReader(reopenedAgain);
      await openBookmarksSheet();
      expect(find.textContaining('لا توجد علامات مرجعية'), findsOneWidget);
    },
  );

  testWidgets('PDF restored bookmark lists, deletes, and stays deleted after '
      'reopening', (tester) async {
    // The host book record, synchronized exactly as readBook does it.
    // The file itself is absent: PDFium page rendering/navigation needs
    // a device, but bookmark restore/list/delete must work regardless
    // and must not depend on the document loading.
    final book = Book(title: 'كتاب PDF', format: 'digital');
    PdfReaderBookmark.upsertInBookBookmarks(
      book.bookmarks,
      PdfReaderBookmark(
        page: 7,
        label: 'صفحة 7',
        createdAt: DateTime.utc(2026, 12, 24),
      ),
    );

    Future<void> pumpReader(Book host) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: PdfReaderScreen(
            key: UniqueKey(),
            filePath: '/nonexistent/book.pdf',
            title: host.title,
            initialBookmarks: PdfReaderBookmark.listFromBookBookmarks(
              host.bookmarks,
            ),
            onBookmark: (b) {
              PdfReaderBookmark.upsertInBookBookmarks(host.bookmarks, b);
            },
            onBookmarkDeleted: (b) {
              PdfReaderBookmark.removeFromBookBookmarks(host.bookmarks, b);
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    // The loading indicator never settles, so pump fixed frames instead
    // of pumpAndSettle.
    Future<void> pumpFrames() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openBookmarksSheet() async {
      await tester.tap(find.byTooltip('خيارات القراءة'));
      await pumpFrames();
      await tester.tap(find.text('العلامات المرجعية'));
      await pumpFrames();
    }

    final reopened = Book.fromJson(
      jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
    );
    await pumpReader(reopened);
    await openBookmarksSheet();
    expect(find.text('صفحة 7'), findsWidgets);
    expect(find.text('الصفحة 7'), findsOneWidget);

    await tester.tap(find.byTooltip('حذف العلامة المرجعية'));
    await pumpFrames();
    expect(find.textContaining('لا توجد علامات مرجعية'), findsOneWidget);
    expect(reopened.bookmarks, isEmpty);
    await tester.tapAt(const Offset(20, 20));
    await pumpFrames();

    final reopenedAgain = Book.fromJson(
      jsonDecode(jsonEncode(reopened.toJson())) as Map<String, dynamic>,
    );
    await tester.pumpWidget(const SizedBox());
    await pumpReader(reopenedAgain);
    await openBookmarksSheet();
    expect(find.textContaining('لا توجد علامات مرجعية'), findsOneWidget);
  });
}
