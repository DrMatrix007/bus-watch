import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color backgroundColor = Color(0xFF0A0E17);
  static const Color primaryColor = Color(0xFF00E5FF);
  static const Color secondaryColor = Color(0xFF7C4DFF);

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: primaryColor,
      primary: primaryColor,
      secondary: secondaryColor,
      surface: backgroundColor,
    );

    final baseTextTheme = GoogleFonts.rubikTextTheme(ThemeData.dark().textTheme);
    final displayTextTheme = GoogleFonts.orbitronTextTheme(baseTextTheme);
    final textTheme = baseTextTheme.copyWith(
      displayLarge: displayTextTheme.displayLarge,
      displayMedium: displayTextTheme.displayMedium,
      displaySmall: displayTextTheme.displaySmall,
      headlineLarge: displayTextTheme.headlineLarge,
      headlineMedium: displayTextTheme.headlineMedium,
      headlineSmall: displayTextTheme.headlineSmall,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF131A2A),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }

  static BoxDecoration glowDecoration({double borderRadius = 16}) {
    return BoxDecoration(
      gradient: const LinearGradient(colors: [primaryColor, secondaryColor]),
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: [
        BoxShadow(color: primaryColor.withValues(alpha: 0.35), blurRadius: 16, spreadRadius: 1),
      ],
    );
  }
}
