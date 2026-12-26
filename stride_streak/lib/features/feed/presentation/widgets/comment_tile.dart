import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'avatar_flame_badge.dart';

/// Displays a single comment or nested reply with like, reply, and optimistic
/// delete actions.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.onToggleLike,
    this.onReply,
    this.onDelete,
    this.isReply = false,
  });

  final FeedComment comment;
  final VoidCallback onToggleLike;
  final VoidCallback? onReply;
  final VoidCallback? onDelete;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(
        left: isReply ? AppSpacing.lg : 0,
        top: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarFlameBadge(
            initial: comment.authorInitial,
            streakDays: comment.authorStreak,
            accent: comment.authorAccent,
            size: isReply ? 32 : 38,
            showStreakCount: false,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.inputBorderRadius,
                border: Border.all(
                  color: colors.border,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          comment.authorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        formatRelativeTime(comment.createdAt),
                        style: textTheme.bodySmall?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    comment.text,
                    style: textTheme.bodyLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        excludeSemantics: true,
                        toggled: comment.isLiked,
                        label: comment.isLiked
                            ? 'Unlike comment, ${comment.likeCount} likes'
                            : 'Like comment, ${comment.likeCount} likes',
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onToggleLike();
                          },
                          borderRadius: AppRadius.fullBorderRadius,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xxs,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  comment.isLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 16,
                                  color: comment.isLiked
                                      ? colors.error
                                      : colors.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${comment.likeCount}',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontSize: 12,
                                    color: comment.isLiked
                                        ? colors.error
                                        : colors.textMuted,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (onReply != null) ...[
                        const SizedBox(width: AppSpacing.md),
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onReply!();
                          },
                          borderRadius: AppRadius.fullBorderRadius,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xxs,
                              vertical: 2,
                            ),
                            child: Text(
                              'Reply',
                              style: textTheme.labelMedium?.copyWith(
                                fontSize: 12,
                                color: colors.skyBlue,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (comment.isOwn && onDelete != null) ...[
                        const Spacer(),
                        Semantics(
                          button: true,
                          label: 'Delete comment',
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              onDelete!();
                            },
                            borderRadius: AppRadius.fullBorderRadius,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xxs,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                    color: colors.error,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Delete',
                                    style: textTheme.labelMedium?.copyWith(
                                      fontSize: 12,
                                      color: colors.error,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
