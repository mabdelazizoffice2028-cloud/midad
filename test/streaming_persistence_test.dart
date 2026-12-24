import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/data/assets/assets.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/repositories/midad_store.dart';

/// FIX-04 (streaming large-attachment export) and FIX-05 (queued /
/// coalesced persistence) regression + profile tests.

Future<String> _sha256Of(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

/// Writes [bytes] of deterministic pseudo-random data without holding
/// the whole file in memory, returning its SHA-256.
Future<String> _writePatternFile(File file, int bytes, {int seed = 42}) async {
  await file.parent.create(recursive: true);
  final sink = file.openWrite();
  final digestSink = _DigestSink();
  final hashInput = sha256.startChunkedConversion(digestSink);
  final rnd = Random(seed);
  final chunk = List<int>.generate(65536, (_) => rnd.nextInt(256));
  var written = 0;
  var round = 0;
  while (written < bytes) {
    chunk[round % chunk.length] = (chunk[round % chunk.length] + round) & 0xff;
    final piece = chunk.sublist(0, min(chunk.length, bytes - written));
    sink.add(piece);
    hashInput.add(piece);
    written += piece.length;
    round++;
  }
  await sink.flush();
  await sink.close();
  hashInput.close();
  return digestSink.digest.toString();
}

class _DigestSink implements Sink<Digest> {
  late Digest digest;
  @override
  void add(Digest data) => digest = data;
  @override
  void close() {}
}

ManagedAsset _asset({
  required String id,
  required String name,
  required String relativePath,
  required int size,
  required String sha,
  AssetKind kind = AssetKind.pdf,
  String mime = 'application/pdf',
}) => ManagedAsset(
  id: id,
  kind: kind,
  mimeType: mime,
  originalName: name,
  relativePath: relativePath,
  sizeBytes: size,
  sha256: sha,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FIX-04 streaming export', () {
    late Directory temp;
    late AssetService service;
    late Directory root;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('midad_streaming_test');
      service = AssetService(rootOverride: Directory('${temp.path}/managed'));
      root = await service.root();
    });
    tearDown(() async => temp.delete(recursive: true));

    test('large attachment copy is byte-identical with progress', () async {
      const size = 8 * 1024 * 1024 + 12345;
      final source = File('${root.path}/files/big.pdf');
      final sha = await _writePatternFile(source, size);
      final asset = _asset(
        id: 'big1',
        name: 'كتاب كبير.pdf',
        relativePath: 'files/big.pdf',
        size: size,
        sha: sha,
      );
      final progress = <int>[];
      final exported = await service.exportAssetCopy(
        asset,
        onProgress: (_, copied, total) {
          expect(total, size);
          progress.add(copied);
        },
      );
      expect(await exported.length(), size);
      expect(await _sha256Of(exported), sha);
      expect(progress.last, size);
      expect(progress.length, greaterThan(10));
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i], greaterThan(progress[i - 1]));
      }
      // Original managed copy untouched; second export never overwrites.
      expect(await _sha256Of(source), sha);
      final again = await service.exportAssetCopy(asset);
      expect(again.path, isNot(exported.path));
      expect(await _sha256Of(exported), sha);
    });

    test('interrupted copy leaves no final and no partial file', () async {
      const size = 4 * 1024 * 1024;
      final source = File('${root.path}/files/big.pdf');
      final sha = await _writePatternFile(source, size);
      final asset = _asset(
        id: 'big1',
        name: 'big.pdf',
        relativePath: 'files/big.pdf',
        size: size,
        sha: sha,
      );
      final dest = Directory('${temp.path}/out');
      var cancelled = false;
      await expectLater(
        service.exportAssetCopy(
          asset,
          destination: dest,
          onProgress: (_, copied, _) {
            if (copied > 0) cancelled = true;
          },
          isCancelled: () => cancelled,
        ),
        throwsA(isA<AssetExportCancelled>()),
      );
      expect(await dest.list().toList(), isEmpty);
    });

    test('corrupt or missing copy fails honestly, no final file', () async {
      final source = File('${root.path}/files/bad.pdf');
      await _writePatternFile(source, 100000);
      final corrupt = _asset(
        id: 'bad1',
        name: 'bad.pdf',
        relativePath: 'files/bad.pdf',
        size: 100000,
        sha: '0' * 64,
      );
      final dest = Directory('${temp.path}/out');
      await expectLater(
        service.exportAssetCopy(corrupt, destination: dest),
        throwsA(isA<AssetExportFailure>()),
      );
      final missing = _asset(
        id: 'gone',
        name: 'gone.pdf',
        relativePath: 'files/gone.pdf',
        size: 1,
        sha: '0' * 64,
      );
      await expectLater(
        service.exportAssetCopy(missing, destination: dest),
        throwsA(isA<AssetExportFailure>()),
      );
      expect(await dest.list().toList(), isEmpty);
    });

    test(
      'zip package streams large + text, excludes corrupt/missing',
      () async {
        const size = 8 * 1024 * 1024 + 777;
        final big = File('${root.path}/files/big.pdf');
        final bigSha = await _writePatternFile(big, size);
        final textBytes = utf8.encode('نص عربي قابل للضغط. ' * 5000);
        final textFile = File('${root.path}/files/note.txt');
        await textFile.writeAsBytes(textBytes);
        final badFile = File('${root.path}/files/bad.pdf');
        await _writePatternFile(badFile, 50000, seed: 7);

        final assets = [
          _asset(
            id: 'big1',
            name: 'big.pdf',
            relativePath: 'files/big.pdf',
            size: size,
            sha: bigSha,
          ),
          _asset(
            id: 'note1',
            name: 'note.txt',
            relativePath: 'files/note.txt',
            size: textBytes.length,
            sha: sha256.convert(textBytes).toString(),
            kind: AssetKind.text,
            mime: 'text/plain',
          ),
          _asset(
            id: 'bad1',
            name: 'bad.pdf',
            relativePath: 'files/bad.pdf',
            size: 50000,
            sha: '0' * 64,
          ),
          _asset(
            id: 'gone',
            name: 'gone.pdf',
            relativePath: 'files/gone.pdf',
            size: 1,
            sha: '0' * 64,
          ),
        ];
        var lastProgress = 0;
        final zip = await service.exportZipPackage(
          assets: assets,
          packageName: 'حزمة كبيرة',
          extraManifest: {'bookTitle': 'الأيام'},
          onProgress: (_, copied, total) {
            expect(copied, greaterThanOrEqualTo(lastProgress));
            expect(copied, lessThanOrEqualTo(total));
            lastProgress = copied;
          },
        );
        final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
        final names = archive.files.map((f) => f.name).toList();
        expect(names, contains('manifest.json'));
        expect(names.any((n) => n.contains('bad.pdf')), isFalse);
        final bigEntry = archive.files.firstWhere(
          (f) => f.name.endsWith('big.pdf'),
        );
        expect(bigEntry.size, size);
        expect(
          sha256.convert(bigEntry.content as List<int>).toString(),
          bigSha,
        );
        final textEntry = archive.files.firstWhere(
          (f) => f.name.endsWith('note.txt'),
        );
        expect(textEntry.content, textBytes);
        final manifest = jsonDecode(
          utf8.decode(archive.findFile('manifest.json')!.content as List<int>),
        ) as Map<String, dynamic>;
        expect(manifest['schemaVersion'], 1);
        expect(manifest['bookTitle'], 'الأيام');
        expect(manifest['missingAssetIds'], containsAll(['bad1', 'gone']));
        expect((manifest['assets'] as List).length, 2);
      },
    );

    test('interrupted zip leaves no final and no partial file', () async {
      const size = 4 * 1024 * 1024;
      final source = File('${root.path}/files/big.pdf');
      final sha = await _writePatternFile(source, size);
      final dest = Directory('${temp.path}/out');
      var cancelled = false;
      await expectLater(
        service.exportZipPackage(
          assets: [
            _asset(
              id: 'big1',
              name: 'big.pdf',
              relativePath: 'files/big.pdf',
              size: size,
              sha: sha,
            ),
          ],
          packageName: 'pkg',
          destination: dest,
          onProgress: (_, copied, _) {
            if (copied > 0) cancelled = true;
          },
          isCancelled: () => cancelled,
        ),
        throwsA(isA<AssetExportCancelled>()),
      );
      expect(await dest.list().toList(), isEmpty);
    });
  });

  group('FIX-05 queued/coalesced persistence', () {
    const channel = MethodChannel('midad/prefs');
    late List<String> written;
    late Future<bool> Function() behaviour;

    setUp(() {
      written = [];
      behaviour = () async => true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'set') {
              written.add(call.arguments['value'] as String);
              return behaviour();
            }
            return null;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('rapid changes coalesce; nothing is lost or reordered', () async {
      behaviour = () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return true;
      };
      final store = MidadStore();
      // Synchronous burst: must collapse into a single snapshot write.
      for (var i = 0; i < 100; i++) {
        store.upsertBook(Book(id: 'b$i', title: 'كتاب $i', author: 'مؤلف'));
      }
      expect(store.hasUnsavedChanges, isTrue);
      // Changes while that write is in flight: one follow-up write.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      for (var i = 100; i < 150; i++) {
        store.upsertBook(Book(id: 'b$i', title: 'كتاب $i', author: 'مؤلف'));
      }
      expect(await store.flushPendingSaves(), isTrue);
      expect(written.length, lessThanOrEqualTo(3));
      expect(store.persistedWriteCount, written.length);
      expect(store.hasUnsavedChanges, isFalse);
      expect(store.saveFailed, isFalse);
      final persisted = jsonDecode(written.last) as Map<String, dynamic>;
      final titles = (persisted['books'] as List)
          .map((b) => (b as Map)['title'])
          .toSet();
      expect(titles.length, 150);
      expect(titles, containsAll(['كتاب 0', 'كتاب 99', 'كتاب 149']));
      // No outstanding work: flush does not write again.
      final count = written.length;
      expect(await store.flushPendingSaves(), isTrue);
      expect(written.length, count);
    });

    test('commit returning false surfaces and retries honestly', () async {
      var attempts = 0;
      behaviour = () async => ++attempts > 1;
      final store = MidadStore();
      store.upsertBook(Book(id: 'b1', title: 'الأيام', author: 'طه حسين'));
      expect(await store.saveNow(), isFalse);
      expect(store.saveFailed, isTrue);
      expect(store.lastSaveError, isNotNull);
      expect(store.hasUnsavedChanges, isTrue);
      // Retry persists the same latest state and clears the failure.
      expect(await store.flushPendingSaves(), isTrue);
      expect(store.saveFailed, isFalse);
      expect(store.lastSaveError, isNull);
      expect(store.hasUnsavedChanges, isFalse);
      expect(written.last, contains('الأيام'));
    });

    test('channel exception surfaces; autosave result is honest', () async {
      behaviour = () async =>
          throw PlatformException(code: 'io', message: 'disk full');
      final store = MidadStore();
      final ok = await store.autosaveWriting(
        WritingEntry(id: 'w1', title: 'مسودة', body: 'نص'),
      );
      expect(ok, isFalse);
      expect(store.saveFailed, isTrue);
      expect(store.lastSaveError, isA<PlatformException>());
      expect(store.hasUnsavedChanges, isTrue);
    });

    test('newer write superseding a failed one resolves waiters', () async {
      var attempts = 0;
      behaviour = () async {
        attempts++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return attempts > 1;
      };
      final store = MidadStore();
      store.upsertBook(Book(id: 'b1', title: 'أول', author: ''));
      final firstSave = store.saveNow();
      await Future<void>.delayed(const Duration(milliseconds: 2));
      store.upsertBook(Book(id: 'b2', title: 'ثانٍ', author: ''));
      // The first attempt fails, but the follow-up write persists both
      // books, so the earlier waiter is honestly resolved true.
      expect(await firstSave, isTrue);
      expect(await store.flushPendingSaves(), isTrue);
      expect(store.saveFailed, isFalse);
      expect(written.last, contains('أول'));
      expect(written.last, contains('ثانٍ'));
    });
  });

  group('profile: large dataset (measurements printed)', () {
    const channel = MethodChannel('midad/prefs');

    test('large library export + rapid-change persistence', () async {
      var writes = 0;
      var writtenChars = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'set') {
              writes++;
              writtenChars += (call.arguments['value'] as String).length;
              await Future<void>.delayed(const Duration(milliseconds: 2));
              return true;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final store = MidadStore();
      for (var i = 0; i < 3000; i++) {
        store.books.add(
          Book(
            id: 'b$i',
            title: 'كتاب رقم $i عن الأدب العربي الحديث',
            author: 'مؤلف $i',
            pages: 300,
            currentPage: i % 300,
            category: 'أدب',
            tags: ['وسم$i', 'قراءة'],
            description: 'وصف مختصر للكتاب رقم $i ' * 4,
          ),
        );
      }
      for (var i = 0; i < 10000; i++) {
        store.sessions.add(
          ReadingSession(
            id: 's$i',
            bookId: 'b${i % 3000}',
            bookTitle: 'كتاب ${i % 3000}',
            minutes: 30,
            pagesRead: 12,
          ),
        );
      }
      for (var i = 0; i < 5000; i++) {
        store.quotes.add(
          Quote(
            id: 'q$i',
            text: 'اقتباس عربي طويل نسبيًا رقم $i ' * 3,
            author: 'قائل $i',
          ),
        );
      }
      for (var i = 0; i < 2000; i++) {
        store.writings.add(
          WritingEntry(id: 'w$i', title: 'كتابة $i', body: 'نص عربي ' * 80),
        );
      }

      var sw = Stopwatch()..start();
      final json = store.exportJson();
      sw.stop();
      // ignore: avoid_print
      print(
        'PROFILE exportJson(pretty backup) ms=${sw.elapsedMilliseconds} '
        'chars=${json.length}',
      );

      writes = 0;
      writtenChars = 0;
      sw = Stopwatch()..start();
      expect(await store.saveNow(), isTrue);
      sw.stop();
      // ignore: avoid_print
      print(
        'PROFILE saveNow(compact persistence) ms=${sw.elapsedMilliseconds} '
        'writes=$writes chars=$writtenChars',
      );
      expect(writes, 1);
      expect(writtenChars, lessThan(json.length));

      writes = 0;
      writtenChars = 0;
      sw = Stopwatch()..start();
      for (var i = 0; i < 200; i++) {
        store.touch();
      }
      expect(await store.flushPendingSaves(), isTrue);
      sw.stop();
      // ignore: avoid_print
      print(
        'PROFILE rapid200Changes ms=${sw.elapsedMilliseconds} '
        'writes=$writes chars=$writtenChars',
      );
      // 200 rapid changes, one coalesced write of the latest state.
      expect(writes, 1);
      expect(store.hasUnsavedChanges, isFalse);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('32 MiB attachment zip export', () async {
      final temp = await Directory.systemTemp.createTemp('midad_profile');
      addTearDown(() => temp.delete(recursive: true));
      final service = AssetService(
        rootOverride: Directory('${temp.path}/managed'),
      );
      final root = await service.root();
      const size = 32 * 1024 * 1024;
      final source = File('${root.path}/files/big.pdf');
      final sha = await _writePatternFile(source, size);
      final asset = _asset(
        id: 'big1',
        name: 'big.pdf',
        relativePath: 'files/big.pdf',
        size: size,
        sha: sha,
      );
      var sw = Stopwatch()..start();
      final zip = await service.exportZipPackage(
        assets: [asset],
        packageName: 'profile',
      );
      sw.stop();
      // ignore: avoid_print
      print(
        'PROFILE zipExport32MiB ms=${sw.elapsedMilliseconds} '
        'zipBytes=${await zip.length()}',
      );
      sw = Stopwatch()..start();
      final copy = await service.exportAssetCopy(asset);
      sw.stop();
      // ignore: avoid_print
      print(
        'PROFILE copyExport32MiB ms=${sw.elapsedMilliseconds} '
        'bytes=${await copy.length()}',
      );
      expect(await _sha256Of(copy), sha);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('FIX-04 SAF streaming export UI wiring', () {
    const channel = MethodChannel('midad/saf_export');
    late List<MethodCall> calls;
    late Future<Object?> Function(MethodCall call) behaviour;

    setUp(() {
      calls = [];
      behaviour = (_) async => {
        'status': 'saved',
        'displayName': 'كتاب كبير.pdf',
        'bytesCopied': 123456789,
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return behaviour(call);
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('only path/name/mime cross the channel, never file bytes', () async {
      final result = await const SafExporter().saveFileStreaming(
        source: File('/managed/files/big.pdf'),
        fileName: 'كتاب كبير.pdf',
        mimeType: 'application/pdf',
      );
      expect(result.isSaved, isTrue);
      expect(result.displayName, 'كتاب كبير.pdf');
      expect(result.bytesCopied, 123456789);
      expect(calls, hasLength(1));
      expect(calls.single.method, 'saveFileStreaming');
      final args = Map<String, Object?>.from(
        calls.single.arguments as Map<dynamic, dynamic>,
      );
      expect(
        args.keys,
        unorderedEquals(['sourcePath', 'fileName', 'mimeType']),
      );
      expect(args['sourcePath'], '/managed/files/big.pdf');
      expect(args['mimeType'], 'application/pdf');
    });

    test('picker cancellation is reported as cancelled, not failure', () async {
      behaviour = (_) async => {'status': 'cancelled'};
      final result = await const SafExporter().saveFileStreaming(
        source: File('/managed/exports/midad-full-backup.zip'),
        fileName: 'midad-full-backup.zip',
        mimeType: 'application/zip',
      );
      expect(result.isCancelled, isTrue);
      expect(result.bytesCopied, 0);
    });

    test(
      'copy failure stays a failure, with partial-cleanup honesty',
      () async {
        behaviour = (_) async => throw PlatformException(
          code: 'copy_failed',
          details: {'partialMayRemain': true},
        );
        await expectLater(
          const SafExporter().saveFileStreaming(
            source: File('/managed/files/big.pdf'),
            fileName: 'big.pdf',
          ),
          throwsA(
            isA<SafExportException>()
                .having((e) => e.code, 'code', 'copy_failed')
                .having((e) => e.partialMayRemain, 'partialMayRemain', isTrue),
          ),
        );
      },
    );

    test('v14 hub no longer loads whole files to save them', () {
      final hub = File('lib/features/v14/v14_hub.dart').readAsStringSync();
      expect(hub, isNot(contains('readAsBytes')));
      expect(hub, isNot(contains('FilePicker.saveFile')));
      expect(hub, contains('SafExporter'));
      final activity = File(
        'android/app/src/main/kotlin/com/mustafa/midad/MainActivity.kt',
      ).readAsStringSync();
      expect(activity, contains('ACTION_CREATE_DOCUMENT'));
      expect(activity, contains('midad/saf_export'));
    });
  });
}
