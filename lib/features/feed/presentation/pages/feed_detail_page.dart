import 'package:app_base/core/di/injection.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/theme/app_typography.dart';
import 'package:app_base/core/utils/formatters.dart';
import 'package:app_base/core/widgets/app_card.dart';
import 'package:app_base/core/widgets/app_error_state.dart';
import 'package:app_base/core/widgets/app_skeleton.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_detail_cubit.dart';
import 'package:app_base/features/feed/presentation/cubit/feed_detail_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FeedDetailPage extends StatelessWidget {
  const FeedDetailPage({required this.itemId, super.key});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<FeedDetailCubit>()..load(itemId),
      child: _FeedDetailView(itemId: itemId),
    );
  }
}

class _FeedDetailView extends StatelessWidget {
  const _FeedDetailView({required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service Details')),
      body: BlocBuilder<FeedDetailCubit, FeedDetailState>(
        builder: (context, state) {
          return switch (state) {
            FeedDetailInitial() ||
            FeedDetailLoading() =>
              const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeleton(width: 220, height: 24),
                    SizedBox(height: AppSpacing.sm),
                    AppSkeleton(height: 80),
                  ],
                ),
              ),
            FeedDetailError(:final message) => AppErrorState(
                message: message,
                onRetry: () => context.read<FeedDetailCubit>().load(itemId),
              ),
            FeedDetailLoaded(:final item) => _DetailBody(item: item),
          };
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    final statusColor = switch (item.status) {
      FeedItemStatus.operational => colors.success,
      FeedItemStatus.degraded => colors.warning,
      FeedItemStatus.maintenance => colors.accent,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(item.category.toUpperCase(), style: textTheme.labelSmall),
              const Spacer(),
              Text(
                'Updated ${Formatters.shortDate(item.updatedAt)}',
                style: AppTypography.tabular(textTheme.labelSmall!),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(item.title, style: textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(item.summary, style: textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppCard(
                  child: _StatBlock(
                    label: 'LATENCY (P95)',
                    value: '${item.latencyMs} ms',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppCard(
                  child: _StatBlock(
                    label: 'UPTIME (30D)',
                    value: '${item.uptimePercent.toStringAsFixed(2)}%',
                    valueColor: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Telemetry Notes', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(item.details, style: textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelSmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          value,
          style: AppTypography.tabular(
            textTheme.titleLarge!.copyWith(
              color: valueColor ?? colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
