import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_component_themes.dart';
import 'app_motion.dart';
import 'app_radius.dart';
import 'app_typography.dart';

/// Independent Light / Dark ThemeData (BRD §2.8). Sepia removed (§18.1.1);
/// a stored 'sepia' preference migrates to light in the data layer.
class AppTheme {
  AppTheme._();
  static const fontFamily = AppTypography.fontFamily;

  static ThemeData light({
    String accent = 'calmBlue',
    double generalSize = 16,
  }) => _build(
    AppPalette.light.withAccent(accent, false),
    Brightness.light,
    generalSize,
  );
  static ThemeData dark({
    String accent = 'calmBlue',
    double generalSize = 16,
  }) => _build(
    AppPalette.dark.withAccent(accent, true),
    Brightness.dark,
    generalSize,
  );

  static ThemeData _build(AppPalette p, Brightness b, double generalSize) {
    return ThemeData(
      brightness: b,
      useMaterial3: true,
      fontFamily: fontFamily,
      extensions: [p],
      colorScheme: ColorScheme(
        brightness: b,
        primary: p.primary,
        onPrimary: p.onPrimary,
        secondary: p.heading,
        onSecondary: p.background,
        error: p.danger,
        onError: p.background,
        surface: p.surface,
        onSurface: p.text,
      ),
      scaffoldBackgroundColor: p.background,
      // One quiet transition for every route in the app (fade + short
      // RTL-aware slide); reduced motion makes pushes instant.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: MidadPageTransitionsBuilder(),
          TargetPlatform.iOS: MidadPageTransitionsBuilder(),
          TargetPlatform.linux: MidadPageTransitionsBuilder(),
          TargetPlatform.macOS: MidadPageTransitionsBuilder(),
          TargetPlatform.windows: MidadPageTransitionsBuilder(),
          TargetPlatform.fuchsia: MidadPageTransitionsBuilder(),
        },
      ),
      textTheme: AppTypography.textTheme(p, generalSize),
      appBarTheme: AppComponentThemes.appBar(p),
      cardTheme: AppComponentThemes.card(p),
      chipTheme: AppComponentThemes.chip(p),
      inputDecorationTheme: AppComponentThemes.input(p),
      navigationBarTheme: AppComponentThemes.navigation(p),
      bottomSheetTheme: AppComponentThemes.sheet(p),
      dialogTheme: AppComponentThemes.dialog(p),
      filledButtonTheme: FilledButtonThemeData(
        style: AppComponentThemes.primary(p),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppComponentThemes.secondary(p),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.heading,
          minimumSize: const Size(0, AppComponentThemes.buttonSmall),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: AppTypography.primary,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.heading,
          minimumSize: const Size(
            AppComponentThemes.iconTarget,
            AppComponentThemes.iconTarget,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.heading,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.background,
          fontSize: 15,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        insetPadding: const EdgeInsets.all(16),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.softSurface,
        circularTrackColor: p.softSurface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.surfaceAlt,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        thumbColor: p.primary,
        inactiveTrackColor: p.softSurface,
      ),
    );
  }
}
