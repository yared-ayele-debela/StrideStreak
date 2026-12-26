import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../domain/feed_models.dart';
import '../providers/feed_controller.dart';
import '../widgets/comments_bottom_sheet.dart';
import '../widgets/feed_empty_state.dart';
import '../widgets/feed_error_state.dart';
import '../widgets/feed_fab.dart';
import '../widgets/feed_post_item.dart';
import '../widgets/feed_skeleton_list.dart';
import '../widgets/feed_tab_switcher.dart';
import '../widgets/flame_refresh_indicator.dart';

/// Main Feed tab with Following / Discover tabs, custom flame pull-to-refresh,
/// infinite scroll pagination, staggered card animations, and create-post FAB.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 280) {
      ref.read(feedControllerProvider.notifier).loadMore();
    }
  }

  void _handleShare(FeedPost post) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Shared ${post.authorName}\'s post!'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleCheer(FeedPost post) {
    final willCheer = !post.isCheered;
    ref.read(feedControllerProvider.notifier).toggleCheer(post.id);
    if (willCheer) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Sent a cheer to ${post.authorName}!'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openDebugStateSheet(FeedViewMode currentMode) {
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
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: AppSizes.avatarSm,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: AppRadius.fullBorderRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Debug Feed State',
                  style: textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Preview skeleton loading, empty feed, or error retry states.',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.center,
                  children: FeedViewMode.values.map((mode) {
                    final selected = mode == currentMode;
                    return ChoiceChip(
                      label: Text(_modeLabel(mode)),
                      selected: selected,
                      selectedColor: colors.skyBlue.withValues(alpha: 0.18),
                      side: BorderSide(
                        color: selected ? colors.skyBlue : colors.border,
                        width: AppSizes.borderWidth,
                      ),
                      labelStyle: textTheme.labelMedium?.copyWith(
                        color: selected ? colors.skyBlue : colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        Navigator.of(sheetContext).pop();
                        ref
                            .read(feedControllerProvider.notifier)
                            .setViewMode(mode);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _modeLabel(FeedViewMode mode) {
    switch (mode) {
      case FeedViewMode.normal:
        return 'Normal';
      case FeedViewMode.loading:
        return 'Skeletons';
      case FeedViewMode.empty:
        return 'Empty';
      case FeedViewMode.error:
        return 'Error';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final activeTab = ref.watch(
      feedControllerProvider.select((s) => s.activeTab),
    );
    final tabState = ref.watch(
      feedControllerProvider.select((s) => s.currentTabState),
    );
    final heroScope = activeTab.name;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Feed'),
        actions: [
          IconButton(
            tooltip: 'Switch feed debug state',
            onPressed: () => _openDebugStateSheet(tabState.viewMode),
            icon: Icon(
              Icons.tune_rounded,
              size: AppSizes.iconSm,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
      floatingActionButton: FeedFab(
        onPressed: () => context.push(AppRoutes.createPost),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: FeedTabSwitcher(
                    activeTab: activeTab,
                    onChanged: (nextTab) {
                      ref
                          .read(feedControllerProvider.notifier)
                          .selectTab(nextTab);
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
                      }
                    },
                  ),
                ),
                Expanded(
                  child: FlameRefreshIndicator(
                    isRefreshing: tabState.isRefreshing,
                    onRefresh: () =>
                        ref.read(feedControllerProvider.notifier).refresh(),
                    child: _buildBody(
                      context: context,
                      tabState: tabState,
                      heroScope: heroScope,
                      colors: colors,
                      textTheme: textTheme,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required FeedTabState tabState,
    required String heroScope,
    required AppColorsExtension colors,
    required TextTheme textTheme,
  }) {
    switch (tabState.viewMode) {
      case FeedViewMode.loading:
        return const FeedSkeletonList();
      case FeedViewMode.empty:
        return FeedEmptyState(
          onFindFriends: () {
            final notifier = ref.read(feedControllerProvider.notifier);
            notifier.selectTab(FeedTab.discover);
            notifier.setViewMode(FeedViewMode.normal, tab: FeedTab.discover);
          },
        );
      case FeedViewMode.error:
        return FeedErrorState(
          message:
              tabState.errorMessage ??
              'Something went wrong loading your feed.',
          onRetry: () => ref.read(feedControllerProvider.notifier).retry(),
        );
      case FeedViewMode.normal:
        if (tabState.posts.isEmpty) {
          return FeedEmptyState(
            onFindFriends: () => ref
                .read(feedControllerProvider.notifier)
                .selectTab(FeedTab.discover),
          );
        }

        return ListView.separated(
          controller: _scrollController,
          cacheExtent: 600,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xl * 3,
          ),
          itemCount: tabState.posts.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            if (index == tabState.posts.length) {
              return _PaginationFooter(
                isLoadingMore: tabState.isLoadingMore,
                hasMore: tabState.hasMore,
                colors: colors,
                textTheme: textTheme,
              );
            }

            final post = tabState.posts[index];
            return FeedPostItem(
              key: ValueKey('${heroScope}_${post.id}'),
              post: post,
              index: index,
              heroScope: heroScope,
              onTap: () => context.push(
                AppRoutes.postDetailPath(post.id, scope: heroScope),
              ),
              onLike: () =>
                  ref.read(feedControllerProvider.notifier).toggleLike(post.id),
              onComment: () =>
                  showCommentsBottomSheet(context, postId: post.id),
              onCheer: () => _handleCheer(post),
              onShare: () => _handleShare(post),
            );
          },
        );
    }
  }
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({
    required this.isLoadingMore,
    required this.hasMore,
    required this.colors,
    required this.textTheme,
  });

  final bool isLoadingMore;
  final bool hasMore;
  final AppColorsExtension colors;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const FlameVector(size: 28)
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.9, 0.9),
                  end: const Offset(1.1, 1.12),
                  duration: 500.ms,
                ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Loading more walks...',
              style: textTheme.labelMedium?.copyWith(
                color: colors.streakOrange,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'You\'re all caught up!',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall,
        ),
      );
    }

    return const SizedBox(height: AppSpacing.md);
  }
}
