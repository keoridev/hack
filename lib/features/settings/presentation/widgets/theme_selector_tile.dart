import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_durations.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:flutter/material.dart';

class ThemeSelectorTile extends StatelessWidget {
  const ThemeSelectorTile({
    required this.mode,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    final icon = switch (mode) {
      AppThemeMode.system => Icons.brightness_auto_outlined,
      AppThemeMode.dark => Icons.dark_mode_outlined,
      AppThemeMode.light => Icons.light_mode_outlined,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? colors.accent : colors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                mode.label,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            AnimatedOpacity(
              duration: AppDurations.fast,
              opacity: selected ? 1 : 0,
              child: Icon(
                Icons.check_rounded,
                size: 18,
                color: colors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
