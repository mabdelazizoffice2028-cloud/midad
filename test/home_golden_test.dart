import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/theme/app_theme.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/repositories/midad_store.dart';
import 'package:midad/features/shell/app_shell.dart';

Future<void> _loadAmiri() async {
  final loader = FontLoader('Amiri')
    ..addFont(rootBundle.load('assets/fonts/Amiri-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Amiri-Bold.ttf'));
  await loader.load();
  // flutter_test runs with asset fonts disabled, so Material icons would
  // render as boxes in the golden; load the SDK icon font explicitly.
  final root =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await iconLoader.load();
  }
}

void main() {
  testWidgets('home desk golden', (tester) async {
    await _loadAmiri();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MidadStore(useChannel: false);
    await store.load();
    store.upsertBook(
      Book(
        id: 'golden-reading',
        title: 'الأيام',
        author: 'طه حسين',
        pages: 320,
        currentPage: 128,
        readingStatus: ReadingStatus.reading,
        coverColor: 0,
        addedAt: DateTime(2026, 12, 24, 9),
      ),
    );
    store.upsertBook(
      Book(
        id: 'golden-finished',
        title: 'العجوز والبحر',
        author: 'إرنست همنغواي',
        pages: 160,
        currentPage: 160,
        readingStatus: ReadingStatus.finished,
        coverColor: 3,
        addedAt: DateTime(2026, 12, 24, 9),
      ),
    );
    store.upsertQuote(
      Quote(
        id: 'golden-quote',
        text: 'الكتب مرافئ هادئة، نرسو عندها كلما أتعبنا صخب الأيام.',
        author: 'من دفتر مداد',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: AppShell(store: store, clock: () => DateTime(2026, 12, 24, 9)),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/home_desk.png'),
    );
  });
}
