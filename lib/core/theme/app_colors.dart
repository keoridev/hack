import 'package:flutter/material.dart';

/// Semantic color tokens exposed via [ThemeExtension].
/// Styled strictly after the «Альянс Алтын» brandbook (Bauns):
/// Yellow #FCB018, Orange #FF760D, Norm #00948D, Alarm #E22D00.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentMuted,
    required this.brandYellow,
    required this.success,
    required this.warning,
    required this.error,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentMuted;
  final Color brandYellow;
  final Color success;
  final Color warning;
  final Color error;

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF760D), Color(0xFFFCB018)],
  );

  static const LinearGradient activeCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF760D), Color(0xFFFCB018), Color(0xFFFFE5A8)],
    stops: [0.0, 0.65, 1.0],
  );

  static const LinearGradient natureGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5F88BD), Color(0xFF8CA3BE), Color(0xFFA3947E)],
  );

  static const dark = AppColors(
    background: Color(0xFF0E0E0F),
    surface: Color(0xFF17171A),
    surfaceElevated: Color(0xFF222226),
    border: Color(0x1AFFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA7A7A7),
    textMuted: Color(0xFF767676),
    accent: Color(0xFFFF760D),
    accentMuted: Color(0x29FF760D),
    brandYellow: Color(0xFFFCB018),
    success: Color(0xFF00948D),
    warning: Color(0xFFFCB018),
    error: Color(0xFFE22D00),
  );

  static const light = AppColors(
    background: Color(0xFFF8F8F8),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF1F1F1),
    border: Color(0xFFE5E5E5),
    borderStrong: Color(0xFFCFCFCF),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF333333),
    textMuted: Color(0xFF646464),
    accent: Color(0xFFFF760D),
    accentMuted: Color(0x1FFF760D),
    brandYellow: Color(0xFFFCB018),
    success: Color(0xFF00948D),
    warning: Color(0xFFFCB018),
    error: Color(0xFFE22D00),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentMuted,
    Color? brandYellow,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentMuted: accentMuted ?? this.accentMuted,
      brandYellow: brandYellow ?? this.brandYellow,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentMuted: Color.lerp(accentMuted, other.accentMuted, t)!,
      brandYellow: Color.lerp(brandYellow, other.brandYellow, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

extension AppColorsBuildContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
