import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../domain/feed_models.dart';
import 'post_action_bar.dart';
import 'post_header.dart';

/// Orange-to-yellow gradient milestone card celebrating major streak achievements
/// (e.g. "30-DAY STREAK!") with a big animated flame, user's name, and total steps.
class MilestonePostCard extends StatelessWidget {
  const MilestonePostCard({
    super.key,
    required this.post,
    required this.heroTag,
    required this.onTap,
    required this.onLike,
    required this.onComment,
    required this.onCheer,
    required this.onShare,
  });

  final FeedPost post;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onCheer;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formattedSteps = NumberFormat.decimalPattern().format(
      post.totalSteps ?? 250000,
    );
    final headline =
        post.milestoneHeadline ?? '${post.milestoneDays ?? 30}-DAY STREAK!';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.streakOrange, colors.gold],
        ),
        borderRadius: AppRadius.cardBorderRadius,
        border: Border.all(
          color: colors.streakOrangeLip,
          width: AppSizes.borderWidthThick,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.cardBorderRadius,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PostHeader(
                  post: post,
                  badgeLabel: 'MILESTONE',
                  onGradient: true,
                ),
                const SizedBox(height: AppSpacing.md),
                Hero(
                  tag: heroTag,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.lg,
                      ),
                      decoration: BoxDecoration(
                        color: colors.onBrand.withValues(alpha: 0.16),
                        borderRadius: AppRadius.inputBorderRadius,
                        border: Border.all(
                          color: colors.onBrand.withValues(alpha: 0.28),
                          width: AppSizes.borderWidth,
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.onBrand.withValues(alpha: 0.24),
                            ),
                            alignment: Alignment.center,
                            child: const FlameVector(size: 74)
                                .animate(onPlay: (c) => c.repeat(reverse: true))
                                .scale(
                                  begin: const Offset(0.94, 0.94),
                                  end: const Offset(1.06, 1.08),
                                  duration: 950.ms,
                                  curve: Curves.easeInOut,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            headline,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineLarge?.copyWith(
                              color: colors.onBrand,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            post.authorName,
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium?.copyWith(
                              color: colors.onBrand.withValues(alpha: 0.95),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.onBrand.withValues(alpha: 0.22),
                              borderRadius: AppRadius.fullBorderRadius,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.directions_walk_rounded,
                                  size: AppSizes.iconXs,
                                  color: colors.onBrand,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Flexible(
                                  child: Text(
                                    '$formattedSteps total steps',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      color: colors.onBrand,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (post.caption.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    post.caption,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.onBrand,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                PostActionBar(
                  post: post,
                  onLike: onLike,
                  onComment: onComment,
                  onCheer: onCheer,
                  onShare: onShare,
                  onGradient: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
