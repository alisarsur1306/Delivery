import 'package:flutter/material.dart';

/// Design tokens for Delivery platform – inspired by Caffein, Coffee Shop, Food Delivery.
/// Use for consistent spacing, radius, and shadows across all apps.
class DesignTokens {
  DesignTokens._();

  // Animation durations
  static const Duration fastDuration = Duration(milliseconds: 150);
  static const Duration normalDuration = Duration(milliseconds: 200);
  static const Duration slowDuration = Duration(milliseconds: 300);

  /// Display duration for SnackBars — long enough for users to read.
  static const Duration snackBarDuration = Duration(seconds: 4);

  // Sizes (dp)
  static const double inputFieldHeight = 48.0;
  static const double iconSizeSmall = 16.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;

  // Radius (px)
  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 20;
  static const double radiusXl = 24;

  // Spacing (px)
  static const double spacingXs = 4;
  static const double spacingSm = 8;
  static const double spacingMd = 12;
  static const double spacingLg = 16;
  static const double spacingXl = 24;
  static const double spacing2Xl = 32;

  /// Card shadow (Caffein / Coffee Shop style)
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: 0.06),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  /// Light surface colors for customer_app (Caffein warm tone)
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowestLight = Color(0xFFF8FAF9);
  static const Color surfaceContainerHighestLight = Color(0xFFEEF2F1);
  static const Color onSurfaceLight = Color(0xFF1A1A1A);
  static const Color onSurfaceVariantLight = Color(0xFF757575);

  /// Dark surface colors
  static const Color surfaceDark = Color(0xFF1E1E1E);
  static const Color surfaceContainerLowestDark = Color(0xFF121212);
  static const Color surfaceContainerHighestDark = Color(0xFF2D2D2D);
  static const Color onSurfaceDark = Color(0xFFE8E8E8);
  static const Color onSurfaceVariantDark = Color(0xFF9E9E9E);

  /// Primary container for badges (Caffein)
  static const Color primaryContainerLight = Color(0xFFE6F7F2);

  // --- Semantic colors ---

  /// Success (green)
  static const Color successLight = Color(0xFF2E7D32);
  static const Color successDark = Color(0xFF66BB6A);

  /// Warning (amber)
  static const Color warningLight = Color(0xFFF57F17);
  static const Color warningDark = Color(0xFFFFCA28);

  /// Error (red) — complement Material's errorColor
  static const Color errorLight = Color(0xFFC62828);
  static const Color errorDark = Color(0xFFEF5350);

  /// Border / divider
  static const Color borderLight = Color(0xFFE0E0E0);
  static const Color borderDark = Color(0xFF424242);

  /// Disabled / inactive
  static const Color disabledLight = Color(0xFFBDBDBD);
  static const Color disabledDark = Color(0xFF616161);

  // --- Restaurant card tokens ---

  /// Card elevation for restaurant cards.
  static const double cardElevation = 2.0;

  /// Restaurant card image height in non-compact (list) mode.
  static const double restaurantCardImageHeight = 168.0;

  /// Height for category pill chips.
  static const double categoryChipHeight = 40.0;

  /// Bottom gradient overlay for restaurant card image (transparent → 60% black).
  /// Uses [Alignment] (not [AlignmentDirectional]) per project ShaderMask convention
  /// — gradient paint callbacks have no [Directionality] context.
  static LinearGradient get imageOverlayGradient => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Color(0x99000000)],
      );

  /// Accent colors per category (key = translation key suffix from home_screen._kCategoryKeys).
  static const Map<String, Color> categoryColors = {
    'catAll': Color(0xFF2E7D32),     // green (primary)
    'catPizza': Color(0xFFC62828),   // red
    'catBurgers': Color(0xFFE65100), // deep orange
    'catAsian': Color(0xFF00695C),   // teal
    'catCoffee': Color(0xFF4E342E),  // brown
    'catSushi': Color(0xFF1565C0),   // blue
  };
}
