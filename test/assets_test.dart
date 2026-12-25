import 'dart:convert';

import 'package:midad/core/strings/asset_failure_strings.dart';
import 'package:midad/core/utils/byte_format.dart';

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/theme/app_theme.dart';
import 'package:midad/data/assets/assets.dart';
import 'package:midad/features/assets/assets.dart';

const _pngBytes = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

ManagedAsset _asset({
  String id = 'a1',
  AssetKind kind = AssetKind.image,
  String name = 'غلاف.png',
  int size = 100,
  List<AssetLink>? links,
  DateTime? createdAt,
  AssetClass assetClass = AssetClass.user,
  DateTime? deletedAt,
}) => ManagedAsset(
  id: id,
  assetClass: assetClass,
  kind: kind,
  mimeType: 'image/png',
  originalName: name,
  sizeBytes: size,
  sha256: 'abc$id',
  relativePath: 'files/$id.png',
  createdAt: createdAt ?? DateTime(2026, 1, 1),
  deletedAt: deletedAt,
  availability: deletedAt == null
      ? AssetAvailability.available
      : AssetAvailability.deleted,
  links: links,
);

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  group('ManagedAsset model (§26.1, §29.6)', () {
    test('JSON round-trip keeps identity, links, role, transform', () {
      final asset = _asset(
        links: [
          AssetLink(
            parentType: 'book',
            parentId: 'b1',
            parentTitle: 'الأيام',
            role: AssetRole.cover,
          ),
        ],
      )..transform = {'scale': 2.0, 'rotationQuarterTurns': 1};
      final restored = ManagedAsset.fromJson(
        jsonDecode(jsonEncode(asset.toJson())) as Map<String, dynamic>,
      );
      expect(restored.id, asset.id);
      expect(restored.isCover, isTrue);
      expect(restored.links.single.parentTitle, 'الأيام');
      expect(restored.transform?['scale'], 2.0);
      expect(restored.sha256, asset.sha256);
    });

    test('removing one link keeps the asset and other links (§26.9)', () {
      final asset = _asset(
        links: [
          AssetLink(parentType: 'book', parentId: 'b1'),
          AssetLink(parentType: 'writing', parentId: 'w1'),
        ],
      );
      expect(asset.removeLink('book', 'b1'), isTrue);
      expect(asset.links.single.parentType, 'writing');
      // Duplicate link is not added twice.
      expect(
        asset.addLink(AssetLink(parentType: 'writing', parentId: 'w1')),
        isFalse,
      );
    });

    test('formatAssetBytes uses Arabic units', () {
      expect(formatAssetBytes(512), contains('بايت'));
      expect(formatAssetBytes(2048), contains('كيلوبايت'));
      expect(formatAssetBytes(5 * 1024 * 1024), contains('ميجابايت'));
    });
  });

  group('signature/MIME validation (§12.3.1)', () {
    test('accepts matching signatures', () {
      expect(
        validateAsset(filename: 'a.png', head: _pngBytes).type?.mimeType,
        'image/png',
      );
      expect(
        validateAsset(
          filename: 'a.pdf',
          head: utf8.encode('%PDF-1.7\n'),
        ).type?.kind,
        AssetKind.pdf,
      );
      expect(
        validateAsset(
          filename: 'a.docx',
          head: const [0x50, 0x4B, 0x03, 0x04, 0x14],
        ).type?.kind,
        AssetKind.document,
      );
      expect(
        validateAsset(
          filename: 'a.epub',
          head: const [0x50, 0x4B, 0x03, 0x04, 0x14],
        ).type?.kind,
        AssetKind.epub,
      );
      expect(
        validateAsset(
          filename: 'a.txt',
          head: utf8.encode('نص عربي'),
        ).type?.kind,
        AssetKind.text,
      );
    });

    test('rejects mismatch, unsupported, empty, non-image in image mode', () {
      // PDF bytes disguised as a PNG.
      expect(
        validateAsset(
          filename: 'evil.png',
          head: utf8.encode('%PDF-1.7'),
        ).isValid,
        isFalse,
      );
      expect(
        validateAsset(
          filename: 'app.exe',
          head: const [0x4D, 0x5A, 0x90],
        ).isValid,
        isFalse,
      );
      expect(validateAsset(filename: 'a.png', head: const []).isValid, isFalse);
      expect(
        validateAsset(
          filename: 'a.pdf',
          head: utf8.encode('%PDF-1.7'),
          imagesOnly: true,
        ).isValid,
        isFalse,
      );
    });
  });

  group('AssetService import/delete/stats/export', () {
    late Directory temp;
    late AssetService service;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('midad_assets_test');
      service = AssetService(rootOverride: Directory('${temp.path}/managed'));
    });
    tearDown(() async => temp.delete(recursive: true));

    Future<File> source(String name, List<int> bytes) async {
      final file = File('${temp.path}/$name');
      await file.writeAsBytes(bytes);
      return file;
    }

    test('imports into app-private storage with hash and link', () async {
      final png = await source('cover.png', _pngBytes);
      final result = await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b1',
        parentTitle: 'الأيام',
        role: AssetRole.cover,
      );
      expect(result.failures, isEmpty);
      final asset = result.imported.single;
      expect(asset.sha256.length, 64);
      expect(asset.isCover, isTrue);
      expect(asset.relativePath, startsWith('files/'));
      expect(await service.fileExists(asset), isTrue);
      expect(await service.verifyAsset(asset), AssetAvailability.available);
      // Original untouched.
      expect(await png.exists(), isTrue);
    });

    test('batch keeps successes, reports failures per file (§26.6)', () async {
      final png = await source('ok.png', _pngBytes);
      final bad = await source('bad.png', utf8.encode('%PDF-1.7'));
      final exe = await source('x.exe', const [0x4D, 0x5A]);
      final result = await service.importFromPaths(
        [png.path, bad.path, exe.path],
        parentType: 'writing',
        parentId: 'w1',
      );
      expect(result.imported.length, 1);
      expect(result.failures.length, 2);
    });

    test('oversized file rejected with the limit explained', () async {
      final small = AssetService(
        rootOverride: Directory('${temp.path}/small'),
        maxFileBytes: 10,
      );
      final png = await source('big.png', _pngBytes);
      final result = await small.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b1',
      );
      expect(result.imported, isEmpty);
      expect(
        assetFailureMessage(result.failures.single.code, actualBytes: result.failures.single.actualBytes, maxBytes: result.failures.single.maxBytes, validationCode: result.failures.single.validation?.rejection, validationExtension: result.failures.single.validation?.extension),
        contains('الحد الأقصى'),
      );
    });

    test('duplicate detection: skip / reuse / keep separate (§29.3)', () async {
      final png = await source('dup.png', _pngBytes);
      final first = await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b1',
      );
      final existing = first.imported;

      final skipped = await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b2',
        existingAssets: existing,
      );
      expect(skipped.skippedDuplicates, ['dup.png']);
      expect(skipped.imported, isEmpty);

      final reused = await service.importFromPaths(
        [png.path],
        parentType: 'writing',
        parentId: 'w1',
        existingAssets: existing,
        onDuplicate: (_, _) async => DuplicateDecision.reuseExisting,
      );
      expect(reused.reused.single.id, existing.single.id);
      expect(existing.single.links.length, 2);

      final kept = await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b3',
        existingAssets: existing,
        onDuplicate: (_, _) async => DuplicateDecision.keepSeparate,
      );
      expect(kept.imported.single.id, isNot(existing.single.id));
      expect(kept.imported.single.sha256, existing.single.sha256);
    });

    test('delete moves to trash, restore brings it back', () async {
      final png = await source('del.png', _pngBytes);
      final asset = (await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b1',
      )).imported.single;

      final deleted = await service.deleteFile(asset);
      expect(deleted.isDeleted, isTrue);
      expect(deleted.relativePath, startsWith('trash/'));
      expect(await service.fileExists(deleted), isTrue);

      final restored = await service.restoreFile(deleted);
      expect(restored.isDeleted, isFalse);
      expect(restored.relativePath, startsWith('files/'));
      expect(await service.fileExists(restored), isTrue);

      // Permanent deletion blocked while actively linked.
      expect(() => service.permanentlyDelete(restored), throwsStateError);
      await service.permanentlyDelete(restored, force: true);
      expect(await service.fileExists(restored), isFalse);
    });

    test('bundled assets are never deleted (§26.9)', () async {
      final bundled = _asset(assetClass: AssetClass.bundled);
      expect(() => service.deleteFile(bundled), throwsStateError);
    });

    test('storage stats separate user, trash, bundled (§26.7)', () async {
      final stats = await service.storageStats([
        _asset(id: 'a', size: 300),
        _asset(
          id: 'b',
          kind: AssetKind.pdf,
          name: 'k.pdf',
          size: 700,
          links: [
            AssetLink(
              parentType: 'book',
              parentId: 'b1',
              role: AssetRole.cover,
            ),
          ],
        ),
        _asset(id: 'c', size: 50, deletedAt: DateTime(2026)),
        _asset(id: 'd', size: 999, assetClass: AssetClass.bundled),
      ]);
      expect(stats.totalUserBytes, 1000);
      expect(stats.totalUserCount, 2);
      expect(stats.recentlyDeletedBytes, 50);
      expect(stats.bundledBytes, 999);
      expect(stats.largest.first.id, 'b');
    });

    test('export zip package has manifest, files, checksums (§26.8)', () async {
      final png = await source('pkg.png', _pngBytes);
      final asset = (await service.importFromPaths(
        [png.path],
        parentType: 'book',
        parentId: 'b1',
        parentTitle: 'الأيام',
      )).imported.single;
      final missing = _asset(id: 'gone', name: 'gone.png');

      final zip = await service.exportZipPackage(
        assets: [asset, missing],
        packageName: 'حزمة كتاب',
        extraManifest: {'bookTitle': 'الأيام'},
      );
      expect(await zip.exists(), isTrue);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
      final names = archive.files.map((f) => f.name).toList();
      expect(names, contains('manifest.json'));
      expect(names.any((n) => n.startsWith('files/')), isTrue);
      final manifest = jsonDecode(
        utf8.decode(archive.findFile('manifest.json')!.content as List<int>),
      ) as Map<String, dynamic>;
      expect(manifest['schemaVersion'], 1);
      expect(manifest['bookTitle'], 'الأيام');
      expect(manifest['missingAssetIds'], contains('gone'));
      final entry = (manifest['assets'] as List).single as Map;
      expect(entry['sha256'], asset.sha256);
      expect(entry['packagePath'], startsWith('files/'));

      // Second export never overwrites the first.
      final zip2 = await service.exportZipPackage(
        assets: [asset],
        packageName: 'حزمة كتاب',
      );
      expect(zip2.path, isNot(zip.path));
    });
  });

  group('gallery filtering (§26.4.1)', () {
    final assets = [
      _asset(
        id: '1',
        name: 'غلاف الأيام.png',
        links: [
          AssetLink(parentType: 'book', parentId: 'b1', parentTitle: 'الأيام'),
        ],
        createdAt: DateTime(2026, 1, 2),
      ),
      _asset(
        id: '2',
        kind: AssetKind.pdf,
        name: 'بحث.pdf',
        size: 500,
        links: [AssetLink(parentType: 'writing', parentId: 'w1')],
        createdAt: DateTime(2026, 1, 3),
      ),
      _asset(id: '3', kind: AssetKind.text, name: 'ملحوظة.txt', size: 10),
      _asset(id: '4', deletedAt: DateTime(2026)),
      _asset(id: '5', assetClass: AssetClass.bundled),
    ];

    test('type, parent, unlinked, deleted, bundled handling', () {
      expect(filterAssets(assets).map((a) => a.id), ['2', '1', '3']);
      expect(filterAssets(assets, kindFilter: AssetKind.image).single.id, '1');
      expect(
        filterAssets(assets, kindFilter: AssetKind.document).single.id,
        '3',
      );
      expect(filterAssets(assets, parentFilter: 'book').single.id, '1');
      expect(filterAssets(assets, parentFilter: '').single.id, '3');
      expect(
        filterAssets(assets, includeDeleted: true).map((a) => a.id),
        contains('4'),
      );
    });

    test('Arabic search and size sorting', () {
      expect(filterAssets(assets, query: 'الايام').single.id, '1');
      expect(
        filterAssets(assets, sort: AssetSort.sizeDescending).first.id,
        '2',
      );
    });
  });

  group('widgets (Arabic RTL, existing theme)', () {
    testWidgets('AttachmentSection shows both import paths and rows', (
      tester,
    ) async {
      var pickedImage = false;
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: AttachmentSection(
                assets: [_asset()],
                onPickImage: () => pickedImage = true,
                onPickFile: () {},
                onOpen: (_) {},
                onRemove: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('المرفقات'), findsOneWidget);
      expect(find.text('اختيار صورة'), findsOneWidget);
      expect(find.text('اختيار ملف'), findsOneWidget);
      expect(find.text('غلاف.png'), findsOneWidget);
      expect(find.textContaining('50 ميجابايت'), findsOneWidget);
      await tester.tap(find.text('اختيار صورة'));
      expect(pickedImage, isTrue);
    });

    testWidgets('gallery search filters and details show links', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          AssetGalleryScreen(
            assets: [
              _asset(
                id: '1',
                name: 'غلاف.png',
                links: [
                  AssetLink(
                    parentType: 'book',
                    parentId: 'b1',
                    parentTitle: 'الأيام',
                    role: AssetRole.cover,
                  ),
                ],
              ),
              _asset(id: '2', kind: AssetKind.pdf, name: 'بحث.pdf'),
            ],
            onOpen: (_) {},
            onDelete: (_) {},
          ),
        ),
      );
      expect(find.text('مكتبة الملفات والمرفقات'), findsOneWidget);
      await tester.tap(find.text('غلاف.png'));
      await tester.pumpAndSettle();
      expect(find.text('الارتباطات'), findsOneWidget);
      expect(find.text('الأيام'), findsOneWidget);
      expect(find.text('نقل إلى المحذوفات مؤخرًا'), findsOneWidget);
    });

    testWidgets('storage dashboard shows totals and cache note', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: StorageDashboard(
              stats: AssetStorageStats(
                totalUserBytes: 3 * 1024 * 1024,
                totalUserCount: 4,
                bytesByKind: const {AssetKind.image: 1024 * 1024},
                countByKind: const {AssetKind.image: 2},
                coverBytes: 512 * 1024,
                recentlyDeletedBytes: 0,
                recentlyDeletedCount: 0,
                exportsBytes: 0,
                cacheBytes: 2048,
                bundledBytes: 0,
                largest: [_asset(size: 2 * 1024 * 1024)],
              ),
              onClearCache: () {},
            ),
          ),
        ),
      );
      expect(find.text('إجمالي مساحة ملفات مداد'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('أكبر الملفات'), 200);
      expect(find.text('أكبر الملفات'), findsOneWidget);
      expect(find.textContaining('لا يحذف أي كتاب'), findsOneWidget);
    });

    testWidgets('image preview missing state and reset action', (tester) async {
      await tester.pumpWidget(
        _wrap(ImagePreviewScreen(asset: _asset(), file: null)),
      );
      expect(find.text('تعذّر عرض هذه الصورة'), findsOneWidget);
      expect(find.byTooltip('إعادة الضبط لملاءمة الشاشة'), findsOneWidget);
    });

    testWidgets('cover editor returns transform map on confirm', (
      tester,
    ) async {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    result = await Navigator.of(context)
                        .push<Map<String, dynamic>>(
                          MaterialPageRoute(
                            builder: (_) => CoverEditorScreen(
                              imageFile: File('/nonexistent/cover.png'),
                            ),
                          ),
                        );
                  },
                  child: const Text('افتح المحرر'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('افتح المحرر'));
      await tester.pumpAndSettle();
      expect(find.text('تحرير غلاف الكتاب'), findsOneWidget);
      await tester.tap(find.byTooltip('تكبير'));
      await tester.pump();
      await tester.tap(find.byTooltip('تدوير ٩٠ درجة'));
      await tester.pump();
      await tester.tap(find.text('اعتماد الغلاف'));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!['scale'], greaterThan(1));
      expect(result!['rotationQuarterTurns'], 1);
      expect(result!['aspectRatio'], closeTo(2 / 3, 0.001));
    });
  });
}
