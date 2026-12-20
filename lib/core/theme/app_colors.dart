import 'package:flutter/material.dart';

/// Immutable BRD palette tokens (BRD §2.3–2.4). No global mutable state:
/// the active palette travels through [ThemeData] as a [ThemeExtension].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color softSurface;
  final Color primary;
  final Color heading;
  final Color text;
  final Color muted;
  final Color onPrimary;
  final Color border;
  final Color danger;
  final Color success;
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.softSurface,
    required this.primary,
    required this.heading,
    required this.text,
    required this.muted,
    required this.onPrimary,
    required this.border,
    required this.danger,
    required this.success,
  });

  static const light = AppPalette(
    background: Color(0xFFF7F5EF), // Warm Ivory
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE9E3D8), // Soft Beige
    softSurface: Color(0xFFDCE5ED), // Pale Blue
    primary: Color(0xFF7896B5), // Calm Blue
    heading: Color(0xFF344B65), // Deep Slate Blue
    text: Color(0xFF4A4A48), // Warm Charcoal
    muted: Color(0xFF6B6B66),
    // Deep slate on Calm Blue keeps AA contrast for button labels
    // (white on #7896B5 is ~3.1:1); documented adjustment per BRD §2.5.
    onPrimary: Color(0xFF1E2E40),
    border: Color(0xFFD8D2C4),
    danger: Color(0xFFB3261E),
    success: Color(0xFF2E6B4F),
  );

  static const dark = AppPalette(
    background: Color(0xFF202B36), // Dark Blue Gray
    surface: Color(0xFF2B3948), // Deep Blue Gray
    surfaceAlt: Color(0xFF2B3948),
    softSurface: Color(0xFF34465A),
    primary: Color(0xFF9BB6D2), // Light Calm Blue
    heading: Color(0xFFF1EEE7), // Light Ivory
    text: Color(0xFFF1EEE7),
    muted: Color(0xFFB5C0CB), // Muted Blue Gray
    onPrimary: Color(0xFF16222E),
    border: Color(0xFF41556B),
    danger: Color(0xFFF2B8B5),
    success: Color(0xFF9FD3B4),
  );

  /// Limited coordinated accent palette (BRD §9.2); Calm Blue default.
  static const accents = <String, Color>{
    'calmBlue': Color(0xFF7896B5),
    'sage': Color(0xFF8FA58B),
    'lavender': Color(0xFFA79BC0),
    'sand': Color(0xFFC2A878),
    'slate': Color(0xFF5B7A99),
  };
  static const accentsDark = <String, Color>{
    'calmBlue': Color(0xFF9BB6D2),
    'sage': Color(0xFFB3C7AE),
    'lavender': Color(0xFFC4BADB),
    'sand': Color(0xFFDCC49A),
    'slate': Color(0xFF93B2CC),
  };

  AppPalette withAccent(String name, bool isDark) {
    final c = (isDark ? accentsDark : accents)[name];
    return c == null ? this : copyWith(primary: c);
  }

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? softSurface,
    Color? primary,
    Color? heading,
    Color? text,
    Color? muted,
    Color? onPrimary,
    Color? border,
    Color? danger,
    Color? success,
  }) => AppPalette(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceAlt: surfaceAlt ?? this.surfaceAlt,
    softSurface: softSurface ?? this.softSurface,
    primary: primary ?? this.primary,
    heading: heading ?? this.heading,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    onPrimary: onPrimary ?? this.onPrimary,
    border: border ?? this.border,
    danger: danger ?? this.danger,
    success: success ?? this.success,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color f(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: f(background, other.background),
      surface: f(surface, other.surface),
      surfaceAlt: f(surfaceAlt, other.surfaceAlt),
      softSurface: f(softSurface, other.softSurface),
      primary: f(primary, other.primary),
      heading: f(heading, other.heading),
      text: f(text, other.text),
      muted: f(muted, other.muted),
      onPrimary: f(onPrimary, other.onPrimary),
      border: f(border, other.border),
      danger: f(danger, other.danger),
      success: f(success, other.success),
    );
  }
}

/// Named BRD tokens (immutable constants only).
class AppColors {
  AppColors._();
  static const warmIvory = Color(0xFFF7F5EF);
  static const calmBlue = Color(0xFF7896B5);
  static const deepSlateBlue = Color(0xFF344B65);
  static const softBeige = Color(0xFFE9E3D8);
  static const paleBlue = Color(0xFFDCE5ED);
  static const warmCharcoal = Color(0xFF4A4A48);
  static const darkBlueGray = Color(0xFF202B36);
  static const deepBlueGray = Color(0xFF2B3948);
  static const lightIvory = Color(0xFFF1EEE7);
  static const mutedBlueGray = Color(0xFFB5C0CB);
  static const lightCalmBlue = Color(0xFF9BB6D2);

  /// Generated-cover palette (calm, coordinated; no fabricated covers).
  static const coverPalette = [
    Color(0xFF7896B5),
    Color(0xFF8FA58B),
    Color(0xFFA79BC0),
    Color(0xFFC2A878),
    Color(0xFF5B7A99),
    Color(0xFF9B8B7A),
  ];
}

extension PaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
