import 'package:app_base/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Deliberate typographic scale with tight line heights and tabular figures
/// for counters, timestamps, and metrics.
abstract final class AppTypography {
  static TextTheme buildTextTheme(AppColors colors) {
    return TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.15,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.4,
        color: colors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        height: 1.2,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.25,
        color: colors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: colors.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.48,
        fontWeight: FontWeight.w400,
        color: colors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: colors.textPrimary,
      ),
      labelSmall: TextStyle(
        fontSize: 11.5,
        height: 1.2,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: colors.textMuted,
      ),
    );
  }

  /// Apply to numeric counters, timers, and table values to prevent layout jitter.
  static TextStyle tabular(TextStyle base) {
    return base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
