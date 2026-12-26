import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../feed/presentation/widgets/avatar_flame_badge.dart';
import '../../../search/domain/search_models.dart';
import '../../../search/presentation/providers/social_graph_controller.dart';
import '../../../search/presentation/widgets/follow_morph_button.dart';

/// Tabbed Followers and Following list screen with Hero avatars and animated
/// Follow/Following toggle buttons.
class FollowersFollowingScreen extends ConsumerWidget {
  const FollowersFollowingScreen({
    super.key,
    this.initialTab = 0,
  });

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final graph = ref.watch(socialGraphProvider);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Connections'),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Followers (${graph.followers.length})'),
              Tab(text: 'Following (${graph.following.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _UserConnectionsList(users: graph.followers, scope: 'followers'),
            _UserConnectionsList(users: graph.following, scope: 'following'),
          ],
        ),
      ),
    );
  }
}

class _UserConnectionsList extends ConsumerWidget {
  const _UserConnectionsList({
    required this.users,
    required this.scope,
  });

  final List<SocialUser> users;
  final String scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    if (users.isEmpty) {
      return Center(
        child: Text('No walkers yet.', style: textTheme.bodyMedium),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
        child: ListView.separated(
          padding: AppSpacing.screenPadding,
          itemCount: users.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (context, index) {
            final user = users[index];
            final heroTag = '$scope-avatar-${user.id}';

            return Card(
              child: InkWell(
                borderRadius: AppRadius.cardBorderRadius,
                onTap: () => context.push(
                  AppRoutes.userProfilePath(user.id, heroTag: heroTag),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      Hero(
                        tag: heroTag,
                        child: Material(
                          type: MaterialType.transparency,
                          child: AvatarFlameBadge(
                            initial: user.initial,
                            streakDays: user.streakDays,
                            accent: user.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name, style: textTheme.titleMedium),
                            Text(
                              '@${user.username}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      FollowMorphButton(
                        status: user.followStatus,
                        isPrivate: user.isPrivate,
                        onPressed: () => ref
                            .read(socialGraphProvider.notifier)
                            .toggleFollow(user.id),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
