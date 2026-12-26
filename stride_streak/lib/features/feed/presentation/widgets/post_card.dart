import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';
import 'post_action_bar.dart';
import 'post_header.dart';
import 'post_photo_view.dart';

/// Standard social feed post card with avatar + flame badge, photo, caption,
/// and interactive action bar.
class PostCard extends StatelessWidget {
  const PostCard({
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
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.cardBorderRadius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PostHeader(post: post),
              const SizedBox(height: AppSpacing.sm),
              PostPhotoView(
                photoTheme: post.photoTheme,
                photoBytes: post.photoBytes,
                imageUrl: post.imageUrl,
                locationLabel: post.photoLocationLabel,
                heroTag: heroTag,
              ),
              if (post.caption.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  post.caption,
                  style: textTheme.bodyLarge,
                ),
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
