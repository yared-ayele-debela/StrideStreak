import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'heart_burst_like_button.dart';

/// Social action row for feed posts: animated like, comment count, cheer, share.
class PostActionBar extends StatelessWidget {
  const PostActionBar({
    super.key,
    required this.post,
    required this.onLike,
    required this.onComment,
    required this.onCheer,
    required this.onShare,
    this.onGradient = false,
  });

  final FeedPost post;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onCheer;
  final VoidCallback onShare;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final muted = onGradient
        ? colors.onBrand.withValues(alpha: 0.9)
        : colors.textMuted;

    final cheerBg = post.isCheered
        ? (onGradient
              ? colors.onBrand.withValues(alpha: 0.28)
              : colors.streakOrange.withValues(alpha: 0.16))
        : (onGradient
              ? colors.onBrand.withValues(alpha: 0.16)
              : colors.background);
    final cheerBorder = post.isCheered
        ? (onGradient ? colors.onBrand : colors.streakOrange)
        : (onGradient
              ? colors.onBrand.withValues(alpha: 0.4)
              : colors.border);
    final cheerFg = onGradient
        ? colors.onBrand
        : (post.isCheered ? colors.streakOrange : colors.textPrimary);

    return Row(
      children: [
        HeartBurstLikeButton(
          isLiked: post.isLiked,
          count: post.likeCount,
          onTap: onLike,
          onGradient: onGradient,
        ),
        const SizedBox(width: AppSpacing.xxs),
        Semantics(
          button: true,
          excludeSemantics: true,
          label: 'Comments, ${post.totalCommentCount}',
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onComment();
            },
            borderRadius: AppRadius.fullBorderRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 20,
                    color: muted,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    '${post.totalCommentCount}',
                    style: textTheme.labelMedium?.copyWith(
                      color: muted,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xxs),
        Semantics(
          button: true,
          label: 'Share post',
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onShare();
            },
            borderRadius: AppRadius.fullBorderRadius,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Icon(
                Icons.ios_share_rounded,
                size: 20,
                color: muted,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                button: true,
                toggled: post.isCheered,
                label: post.isCheered
                    ? 'Cheered, ${post.cheerCount} cheers'
                    : 'Cheer ${post.authorName}, ${post.cheerCount} cheers',
                child: InkWell(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    onCheer();
                  },
                  borderRadius: AppRadius.fullBorderRadius,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: cheerBg,
                      borderRadius: AppRadius.fullBorderRadius,
                      border: Border.all(
                        color: cheerBorder,
                        width: AppSizes.borderWidth,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          post.isCheered
                              ? Icons.celebration_rounded
                              : Icons.waving_hand_rounded,
                          size: AppSizes.iconXs,
                          color: cheerFg,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          post.isCheered
                              ? 'Cheered • ${post.cheerCount}'
                              : 'Cheer • ${post.cheerCount}',
                          style: textTheme.labelMedium?.copyWith(
                            color: cheerFg,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
