import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'design_tokens.dart';

/// Per-app color scheme presets.
enum AppColorScheme {
  customer(Color(0xFF2E7D32)), // green
  courier(Color(0xFFF57F17)),  // orange
  admin(Color(0xFF3949AB)),    // indigo
  partner(Color(0xFF2E7D32));  // green

  const AppColorScheme(this.seedColor);
  final Color seedColor;
}

/// Semantic design system for Delivery platform (Israel 2026).
/// Inspired by Caffein, Coffee Shop, Food Delivery templates.
/// Heebo for headings/buttons, Assistant for body; RTL-friendly; Light/Dark.
class AppTheme {
  AppTheme._();

  static const double _hebrewLineHeight = 1.4;

  static ThemeData getAppTheme({
    required bool isDark,
    Color? seedColor,
    AppColorScheme? scheme,
  }) {
    final seed = seedColor ?? scheme?.seedColor ?? Colors.blue;
    final colorScheme = isDark
        ? ColorScheme.fromSeed(
            seedColor: seed,
            brightness: Brightness.dark,
            primary: seed,
          )
        : ColorScheme.fromSeed(
            seedColor: seed,
            brightness: Brightness.light,
            primary: seed,
          );

    final heebo = GoogleFonts.heeboTextTheme();
    final assistant = GoogleFonts.assistantTextTheme();

    final textTheme = TextTheme(
      displayLarge: heebo.displayLarge?.copyWith(height: _hebrewLineHeight),
      displayMedium: heebo.displayMedium?.copyWith(height: _hebrewLineHeight),
      displaySmall: heebo.displaySmall?.copyWith(height: _hebrewLineHeight),
      headlineLarge: heebo.headlineLarge?.copyWith(height: _hebrewLineHeight),
      headlineMedium: heebo.headlineMedium?.copyWith(height: _hebrewLineHeight),
      headlineSmall: heebo.headlineSmall?.copyWith(height: _hebrewLineHeight),
      titleLarge: heebo.titleLarge?.copyWith(height: _hebrewLineHeight),
      titleMedium: heebo.titleMedium?.copyWith(height: _hebrewLineHeight),
      titleSmall: heebo.titleSmall?.copyWith(height: _hebrewLineHeight),
      bodyLarge: assistant.bodyLarge?.copyWith(height: _hebrewLineHeight),
      bodyMedium: assistant.bodyMedium?.copyWith(height: _hebrewLineHeight),
      bodySmall: assistant.bodySmall?.copyWith(height: _hebrewLineHeight),
      labelLarge: heebo.labelLarge?.copyWith(height: _hebrewLineHeight),
      labelMedium: heebo.labelMedium?.copyWith(height: _hebrewLineHeight),
      labelSmall: heebo.labelSmall?.copyWith(height: _hebrewLineHeight),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      fontFamily: GoogleFonts.assistant().fontFamily,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 2,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontFamily: GoogleFonts.heebo().fontFamily,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        color: colorScheme.surface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? DesignTokens.surfaceContainerHighestDark
            : DesignTokens.surfaceContainerHighestLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontFamily: GoogleFonts.heebo().fontFamily,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
        ),
      ),
    );
  }
}
