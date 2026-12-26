import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/theme.dart';

/// Single shimmering skeleton card matching the layout of a feed post.
class FeedSkeletonCard extends StatelessWidget {
  const FeedSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final baseColor = colors.border;
    final highlightColor = colors.surface;

    Widget bar({required double height, double? width, double radius = 8}) {
      return Container(
        height: height,
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: AppSizes.avatarSm,
                  height: AppSizes.avatarSm,
                  decoration: BoxDecoration(
                    color: baseColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(height: 14, width: 132),
                      const SizedBox(height: AppSpacing.xs),
                      bar(height: 11, width: 92),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            bar(height: 184, radius: AppRadius.input),
            const SizedBox(height: AppSpacing.sm),
            bar(height: 14),
            const SizedBox(height: AppSpacing.xs),
            bar(height: 14, width: 210),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                bar(height: 24, width: 58, radius: AppRadius.full),
                const SizedBox(width: AppSpacing.sm),
                bar(height: 24, width: 58, radius: AppRadius.full),
                const Spacer(),
                bar(height: 28, width: 96, radius: AppRadius.full),
              ],
            ),
          ],
        ),
      ),
    )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          duration: 1200.ms,
          color: highlightColor.withValues(alpha: 0.72),
        );
  }
}
