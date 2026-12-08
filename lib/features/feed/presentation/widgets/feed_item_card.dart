import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/theme/app_typography.dart';
import 'package:app_base/core/utils/formatters.dart';
import 'package:app_base/core/widgets/app_card.dart';
import 'package:app_base/features/feed/domain/entities/feed_item.dart';
import 'package:flutter/material.dart';

class FeedItemCard extends StatelessWidget {
  const FeedItemCard({
    required this.item,
    required this.onTap,
    super.key,
  });

  final FeedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    final statusColor = switch (item.status) {
      FeedItemStatus.operational => colors.success,
      FeedItemStatus.degraded => colors.warning,
      FeedItemStatus.maintenance => colors.accent,
    };

    final statusLabel = switch (item.status) {
      FeedItemStatus.operational => 'Operational',
      FeedItemStatus.degraded => 'Degraded',
      FeedItemStatus.maintenance => 'Maintenance',
    };

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  item.category,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    statusLabel,
                    style: textTheme.labelSmall?.copyWith(color: statusColor),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                Formatters.relativeTime(item.updatedAt),
                style: AppTypography.tabular(textTheme.labelSmall!),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            item.title,
            style: textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            item.summary,
            style: textTheme.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.sm),
          Divider(color: colors.border),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              _MetricLabel(
                label: 'Latency',
                value: '${item.latencyMs} ms',
              ),
              const SizedBox(width: AppSpacing.lg),
              _MetricLabel(
                label: 'Uptime',
                value: '${item.uptimePercent.toStringAsFixed(2)}%',
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricLabel extends StatelessWidget {
  const _MetricLabel({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: textTheme.labelSmall,
        ),
        Text(
          value,
          style: AppTypography.tabular(
            textTheme.labelSmall!.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
