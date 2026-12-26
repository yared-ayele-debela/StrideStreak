import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'post_action_bar.dart';
import 'post_header.dart';

/// Badge-earned post variant highlighting a newly unlocked StrideStreak badge.
class BadgePostCard extends StatelessWidget {
  const BadgePostCard({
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

  (Color, Color) _tierColors(AppColorsExtension colors) {
    switch (post.badgeTier) {
      case BadgeTier.gold:
        return (colors.gold, colors.goldLip);
      case BadgeTier.skyBlue:
        return (colors.skyBlue, colors.skyBlueLip);
      case BadgeTier.primary:
        return (colors.primary, colors.primaryLip);
      case BadgeTier.streakOrange:
        return (colors.streakOrange, colors.streakOrangeLip);
    }
  }

  IconData _emblemIcon() {
    switch (post.badgeEmblem) {
      case BadgeEmblem.trophy:
        return Icons.emoji_events_rounded;
      case BadgeEmblem.sunrise:
        return Icons.wb_sunny_rounded;
      case BadgeEmblem.bolt:
        return Icons.bolt_rounded;
      case BadgeEmblem.mountain:
        return Icons.terrain_rounded;
      case BadgeEmblem.shield:
        return Icons.shield_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final (accent, lip) = _tierColors(colors);

    return Card(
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
                badgeLabel: 'BADGE EARNED',
                badgeColor: lip,
              ),
              const SizedBox(height: AppSpacing.sm),
              Hero(
                tag: heroTag,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: AppRadius.inputBorderRadius,
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                        width: AppSizes.borderWidthThick,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: AppSizes.avatarLg,
                          height: AppSizes.avatarLg,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: lip,
                              width: 3,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            _emblemIcon(),
                            size: AppSizes.iconLg,
                            color: colors.onBrand,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UNLOCKED NEW BADGE',
                                style: textTheme.labelMedium?.copyWith(
                                  fontSize: 11,
                                  color: lip,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                post.badgeTitle ?? 'Trail Champion',
                                style: textTheme.headlineSmall,
                              ),
                              if (post.badgeSubtitle != null &&
                                  post.badgeSubtitle!.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  post.badgeSubtitle!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.textPrimary.withValues(
                                      alpha: 0.78,
                                    ),
                                  ),
                                ),
                              ],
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
                Text(post.caption, style: textTheme.bodyLarge),
              ],
              const SizedBox(height: AppSpacing.sm),
              PostActionBar(
                post: post,
                onLike: onLike,
                onComment: onComment,
                onCheer: onCheer,
                onShare: onShare,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
