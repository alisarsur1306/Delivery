import 'package:flutter/material.dart';

/// Design tokens for Delivery platform – inspired by Caffein, Coffee Shop, Food Delivery.
/// Use for consistent spacing, radius, and shadows across all apps.
class DesignTokens {
  DesignTokens._();

  // Animation durations
  static const Duration fastDuration = Duration(milliseconds: 150);
  static const Duration normalDuration = Duration(milliseconds: 200);
  static const Duration slowDuration = Duration(milliseconds: 300);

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
}
