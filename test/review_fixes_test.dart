import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/app.dart';
import 'package:midad/core/strings/app_strings.dart';
import 'package:midad/data/assets/package_restore.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/repositories/midad_store.dart';
import 'package:midad/data/security/backup_crypto.dart';
import 'package:midad/data/security/pin_attempts.dart';
import 'package:midad/features/lock/lock_screen.dart';

/// Regression tests for the external review fixes: critical 2-1..2-5,
/// important 3-4/3-5/3-9, release-signing failure, adaptive and
/// notification icons. One group per report item.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const prefsChannel = MethodChannel('midad/prefs');

  void mockPrefs(Map<String, String> disk, {bool failMainGet = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(prefsChannel, (call) async {
          final args = (call.arguments as Map?) ?? const {};
          final key = '${args['key'] ?? ''}';
          switch (call.method) {
            case 'get':
              if (failMainGet && key == 'midad_data_v1') {
                throw PlatformException(code: 'read_failed');
              }
              return disk[key];
            case 'set':
              disk[key] = '${args['value'] ?? ''}';
              return true;
            case 'remove':
              disk.remove(key);
              return true;
            default:
              return true;
          }
        });
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(prefsChannel, null);
  });

  Future<String> validDocument() async {
    final seed = MidadStore(useChannel: false);
    await seed.load();
    seed.upsertBook(Book(title: 'الأيام', author: 'طه حسين'));
    return seed.exportJson();
  }

  group('2-1 32-bit support', () {
    test('CI builds arm+arm64 and verifies APK libraries', () {
      final workflow = File('.github/workflows/build-apk.yml')
          .readAsStringSync();
      expect(workflow, contains('--target-platform android-arm,android-arm64'));
      expect(workflow, contains('libflutter.so'));
      expect(workflow, contains('armeabi-v7a'));
    });

    test('gradle ships only the ABIs the engine is built for', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('abiFilters'));
      expect(gradle, contains('"armeabi-v7a", "arm64-v8a"'));
      // x86 names may appear only as packaging exclusions that keep
      // those libraries out of the APK, never as a shipped ABI.
      expect(
        gradle,
        contains('excludes += setOf("lib/x86/**", "lib/x86_64/**")'),
      );
      final withoutExclusions = gradle.replaceAll(
        'excludes += setOf("lib/x86/**", "lib/x86_64/**")',
        '',
      );
      expect(withoutExclusions, isNot(contains('x86')));
      // Identity is unchanged.
      expect(gradle, contains('applicationId = "com.mustafa.midad"'));
    });
  });

  group('2-2 lock covers pushed routes', () {
    testWidgets('sub-page is covered, back is consumed, draft survives', (
      tester,
    ) async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.prefs.onboardingDone = true;
      await tester.pumpWidget(MidadApp(store: store));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(Scaffold).first);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('مسودة سرية')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('مسودة سرية'), findsOneWidget);

      final hashed = BackupCrypto.hashPin('123456');
      store.prefs
        ..lockEnabled = true
        ..pinHash = hashed.hash
        ..pinSalt = hashed.salt
        ..autoLockMinutes = 0;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.byType(LockScreen), findsOneWidget);
      // The covered route is out of semantics and cannot be tapped.
      final covered = find.text('مسودة سرية');
      expect(
        tester
            .widget<ExcludeSemantics>(
              find.ancestor(
                of: covered,
                matching: find.byType(ExcludeSemantics),
              ),
            )
            .excluding,
        isTrue,
      );
      expect(
        tester
            .widgetList<IgnorePointer>(
              find.ancestor(of: covered, matching: find.byType(IgnorePointer)),
            )
            .any((w) => w.ignoring),
        isTrue,
      );

      // System back must not pop the covered route or skip the lock.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LockScreen), findsOneWidget);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text(AppStrings.startUsing));
      await tester.pumpAndSettle();
      expect(find.byType(LockScreen), findsNothing);
      expect(find.text('مسودة سرية'), findsOneWidget);
    });
  });

  group('2-3 read failure is not a first launch', () {
    test('failed get seeds nothing, saves nothing, retry recovers', () async {
      final disk = <String, String>{};
      mockPrefs(disk, failMainGet: true);
      final store = MidadStore();
      await store.load();
      expect(store.loadFailed, isTrue);
      expect(store.loaded, isFalse);
      expect(store.persistenceBlocked, isTrue);
      expect(disk, isEmpty, reason: 'no write may happen after a failed read');
      expect(await store.saveNow(), isFalse);
      expect(disk, isEmpty);

      disk['midad_data_v1'] = await validDocument();
      mockPrefs(disk);
      await store.load();
      expect(store.loadFailed, isFalse);
      expect(store.loaded, isTrue);
      expect(store.books.single.title, 'الأيام');
    });
  });

  group('2-4 corrupt data preservation', () {
    test('checksum mismatch on load is preserved and blocks saving', () async {
      final tampered = (await validDocument()).replaceFirst(
        'الأيام',
        'كتاب آخر',
      );
      final disk = {'midad_data_v1': tampered};
      mockPrefs(disk);
      final store = MidadStore();
      await store.load();

      expect(store.corruptDataPreserved, isTrue);
      expect(store.persistenceBlocked, isTrue);
      expect(store.books, isEmpty);
      expect(store.corruptBackups, hasLength(1));
      expect(
        await store.corruptBackupRaw(store.corruptBackups.single),
        tampered,
      );
      // The corrupt document itself was not overwritten.
      expect(disk['midad_data_v1'], tampered);
      store.upsertBook(Book(title: 'جديد'));
      expect(await store.saveNow(), isFalse);
      expect(disk['midad_data_v1'], tampered);

      // A validated restore is an explicit way out.
      expect(await store.importJsonSafe(await validDocument()), isTrue);
      expect(store.persistenceBlocked, isFalse);
      expect(store.books.single.title, 'الأيام');
    });

    test('rotation keeps newest 3 distinct copies, dedupes repeats', () async {
      final disk = <String, String>{};
      mockPrefs(disk);
      for (var i = 1; i <= 4; i++) {
        disk['midad_data_v1'] = '{"books": broken-$i';
        final store = MidadStore();
        await store.load();
        expect(store.corruptBackups.length, i > 3 ? 3 : i);
      }
      final keys = disk.keys
          .where((k) => k.startsWith('midad_data_v1_corrupt_backup_'))
          .toList();
      expect(keys, hasLength(3));

      // Relaunching over the same corrupt document adds nothing.
      final again = MidadStore();
      await again.load();
      expect(again.corruptBackups, hasLength(3));
      expect(
        disk.keys.where((k) => k.startsWith('midad_data_v1_corrupt_backup_')),
        hasLength(3),
      );

      // Explicit start-fresh replaces the main document but keeps copies.
      expect(await again.discardCorruptAndStartFresh(), isTrue);
      expect(again.persistenceBlocked, isFalse);
      expect(again.corruptBackups, hasLength(3));
      final reloaded = MidadStore();
      await reloaded.load();
      expect(reloaded.corruptDataPreserved, isFalse);
      expect(reloaded.corruptBackups, hasLength(3));
    });

    test('legacy single corrupt slot is adopted and exportable', () async {
      final disk = {
        'midad_data_v1': await validDocument(),
        'midad_data_v1_corrupt_backup': '{"old": corrupt',
      };
      mockPrefs(disk);
      final store = MidadStore();
      await store.load();
      expect(store.books.single.title, 'الأيام');
      expect(store.corruptBackups, hasLength(1));
      expect(
        await store.corruptBackupRaw(store.corruptBackups.single),
        '{"old": corrupt',
      );
    });
  });

  group('2-5 backup as file, not clipboard', () {
    test('settings never copies a backup to the clipboard', () {
      final settings = File('lib/features/settings/settings_screen.dart')
          .readAsStringSync();
      expect(settings, isNot(contains('ClipboardData(text: store.exportJson')));
      expect(
        settings,
        isNot(contains('ClipboardData(text: store.exportEncrypted')),
      );
      expect(settings, contains('SafExporter'));
      expect(settings, contains('writeBackupToFile'));
      // Restore picks a file by path instead of pasting text.
      expect(settings, contains('withData: false'));
      expect(settings, isNot(contains('rawCtl')));
    });

    test('streamed backup file round-trips through validation', () async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'الأيام', author: 'طه حسين'));
      final dir = await Directory.systemTemp.createTemp('midad-backup-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/backup.json');
      await store.writeBackupToFile(file);
      final raw = await file.readAsString();
      expect(store.previewBackup(raw)?['books'], 1);
      final restored = MidadStore(useChannel: false);
      await restored.load();
      expect(await restored.importJsonSafe(raw), isTrue);
      expect(restored.books.single.title, 'الأيام');
    });
  });

  group('3-4 Android auto-backup off', () {
    test('manifest disables backup and points at exclusion rules', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('@xml/data_extraction_rules'));
      expect(manifest, contains('@xml/backup_rules'));
      final rules = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      expect(rules, contains('<cloud-backup>'));
      expect(rules, contains('<device-transfer>'));
      expect(rules, contains('domain="sharedpref"'));
      final legacy = File('android/app/src/main/res/xml/backup_rules.xml')
          .readAsStringSync();
      expect(legacy, contains('domain="sharedpref"'));
    });
  });

  group('3-5 PIN strength', () {
    test('delay escalates after the fifth failure and caps', () {
      expect(PinAttemptPolicy.delayAfterFailures(4), Duration.zero);
      expect(
        PinAttemptPolicy.delayAfterFailures(5),
        const Duration(seconds: 30),
      );
      expect(
        PinAttemptPolicy.delayAfterFailures(6),
        const Duration(seconds: 60),
      );
      expect(
        PinAttemptPolicy.delayAfterFailures(7),
        const Duration(seconds: 120),
      );
      expect(
        PinAttemptPolicy.delayAfterFailures(50),
        PinAttemptPolicy.maxDelay,
      );
    });

    test('new PIN needs 6 digits; old PINs still verify', () {
      expect(PinAttemptPolicy.isAcceptableNewPin('12345'), isFalse);
      expect(PinAttemptPolicy.isAcceptableNewPin('123456'), isTrue);
      expect(PinAttemptPolicy.isAcceptableNewPin('12345a'), isFalse);
      final old = BackupCrypto.hashPin('1234');
      expect(BackupCrypto.verifyPin('1234', old.hash, old.salt), isTrue);
    });

    test('failed attempts persist across a restart', () async {
      final disk = {'midad_data_v1': await validDocument()};
      mockPrefs(disk);
      final store = MidadStore();
      await store.load();
      for (var i = 0; i < 5; i++) {
        await store.recordPinFailure();
      }
      expect(store.pinWaitRemaining(), greaterThan(Duration.zero));

      final restarted = MidadStore();
      await restarted.load();
      expect(restarted.pinFailedAttempts, 5);
      expect(restarted.pinWaitRemaining(), greaterThan(Duration.zero));

      await restarted.resetPinAttempts();
      final cleared = MidadStore();
      await cleared.load();
      expect(cleared.pinFailedAttempts, 0);
      expect(cleared.pinWaitRemaining(), Duration.zero);
    });

    testWidgets('lock screen disables entry while waiting', (tester) async {
      final store = MidadStore(useChannel: false);
      await store.load();
      final hashed = BackupCrypto.hashPin('123456');
      store.prefs
        ..lockEnabled = true
        ..pinHash = hashed.hash
        ..pinSalt = hashed.salt;
      for (var i = 0; i < 5; i++) {
        await store.recordPinFailure();
      }
      await tester.pumpWidget(
        MaterialApp(
          home: LockScreen(store: store, onUnlocked: () {}),
        ),
      );
      await tester.pump();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.enabled, isFalse);
      expect(find.textContaining('انتظر'), findsOneWidget);
      expect(find.textContaining('لا يمكن استرداده'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('3-9 package restore streams from path', () {
    test('extracts and hashes a large entry without loading the zip', () async {
      final dir = await Directory.systemTemp.createTemp('midad-pkg-');
      addTearDown(() => dir.delete(recursive: true));
      final payload = List<int>.generate(
        2 * 1024 * 1024,
        (i) => (i * 31 + 7) % 251,
      );
      final source = File('${dir.path}/asset.bin')..writeAsBytesSync(payload);
      final manifest = File('${dir.path}/manifest.json')
        ..writeAsStringSync(jsonEncode({'packageData': {}}));
      final zipPath = '${dir.path}/package.zip';
      final encoder = ZipFileEncoder()..create(zipPath);
      await encoder.addFile(manifest, 'manifest.json');
      await encoder.addFile(source, 'files/asset.bin');
      await encoder.close();

      final reader = PackageRestoreReader.open(zipPath);
      addTearDown(reader.close);
      expect(reader.manifest(), isNotNull);
      final entry = reader.entry('files/asset.bin');
      expect(entry, isNotNull);
      final staged = File('${dir.path}/staged/asset.bin');
      final extracted = await reader.extractTo(entry!, staged);
      expect(extracted.size, payload.length);
      expect(extracted.sha256, crypto.sha256.convert(payload).toString());
      expect(await staged.readAsBytes(), payload);
    });

    test('restore wiring picks by path and never decodeBytes', () {
      final hub = File('lib/features/v14/v14_hub.dart').readAsStringSync();
      expect(hub, contains('PackageRestoreReader.open'));
      expect(hub, isNot(contains('withData: true')));
      expect(hub, isNot(contains('decodeBytes')));
    });
  });

  group('smaller items', () {
    test('release build fails without signing key, no debug fallback', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('throw GradleException'));
      expect(gradle, contains('key.properties is missing'));
      expect(gradle, isNot(contains('signingConfigs.getByName("debug")')));
    });

    test('adaptive icon and notification icon are wired', () {
      final adaptive = File(
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
      ).readAsStringSync();
      expect(adaptive, contains('<adaptive-icon'));
      expect(adaptive, contains('@drawable/ic_launcher_foreground'));
      expect(adaptive, contains('<monochrome'));
      expect(
        File('android/app/src/main/res/drawable/ic_launcher_foreground.xml')
            .existsSync(),
        isTrue,
      );
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:roundIcon="@mipmap/ic_launcher"'));
      final main = File(
        'android/app/src/main/kotlin/com/mustafa/midad/ReminderReceiver.kt',
      ).readAsStringSync();
      expect(main, contains('R.drawable.ic_stat_midad'));
      expect(main, isNot(contains('ic_dialog_info')));
      for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        expect(
          File('android/app/src/main/res/drawable-$density/ic_stat_midad.png')
              .existsSync(),
          isTrue,
          reason: density,
        );
      }
    });
  });
}
