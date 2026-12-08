import 'package:app_base/core/di/injection.dart';
import 'package:app_base/core/router/app_routes.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_durations.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/widgets/app_empty_state.dart';
import 'package:app_base/core/widgets/app_error_state.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_state.dart';
import 'package:app_base/features/feed/presentation/widgets/feed_item_card.dart';
import 'package:app_base/features/feed/presentation/widgets/feed_loading_skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class FeedPage extends StatelessWidget {
  const FeedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<FeedCubit>()..load(),
      child: const _FeedView(),
    );
  }
}

class _FeedView extends StatelessWidget {
  const _FeedView();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Feed'),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: colors.textSecondary),
            tooltip: 'Debug actions',
            onSelected: (value) {
              if (value == 'simulate_error') {
                context.read<FeedCubit>().load(simulateError: true);
              } else if (value == 'reload') {
                context.read<FeedCubit>().load();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'reload',
                child: Text('Reload feed'),
              ),
              PopupMenuItem(
                value: 'simulate_error',
                child: Text('Simulate network error'),
              ),
            ],
          ),
        ],
      ),
      body: BlocBuilder<FeedCubit, FeedState>(
        builder: (context, state) {
          return AnimatedSwitcher(
            duration: AppDurations.fast,
            switchInCurve: AppDurations.easeOut,
            switchOutCurve: AppDurations.easeOut,
            child: switch (state) {
              FeedInitial() || FeedLoading() => const FeedLoadingSkeleton(),
              FeedEmpty() => AppEmptyState(
                  title: 'No services monitored',
                  subtitle: 'Pull down or tap below to refresh the feed.',
                  actionLabel: 'Refresh',
                  onAction: () => context.read<FeedCubit>().load(),
                ),
              FeedError(:final message) => AppErrorState(
                  message: message,
                  onRetry: () => context.read<FeedCubit>().load(),
                ),
              FeedLoaded() => _FeedLoadedBody(state: state),
            },
          );
        },
      ),
    );
  }
}

class _FeedLoadedBody extends StatelessWidget {
  const _FeedLoadedBody({required this.state});

  final FeedLoaded state;

  @override
  Widget build(BuildContext context) {
    final items = state.filteredItems;

    return RefreshIndicator(
      onRefresh: () => context.read<FeedCubit>().load(),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  _CategoryFilterChip(
                    label: 'All',
                    selected: state.activeCategory == null,
                    onTap: () => context.read<FeedCubit>().selectCategory(null),
                  ),
                  ...state.categories.map(
                    (category) => Padding(
                      padding: const EdgeInsets.only(left: AppSpacing.xs),
                      child: _CategoryFilterChip(
                        label: category,
                        selected: state.activeCategory == category,
                        onTap: () =>
                            context.read<FeedCubit>().selectCategory(category),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = items[index];
                return FeedItemCard(
                  item: item,
                  onTap: () => context.goNamed(
                    AppRoutes.feedDetailName,
                    pathParameters: {'id': item.id},
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: selected ? colors.accentMuted : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.sm),
        side: BorderSide(
          color: selected ? colors.accent : colors.border,
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          child: Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: selected ? colors.accent : colors.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
