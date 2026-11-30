import 'package:flutter/material.dart';

abstract final class GameTheme {
  static const paper = Color(0xfffaf1df);
  static const card = Color(0xfffffaf0);
  static const ink = Color(0xff35291f);
  static const blue = Color(0xff2c536c);
  static const honey = Color(0xfff2ce8c);
  static const sky = Color(0xffc9dce8);
  static const apricot = Color(0xfff5caac);
  static const oat = Color(0xffead9bc);
  static const correct = Color(0xffbce1c1);
  static const wrong = Color(0xfff6c0b2);
  static const outline = Color(0xff816e5b);
  static const tiles = [honey, sky, apricot, oat];

  static ThemeData forLanguage(bool english) {
    final display = english ? 'Fredoka' : 'Baloo2';
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    const minimum = Size(64, 60);
    final scheme = ColorScheme.fromSeed(seedColor: blue).copyWith(
      primary: blue,
      onPrimary: Colors.white,
      primaryContainer: sky,
      onPrimaryContainer: ink,
      secondaryContainer: honey,
      onSecondaryContainer: ink,
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: const Color(0xff614e3f),
      surfaceContainerLow: card,
      surfaceContainerHigh: oat,
      outline: outline,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: paper,
      fontFamily: english ? 'Nunito' : 'NotoSansDevanagari',
      fontFamilyFallback: const ['Nunito', 'NotoSansDevanagari'],
      visualDensity: VisualDensity.standard,
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontFamily: display,
          fontSize: 34,
          height: 1.2,
        ),
        headlineSmall: TextStyle(
          fontFamily: display,
          fontSize: 28,
          height: 1.25,
        ),
        titleLarge: TextStyle(fontFamily: display, fontSize: 24, height: 1.25),
        titleMedium: const TextStyle(fontSize: 19, height: 1.35),
        bodyMedium: const TextStyle(fontSize: 17, height: 1.45),
        labelLarge: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        toolbarHeight: 64,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minimum,
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: blue,
        linearTrackColor: oat,
        linearMinHeight: 8,
        borderRadius: BorderRadius.circular(4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: shape,
      ),
      listTileTheme: const ListTileThemeData(
        minTileHeight: 64,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
}
