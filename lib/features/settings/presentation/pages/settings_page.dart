import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/widgets/app_card.dart';
import 'package:app_base/features/settings/domain/entities/app_theme_mode.dart';
import 'package:app_base/features/settings/presentation/cubit/theme_cubit.dart';
import 'package:app_base/features/settings/presentation/cubit/theme_state.dart';
import 'package:app_base/features/settings/presentation/widgets/theme_selector_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xxs,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              'APPEARANCE',
              style: textTheme.labelSmall,
            ),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: BlocBuilder<ThemeCubit, ThemeState>(
              builder: (context, state) {
                return Column(
                  children: [
                    for (int i = 0; i < AppThemeMode.values.length; i++) ...[
                      ThemeSelectorTile(
                        mode: AppThemeMode.values[i],
                        selected: state.mode == AppThemeMode.values[i],
                        onTap: () => context
                            .read<ThemeCubit>()
                            .setTheme(AppThemeMode.values[i]),
                      ),
                      if (i < AppThemeMode.values.length - 1)
                        Divider(color: colors.border),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xxs,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              'ARCHITECTURE',
              style: textTheme.labelSmall,
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Clean Architecture Starter', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Feature-first layout with GetIt + Injectable, Dio, GoRouter, and BLoC/Cubit.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
