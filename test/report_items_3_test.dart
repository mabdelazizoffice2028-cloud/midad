import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/data/platform/reminder_service.dart';
import 'package:midad/core/strings/app_strings.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/reliability/editor_draft_file.dart';
import 'package:midad/data/reliability/version_history_service.dart';
import 'package:midad/data/repositories/midad_store.dart';
import 'package:midad/features/reading/reading_screen.dart';
import 'package:midad/features/reading/session_clock.dart';
import 'package:midad/features/writing/writing_screen.dart';

EditorDraft _draft(String body, {String recordId = 'w1'}) => EditorDraft(
  recordId: recordId,
  title: 'عنوان',
  body: body,
  category: 'أدب',
  tags: const ['وسم'],
  status: 'draft',
  baseSha256: 'abc',
  baseLength: 3,
  sessionId: 's1',
  at: DateTime.utc(2026, 12, 24, 10),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('3-1 editor draft file', () {
    late Directory dir;
    late EditorDraftFileStore drafts;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('midad_drafts_test');
      drafts = EditorDraftFileStore(directoryProvider: () async => dir);
    });
    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('write/read/delete round-trip, only this record', () async {
      await drafts.write(_draft('نص المسودة'));
      final read = await drafts.read('w1');
      expect(read?.body, 'نص المسودة');
      expect(read?.category, 'أدب');
      expect(read?.baseSha256, 'abc');
      expect(await drafts.read('other'), isNull);
      await drafts.delete('w1');
      expect(await drafts.read('w1'), isNull);
    });

    test('queued writes land in order; newest wins', () async {
      final first = drafts.write(_draft('أول'));
      final second = drafts.write(_draft('ثانٍ'));
      await Future.wait([first, second]);
      expect((await drafts.read('w1'))?.body, 'ثانٍ');
    });

    test('corrupt main file falls back to temp copy', () async {
      await drafts.write(_draft('سليم'));
      final main = File('${dir.path}/w1.json');
      final good = await main.readAsString();
      await File('${main.path}.tmp').writeAsString(good);
      await main.writeAsString('{corrupt');
      expect((await drafts.read('w1'))?.body, 'سليم');
    });

    test('draft for another record is never returned', () async {
      await drafts.write(_draft('نص', recordId: 'w2'));
      // Simulate a misplaced file: w2 content under w1's name.
      await File('${dir.path}/w2.json').copy('${dir.path}/w1.json');
      expect(await drafts.read('w1'), isNull);
    });
  });

  group('3-1 editor widget: typing does not rewrite the library', () {
    testWidgets('keystrokes only debounce draft + canonical save', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('midad_editor_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = MidadStore(useChannel: false);
      await store.load();
      final entry = WritingEntry(id: 'w-edit', title: 'عنوان', body: 'بداية');
      store.writings.add(entry);
      final writesBefore = store.persistedWriteCount;

      await tester.pumpWidget(
        MaterialApp(
          home: WritingEditorPage(
            store: store,
            existing: entry,
            draftStore: EditorDraftFileStore(
              directoryProvider: () async => dir,
            ),
            draftDebounce: const Duration(milliseconds: 100),
            canonicalDebounce: const Duration(milliseconds: 400),
            snapshotInterval: const Duration(minutes: 10),
          ),
        ),
      );
      await tester.pump();

      // Draft-file IO starts in the fake-async zone; alternate real
      // waiting with fake-zone pumps so chained futures complete.
      Future<void> settleIo() async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
      }

      final bodyField = find.byType(TextField).at(1);
      for (var i = 0; i < 20; i++) {
        await tester.enterText(bodyField, 'بداية${'ح' * i}');
        await tester.pump(const Duration(milliseconds: 10));
      }
      // No whole-library write and no in-library checkpoint per
      // keystroke (the old behaviour wrote both every character).
      expect(store.persistedWriteCount, writesBefore);
      expect(store.draftCheckpoints, isEmpty);
      expect(store.contentVersions, isEmpty);

      // Draft file lands after its debounce, still without touching
      // the library document.
      await tester.pump(const Duration(milliseconds: 150));
      await settleIo();
      expect(File('${dir.path}/w-edit.json').existsSync(), isTrue);
      expect(store.persistedWriteCount, writesBefore);

      // Canonical save after the longer debounce: at most the
      // snapshot + autosave pair, coalesced by the store writer.
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo();
      await tester.pump();
      expect(store.persistedWriteCount, lessThanOrEqualTo(writesBefore + 2));
      expect(entry.body, startsWith('بداية'));
      expect(
        store.contentVersions.where((v) => v['recordId'] == 'w-edit').length,
        1,
      );

      // More typing inside the snapshot interval: canonical save
      // happens, but no new version snapshot is created.
      await tester.enterText(bodyField, 'نص أحدث');
      await tester.pump(const Duration(milliseconds: 600));
      await settleIo();
      await tester.pump();
      expect(
        store.contentVersions.where((v) => v['recordId'] == 'w-edit').length,
        1,
      );

      // Leaving the editor takes the exit snapshot.
      await tester.enterText(bodyField, 'نص أخير');
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await settleIo();
      expect(
        store.contentVersions.where((v) => v['recordId'] == 'w-edit').length,
        2,
      );
    });
  });

  group('version-history snapshot cadence', () {
    test('default interval merges autosaves within 5 minutes', () {
      var now = DateTime.utc(2026, 12, 24, 10);
      final service = VersionHistoryService(now: () => now);
      service.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'a',
      );
      now = now.add(const Duration(minutes: 4));
      service.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'b',
      );
      expect(service.countFor('w1'), 1);
      expect(service.latestFor('w1')?.body, 'b');
      now = now.add(const Duration(minutes: 6));
      service.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'c',
      );
      expect(service.countFor('w1'), 2);
    });
  });

  group('3-2 reading session clock', () {
    test('screen-off/background time counts; manual pause does not', () {
      var now = DateTime(2026, 12, 24, 10);
      final clock = ReadingSessionClock(now: () => now)..start();
      now = now.add(const Duration(minutes: 30)); // screen off, reading
      expect(clock.elapsed, const Duration(minutes: 30));
      clock.pause();
      now = now.add(const Duration(minutes: 10)); // manual pause
      expect(clock.elapsed, const Duration(minutes: 30));
      clock.resume();
      now = now.add(const Duration(minutes: 5));
      expect(clock.elapsed, const Duration(minutes: 35));
    });

    test('state survives JSON round-trip (process kill)', () {
      var now = DateTime(2026, 12, 24, 10);
      final clock = ReadingSessionClock(now: () => now)..start();
      now = now.add(const Duration(minutes: 12));
      clock.pause();
      clock.resume();
      final restored = ReadingSessionClock.fromJson(
        clock.toJson(),
        now: () => now,
      );
      now = now.add(const Duration(minutes: 20)); // app dead, still reading
      expect(restored.running, isTrue);
      expect(restored.elapsed, const Duration(minutes: 32));
    });

    test('active session persists and clears via its own key', () async {
      final storage = <String, String>{};
      const channel = MethodChannel('test/session_prefs');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = Map<String, dynamic>.from(call.arguments as Map);
            if (call.method == 'get') return storage[args['key']];
            if (call.method == 'set') {
              storage[args['key'] as String] = args['value'] as String;
              return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final sessions = ActiveSessionStore(channel: channel);
      final clock = ReadingSessionClock()..start();
      await sessions.save(
        ActiveReadingSession(
          bookId: 'b1',
          bookTitle: 'كتاب',
          startAt: DateTime(2026, 12, 24, 9),
          startPage: 40,
          clock: clock,
        ),
      );
      final loaded = await sessions.load();
      expect(loaded?.bookId, 'b1');
      expect(loaded?.startPage, 40);
      expect(loaded?.clock.running, isTrue);
      await sessions.clear();
      expect(await sessions.load(), isNull);
    });
  });

  group('3-2/3-3 session runner widget', () {
    late Map<String, String> storage;
    late ActiveSessionStore sessions;
    late MidadStore store;
    late Book book;

    setUp(() async {
      storage = {};
      const channel = MethodChannel('test/runner_prefs');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = Map<String, dynamic>.from(call.arguments as Map);
            if (call.method == 'get') return storage[args['key']];
            if (call.method == 'set') {
              storage[args['key'] as String] = args['value'] as String;
              return true;
            }
            return null;
          });
      sessions = ActiveSessionStore(channel: channel);
      store = MidadStore(useChannel: false);
      await store.load();
      book = Book(title: 'كتاب ورقي', pages: 300, currentPage: 10);
      store.books.add(book);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('test/runner_prefs'),
            null,
          );
    });

    Future<void> openRunner(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SessionRunnerPage(
                      store: store,
                      book: book,
                      sessionStore: sessions,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('backgrounding does not pause the session', (tester) async {
      await openRunner(tester);
      expect(find.text(AppStrings.sessionRunning), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text(AppStrings.sessionRunning), findsOneWidget);
      // Persisted for kill-recovery while it runs.
      final raw = storage[ActiveSessionStore.storageKey];
      expect(raw, isNotNull);
      expect(jsonDecode(raw!)['bookId'], book.id);
    });

    testWidgets('back asks «تحفظ الجلسة؟» and discard clears it', (
      tester,
    ) async {
      await openRunner(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('تحفظ الجلسة؟'), findsOneWidget);
      await tester.tap(find.text('تجاهل الجلسة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('open'), findsOneWidget);
      expect(storage[ActiveSessionStore.storageKey], '');
      expect(store.sessions, isEmpty);
    });

    testWidgets('back then cancel keeps the session running', (tester) async {
      await openRunner(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(AppStrings.sessionRunning), findsOneWidget);
    });
  });

  group('3-6/3-7 notifications Dart side', () {
    test('quote reminder prepares 14 days, generic fallback body', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.quotes.addAll([
        Quote(id: 'q1', text: 'اقتباس أول'),
        Quote(id: 'q2', text: 'اقتباس ثانٍ'),
        Quote(id: 'q3', text: 'اقتباس ثالث'),
      ]);
      store.prefs
        ..notificationsEnabled = true
        ..notifQuote = true
        ..notifPrivateContent = true;
      final items = ReminderService.buildItems(
        store,
        today: DateTime(2026, 12, 24),
      );
      final quote = items.singleWhere((i) => i['id'] == 3);
      expect(quote['body'], AppStrings.notifQuoteBody);
      final byDate = quote['quotesByDate'] as Map<String, String>;
      expect(byDate.length, ReminderService.quoteHorizonDays);
      expect(byDate.keys.first, '2026-12-24');
      expect(byDate.keys.last, '2027-01-06');
      // Each day carries that day's quote, not today's frozen one.
      expect(
        byDate['2026-12-25'],
        '«${store.quoteOfDay(DateTime(2026, 12, 25))!.text}»',
      );
      expect(byDate.values.toSet().length, greaterThan(1));
    });

    test('no private quote text when private content is off', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.quotes.add(Quote(id: 'q1', text: 'سرّي'));
      store.prefs
        ..notificationsEnabled = true
        ..notifQuote = true
        ..notifPrivateContent = false;
      final quote = ReminderService.buildItems(store)
          .singleWhere((i) => i['id'] == 3);
      expect(quote.containsKey('quotesByDate'), isFalse);
      expect(quote['body'], AppStrings.notifQuoteBody);
    });

    test('permission APIs return the real channel answer', () async {
      const channel = MethodChannel('midad/reminders');
      final answers = <String, bool>{
        'requestPermission': false,
        'hasPermission': false,
        'openNotificationSettings': true,
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            return answers[call.method];
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      expect(await ReminderService.requestPermission(), isFalse);
      expect(await ReminderService.hasPermission(), isFalse);
      expect(await ReminderService.openNotificationSettings(), isTrue);
      answers['requestPermission'] = true;
      expect(await ReminderService.requestPermission(), isTrue);
    });
  });
}
