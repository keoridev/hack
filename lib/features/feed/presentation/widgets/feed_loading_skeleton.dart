import 'package:app_base/core/theme/app_spacing.dart';
import 'package:app_base/core/widgets/app_card.dart';
import 'package:app_base/core/widgets/app_skeleton.dart';
import 'package:flutter/material.dart';

class FeedLoadingSkeleton extends StatelessWidget {
  const FeedLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        return const AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppSkeleton(width: 72, height: 18),
                  Spacer(),
                  AppSkeleton(width: 56, height: 14),
                ],
              ),
              SizedBox(height: AppSpacing.sm),
              AppSkeleton(width: 210, height: 18),
              SizedBox(height: AppSpacing.xs),
              AppSkeleton(height: 14),
              SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  AppSkeleton(width: 68, height: 14),
                  SizedBox(width: AppSpacing.md),
                  AppSkeleton(width: 82, height: 14),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
