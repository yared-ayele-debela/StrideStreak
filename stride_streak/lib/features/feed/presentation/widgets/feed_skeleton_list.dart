import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import 'feed_skeleton_card.dart';

/// Scrollable list of shimmering [FeedSkeletonCard] placeholders shown while
/// the feed is loading.
class FeedSkeletonList extends StatelessWidget {
  const FeedSkeletonList({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xl * 2,
      ),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, _) => const FeedSkeletonCard(),
    );
  }
}
