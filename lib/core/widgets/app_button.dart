import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_durations.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// Tactile, restrained action button with consistent height and fast feedback.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.fullWidth = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onPressed != null && !isLoading;

    final backgroundColor = switch (variant) {
      AppButtonVariant.primary => colors.accent,
      AppButtonVariant.secondary => colors.surfaceElevated,
      AppButtonVariant.ghost => Colors.transparent,
    };

    final foregroundColor = switch (variant) {
      AppButtonVariant.primary => Colors.white,
      AppButtonVariant.secondary => colors.textPrimary,
      AppButtonVariant.ghost => colors.textSecondary,
    };

    final borderSide = switch (variant) {
      AppButtonVariant.primary => BorderSide.none,
      AppButtonVariant.secondary => BorderSide(color: colors.border),
      AppButtonVariant.ghost => BorderSide.none,
    };

    final child = AnimatedSwitcher(
      duration: AppDurations.fast,
      switchInCurve: AppDurations.easeOut,
      switchOutCurve: AppDurations.easeOut,
      child: isLoading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foregroundColor,
              ),
            )
          : Row(
              key: const ValueKey('content'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: foregroundColor),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foregroundColor,
                      ),
                ),
              ],
            ),
    );

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      height: 42,
      child: Material(
        color: enabled ? backgroundColor : backgroundColor.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          side: borderSide,
        ),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
