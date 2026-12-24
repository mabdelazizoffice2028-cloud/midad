import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midad/core/theme/app_motion.dart';
import 'package:midad/core/theme/app_theme.dart';
import 'package:midad/core/theme/app_typography.dart';
import 'package:midad/core/utils/format.dart';
import 'package:midad/core/widgets/common.dart';
import 'package:midad/data/models/models.dart';
import 'package:midad/data/repositories/midad_store.dart';
import 'package:midad/features/library/library_screen.dart';
import 'package:midad/data/reliability/editor_draft_file.dart';
import 'package:midad/features/onboarding/onboarding_screen.dart';
import 'package:midad/features/writing/writing_screen.dart';

Widget _app(Widget home, {bool disableAnimations = false, Key? key}) {
  return MaterialApp(
    key: key,
    theme: AppTheme.light(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: media.copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
      );
    },
    home: home,
  );
}

void main() {
  group('AppMotion', () {
    testWidgets('preference and system both reduce motion', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(AppMotion.isReduced(captured), isFalse);
      expect(AppMotion.isReduced(captured, preference: true), isTrue);
      expect(AppMotion.duration(captured, true), Duration.zero);
      expect(AppMotion.duration(captured, false), AppMotion.normal);

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
          disableAnimations: true,
        ),
      );
      expect(AppMotion.isReduced(captured), isTrue);
      expect(AppMotion.duration(captured, false), Duration.zero);
    });

    testWidgets('FadeSlideIn is instant when animations are disabled', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const Scaffold(body: FadeSlideIn(child: Text('مرحبًا'))),
          disableAnimations: true,
        ),
      );
      final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacity.opacity, 1);
    });

    testWidgets('FadeSlideIn settles fully visible', (tester) async {
      await tester.pumpWidget(
        _app(const Scaffold(body: FadeSlideIn(child: Text('مرحبًا')))),
      );
      await tester.pumpAndSettle();
      final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacity.opacity, 1);
      expect(find.text('مرحبًا'), findsOneWidget);
    });

    testWidgets('page transition fades normally, is instant when reduced', (
      tester,
    ) async {
      Widget host({required bool reduced}) => _app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const Scaffold(body: Center(child: Text('الصفحة'))),
                ),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
        disableAnimations: reduced,
        // Fresh Navigator per phase.
        key: ValueKey(reduced),
      );

      await tester.pumpWidget(host(reduced: false));
      await tester.tap(find.text('افتح'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(FadeTransition), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.text('الصفحة'), findsOneWidget);

      await tester.pumpWidget(host(reduced: true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افتح'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('الصفحة'), findsOneWidget);
      // No fade is running for the pushed page under reduced motion.
      final fades = tester
          .widgetList<FadeTransition>(find.byType(FadeTransition))
          .where((f) => f.opacity.value < 1);
      expect(fades, isEmpty);
    });
  });

  group('typography consistency', () {
    test('every textTheme style is Amiri and scales with general size', () {
      final theme = AppTheme.light(generalSize: 20);
      final styles = <TextStyle?>[
        theme.textTheme.displayLarge,
        theme.textTheme.displayMedium,
        theme.textTheme.displaySmall,
        theme.textTheme.headlineLarge,
        theme.textTheme.headlineMedium,
        theme.textTheme.headlineSmall,
        theme.textTheme.titleLarge,
        theme.textTheme.titleMedium,
        theme.textTheme.titleSmall,
        theme.textTheme.bodyLarge,
        theme.textTheme.bodyMedium,
        theme.textTheme.bodySmall,
        theme.textTheme.labelLarge,
        theme.textTheme.labelMedium,
        theme.textTheme.labelSmall,
      ];
      for (final style in styles) {
        expect(style, isNotNull);
        expect(style!.fontFamily, AppTypography.fontFamily);
      }
      // 20/16 scale applied to the 16pt primary size.
      expect(theme.textTheme.bodyMedium!.fontSize, 20);
      expect(
        AppTheme.dark().textTheme.bodyMedium!.fontFamily,
        AppTypography.fontFamily,
      );
    });
  });

  group('countWords', () {
    test(
      'counts Arabic words and ignores markdown/punctuation-only tokens',
      () {
        expect(countWords(''), 0);
        expect(countWords('  '), 0);
        expect(countWords('أقرأ كتابًا جميلًا'), 3);
        expect(countWords('# عنوان\n- **كلمة** أخرى، — …'), 3);
        expect(countWords('صفحة ١٢ و 34'), 4);
      },
    );
  });

  group('empty state and onboarding', () {
    testWidgets('EmptyState shows title, message and working action', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: EmptyState(
              title: 'طاولتك خالية الآن',
              message: 'أضف كتابًا لتبدأ.',
              actionLabel: 'المكتبة',
              onAction: () => tapped = true,
            ),
          ),
        ),
      );
      expect(find.text('طاولتك خالية الآن'), findsOneWidget);
      await tester.tap(find.text('المكتبة'));
      expect(tapped, isTrue);
    });

    testWidgets('onboarding advances and keeps skip available', (tester) async {
      final store = MidadStore(useChannel: false);
      await store.load();
      var done = false;
      await tester.pumpWidget(
        _app(OnboardingScreen(store: store, onDone: () => done = true)),
      );
      expect(find.text('أهلًا بك في مِداد'), findsOneWidget);
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('على طاولتي'), findsWidgets);
      expect(done, isFalse);
      await tester.tap(find.text('تخطي'));
      await tester.pumpAndSettle();
      expect(done, isTrue);
    });
  });

  group('library filters', () {
    testWidgets('ownership filter becomes a removable active chip', (
      tester,
    ) async {
      final store = MidadStore(useChannel: false);
      await store.load();
      store.upsertBook(Book(title: 'كتابي', author: 'مؤلف'));
      store.upsertBook(
        Book(
          title: 'أمنية',
          author: 'مؤلف آخر',
          ownership: OwnershipStatus.wishlist,
        ),
      );
      await tester.pumpWidget(_app(LibraryScreen(store: store)));
      await tester.pumpAndSettle();
      expect(find.textContaining('كتابان'), findsWidgets);

      await tester.tap(find.text('التصنيف'));
      await tester.pumpAndSettle();
      // Ownership group in the filter sheet.
      await tester.tap(find.text('أتمنى اقتناءه').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();

      expect(find.text('أمنية'), findsWidgets);
      expect(find.text('مسح المرشحات'), findsOneWidget);
      await tester.tap(find.text('مسح المرشحات'));
      await tester.pumpAndSettle();
      expect(find.text('كتابي'), findsWidgets);
    });
  });

  group('writing editor', () {
    testWidgets('live word count and focus mode hide the tools', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('midad_visual_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = MidadStore(useChannel: false);
      await store.load();
      final entry = WritingEntry(
        id: 'w-visual',
        title: 'عنوان',
        body: 'كلمة أخرى ثالثة',
      );
      store.writings.add(entry);
      await tester.pumpWidget(
        _app(
          WritingEditorPage(
            store: store,
            existing: entry,
            draftStore: EditorDraftFileStore(
              directoryProvider: () async => dir,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('3 كلمة'), findsWidgets);
      expect(find.text('التصنيف'), findsWidgets);

      await tester.tap(find.byTooltip('وضع التركيز'));
      await tester.pumpAndSettle();
      expect(find.text('التصنيف'), findsNothing);
      expect(find.textContaining('3 كلمة'), findsWidgets);

      await tester.tap(find.byTooltip('إظهار الأدوات'));
      await tester.pumpAndSettle();
      expect(find.text('التصنيف'), findsWidgets);
    });
  });
}
