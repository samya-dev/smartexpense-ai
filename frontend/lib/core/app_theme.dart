import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MizaColors {
  static const Color primary = Color(0xFF7C3AED); // Electric Violet
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color secondary = Color(0xFFF9C846); // Warm Gold
  static const Color onSecondary = Color(0xFF111116);
  static const Color dockBg = Color(0xFF111116);
  static const Color onDock = Color(0xFFFFFFFF);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Category accents
  static const Color catFood = Color(0xFFF97316);
  static const Color catTransport = Color(0xFF06B6D4);
  static const Color catStudies = Color(0xFF8B5CF6);
  static const Color catLeisure = Color(0xFFEC4899);
  static const Color catHealth = Color(0xFF10B981);
  static const Color catHousing = Color(0xFF6366F1);
  static const Color catOther = Color(0xFF64748B);

  // Light surfaces
  static const Color lightSurface = Color(0xFFF6F6F8);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFEFEFF2);
  static const Color lightText = Color(0xFF111116);
  static const Color lightMuted = Color(0xFF646473);
  static const Color lightOutline = Color(0xFFE5E7EB);

  // Dark surfaces
  static const Color darkSurface = Color(0xFF09090D);
  static const Color darkCard = Color(0xFF14141A);
  static const Color darkElevated = Color(0xFF1E1E26);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkMuted = Color(0xFF9CA3AF);
  static const Color darkOutline = Color(0xFF262630);
  static const Color darkBorder = darkOutline;

  static Color forCategory(String category) => switch (category) {
        'food' => catFood,
        'transport' => catTransport,
        'studies' => catStudies,
        'leisure' => catLeisure,
        'health' => catHealth,
        'housing' => catHousing,
        _ => catOther,
      };
}

class AppTheme {
  // Backward-compatible aliases used by existing widgets
  static const Color primary = MizaColors.primary;
  static const Color secondary = MizaColors.secondary;
  static const Color lime = MizaColors.secondary;
  static const Color purple = MizaColors.primary;
  static const Color success = MizaColors.success;
  static const Color warning = MizaColors.warning;
  static const Color danger = MizaColors.error;

  static TextTheme _buildTextTheme(Color textColor, Color mutedColor) {
    final body = GoogleFonts.radioCanadaBigTextTheme().apply(
      bodyColor: textColor,
      displayColor: textColor,
    );
    return body.copyWith(
      displaySmall: GoogleFonts.redHatDisplay(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        height: 1.18,
        letterSpacing: -0.5,
        color: textColor,
      ),
      headlineMedium: GoogleFonts.redHatDisplay(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.3,
        color: textColor,
      ),
      headlineSmall: GoogleFonts.redHatDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.25,
        color: textColor,
      ),
      titleLarge: GoogleFonts.redHatDisplay(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.2,
        color: textColor,
      ),
      titleMedium: GoogleFonts.radioCanadaBig(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      bodyMedium: GoogleFonts.radioCanadaBig(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: textColor,
      ),
      bodySmall: GoogleFonts.radioCanadaBig(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: mutedColor,
      ),
      labelMedium: GoogleFonts.radioCanadaBig(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: textColor,
      ),
      labelSmall: GoogleFonts.sourceCodePro(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: mutedColor,
      ),
    );
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: MizaColors.primary,
      onPrimary: MizaColors.onPrimary,
      secondary: MizaColors.secondary,
      onSecondary: MizaColors.onSecondary,
      surface: MizaColors.lightCard,
      onSurface: MizaColors.lightText,
      error: MizaColors.error,
      outline: MizaColors.lightOutline,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: MizaColors.lightSurface,
      textTheme: _buildTextTheme(MizaColors.lightText, MizaColors.lightMuted),
      cardTheme: CardThemeData(
        color: MizaColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: MizaColors.lightOutline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizaColors.lightElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MizaColors.dockBg,
        contentTextStyle: GoogleFonts.radioCanadaBig(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: MizaColors.primary,
      onPrimary: MizaColors.onPrimary,
      secondary: MizaColors.secondary,
      onSecondary: MizaColors.onSecondary,
      surface: MizaColors.darkCard,
      onSurface: MizaColors.darkText,
      error: MizaColors.error,
      outline: MizaColors.darkOutline,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: MizaColors.darkSurface,
      textTheme: _buildTextTheme(MizaColors.darkText, MizaColors.darkMuted),
      cardTheme: CardThemeData(
        color: MizaColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: MizaColors.darkOutline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MizaColors.darkElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MizaColors.darkElevated,
        contentTextStyle: GoogleFonts.radioCanadaBig(
          color: MizaColors.darkText,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: MizaColors.darkOutline),
        ),
      ),
    );
  }
}