import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'avatar_flame_badge.dart';

/// Reusable author header row for all feed post card variants.
class PostHeader extends StatelessWidget {
  const PostHeader({
    super.key,
    required this.post,
    this.badgeLabel,
    this.badgeColor,
    this.onGradient = false,
  });

  final FeedPost post;
  final String? badgeLabel;
  final Color? badgeColor;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final titleColor = onGradient ? colors.onBrand : colors.textPrimary;
    final subtitleColor = onGradient
        ? colors.onBrand.withValues(alpha: 0.86)
        : colors.textMuted;

    return Row(
      children: [
        AvatarFlameBadge(
          initial: post.authorInitial,
          streakDays: post.authorStreak,
          accent: post.authorAccent,
          imageUrl: post.authorAvatarUrl,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      post.authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: titleColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (post.visibility == PostVisibility.followers) ...[
                    const SizedBox(width: AppSpacing.xxs),
                    Icon(
                      Icons.people_alt_rounded,
                      size: 14,
                      color: subtitleColor,
                    ),
                  ],
                ],
              ),
              Text(
                '${post.authorHandle} • ${formatRelativeTime(post.createdAt)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: subtitleColor),
              ),
            ],
          ),
        ),
        if (badgeLabel != null) ...[
          const SizedBox(width: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: onGradient
                  ? colors.onBrand.withValues(alpha: 0.22)
                  : (badgeColor ?? colors.primary).withValues(alpha: 0.14),
              borderRadius: AppRadius.fullBorderRadius,
            ),
            child: Text(
              badgeLabel!,
              style: textTheme.labelMedium?.copyWith(
                fontSize: 11,
                color: onGradient
                    ? colors.onBrand
                    : (badgeColor ?? colors.primary),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
