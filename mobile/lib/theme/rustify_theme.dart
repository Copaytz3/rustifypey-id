import 'package:flutter/material.dart';

enum RustifyThemeMode { liquidGlass, spotify, appleMusic }

class RustifyTheme {
  static String label(RustifyThemeMode mode) {
    switch (mode) {
      case RustifyThemeMode.liquidGlass:
        return 'Liquid Glass';
      case RustifyThemeMode.spotify:
        return 'Spotify';
      case RustifyThemeMode.appleMusic:
        return 'Apple Music';
    }
  }

  static ThemeData build(RustifyThemeMode mode) {
    final Color bg;
    final Color surface;
    final Color accent;
    switch (mode) {
      case RustifyThemeMode.liquidGlass:
        bg = const Color(0xFF0B1020);
        surface = const Color(0xFF161E34);
        accent = const Color(0xFF60A5FA);
        break;
      case RustifyThemeMode.spotify:
        bg = const Color(0xFF121212);
        surface = const Color(0xFF1E1E1E);
        accent = const Color(0xFF1DB954);
        break;
      case RustifyThemeMode.appleMusic:
        bg = const Color(0xFF161618);
        surface = const Color(0xFF232327);
        accent = const Color(0xFFFA2D48);
        break;
    }

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.dark(
        primary: accent,
        secondary: accent,
        surface: surface,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface.withValues(alpha: 0.92),
        indicatorColor: accent.withValues(alpha: 0.22),
      ),
    );
  }
}
