import 'package:flutter/material.dart';

import '../../domain/constants.dart';

class AppTheme {
  static ThemeData build(String hexSeed, Brightness brightness) {
    final seed = parseHexColor(hexSeed);
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'TiroBangla',
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0D1310) : const Color(0xFFF2F5F2),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? const Color(0xFF151E19) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? const Color(0xFF24312A) : const Color(0xFFE1E8E3),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF0D1310) : const Color(0xFFF2F5F2),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFF24312A) : const Color(0xFFE1E8E3),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFF24312A) : const Color(0xFFE1E8E3),
          ),
        ),
      ),
    );
  }
}
