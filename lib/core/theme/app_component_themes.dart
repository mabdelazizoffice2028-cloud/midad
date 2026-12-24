import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Component themes + button size tokens (BRD §3.2: 52/44/36, 48dp icons).
class AppComponentThemes {
  AppComponentThemes._();
  static const buttonLarge = 52.0;
  static const buttonMedium = 44.0;
  static const buttonSmall = 36.0;
  static const iconTarget = 48.0;

  static ButtonStyle primary(AppPalette p, {double height = buttonMedium}) =>
      FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl - 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: AppTypography.primary,
          fontWeight: FontWeight.bold,
        ),
      );

  static ButtonStyle secondary(AppPalette p, {double height = buttonMedium}) =>
      OutlinedButton.styleFrom(
        foregroundColor: p.heading,
        backgroundColor: p.surface,
        side: BorderSide(color: p.border),
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl - 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: AppTypography.primary,
        ),
      );

  static InputDecorationTheme input(AppPalette p) => InputDecorationTheme(
    filled: true,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    fillColor: p.surface,
    labelStyle: TextStyle(fontFamily: AppTypography.fontFamily, color: p.muted),
    hintStyle: TextStyle(fontFamily: AppTypography.fontFamily, color: p.muted),
    border: OutlineInputBorder(
      borderRadius: AppRadius.input,
      borderSide: BorderSide(color: p.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: AppRadius.input,
      borderSide: BorderSide(color: p.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: AppRadius.input,
      borderSide: BorderSide(color: p.primary, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: AppRadius.input,
      borderSide: BorderSide(color: p.danger),
    ),
  );

  static ChipThemeData chip(AppPalette p) => ChipThemeData(
    backgroundColor: p.surface,
    selectedColor: p.primary,
    disabledColor: p.surfaceAlt,
    side: BorderSide(color: p.border),
    labelStyle: TextStyle(fontFamily: AppTypography.fontFamily, color: p.text),
    secondaryLabelStyle: TextStyle(
      fontFamily: AppTypography.fontFamily,
      color: p.onPrimary,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    showCheckmark: false,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
  );

  static CardThemeData card(AppPalette p) => CardThemeData(
    color: p.surface,
    elevation: 1,
    shadowColor: p.heading.withValues(alpha: 0.10),
    margin: const EdgeInsets.only(bottom: AppSpacing.md),
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.card,
      side: BorderSide(color: p.border.withValues(alpha: 0.6)),
    ),
  );

  static NavigationBarThemeData navigation(AppPalette p) =>
      NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.softSurface,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        elevation: 2,
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: AppTypography.metadata + 1,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.bold
                : FontWeight.normal,
            color: states.contains(WidgetState.selected) ? p.primary : p.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? p.primary : p.muted,
            size: 24,
          ),
        ),
      );

  static AppBarTheme appBar(AppPalette p) => AppBarTheme(
    backgroundColor: p.background,
    foregroundColor: p.heading,
    centerTitle: true,
    elevation: 0,
    titleTextStyle: TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: AppTypography.sectionHeading,
      fontWeight: FontWeight.bold,
      color: p.heading,
    ),
    iconTheme: IconThemeData(color: p.heading),
  );

  static BottomSheetThemeData sheet(AppPalette p) => BottomSheetThemeData(
    backgroundColor: p.surface,
    shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    showDragHandle: true,
  );

  static DialogThemeData dialog(AppPalette p) => DialogThemeData(
    backgroundColor: p.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    titleTextStyle: TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: AppTypography.cardTitle,
      fontWeight: FontWeight.bold,
      color: p.heading,
    ),
    contentTextStyle: TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: AppTypography.primary,
      color: p.text,
      height: 1.6,
    ),
  );
}
