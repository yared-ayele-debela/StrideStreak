import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../domain/feed_models.dart';
import '../providers/feed_controller.dart';
import '../widgets/comment_tile.dart';
import '../widgets/comments_bottom_sheet.dart';
import '../widgets/post_action_bar.dart';
import '../widgets/post_header.dart';
import '../widgets/post_photo_view.dart';
import '../widgets/route_map_thumbnail.dart';

/// Full-screen Post Detail view with Hero media transition, full caption,
/// social interactions, and comments list + quick comment bar.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    this.heroScope = 'following',
  });

  final String postId;
  final String heroScope;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() async {
      if (!mounted) return;
      final notifier = ref.read(feedControllerProvider.notifier);
      if (ref.read(feedControllerProvider).postById(widget.postId) == null) {
        await notifier.loadPostById(widget.postId);
      }
      if (!mounted) return;
      await notifier.loadCommentsForPost(widget.postId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final postId = widget.postId;
    final heroScope = widget.heroScope;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final post = ref.watch(
      feedControllerProvider.select((s) => s.postById(postId)),
    );

    if (post == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Post')),
        body: Center(
          child: Text('Post not found.', style: textTheme.bodyLarge),
        ),
      );
    }

    final heroTag = post.heroTag(heroScope);

    return Scaffold(
      appBar: AppBar(
        title: Text(post.authorName),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PostHeader(post: post),
                  const SizedBox(height: AppSpacing.md),
                  _buildHeroMedia(context, post, heroTag),
                  if (post.type == PostType.walk) ...[
                    const SizedBox(height: AppSpacing.md),
                    _WalkDetailStatsCard(post: post),
                  ],
                  if (post.caption.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      post.caption,
                      style: textTheme.bodyLarge?.copyWith(fontSize: 17),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: PostActionBar(
                        post: post,
                        onLike: () => ref
                            .read(feedControllerProvider.notifier)
                            .toggleLike(post.id),
                        onComment: () =>
                            showCommentsBottomSheet(context, postId: post.id),
                        onCheer: () {
                          ref
                              .read(feedControllerProvider.notifier)
                              .toggleCheer(post.id);
                        },
                        onShare: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Shared ${post.authorName}\'s post!',
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Comments (${post.totalCommentCount})',
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          showCommentsBottomSheet(context, postId: post.id);
                        },
                        icon: Icon(
                          Icons.add_comment_rounded,
                          size: AppSizes.iconSm,
                          color: colors.skyBlue,
                        ),
                        label: Text(
                          'Add comment',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.skyBlue,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (post.comments.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'No comments yet. Tap "Add comment" to start the conversation!',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    ...post.comments.map(
                      (comment) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CommentTile(
                            comment: comment,
                            onToggleLike: () => ref
                                .read(feedControllerProvider.notifier)
                                .toggleCommentLike(
                                  postId: post.id,
                                  commentId: comment.id,
                                ),
                            onReply: () => showCommentsBottomSheet(
                              context,
                              postId: post.id,
                            ),
                            onDelete: comment.isOwn
                                ? () => ref
                                      .read(feedControllerProvider.notifier)
                                      .deleteComment(
                                        postId: post.id,
                                        commentId: comment.id,
                                      )
                                : null,
                          ),
                          ...comment.replies.map(
                            (reply) => CommentTile(
                              comment: reply,
                              isReply: true,
                              onToggleLike: () => ref
                                  .read(feedControllerProvider.notifier)
                                  .toggleCommentLike(
                                    postId: post.id,
                                    commentId: reply.id,
                                    parentCommentId: comment.id,
                                  ),
                              onDelete: reply.isOwn
                                  ? () => ref
                                        .read(feedControllerProvider.notifier)
                                        .deleteComment(
                                          postId: post.id,
                                          commentId: reply.id,
                                          parentCommentId: comment.id,
                                        )
                                  : null,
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
      ),
    );
  }

  Widget _buildHeroMedia(
    BuildContext context,
    FeedPost post,
    String heroTag,
  ) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    switch (post.type) {
      case PostType.photo:
        return PostPhotoView(
          photoTheme: post.photoTheme,
          photoBytes: post.photoBytes,
          imageUrl: post.imageUrl,
          locationLabel: post.photoLocationLabel,
          heroTag: heroTag,
          aspectRatio: 4 / 3,
          borderRadius: AppRadius.cardBorderRadius,
        );
      case PostType.walk:
        return RouteMapThumbnail(
          distanceKm: post.walkDistanceKm ?? 5.0,
          durationMinutes: post.walkDurationMinutes ?? 48,
          routeName: post.walkRouteName,
          heroTag: heroTag,
          aspectRatio: 16 / 10,
        );
      case PostType.milestone:
        final formattedSteps = NumberFormat.decimalPattern().format(
          post.totalSteps ?? 250000,
        );
        final headline =
            post.milestoneHeadline ?? '${post.milestoneDays ?? 30}-DAY STREAK!';
        return Hero(
          tag: heroTag,
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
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
              child: Column(
                children: [
                  const FlameVector(size: 104)
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(0.95, 0.95),
                        end: const Offset(1.06, 1.08),
                        duration: 950.ms,
                      ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineLarge?.copyWith(
                      color: colors.onBrand,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    post.authorName,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.onBrand,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '$formattedSteps total steps',
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.onBrand,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case PostType.badge:
        final (accent, lip) = _badgeTierColors(post.badgeTier, colors);
        return Hero(
          tag: heroTag,
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: AppRadius.cardBorderRadius,
                border: Border.all(
                  color: accent,
                  width: AppSizes.borderWidthThick,
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: lip, width: 3),
                    ),
                    child: Icon(
                      _badgeEmblemIcon(post.badgeEmblem),
                      size: AppSizes.iconXl,
                      color: colors.onBrand,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    post.badgeTitle ?? 'Trail Champion',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  if (post.badgeSubtitle != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      post.badgeSubtitle!,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
    }
  }

  (Color, Color) _badgeTierColors(BadgeTier tier, AppColorsExtension colors) {
    switch (tier) {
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

  IconData _badgeEmblemIcon(BadgeEmblem emblem) {
    switch (emblem) {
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
}

class _WalkDetailStatsCard extends StatelessWidget {
  const _WalkDetailStatsCard({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formattedSteps = NumberFormat.decimalPattern().format(
      post.walkSteps ?? 6500,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _DetailStat(
              label: 'Distance',
              value: '${(post.walkDistanceKm ?? 5.0).toStringAsFixed(1)} km',
              color: colors.skyBlue,
              textTheme: textTheme,
            ),
            _DetailStat(
              label: 'Duration',
              value: '${post.walkDurationMinutes ?? 48} min',
              color: colors.primary,
              textTheme: textTheme,
            ),
            _DetailStat(
              label: 'Steps',
              value: formattedSteps,
              color: colors.streakOrange,
              textTheme: textTheme,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  const _DetailStat({
    required this.label,
    required this.value,
    required this.color,
    required this.textTheme,
  });

  final String label;
  final String value;
  final Color color;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: textTheme.headlineSmall?.copyWith(
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
