import 'package:flutter/material.dart';

/// The only place colors are defined in Midad.
///
/// Warm cream ground, calm blue, warm beige / gold / brown accents
/// (after the owner's design inspiration: cream, gold, brown).
/// Widgets must reference these constants — never raw `Color(0x…)` values.
class AppColors {
  AppColors._();

  static Color cream = Color(0xFFF7F0DF); // warm cream ground
  static Color card = Color(0xFFFFFAF0);
  static Color blue = Color(0xFF2E5A7B); // calm blue
  static Color blueLight = Color(0xFF3E7196);
  static Color blueSoft = Color(0xFFDCE8F0);
  static Color beige = Color(0xFFE8DCC4); // warm beige
  static Color sand = Color(0xFFF3EAD3); // highlighted card ground
  static Color gold = Color(0xFFB98A2F); // warm gold
  static Color brown = Color(0xFF6B4A2B); // warm brown
  static Color ink = Color(0xFF2B2620);
  static Color muted = Color(0xFF7A6F5E);
  static Color onBlue = Color(0xFFEAF1F6);
  static const danger = Colors.redAccent;

  /// Swap the whole palette (light / sepia / dark) in one place.
  static void apply(String theme) {
    final dark = theme == 'dark';
    final sepia = theme == 'sepia';
    cream = dark
        ? AppColorsDark.cream
        : sepia
        ? AppColorsSepia.cream
        : const Color(0xFFF7F0DF);
    card = dark
        ? AppColorsDark.card
        : sepia
        ? AppColorsSepia.card
        : const Color(0xFFFFFAF0);
    blue = dark
        ? AppColorsDark.blue
        : sepia
        ? AppColorsSepia.blue
        : const Color(0xFF2E5A7B);
    blueLight = dark
        ? AppColorsDark.blueLight
        : sepia
        ? AppColorsSepia.blueLight
        : const Color(0xFF3E7196);
    blueSoft = dark
        ? AppColorsDark.blueSoft
        : sepia
        ? AppColorsSepia.blueSoft
        : const Color(0xFFDCE8F0);
    beige = dark
        ? AppColorsDark.beige
        : sepia
        ? AppColorsSepia.beige
        : const Color(0xFFE8DCC4);
    sand = dark
        ? AppColorsDark.sand
        : sepia
        ? AppColorsSepia.sand
        : const Color(0xFFF3EAD3);
    gold = dark
        ? AppColorsDark.gold
        : sepia
        ? AppColorsSepia.gold
        : const Color(0xFFB98A2F);
    brown = dark
        ? AppColorsDark.brown
        : sepia
        ? AppColorsSepia.brown
        : const Color(0xFF6B4A2B);
    ink = dark
        ? AppColorsDark.ink
        : sepia
        ? AppColorsSepia.ink
        : const Color(0xFF2B2620);
    muted = dark
        ? AppColorsDark.muted
        : sepia
        ? AppColorsSepia.muted
        : const Color(0xFF7A6F5E);
    onBlue = dark
        ? AppColorsDark.onBlue
        : sepia
        ? AppColorsSepia.onBlue
        : const Color(0xFFEAF1F6);
  }
}

/// Night palette — same identity, deep blue-brown ground.
class AppColorsDark {
  AppColorsDark._();
  static Color cream = Color(0xFF171410);
  static Color card = Color(0xFF221D17);
  static Color blue = Color(0xFF7FA8C4);
  static Color blueLight = Color(0xFF5B87A6);
  static Color blueSoft = Color(0xFF2A3742);
  static Color beige = Color(0xFF3A3126);
  static Color sand = Color(0xFF2C251C);
  static Color gold = Color(0xFFD9B36A);
  static Color brown = Color(0xFFE3D3B8);
  static Color ink = Color(0xFFF0E8D8);
  static Color muted = Color(0xFFB3A68F);
  static Color onBlue = Color(0xFF10181F);
}

/// Warm paper / sepia palette.
class AppColorsSepia {
  AppColorsSepia._();
  static Color cream = Color(0xFFF1E3C8);
  static Color card = Color(0xFFF8EED6);
  static Color blue = Color(0xFF6B4A2B);
  static Color blueLight = Color(0xFF8A653D);
  static Color blueSoft = Color(0xFFE7D7B8);
  static Color beige = Color(0xFFE2CFA6);
  static Color sand = Color(0xFFEDDCBB);
  static Color gold = Color(0xFF9A741F);
  static Color brown = Color(0xFF54381E);
  static Color ink = Color(0xFF332619);
  static Color muted = Color(0xFF7D6A50);
  static Color onBlue = Color(0xFFF8EED6);
}
