import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../cheers/presentation/providers/cheers_controller.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../feed/presentation/providers/feed_controller.dart';
import '../../../feed/presentation/widgets/post_photo_view.dart';
import '../../../home/presentation/home_controller.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../../profile_setup/presentation/profile_setup_controller.dart';
import '../../../search/presentation/providers/social_graph_controller.dart';
import '../../../share_card/presentation/widgets/share_milestone_sheet.dart';
import '../widgets/profile_stats_row.dart';

/// My Profile tab with avatar, name, bio, big flame streak banner, counting-up
/// stats row, badge shelf preview, 3-column posts grid, Edit Profile button,
/// social/feature shortcuts, and a debug menu for Private Profile & Badge Unlock.
class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  void _openDebugMenu(BuildContext context, WidgetRef ref) {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Profile Debug Previews',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Preview Badge Unlock',
                  backgroundColor: colors.gold,
                  lipColor: colors.goldLip,
                  icon: Icon(
                    Icons.workspace_premium_rounded,
                    color: colors.onBrand,
                    size: AppSizes.iconSm,
                  ),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.push(AppRoutes.badgeUnlock);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                SecondaryButton(
                  label: 'Preview Private Profile',
                  uppercase: false,
                  icon: Icon(
                    Icons.lock_rounded,
                    color: colors.skyBlue,
                    size: AppSizes.iconSm,
                  ),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.push(
                      AppRoutes.userProfilePath('u_elena', forcePrivate: true),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                SecondaryButton(
                  label: 'Trigger 30-Day Milestone Sheet',
                  uppercase: false,
                  icon: Icon(
                    Icons.local_fire_department_rounded,
                    color: colors.streakOrange,
                    size: AppSizes.iconSm,
                  ),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    showShareMilestoneSheet(
                      context,
                      milestoneDays: 30,
                      onShareNow: () => context.push(
                        AppRoutes.shareCardPath(streakDays: 30),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(profileSetupProvider);
    final home = ref.watch(homeControllerProvider);
    final graph = ref.watch(socialGraphProvider);
    final feed = ref.watch(feedControllerProvider);
    final unreadCheers = ref.watch(cheersUnreadCountProvider);
    final themeMode = ref.watch(themeModeProvider);

    final displayName = profile.username.isEmpty
        ? MockData.defaultUsername
        : profile.username;
    final bio = profile.bio.isEmpty
        ? 'Walking every day to keep the flame alive.'
        : profile.bio;
    final earnedBadges = graph.badges.where((b) => b.isEarned).toList();
    final gridPosts = feed.tabState(FeedTab.following).posts.take(9).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Search people',
            onPressed: () => context.push(AppRoutes.search),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push(AppRoutes.notifications),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Debug profile previews',
            onPressed: () => _openDebugMenu(context, ref),
            icon: Icon(Icons.tune_rounded, color: colors.textMuted),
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
                  // Identity + Big Streak Flame card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              AvatarView(
                                size: 76,
                                imageBytes: profile.avatarBytes,
                                username: displayName,
                                heroTag: null,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: textTheme.headlineSmall,
                                    ),
                                    Text(
                                      '@${displayName.toLowerCase()}',
                                      style: textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      bio,
                                      style: textTheme.bodyMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          // Big flame streak highlight
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [colors.streakOrange, colors.gold],
                              ),
                              borderRadius: AppRadius.inputBorderRadius,
                            ),
                            child: Row(
                              children: [
                                const FlameVector(size: 52)
                                    .animate(
                                      onPlay: (c) => c.repeat(reverse: true),
                                    )
                                    .scale(
                                      begin: const Offset(0.94, 0.94),
                                      end: const Offset(1.06, 1.08),
                                      duration: 900.ms,
                                    ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${home.currentStreak} DAY STREAK',
                                        style: textTheme.headlineSmall
                                            ?.copyWith(color: colors.onBrand),
                                      ),
                                      Text(
                                        'Longest streak: ${home.longestStreak} days',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.onBrand.withValues(
                                            alpha: 0.92,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Share streak card',
                                  onPressed: () => context.push(
                                    AppRoutes.shareCardPath(
                                      streakDays: home.currentStreak,
                                    ),
                                  ),
                                  icon: Icon(
                                    Icons.ios_share_rounded,
                                    color: colors.onBrand,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          SecondaryButton(
                            label: 'Edit Profile',
                            uppercase: false,
                            height: 46,
                            icon: Icon(
                              Icons.edit_rounded,
                              size: AppSizes.iconSm,
                              color: colors.skyBlue,
                            ),
                            onPressed: () =>
                                context.push(AppRoutes.editProfile),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Counting-up stats row
                  ProfileStatsRow(
                    followers: graph.followers.length,
                    following: graph.following.length,
                    totalSteps: home.totalSteps,
                    onTapFollowers: () => context.push(
                      AppRoutes.followersFollowingPath(initialTab: 0),
                    ),
                    onTapFollowing: () => context.push(
                      AppRoutes.followersFollowingPath(initialTab: 1),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Quick links strip (Challenges, Cheers Inbox, Follow Requests, Share Card)
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      ActionChip(
                        avatar: Icon(
                          Icons.directions_walk_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        label: const Text('Walks'),
                        onPressed: () => context.push(AppRoutes.walkHistory),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.flag_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        label: const Text('Challenges'),
                        onPressed: () => context.push(AppRoutes.challenges),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.celebration_rounded,
                          size: 16,
                          color: colors.streakOrange,
                        ),
                        label: Text(
                          unreadCheers > 0
                              ? 'Cheers ($unreadCheers)'
                              : 'Cheers Inbox',
                        ),
                        onPressed: () => context.push(AppRoutes.cheersInbox),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.person_add_rounded,
                          size: 16,
                          color: colors.skyBlue,
                        ),
                        label: Text(
                          'Requests (${graph.pendingRequests.length})',
                        ),
                        onPressed: () =>
                            context.push(AppRoutes.followRequests),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.style_rounded,
                          size: 16,
                          color: colors.goldLip,
                        ),
                        label: const Text('Share Card'),
                        onPressed: () => context.push(
                          AppRoutes.shareCardPath(streakDays: 45),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Badge shelf preview
                  Row(
                    children: [
                      Expanded(
                        child: Text('Badges', style: textTheme.headlineSmall),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.badges),
                        child: Text(
                          'See all (${graph.badges.length})',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.skyBlue,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 98,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: earnedBadges.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final badge = earnedBadges[index];
                        return GestureDetector(
                          onTap: () => context.push(AppRoutes.badges),
                          child: Container(
                            width: 88,
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: AppRadius.cardBorderRadius,
                              border: Border.all(
                                color: colors.border,
                                width: AppSizes.borderWidthThick,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: colors.gold.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    badge.icon,
                                    color: colors.goldLip,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  badge.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: textTheme.labelMedium?.copyWith(
                                    fontSize: 11,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // 3-column posts grid
                  Text('Recent Walks', style: textTheme.headlineSmall),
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
                          AppRoutes.postDetailPath(post.id, scope: 'profile'),
                        ),
                        child: PostPhotoView(
                          photoTheme: PostPhotoTheme
                              .values[index % PostPhotoTheme.values.length],
                          photoBytes: post.photoBytes,
                          aspectRatio: 1,
                          borderRadius: AppRadius.inputBorderRadius,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Appearance switcher
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Appearance', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.sm),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('System'),
                                icon: Icon(Icons.brightness_auto_rounded),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light'),
                                icon: Icon(Icons.light_mode_rounded),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                                icon: Icon(Icons.dark_mode_rounded),
                              ),
                            ],
                            selected: {themeMode},
                            onSelectionChanged: (selection) {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(themeModeProvider.notifier)
                                  .setThemeMode(selection.first);
                            },
                          ),
                        ],
                      ),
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
}
