import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../domain/feed_models.dart';
import 'badge_post_card.dart';
import 'milestone_post_card.dart';
import 'post_card.dart';
import 'walk_post_card.dart';

/// Dispatches a [FeedPost] to its matching card variant with a staggered
/// fade-up entrance animation.
class FeedPostItem extends StatelessWidget {
  const FeedPostItem({
    super.key,
    required this.post,
    required this.index,
    required this.heroScope,
    required this.onTap,
    required this.onLike,
    required this.onComment,
    required this.onCheer,
    required this.onShare,
  });

  final FeedPost post;
  final int index;
  final String heroScope;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onCheer;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final heroTag = post.heroTag(heroScope);
    final Widget card;

    switch (post.type) {
      case PostType.photo:
        card = PostCard(
          post: post,
          heroTag: heroTag,
          onTap: onTap,
          onLike: onLike,
          onComment: onComment,
          onCheer: onCheer,
          onShare: onShare,
        );
      case PostType.milestone:
        card = MilestonePostCard(
          post: post,
          heroTag: heroTag,
          onTap: onTap,
          onLike: onLike,
          onComment: onComment,
          onCheer: onCheer,
          onShare: onShare,
        );
      case PostType.badge:
        card = BadgePostCard(
          post: post,
          heroTag: heroTag,
          onTap: onTap,
          onLike: onLike,
          onComment: onComment,
          onCheer: onCheer,
          onShare: onShare,
        );
      case PostType.walk:
        card = WalkPostCard(
          post: post,
          heroTag: heroTag,
          onTap: onTap,
          onLike: onLike,
          onComment: onComment,
          onCheer: onCheer,
          onShare: onShare,
        );
    }

    // Stagger within each batch of 10 so initial and paginated cards animate
    // smoothly without long delays deep down the list.
    final staggerSlot = index % 6;
    return card
        .animate(delay: (staggerSlot * 55).ms)
        .fadeIn(duration: 300.ms, curve: Curves.easeOut)
        .slideY(
          begin: 0.08,
          end: 0,
          duration: 340.ms,
          curve: Curves.easeOutCubic,
        );
  }
}
