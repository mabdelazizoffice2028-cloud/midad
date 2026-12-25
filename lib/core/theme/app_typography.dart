import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Amiri only (BRD §2.6–2.7). Scale 32/26/22/18/16/14/12.
class AppTypography {
  AppTypography._();
  static const fontFamily = 'Amiri';
  static const display = 32.0;
  static const pageHeading = 26.0;
  static const sectionHeading = 22.0;
  static const cardTitle = 18.0;
  static const primary = 16.0;
  static const secondary = 14.0;
  static const metadata = 12.0;
  static const readingDefault = 18.0;
  static const readingMin = 16.0;
  static const readingMax = 28.0;

  static TextTheme textTheme(AppPalette p, double generalSize) {
    final s = generalSize / primary; // general size scales interface text
    TextStyle st(double size, Color c, {FontWeight? w, double h = 1.6}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size * s,
          color: c,
          fontWeight: w,
          height: h,
        );
    // Every Material slot is defined, all in Amiri on the same
    // 32/26/22/18/16/14/12 scale, so no widget ever falls back to a
    // platform default face or size. Headings take the heading colour,
    // body the text colour, small/labels the muted colour where they
    // are metadata.
    return TextTheme(
      displayLarge: st(display, p.heading, w: FontWeight.bold, h: 1.4),
      displayMedium: st(display, p.heading, w: FontWeight.bold, h: 1.4),
      displaySmall: st(pageHeading, p.heading, w: FontWeight.bold, h: 1.45),
      headlineLarge: st(pageHeading, p.heading, w: FontWeight.bold, h: 1.45),
      headlineMedium: st(pageHeading, p.heading, w: FontWeight.bold, h: 1.45),
      headlineSmall: st(sectionHeading, p.heading, w: FontWeight.bold, h: 1.5),
      titleLarge: st(sectionHeading, p.heading, w: FontWeight.bold, h: 1.5),
      titleMedium: st(cardTitle, p.heading, w: FontWeight.bold, h: 1.55),
      titleSmall: st(primary, p.heading, w: FontWeight.bold, h: 1.5),
      bodyLarge: st(cardTitle, p.text, h: 1.7),
      bodyMedium: st(primary, p.text, h: 1.65),
      bodySmall: st(secondary, p.muted, h: 1.6),
      labelLarge: st(primary, p.text, w: FontWeight.bold, h: 1.4),
      labelMedium: st(secondary, p.text, h: 1.4),
      labelSmall: st(metadata, p.muted, h: 1.4),
    );
  }

  static TextStyle quickAction(AppPalette p) =>
      TextStyle(fontWeight: FontWeight.bold, color: p.heading);

  static TextStyle reading(AppPalette p, double size) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    color: p.text,
    height: 1.85,
  );
  static TextStyle writing(AppPalette p, double size) => reading(p, size);
}
