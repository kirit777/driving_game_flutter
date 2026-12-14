import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgDark = Color(0xFF0A0F1A);
  static const Color surface = Color(0xFF121A2A);
  static const Color surfaceElevated = Color(0xFF1A2438);
  static const Color border = Color(0xFF26334D);

  static const Color accentBlue = Color(0xFF38BDF8);
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF59E0B);
  static const Color dangerRed = Color(0xFFEF4444);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      primaryColor: accentBlue,
      colorScheme: const ColorScheme.dark(
        primary: accentBlue,
        secondary: emerald,
        surface: surface,
        error: dangerRed,
      ),
      fontFamily: 'SF Pro Display',
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accentBlue,
        inactiveTrackColor: border,
        thumbColor: textPrimary,
        overlayColor: accentBlue.withValues(alpha: 0.2),
        trackHeight: 4,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentBlue,
          foregroundColor: const Color(0xFF08101C),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        ),
      ),
    );
  }
}