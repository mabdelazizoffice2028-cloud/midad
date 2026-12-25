import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/strings/asset_failure_strings.dart';
import 'package:midad/core/theme/app_motion_tokens.dart';
import 'package:midad/data/archive/streaming_zip_writer.dart';
import 'package:midad/data/assets/asset_service.dart';
import 'package:midad/data/assets/asset_validation.dart';
import 'package:midad/data/file_signature.dart';
import 'package:midad/data/models/models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:midad/data/platform/file_picker_adapter.dart';
import 'package:midad/data/repositories/midad_store.dart';

void main() {
  test('dependency boundaries: core/domain do not import data/features UI', () {
    String read(String p) => File(p).readAsStringSync();
    for (final f in Directory('lib/core').listSync(recursive: true)) {
      if (f is File && f.path.endsWith('.dart')) {
        final s = read(f.path);
        expect(s.contains("data/"), isFalse, reason: f.path);
        expect(s.contains("features/"), isFalse, reason: f.path);
      }
    }
    for (final f in Directory('lib/domain').listSync(recursive: true)) {
      if (f is File && f.path.endsWith('.dart')) {
        final s = read(f.path);
        expect(s.contains('package:flutter'), isFalse, reason: f.path);
        expect(s.contains('features/'), isFalse, reason: f.path);
        expect(s.contains('data/'), isFalse, reason: f.path);
        expect(s.contains('core/'), isFalse, reason: f.path);
      }
    }
    expect(read('lib/app.dart').contains('MethodChannel'), isFalse);
    expect(
      read('lib/domain/entities/entities.dart').contains('data/models'),
      isFalse,
    );
    // Regression: picker flags must reach the plugin, DI must be wired,
    // and strings must stay in their real feature files.
    final picker = read('lib/data/platform/file_picker_adapter.dart');
    expect(picker, contains('withReadStream: withReadStream'));
    expect(picker, contains('withData: withData'));
    expect(read('lib/main.dart'), contains('MidadDependencies.create()'));
    expect(read('lib/app.dart'), contains('dependencies.privacy'));
    expect(
      read('lib/data/assets/asset_service.dart'),
      contains('this.filePicker = const SystemFilePickerAdapter()'),
    );
    expect(
      read('lib/data/assets/asset_service.dart'),
      isNot(contains('const SystemFilePickerAdapter().pickFiles')),
    );
    expect(
      read('lib/core/strings/writing_strings.dart'),
      contains('pinnedLabel'),
    );
    expect(
      read('lib/core/strings/settings_strings.dart'),
      isNot(contains('pinnedLabel')),
    );
    expect(
      read('lib/core/strings/salon_strings.dart'),
      contains('salonTopicSessions'),
    );
    expect(
      read('lib/core/strings/common_strings.dart'),
      isNot(contains('editorSaving')),
    );
    expect(
      read('lib/core/widgets/cards/cards.dart'),
      isNot(contains('class BookCard')),
    );
  });

  test('injected file picker receives streaming flags', () async {
    final fake = _FakeFilePicker();
    final service = AssetService(filePicker: fake);
    final result = await service.importFiles(
      parentType: 'book',
      parentId: 'b1',
      allowMultiple: false,
    );
    expect(result.cancelled, isTrue);
    expect(fake.withReadStream, isTrue);
    expect(fake.withData, isTrue);
    expect(fake.allowMultiple, isFalse);
  });

  test('token propagation source: progress uses canonical motion token', () {
    expect(AppMotionTokens.progress, const Duration(milliseconds: 650));
    expect(
      File('lib/core/widgets/cards/base_card.dart').readAsStringSync(),
      contains('AppMotionTokens.progress'),
    );
    expect(
      File('lib/core/widgets/cards/base_card.dart').readAsStringSync(),
      contains('AppColors.coverPalette'),
    );
  });

  test('signature compatibility options preserve PNG/GIF/SVG scope', () {
    final png4 = [0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0];
    expect(
      sniffImageMime(
        png4,
        strictPngSignature: true,
        includeGif: false,
        includeSvg: false,
      ),
      isNull,
    );
    expect(
      sniffImageMime(
        png4,
        strictPngSignature: false,
        includeGif: true,
        includeSvg: true,
      ),
      'image/png',
    );
    expect(
      sniffImageMime(
        'GIF89a'.codeUnits,
        strictPngSignature: true,
        includeGif: false,
        includeSvg: false,
      ),
      isNull,
    );
    expect(
      sniffImageMime(
        '<svg></svg>'.codeUnits,
        strictPngSignature: false,
        includeGif: true,
        includeSvg: true,
      ),
      'image/svg+xml',
    );
  });

  test('typed asset failures map to exact Arabic copy', () {
    expect(
      assetFailureMessage(AssetFailureCode.unreadable),
      contains('تعذّرت قراءة الملف'),
    );
    expect(
      assetRejectionMessage(AssetRejectionCode.emptyFile),
      'الملف فارغ ولا يمكن إرفاقه.',
    );
  });

  test('schema 4 serialization round-trip keys unchanged', () {
    final book = Book(id: 'b1', title: 'T', author: 'A', pages: 10);
    final json = book.toJson();
    expect(
      json.keys,
      containsAll(['id', 'title', 'author', 'ownership', 'readingStatus']),
    );
    final back = Book.fromJson(jsonDecode(jsonEncode(json)));
    expect(back.toJson(), json);
    final legacy = Book.fromJson({
      'id': 'x',
      'title': 't',
      'status': 'reading',
    });
    expect(legacy.readingStatus, ReadingStatus.reading);
  });

  test('checksum algorithms unchanged (SHA-256 strong, FNV-1a legacy)', () {
    final payload = {'a': 1, 'b': 'x'};
    expect(MidadStore.checksumOf(payload).length, 64);
    expect(
      MidadStore.legacyChecksumOf(payload),
      MidadStore.legacyChecksumOf({'a': 1, 'b': 'x'}),
    );
    expect(
      MidadStore.checksumOf(payload),
      isNot(MidadStore.legacyChecksumOf(payload)),
    );
  });

  test('streaming zip writer produces readable archive in order', () async {
    final dir = await Directory.systemTemp.createTemp('midad_zip_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/out.zip');
    final out = await file.open(mode: FileMode.write);
    final zip = StreamingZipWriter(out);
    await zip.addStream(
      name: 'a.txt',
      source: Stream.value(utf8.encode('hello')),
      expectedLength: 5,
      deflate: true,
      modified: DateTime(2026, 1, 1),
    );
    await zip.addStream(
      name: 'b.bin',
      source: Stream.value([1, 2, 3]),
      expectedLength: 3,
      deflate: false,
      modified: DateTime(2026, 1, 1),
    );
    await zip.finish();
    await out.close();
    final bytes = await file.readAsBytes();
    expect(bytes.sublist(0, 2), [0x50, 0x4B]);
    final text = latin1.decode(bytes);
    expect(text.indexOf('a.txt') < text.indexOf('b.bin'), isTrue);
  });
}

class _FakeFilePicker implements FilePickerAdapter {
  bool? withReadStream;
  bool? withData;
  bool? allowMultiple;
  @override
  Future<FilePickerResult?> pickFiles({
    required FileType type,
    List<String>? allowedExtensions,
    bool allowMultiple = false,
    bool withReadStream = false,
    bool withData = true,
  }) async {
    this.withReadStream = withReadStream;
    this.withData = withData;
    this.allowMultiple = allowMultiple;
    return null;
  }
}
