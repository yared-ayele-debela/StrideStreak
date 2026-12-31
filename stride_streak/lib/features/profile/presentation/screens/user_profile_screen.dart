import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../cheers/presentation/providers/cheers_controller.dart';
import '../../../cheers/presentation/widgets/cheer_button.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../feed/presentation/providers/feed_controller.dart';
import '../../../feed/presentation/widgets/avatar_flame_badge.dart';
import '../../../feed/presentation/widgets/post_photo_view.dart';
import '../../../search/domain/search_models.dart';
import '../../../search/presentation/providers/social_graph_controller.dart';
import '../../../search/presentation/widgets/follow_morph_button.dart';
import '../widgets/profile_stats_row.dart';

/// Other user's profile screen featuring Hero avatar transition, Follow & Cheer
/// actions, Block/Report menu, and Private Profile locked state.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({
    super.key,
    required this.userId,
    this.heroTag,
    this.fallbackName,
    this.fallbackStreak,
    this.forcePrivate = false,
  });

  final String userId;
  final String? heroTag;
  final String? fallbackName;
  final int? fallbackStreak;
  final bool forcePrivate;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  @override
  void initState() {
    super.initState();
    final numericId = int.tryParse(widget.userId);
    if (numericId != null) {
      Future<void>.microtask(() {
        if (mounted) {
          ref.read(socialGraphProvider.notifier).loadPublicProfile(numericId);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.userId;
    final heroTag = widget.heroTag;
    final fallbackName = widget.fallbackName;
    final fallbackStreak = widget.fallbackStreak;
    final forcePrivate = widget.forcePrivate;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final graph = ref.watch(socialGraphProvider);
    final cheers = ref.watch(cheersControllerProvider);
    final feed = ref.watch(feedControllerProvider);

    final user =
        graph.userById(userId) ??
        SocialUser(
          id: userId,
          name: fallbackName ?? 'Trail Walker',
          username: (fallbackName ?? 'trail_walker')
              .toLowerCase()
              .replaceAll(' ', '_'),
          bio: 'Walking daily and climbing the weekly StrideStreak leagues.',
          initial: (fallbackName ?? 'T')[0].toUpperCase(),
          accent: FriendAccent.skyBlue,
          streakDays: fallbackStreak ?? 18,
          followersCount: 112,
          followingCount: 79,
          totalSteps: 528900,
          isPrivate: forcePrivate,
        );

    final isLockedPrivate =
        (user.isPrivate || forcePrivate) &&
        user.followStatus != FollowStatus.following;
    final gridPosts = feed.tabState(FeedTab.discover).posts.take(6).toList();

    final avatarWidget = AvatarFlameBadge(
      initial: user.initial,
      streakDays: user.streakDays,
      accent: user.accent,
      size: 74,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('@${user.username}'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (value) {
              HapticFeedback.selectionClick();
              if (value == 'block') {
                ref.read(socialGraphProvider.notifier).blockUser(user.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Blocked @${user.username}')),
                );
                context.pop();
              } else if (value == 'report') {
                ref
                    .read(socialGraphProvider.notifier)
                    .reportUser(user.id, reason: 'inappropriate');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Report submitted for @${user.username}. Thank you.',
                    ),
                  ),
                );
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Report'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    Icon(Icons.block_rounded, size: 18, color: colors.error),
                    const SizedBox(width: 8),
                    Text('Block', style: TextStyle(color: colors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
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
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          heroTag != null
                              ? Hero(
                                  tag: heroTag,
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: avatarWidget,
                                  ),
                                )
                              : avatarWidget,
                          const SizedBox(height: AppSpacing.sm),
                          Text(user.name, style: textTheme.headlineSmall),
                          Text('@${user.username}', style: textTheme.bodySmall),
                          if (!isLockedPrivate) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              user.bio,
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FollowMorphButton(
                                status: user.followStatus,
                                isPrivate: user.isPrivate || forcePrivate,
                                compact: false,
                                onPressed: () => ref
                                    .read(socialGraphProvider.notifier)
                                    .toggleFollow(user.id),
                              ),
                              if (!isLockedPrivate) ...[
                                const SizedBox(width: AppSpacing.sm),
                                CheerButton(
                                  isSent:
                                      cheers.reactionFor('u_${user.id}') !=
                                      null,
                                  selectedReaction: cheers.reactionFor(
                                    'u_${user.id}',
                                  ),
                                  onCheer: (reaction) => ref
                                      .read(cheersControllerProvider.notifier)
                                      .sendCheer(
                                        'u_${user.id}',
                                        reaction: reaction,
                                      ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ProfileStatsRow(
                    followers: user.followersCount,
                    following: user.followingCount,
                    totalSteps: user.totalSteps,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isLockedPrivate)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: colors.border.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.lock_rounded,
                                size: 36,
                                color: colors.textMuted,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'This account is private',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Send a follow request to see ${user.name}\'s walks, streak badges, and photos.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Text('Walks & Photos', style: textTheme.headlineSmall),
                    const SizedBox(height: AppSpacing.sm),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: gridPosts.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: AppSpacing.xs,
                            crossAxisSpacing: AppSpacing.xs,
                          ),
                      itemBuilder: (context, index) {
                        final post = gridPosts[index];
                        return GestureDetector(
                          onTap: () => context.push(
                            AppRoutes.postDetailPath(
                              post.id,
                              scope: 'discover',
                            ),
                          ),
                          child: PostPhotoView(
                            photoTheme: PostPhotoTheme
                                .values[index % PostPhotoTheme.values.length],
                            photoBytes: post.photoBytes,
                            imageUrl: post.imageUrl,
                            aspectRatio: 1,
                            borderRadius: AppRadius.inputBorderRadius,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
