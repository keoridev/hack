import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/theme/app_durations.dart';
import 'package:app_base/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Subtle pulsing skeleton placeholder for loading states.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadii.xs,
    super.key,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.skeleton,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          colors.surfaceElevated,
          colors.borderStrong,
          _controller.value * 0.6,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}
