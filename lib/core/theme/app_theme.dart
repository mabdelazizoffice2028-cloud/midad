import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Midad's visual theme, built solely from [AppColors].
/// No colors or texts are defined in feature widgets.
class AppTheme {
  AppTheme._();

  static const fontFamily = 'NotoArabic';

  static ThemeData build(String theme) => ThemeData(
    brightness: theme == 'dark' ? Brightness.dark : Brightness.light,
    useMaterial3: true,
    fontFamily: fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      primary: AppColors.blue,
      secondary: AppColors.gold,
      surface: AppColors.card,
    ),
    scaffoldBackgroundColor: AppColors.cream,
    textTheme: TextTheme(
      bodyMedium: TextStyle(color: AppColors.ink, height: 1.6),
      bodyLarge: TextStyle(color: AppColors.ink, height: 1.7),
      titleMedium: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.cream,
      foregroundColor: AppColors.brown,
      centerTitle: true,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.brown,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 1,
      margin: EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.blue,
      foregroundColor: Colors.white,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.beige,
      labelTextStyle: WidgetStateProperty.all(
        TextStyle(fontFamily: fontFamily, fontSize: 12),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.card,
      selectedColor: AppColors.beige,
      side: BorderSide(color: AppColors.beige),
      labelStyle: TextStyle(fontFamily: fontFamily),
    ),
  );
}
