// Reliability module tests (BRD §29.1–29.10, §31 traceability:
// WRITE-001, WRITE-002, DIAG-001, DIAG-002, SEARCH-001, SEARCH-002,
// BACKUP-001, PORT-001, PRIV-001).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/theme/app_theme.dart';
import 'package:midad/data/reliability/reliability.dart';
import 'package:midad/features/reliability/reliability_screens.dart';

DateTime t(int minute) =>
    DateTime.utc(2026, 12, 23, 12).add(Duration(minutes: minute));

void main() {
  group('ContentVersion (WRITE-002)', () {
    test('JSON round-trip keeps identity, reason and UTC time', () {
      final v = ContentVersion(
        id: 'v1',
        recordId: 'w1',
        recordKind: 'writing',
        title: 'عنوان',
        body: 'نص',
        createdAt: t(0),
        reason: ContentVersionReason.manualRestorePoint,
      );
      final back = ContentVersion.fromJson(v.toJson());
      expect(back, v);
      expect(back.createdAt.isUtc, isTrue);
    });

    test('corrupt entries decode to null instead of throwing', () {
      expect(ContentVersion.tryFromJson(null), isNull);
      expect(ContentVersion.tryFromJson({'id': 'x'}), isNull);
      expect(ContentVersion.tryFromJson('junk'), isNull);
    });

    test('line comparison counts added/removed/unchanged', () {
      final c = VersionComparison.compare('أ\nب\nج', 'أ\nج\nد');
      expect(c.identical, isFalse);
      expect(c.addedLines, 1);
      expect(c.removedLines, 1);
      expect(c.unchangedLines, 2);
      expect(VersionComparison.compare('أ', 'أ').identical, isTrue);
    });
  });

  group('VersionHistoryService bounded history (WRITE-002)', () {
    test('retention bound keeps only the newest N per record', () {
      final s = VersionHistoryService(
        maxVersionsPerRecord: 3,
        minCheckpointInterval: Duration.zero,
      );
      for (var i = 0; i < 6; i++) {
        s.recordCheckpoint(
          recordId: 'w1',
          recordKind: 'writing',
          title: 't',
          body: 'body $i',
          reason: ContentVersionReason.manualRestorePoint,
          at: t(i),
        );
      }
      expect(s.countFor('w1'), 3);
      expect(s.latestFor('w1')!.body, 'body 5');
      expect(s.versionsFor('w1').last.body, 'body 3');
    });

    test('identical consecutive checkpoint is de-duplicated', () {
      final s = VersionHistoryService(minCheckpointInterval: Duration.zero);
      final a = s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'نفس النص',
        at: t(0),
      );
      final b = s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'نفس النص',
        at: t(5),
      );
      expect(b.id, a.id);
      expect(s.countFor('w1'), 1);
    });

    test('rapid autosaves merge instead of growing per pause', () {
      final s = VersionHistoryService(
        minCheckpointInterval: const Duration(minutes: 5),
      );
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'أول',
        at: t(0),
      );
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'ثانٍ',
        at: t(1),
      );
      expect(s.countFor('w1'), 1);
      expect(s.latestFor('w1')!.body, 'ثانٍ');
      // A manual restore point is never merged away.
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'ثالث',
        reason: ContentVersionReason.manualRestorePoint,
        at: t(2),
      );
      expect(s.countFor('w1'), 2);
    });

    test('age retention never prunes the newest version', () {
      final s = VersionHistoryService(
        maxAge: const Duration(days: 1),
        minCheckpointInterval: Duration.zero,
      );
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'قديم',
        reason: ContentVersionReason.manualRestorePoint,
        at: t(0),
      );
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'أحدث لكنه قديم أيضًا',
        reason: ContentVersionReason.manualRestorePoint,
        at: t(60),
      );
      // Prune as of far future via a new checkpoint on another record
      // does not touch w1; loading from JSON re-applies bounds with
      // "now" far ahead and must still keep w1's newest.
      final loaded = VersionHistoryService.fromJson(
        s.toJson(),
        maxAge: const Duration(days: 1),
        now: () => t(60).add(const Duration(days: 30)),
      );
      expect(loaded.countFor('w1'), 1);
      expect(loaded.latestFor('w1')!.body, 'أحدث لكنه قديم أيضًا');
    });

    test('restore preserves the displaced current version', () {
      final s = VersionHistoryService(minCheckpointInterval: Duration.zero);
      final old = s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 'قديم',
        body: 'النص القديم',
        reason: ContentVersionReason.manualRestorePoint,
        at: t(0),
      );
      final result = s.restore(
        recordId: 'w1',
        versionId: old.id,
        currentTitle: 'حالي',
        currentBody: 'النص الحالي',
        at: t(10),
      );
      expect(result, isNotNull);
      expect(result!.restored.body, 'النص القديم');
      expect(result.restored.reason, ContentVersionReason.restored);
      expect(result.preservedCurrent, isNotNull);
      expect(result.preservedCurrent!.body, 'النص الحالي');
      expect(
        result.preservedCurrent!.reason,
        ContentVersionReason.preRestoreSnapshot,
      );
      // The preserved current content is still in history.
      expect(s.versionsFor('w1').map((v) => v.body), contains('النص الحالي'));
    });

    test('restore refuses a version of another record', () {
      final s = VersionHistoryService(minCheckpointInterval: Duration.zero);
      final other = s.recordCheckpoint(
        recordId: 'w2',
        recordKind: 'writing',
        title: 't',
        body: 'b',
        at: t(0),
      );
      expect(
        s.restore(
          recordId: 'w1',
          versionId: other.id,
          currentTitle: 't',
          currentBody: 'b',
        ),
        isNull,
      );
    });

    test('clearing history removes versions, count reported', () {
      final s = VersionHistoryService(minCheckpointInterval: Duration.zero);
      s.recordCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'a',
        at: t(0),
      );
      expect(s.clearHistory('w1'), 1);
      expect(s.countFor('w1'), 0);
      expect(s.storageBytes, 0);
    });

    test('JSON round-trip skips corrupt entries and re-bounds', () {
      final s = VersionHistoryService(
        maxVersionsPerRecord: 2,
        minCheckpointInterval: Duration.zero,
      );
      for (var i = 0; i < 3; i++) {
        s.recordCheckpoint(
          recordId: 'w1',
          recordKind: 'writing',
          title: 't',
          body: 'b$i',
          reason: ContentVersionReason.manualRestorePoint,
          at: t(i),
        );
      }
      final json = s.toJson();
      (json['versions'] as List).add({'broken': true});
      final loaded = VersionHistoryService.fromJson(
        json,
        maxVersionsPerRecord: 2,
      );
      expect(loaded.countFor('w1'), 2);
      expect(loaded.latestFor('w1')!.body, 'b2');
    });
  });

  group('DraftCheckpointService (WRITE-001)', () {
    late Map<String, String> store;
    late DraftCheckpointService service;

    setUp(() {
      store = {};
      service = DraftCheckpointService(
        read: (k) async => store[k],
        write: (k, v) async => store[k] = v,
        delete: (k) async => store.remove(k),
      );
    });

    test('checkpoint survives and is offered only when newer', () async {
      final result = await service.saveCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 'عنوان',
        body: 'مسودة لم تُحفظ بعد',
        baseSavedAt: t(0),
        at: t(5),
      );
      expect(result.ok, isTrue);
      expect(service.state, SaveState.saved);
      final draft = await service.recoverableDraft('w1', lastSavedAt: t(0));
      expect(draft, isNotNull);
      expect(draft!.body, 'مسودة لم تُحفظ بعد');
      // Not offered once a later confirmed save exists.
      expect(await service.recoverableDraft('w1', lastSavedAt: t(9)), isNull);
      // Never applied to another entry.
      expect(await service.loadCheckpoint('w2'), isNull);
    });

    test(
      'failed write keeps last known-good draft and reports failure',
      () async {
        await service.saveCheckpoint(
          recordId: 'w1',
          recordKind: 'writing',
          title: 't',
          body: 'الجيدة',
          at: t(0),
        );
        var failWrites = true;
        final flaky = DraftCheckpointService(
          read: (k) async => store[k],
          write: (k, v) async {
            if (failWrites) throw StateError('disk full');
            store[k] = v;
          },
          delete: (k) async => store.remove(k),
        );
        final failed = await flaky.saveCheckpoint(
          recordId: 'w1',
          recordKind: 'writing',
          title: 't',
          body: 'لن تصل',
          at: t(1),
        );
        expect(failed.ok, isFalse);
        expect(failed.state, SaveState.failed);
        expect(failed.errorCode, 'draft_write_failed');
        expect(flaky.state, SaveState.failed);
        final kept = await flaky.loadCheckpoint('w1');
        expect(kept!.body, 'الجيدة');
        // Retry path works once storage recovers.
        failWrites = false;
        final retried = await flaky.saveCheckpoint(
          recordId: 'w1',
          recordKind: 'writing',
          title: 't',
          body: 'وصلت الآن',
          at: t(2),
        );
        expect(retried.ok, isTrue);
        expect((await flaky.loadCheckpoint('w1'))!.body, 'وصلت الآن');
      },
    );

    test('corrupt main copy falls back to the temp copy', () async {
      await service.saveCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'قابلة للاسترداد',
        at: t(0),
      );
      // Simulate an interrupted write: temp present, main corrupt.
      final mainKey = store.keys.firstWhere((k) => !k.endsWith('.tmp'));
      store['$mainKey.tmp'] = store[mainKey]!;
      store[mainKey] = '{corrupt';
      final draft = await service.loadCheckpoint('w1');
      expect(draft!.body, 'قابلة للاسترداد');
    });

    test('clear removes main and temp copies', () async {
      await service.saveCheckpoint(
        recordId: 'w1',
        recordKind: 'writing',
        title: 't',
        body: 'b',
        at: t(0),
      );
      await service.clearCheckpoint('w1');
      expect(store, isEmpty);
      expect(await service.loadCheckpoint('w1'), isNull);
    });
  });

  group('DiagnosticLog privacy and bounds (DIAG-001/002, PRIV-001)', () {
    test('user content and secrets never enter the log or export', () {
      final log = DiagnosticLog(appVersion: '1.1.0');
      log.record(
        'backup_restore_failed',
        severity: DiagnosticSeverity.error,
        operationId: 'op1',
        operationState: OperationState.failed,
        context: {
          'recordCount': 42,
          'schemaVersion': 3,
          'body': 'نصي الخاص الذي لا يجب أن يظهر',
          'password': 'hunter2',
          'pinCode': '1234',
          'note': 'ملاحظة سرية',
          'freeText': 'some long free text value',
          'mode': 'staged',
        },
        at: t(0),
      );
      final event = log.events.single;
      expect(event.context['recordCount'], 42);
      expect(event.context['mode'], 'staged');
      expect(event.context.containsKey('body'), isFalse);
      expect(event.context.containsKey('password'), isFalse);
      expect(event.context.containsKey('pinCode'), isFalse);
      final exported = log.exportText(generatedAt: t(1));
      expect(exported, contains('backup_restore_failed'));
      expect(exported, isNot(contains('نصي الخاص')));
      expect(exported, isNot(contains('hunter2')));
      expect(exported, isNot(contains('1234')));
      expect(exported, contains('No writing text'));
    });

    test('invalid codes normalize to unknown', () {
      final log = DiagnosticLog();
      log.record('نص حر ليس رمزًا!', at: t(0));
      expect(log.events.single.code, 'unknown');
    });

    test('log is bounded, newest events win', () {
      final log = DiagnosticLog(maxEvents: 3);
      for (var i = 0; i < 5; i++) {
        log.record('event_$i', at: t(i));
      }
      expect(log.length, 3);
      expect(log.events.first.code, 'event_2');
      expect(log.newestFirst.first.code, 'event_4');
    });

    test('incomplete operations are detected and marked on restart', () {
      final log = DiagnosticLog();
      log.record(
        'backup_started',
        operationId: 'op-done',
        operationState: OperationState.running,
        at: t(0),
      );
      log.record(
        'backup_completed',
        operationId: 'op-done',
        operationState: OperationState.completed,
        at: t(1),
      );
      log.record(
        'import_started',
        operationId: 'op-stuck',
        operationState: OperationState.running,
        at: t(2),
      );
      expect(log.incompleteOperationIds(), ['op-stuck']);
      final marked = log.markRecoverableInterruptions();
      expect(marked, ['op-stuck']);
      expect(
        log.latestOperationStates()['op-stuck'],
        OperationState.recoverableInterruption,
      );
      // Still flagged for reconciliation, never reported as success.
      expect(log.incompleteOperationIds(), ['op-stuck']);
    });

    test('stored log re-sanitizes on load', () {
      final loaded = DiagnosticLog.fromJson({
        'events': [
          {
            'id': 'd1',
            'code': 'migration_failed',
            'timestamp': t(0).toIso8601String(),
            'severity': 'error',
            'context': {'body': 'سر', 'count': 2},
          },
          {'broken': true},
        ],
      });
      expect(loaded.length, 1);
      expect(loaded.events.single.context, {'count': 2});
    });
  });

  group('ArabicSearchIndex (SEARCH-001/002)', () {
    late ArabicSearchIndex index;

    setUp(() {
      index = ArabicSearchIndex()
        ..rebuild([
          SearchDocument(
            id: 'b1',
            kind: 'books',
            title: 'الأيّام',
            author: 'طه حسين',
            body: 'سيرة ذاتية',
            updatedAt: t(0),
          ),
          SearchDocument(
            id: 'w1',
            kind: 'writing',
            title: 'خواطر المساء',
            body: 'كتبت عن الإيمان واليقين في ليلة هادئة',
            updatedAt: t(10),
          ),
          SearchDocument(
            id: 'w2',
            kind: 'writing',
            title: 'الإيمان',
            body: 'نص قصير',
            updatedAt: t(5),
          ),
          SearchDocument(
            id: 'q1',
            kind: 'quotes',
            title: 'اقتباس',
            body: 'العلمُ نورٌ والجهلُ ظلام',
            updatedAt: t(1),
          ),
        ]);
    });

    test('normalization unifies alef, ya, ta marbuta, tatweel, digits', () {
      expect(ArabicSearchIndex.normalize('الإيمــان'), 'الايمان');
      expect(ArabicSearchIndex.normalize('مدرسة'), 'مدرسه');
      expect(ArabicSearchIndex.normalize('فتى'), 'فتي');
      expect(ArabicSearchIndex.normalize('عام ١٩٥٠'), 'عام 1950');
      expect(ArabicSearchIndex.normalize('العِلمُ'), 'العلم');
    });

    test('variant spelling finds the record, original text untouched', () {
      final hits = index.search('الايام');
      expect(hits.map((h) => h.document.id), contains('b1'));
      expect(hits.first.document.title, 'الأيّام');
    });

    test('body text is searchable, not only titles', () {
      final hits = index.search('اليقين');
      expect(hits.single.document.id, 'w1');
      expect(hits.single.matchedFields, contains('body'));
    });

    test('diacritic-insensitive matching', () {
      expect(index.search('العلم نور').single.document.id, 'q1');
    });

    test('title match outranks body match', () {
      final hits = index.search('الايمان');
      expect(hits.first.document.id, 'w2');
      expect(hits.map((h) => h.document.id), contains('w1'));
    });

    test('all query terms must match (AND semantics)', () {
      expect(index.search('الايمان اليقين').single.document.id, 'w1');
      expect(index.search('الايمان غيرموجود'), isEmpty);
    });

    test('edit and delete update results incrementally', () {
      index.upsert(
        const SearchDocument(
          id: 'w1',
          kind: 'writing',
          title: 'خواطر المساء',
          body: 'نص جديد تمامًا عن البحر',
        ),
      );
      expect(index.search('اليقين'), isEmpty);
      expect(index.search('البحر').single.document.id, 'w1');
      index.remove('w1');
      expect(index.search('البحر'), isEmpty);
      expect(index.size, 3);
    });

    test('deleted and private documents are excluded by default', () {
      index.upsert(
        const SearchDocument(
          id: 'd1',
          kind: 'writing',
          title: 'محذوف عن البحر',
          isDeleted: true,
        ),
      );
      index.upsert(
        const SearchDocument(
          id: 'p1',
          kind: 'writing',
          title: 'خاص عن البحر',
          isPrivate: true,
        ),
      );
      expect(index.search('البحر'), isEmpty);
      expect(
        index.search('البحر', includePrivate: true).single.document.id,
        'p1',
      );
    });

    test('rebuild collapses duplicates and restores consistency', () {
      index.rebuild([
        const SearchDocument(id: 'x', kind: 'writing', title: 'البحر'),
        const SearchDocument(id: 'x', kind: 'writing', title: 'البحر'),
      ]);
      expect(index.size, 1);
      expect(index.search('البحر').length, 1);
    });

    test('kind filter and limit apply', () {
      expect(index.search('الايمان', kinds: {'books'}), isEmpty);
      expect(index.search('الايمان', limit: 1).length, 1);
      expect(index.search(''), isEmpty);
    });
  });

  group('BackupManifest compatibility (BACKUP-001, PORT-001)', () {
    BackupManifest manifest({
      int formatVersion = BackupManifest.currentFormatVersion,
      int schemaVersion = 3,
      String formatId = BackupManifest.midadFormatId,
    }) => BackupManifest(
      formatId: formatId,
      formatVersion: formatVersion,
      schemaVersion: schemaVersion,
      appVersion: '1.1.0',
      createdAt: t(0),
      recordCounts: const {'books': 2, 'writings': 5},
      includesVersionHistory: true,
      checksums: const {'payload': 'abc123'},
    );

    test('current format is compatible and counts add up', () {
      final m = manifest();
      expect(m.totalRecords, 7);
      final r = m.checkCompatibility(supportedSchemaVersion: 3);
      expect(r.status, BackupCompatibility.compatible);
      expect(r.canRestore, isTrue);
    });

    test('older supported format yields a migration path', () {
      final r = manifest(formatVersion: 1)
          .checkCompatibility(supportedFormatVersion: 3, minFormatVersion: 1);
      expect(r.status, BackupCompatibility.migratable);
      expect(r.migrationPath, [2, 3]);
      expect(r.canRestore, isTrue);
    });

    test('newer backup is rejected safely, never partially restored', () {
      final r = manifest(formatVersion: 99).checkCompatibility();
      expect(r.status, BackupCompatibility.unsupportedTooNew);
      expect(r.canRestore, isFalse);
      final schemaTooNew = manifest(schemaVersion: 99)
          .checkCompatibility(supportedSchemaVersion: 3);
      expect(schemaTooNew.status, BackupCompatibility.unsupportedTooNew);
    });

    test('too-old and foreign formats are rejected with codes', () {
      final old = manifest(formatVersion: 1)
          .checkCompatibility(supportedFormatVersion: 5, minFormatVersion: 3);
      expect(old.status, BackupCompatibility.unsupportedTooOld);
      final foreign = manifest(formatId: 'other.app').checkCompatibility();
      expect(foreign.status, BackupCompatibility.invalid);
      expect(foreign.errorCode, 'unknown_format_id');
    });

    test('unknown fields from a newer backup are preserved', () {
      final json = manifest().toJson()..['futureSection'] = {'anything': true};
      final back = BackupManifest.fromJson(json);
      expect(back.unknownFields['futureSection'], {'anything': true});
      expect(back.toJson()['futureSection'], {'anything': true});
      expect(back.includesVersionHistory, isTrue);
    });

    test('structural validation reports stable error codes', () {
      expect(BackupManifest.validateManifest(manifest().toJson()), isEmpty);
      final errors = BackupManifest.validateManifest({'formatId': 'nope'});
      expect(errors, contains('unknown_format_id'));
      expect(errors, contains('missing_format_version'));
      expect(errors, contains('missing_schema_version'));
      expect(errors, contains('missing_created_at'));
    });
  });

  group('Reliability screens (RTL, existing theme)', () {
    Widget wrap(Widget child) =>
        MaterialApp(theme: AppTheme.light(), home: child);

    testWidgets('version history previews then confirms restore', (
      tester,
    ) async {
      ContentVersion? restored;
      final v = ContentVersion(
        id: 'v1',
        recordId: 'w1',
        recordKind: 'writing',
        title: 'إصدار قديم',
        body: 'النص القديم الكامل',
        createdAt: t(0),
        reason: ContentVersionReason.manualRestorePoint,
      );
      await tester.pumpWidget(
        wrap(
          VersionHistoryScreen(
            versions: [v],
            currentTitle: 'حالي',
            currentBody: 'النص الحالي',
            onRestore: (version) => restored = version,
          ),
        ),
      );
      expect(find.text('سجل الإصدارات'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(Scaffold))),
        TextDirection.rtl,
      );
      await tester.tap(find.text('إصدار قديم'));
      await tester.pumpAndSettle();
      expect(find.text('معاينة الإصدار'), findsOneWidget);
      expect(find.textContaining('النص القديم الكامل'), findsOneWidget);
      await tester.tap(find.text('استعادة هذا الإصدار'));
      await tester.pumpAndSettle();
      expect(find.text('استعادة إصدار سابق؟'), findsOneWidget);
      expect(restored, isNull); // not restored before confirmation
      await tester.tap(find.text('استعد'));
      await tester.pumpAndSettle();
      expect(restored?.id, 'v1');
    });

    testWidgets('empty version history explains retention', (tester) async {
      await tester.pumpWidget(wrap(const VersionHistoryScreen(versions: [])));
      expect(find.textContaining('لا توجد إصدارات محفوظة'), findsOneWidget);
      expect(find.textContaining('يُحتفظ بآخر 20'), findsOneWidget);
    });

    testWidgets('diagnostics discloses scope and previews export', (
      tester,
    ) async {
      String? exported;
      final log = DiagnosticLog(appVersion: '1.1.0')
        ..record(
          'import_started',
          operationId: 'op1',
          operationState: OperationState.running,
          at: t(0),
        );
      await tester.pumpWidget(
        wrap(DiagnosticsScreen(log: log, onExport: (text) => exported = text)),
      );
      expect(find.text('التشخيص واسترداد العمليات'), findsOneWidget);
      expect(find.textContaining('لا يُرفع أو يُرسل تلقائيًا'), findsOneWidget);
      expect(find.text('عمليات لم تكتمل'), findsOneWidget);
      await tester.tap(find.text('معاينة تقرير التشخيص وتصديره'));
      await tester.pumpAndSettle();
      expect(find.text('معاينة التقرير قبل المشاركة'), findsOneWidget);
      expect(find.textContaining('import_started'), findsWidgets);
      expect(exported, isNull); // nothing exported before confirmation
      await tester.tap(find.text('تصدير'));
      await tester.pumpAndSettle();
      expect(exported, contains('Midad diagnostic report'));
      expect(exported, contains('import_started'));
    });
  });
}
