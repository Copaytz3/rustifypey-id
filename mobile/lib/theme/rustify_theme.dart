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
        bg = const Color(0xFF12101A);
        surface = const Color(0xFF1E1B2B);
        accent = const Color(0xFFC4B5FD); // Desktop Liquid Glass lavender accent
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
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: bg,
      colorScheme: ColorScheme.dark(
        primary: accent,
        onPrimary: const Color(0xFF12101A),
        secondary: accent,
        surface: surface,
        onSurface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.07),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12), width: 0.9),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: Colors.white,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
        thumbColor: Colors.white,
        trackHeight: 3.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: const Color(0xFF12101A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
