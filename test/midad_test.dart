import 'package:flutter_test/flutter_test.dart';
import 'package:midad/app.dart';
import 'package:midad/core/config/app_config.dart';
import 'package:midad/data/catalog/sunnah_books.dart';
import 'package:midad/data/catalog/world_authors.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/core/utils/format.dart';
import 'package:midad/data/repositories/midad_store.dart';
import 'package:midad/data/security/backup_crypto.dart';

void main() {
  group('models', () {
    test('book progress and JSON round-trip', () {
      final book = Book(
        title: 'الأيام',
        author: 'طه حسين',
        pages: 200,
        currentPage: 50,
        readingStatus: ReadingStatus.reading,
      );
      expect(book.progress, 0.25);
      expect(book.progressPercent, 25);
      final restored = Book.fromJson(book.toJson());
      expect(restored.title, 'الأيام');
      expect(restored.readingStatus, ReadingStatus.reading);
      expect(restored.currentPage, 50);
    });

    test('finished book is always 100%', () {
      final book = Book(
        title: 'x',
        pages: 10,
        readingStatus: ReadingStatus.finished,
      );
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
          ownership: OwnershipStatus.owned,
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
        expect(book.readingStatus, ReadingStatus.reading);
        store.addSession(
          ReadingSession(
            bookId: book.id,
            bookTitle: book.title,
            minutes: 60,
            pagesRead: 80,
          ),
        );
        expect(book.currentPage, 100);
        expect(book.readingStatus, ReadingStatus.finished);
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
      final book = Book(
        title: 'كتاب',
        pages: 100,
        ownership: OwnershipStatus.owned,
      );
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
    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مصطفى'), findsWidgets);
    expect(find.textContaining(AppConfig.ownerName), findsWidgets);
    expect(find.text('أنت تقرأ الآن'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('اقتباس اليوم'), 200);
    expect(find.text('اقتباس اليوم'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('فكرة عابرة'), 200);
    expect(find.text('فكرة عابرة'), findsWidgets);
    // Navigate to the library via bottom navigation.
    await tester.tap(find.text('مكتبتي').last);
    await tester.pumpAndSettle();
    expect(find.text('كتاب جديد'), findsWidgets);
  });

  group('BRD schema 3', () {
    test(
      'migration: legacy status splits, sepia to light, spark to idea',
      () async {
        final store = MidadStore(useChannel: false);
        await store.load();
        const legacy =
            '{"schemaVersion":2,"books":['
            '{"id":"b1","title":"أ","status":"wishlist"},'
            '{"id":"b2","title":"ب","status":"reading","pages":10,"currentPage":3},'
            '{"id":"b3","title":"ج","status":"finished","pages":5}],'
            '"sessions":[],"quotes":[],'
            '"writings":[{"id":"w1","title":"ومضة","body":"فكرة قديمة","kind":"spark"}],'
            '"salonDrafts":[],"prefs":{"theme":"sepia","fontScale":1.2}}';
        expect(store.importJson(legacy), isTrue);
        expect(store.books[0].ownership, OwnershipStatus.wishlist);
        expect(store.books[0].readingStatus, ReadingStatus.notStarted);
        expect(store.books[1].ownership, OwnershipStatus.owned);
        expect(store.books[1].readingStatus, ReadingStatus.reading);
        expect(store.books[2].readingStatus, ReadingStatus.finished);
        expect(store.prefs.theme, 'light');
        expect(store.ideas.single.text, contains('فكرة قديمة'));
        expect(store.writings, isEmpty);
      },
    );

    test('ownership and reading status are independent', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final borrowed = Book(
        title: 'مستعار',
        ownership: OwnershipStatus.borrowed,
        readingStatus: ReadingStatus.reading,
        pages: 50,
      );
      final ownedUnread = Book(
        title: 'عندي ولم أبدأ',
        ownership: OwnershipStatus.owned,
        readingStatus: ReadingStatus.notStarted,
      );
      store.upsertBook(borrowed);
      store.upsertBook(ownedUnread);
      final restored = MidadStore(useChannel: false);
      await restored.load();
      expect(restored.importJson(store.exportJson()), isTrue);
      final b = restored.books.firstWhere((e) => e.title == 'مستعار');
      expect(b.ownership, OwnershipStatus.borrowed);
      expect(b.readingStatus, ReadingStatus.reading);
      // Wishlist book can be marked reading without becoming owned.
      final wish = Book(
        title: 'أمنية',
        ownership: OwnershipStatus.wishlist,
        readingStatus: ReadingStatus.reading,
      );
      store.upsertBook(wish);
      expect(wish.ownership, OwnershipStatus.wishlist);
    });

    test('quote of day is stable within the calendar day', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      for (var i = 0; i < 5; i++) {
        store.upsertQuote(Quote(id: 'q$i', text: 'اقتباس $i'));
      }
      final day = DateTime(2026, 12, 20, 9);
      final sameDayLater = DateTime(2026, 12, 20, 23);
      expect(store.quoteOfDay(day)?.id, store.quoteOfDay(sameDayLater)?.id);
      expect(store.quoteOfDay(day), isNotNull);
    });

    test('recently deleted restore, book choices and 30-day expiry', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final book = Book(title: 'كتاب للحذف');
      store.upsertBook(book);
      store.upsertQuote(Quote(text: 'اقتباس مرتبط', bookId: book.id));
      store.upsertNote(BookNote(bookId: book.id, text: 'ملاحظة مرتبطة'));
      // Book only: related content retained.
      store.deleteBook(book.id);
      expect(store.books, isEmpty);
      expect(store.quotes.length, 1);
      expect(store.notes.length, 1);
      expect(store.deletedItems.length, 1);
      store.undoDeleteBook();
      expect(store.books.length, 1);
      // Book + related.
      store.deleteBook(book.id, includeRelated: true);
      expect(store.quotes, isEmpty);
      expect(store.notes, isEmpty);
      expect(store.deletedItems.length, 3);
      store.restoreAllDeleted();
      expect(store.books.length, 1);
      expect(store.quotes.length, 1);
      expect(store.notes.length, 1);
      // Expiry.
      store.deleteQuote(store.quotes.single.id);
      store.deletedItems.single.deletedAt = DateTime.now().subtract(
        const Duration(days: 31),
      );
      store.purgeExpiredDeleted();
      expect(store.deletedItems, isEmpty);
    });

    test('encrypted backup roundtrip and wrong password', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'سرّي'));
      final encrypted = store.exportEncrypted('كلمة-سر-قوية');
      expect(BackupCrypto.isEncrypted(encrypted), isTrue);
      expect(encrypted, isNot(contains('سرّي')));
      final restored = MidadStore(useChannel: false);
      await restored.load();
      expect(await restored.importEncrypted(encrypted, 'خاطئة'), isFalse);
      expect(restored.books, isEmpty);
      expect(await restored.importEncrypted(encrypted, 'كلمة-سر-قوية'), isTrue);
      expect(restored.books.single.title, 'سرّي');
    });

    test(
      'restore safety: invalid backup keeps data, safety copy kept',
      () async {
        final store = MidadStore(useChannel: false);
        await store.load();
        store.upsertBook(Book(title: 'الأصلي'));
        expect(await store.importJsonSafe('{"books":"nope"}'), isFalse);
        expect(store.books.single.title, 'الأصلي');
        final other = MidadStore(useChannel: false);
        await other.load();
        other.upsertBook(Book(title: 'المستعاد'));
        expect(await store.importJsonSafe(other.exportJson()), isTrue);
        expect(store.books.single.title, 'المستعاد');
        expect(store.lastSafetyBackup, contains('الأصلي'));
      },
    );

    test('global search normalization and filters', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'كتاب الإيمان', author: 'ابن تيمية'));
      store.upsertQuote(Quote(text: 'نور الهداية', author: 'قائل'));
      store.upsertWriting(WritingEntry(title: 'خواطر', body: 'عن الإيمان'));
      store.upsertIdea(QuickIdea(text: 'فكرة عن القراءة'));
      store.upsertSalonDraft(SalonSession(title: 'جلسة الإيمان'));
      final all = store.globalSearch('ايمان', 'all');
      expect(
        all.map((h) => h.type).toSet(),
        containsAll(['books', 'writing', 'salon']),
      );
      expect(store.globalSearch('ايمان', 'books').length, 1);
      expect(store.globalSearch('هدايه', 'quotes').length, 1);
      expect(store.globalSearch('قراءه', 'ideas').length, 1);
      expect(store.globalSearch('ايمان', 'ideas'), isEmpty);
    });

    test('desk stats do not double count', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final book = Book(
        title: 'كتاب',
        pages: 100,
        readingStatus: ReadingStatus.reading,
      );
      store.upsertBook(book);
      final session = ReadingSession(
        bookId: book.id,
        bookTitle: book.title,
        minutes: 30,
        pagesRead: 40,
      );
      store.addSession(session);
      expect(store.deskStats.pages, 40);
      expect(store.deskStats.minutes, 30);
      // Editing the session replaces, never adds.
      store.updateSession(
        ReadingSession(
          id: session.id,
          bookId: book.id,
          bookTitle: book.title,
          minutes: 30,
          pagesRead: 10,
        ),
      );
      expect(store.deskStats.pages, 10);
      expect(book.currentPage, 10);
      // Independent progress update does not change session statistics.
      store.setProgress(book, 55);
      expect(store.deskStats.pages, 10);
    });

    test('PIN hash verifies and never stores the PIN', () {
      final hashed = BackupCrypto.hashPin('1234');
      expect(hashed.hash, isNot(contains('1234')));
      expect(BackupCrypto.verifyPin('1234', hashed.hash, hashed.salt), isTrue);
      expect(BackupCrypto.verifyPin('9999', hashed.hash, hashed.salt), isFalse);
    });

    test('idea conversion preserves the original idea', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final idea = QuickIdea(text: 'بذرة قصة');
      store.upsertIdea(idea);
      final entry = store.convertIdeaToEntry(idea);
      expect(store.ideas.single.text, 'بذرة قصة');
      expect(idea.linkedWritingId, entry.id);
      expect(entry.sourceIdeaId, idea.id);
    });
  });
}
