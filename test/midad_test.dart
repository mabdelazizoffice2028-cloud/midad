import 'package:flutter_test/flutter_test.dart';
import 'package:midad/app.dart';
import 'package:midad/core/config/app_config.dart';
import 'package:midad/data/catalog/sunnah_books.dart';
import 'package:midad/data/catalog/world_authors.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/core/utils/format.dart';
import 'package:midad/data/repositories/midad_store.dart';

void main() {
  group('models', () {
    test('book progress and JSON round-trip', () {
      final book = Book(
        title: 'الأيام',
        author: 'طه حسين',
        pages: 200,
        currentPage: 50,
        status: BookStatus.reading,
      );
      expect(book.progress, 0.25);
      expect(book.progressPercent, 25);
      final restored = Book.fromJson(book.toJson());
      expect(restored.title, 'الأيام');
      expect(restored.status, BookStatus.reading);
      expect(restored.currentPage, 50);
    });

    test('finished book is always 100%', () {
      final book = Book(title: 'x', pages: 10, status: BookStatus.finished);
      expect(book.progress, 1);
    });
  });

  group('store', () {
    test('first launch seeds the pinned writing', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      expect(store.loaded, isTrue);
      expect(store.writings.length, 1);
      final pinned = store.writings.single;
      expect(pinned.pinned, isTrue);
      expect(pinned.title, 'نافذة من الكلمات');
      expect(pinned.body, contains('ملاذًا، لا ترفًا'));
    });

    test(
      'reading session advances the linked book and can finish it',
      () async {
        final store = MidadStore(useChannel: false);
        await store.load();
        final book = Book(
          title: 'العجوز والبحر',
          pages: 100,
          status: BookStatus.owned,
        );
        store.upsertBook(book);
        store.addSession(
          ReadingSession(
            bookId: book.id,
            bookTitle: book.title,
            minutes: 40,
            pagesRead: 30,
          ),
        );
        expect(book.currentPage, 30);
        expect(book.status, BookStatus.reading);
        store.addSession(
          ReadingSession(
            bookId: book.id,
            bookTitle: book.title,
            minutes: 60,
            pagesRead: 80,
          ),
        );
        expect(book.currentPage, 100);
        expect(book.status, BookStatus.finished);
        expect(store.totalMinutes, 100);
      },
    );

    test('export then import restores everything', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'هاملت', author: 'شكسبير'));
      store.upsertQuote(Quote(text: 'أكون أو لا أكون', author: 'شكسبير'));
      final backup = store.exportJson();
      expect(backup, contains(AppConfig.ownerName));

      final restored = MidadStore(useChannel: false);
      await restored.load();
      expect(restored.importJson(backup), isTrue);
      expect(restored.books.single.title, 'هاملت');
      expect(restored.quotes.single.author, 'شكسبير');
      expect(restored.writings.single.title, 'نافذة من الكلمات');
      expect(restored.importJson('not json'), isFalse);
    });

    test('pinned writings sort first', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertWriting(WritingEntry(title: 'جديد', body: 'نص'));
      expect(store.writingsOfKind(WritingKind.entry).first.pinned, isTrue);
    });
  });

  test('world literature catalogue is curated and complete', () {
    expect(worldAuthors.length, greaterThanOrEqualTo(18));
    for (final a in worldAuthors) {
      expect(a.name.trim(), isNotEmpty);
      expect(a.knownWork.trim(), isNotEmpty);
      expect(a.whyRead.trim(), isNotEmpty);
    }
  });

  test('sunnah catalogue covers salaf, classical and contemporary', () {
    expect(sunnahBooks.length, greaterThanOrEqualTo(95));
    for (final era in ['salaf', 'classical', 'contemporary']) {
      expect(
        sunnahBooks.where((b) => b.era == era).length,
        greaterThanOrEqualTo(10),
      );
    }
    for (final b in sunnahBooks) {
      expect(b.title.trim(), isNotEmpty);
      expect(b.author.trim(), isNotEmpty);
      expect(b.note.trim(), isNotEmpty);
    }
  });

  group('deep improvements', () {
    test('arabic search normalization and digits', () {
      expect(normalizeArabic('الإيمانُ'), 'الايمان');
      expect(matchesQuery('ايمان', ['كتاب الإيمان']), isTrue);
      expect(matchesQuery('طه حسين', ['الأيام', 'طه حسين']), isTrue);
      expect(parseArabicInt('١٢٣'), 123);
      expect(parseArabicInt('٤٥ صفحة'), 45);
    });

    test('invalid or empty backup never wipes data', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'الأيام'));
      expect(store.importJson('{}'), isFalse);
      expect(store.importJson('{"books": "nope"}'), isFalse);
      expect(store.books.length, 1);
      final backup = store.exportJson();
      expect(backup, contains('checksum'));
      expect(backup, contains('schemaVersion'));
      expect(store.previewBackup(backup)?['books'], 1);
      final tampered = backup.replaceFirst('الأيام', 'كتاب آخر');
      expect(store.importJson(tampered), isFalse);
      expect(store.books.single.title, 'الأيام');
    });

    test('deleting and editing a session rolls book pages back', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final book = Book(title: 'كتاب', pages: 100, status: BookStatus.owned);
      store.upsertBook(book);
      final session = ReadingSession(
        bookId: book.id,
        bookTitle: book.title,
        minutes: 20,
        pagesRead: 40,
      );
      store.addSession(session);
      expect(book.currentPage, 40);
      store.updateSession(
        ReadingSession(
          id: session.id,
          bookId: book.id,
          bookTitle: book.title,
          minutes: 20,
          pagesRead: 10,
        ),
      );
      expect(book.currentPage, 10);
      store.deleteSession(session.id);
      expect(book.currentPage, 0);
      store.undoDeleteSession();
      expect(book.currentPage, 10);
    });

    test('catalogue add is duplicate-safe and undo delete works', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      expect(
        store.addCatalogBook(Book(title: 'صحيح البخاري', author: 'البخاري')),
        isTrue,
      );
      expect(
        store.addCatalogBook(Book(title: 'صحيح البخاري', author: 'البخاري')),
        isFalse,
      );
      expect(store.books.length, 1);
      store.deleteBook(store.books.single.id);
      expect(store.books, isEmpty);
      store.undoDeleteBook();
      expect(store.books.length, 1);
    });

    test('streak, goals and preferences round-trip', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final now = DateTime.now();
      for (var i = 0; i < 3; i++) {
        store.addSession(
          ReadingSession(
            bookTitle: 'كتاب',
            date: now.subtract(Duration(days: i)),
            minutes: 25,
            pagesRead: 10,
          ),
        );
      }
      expect(store.readingStreak, 3);
      expect(store.todayGoalProgress, 1);
      store.updatePrefs((p) {
        p.theme = 'dark';
        p.dailyGoalMinutes = 45;
        p.nextPlan = 'أقرأ الفصل الثالث';
      });
      final restored = MidadStore(useChannel: false);
      await restored.load();
      expect(restored.importJson(store.exportJson()), isTrue);
      expect(restored.prefs.theme, 'dark');
      expect(restored.prefs.dailyGoalMinutes, 45);
      expect(restored.prefs.nextPlan, 'أقرأ الفصل الثالث');
    });

    test('extended book fields survive JSON', () {
      final book = Book(
        title: 'الأيام',
        category: 'سيرة',
        format: 'digital',
        rating: 4.5,
        favorite: true,
        isbn: '123',
        publisher: 'دار المعارف',
        year: 1929,
      );
      final restored = Book.fromJson(book.toJson());
      expect(restored.category, 'سيرة');
      expect(restored.rating, 4.5);
      expect(restored.favorite, isTrue);
      expect(restored.year, 1929);
    });

    test('spark converts to entry and word count works', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final spark = WritingEntry(
        title: 'فكرة',
        body: 'واحد اثنان ثلاثة',
        kind: WritingKind.spark,
      );
      store.upsertWriting(spark);
      expect(spark.wordCount, 3);
      store.convertSparkToEntry(spark);
      expect(spark.kind, WritingKind.entry);
    });
  });

  testWidgets('app shows home with owner greeting and desk section', (
    tester,
  ) async {
    final store = MidadStore(useChannel: false);
    await tester.pumpWidget(MidadApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('مداد'), findsWidgets);
    expect(find.textContaining('أهلًا مصطفى'), findsOneWidget);
    expect(find.text('رحلتي مع القراءة'), findsOneWidget);
    expect(find.textContaining(AppConfig.ownerName), findsWidgets);
    // Navigate to the library via bottom navigation.
    await tester.tap(find.text('مكتبتي').last);
    await tester.pumpAndSettle();
    expect(find.text('كتاب جديد'), findsOneWidget);
  });
}