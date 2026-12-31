import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/swr_cache_service.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../home/presentation/home_controller.dart';
import '../../../profile_setup/presentation/profile_setup_controller.dart';
import '../../data/feed_repository.dart';
import '../../data/mock_feed_repository.dart';
import '../../domain/feed_models.dart';

final feedRepositoryProvider = Provider<MockFeedRepository>(
  (ref) => const MockFeedRepository(),
);

@immutable
class FeedState {
  const FeedState({
    required this.activeTab,
    required this.tabs,
  });

  final FeedTab activeTab;
  final Map<FeedTab, FeedTabState> tabs;

  FeedTabState get currentTabState => tabs[activeTab]!;

  FeedTabState tabState(FeedTab tab) => tabs[tab]!;

  FeedPost? postById(String postId) {
    for (final tabState in tabs.values) {
      for (final post in tabState.posts) {
        if (post.id == postId) return post;
      }
    }
    return null;
  }

  FeedState copyWith({
    FeedTab? activeTab,
    Map<FeedTab, FeedTabState>? tabs,
  }) {
    return FeedState(
      activeTab: activeTab ?? this.activeTab,
      tabs: tabs ?? this.tabs,
    );
  }
}

class FeedController extends Notifier<FeedState> {
  static const Duration _feedStaleAfter = Duration(seconds: 45);
  int _idCounter = 0;

  bool get _useLiveApi =>
      ref.read(authControllerProvider).value?.user != null &&
      !ref.read(appConfigProvider).useMocks;

  @override
  FeedState build() {
    final repo = ref.watch(feedRepositoryProvider);
    final user = ref.watch(
      authControllerProvider.select((async) => async.value?.user),
    );
    final useMocks = ref.watch(appConfigProvider).useMocks;

    if (user != null && !useMocks) {
      unawaited(_loadLiveTab(FeedTab.following));
      unawaited(_loadLiveTab(FeedTab.discover));
      return const FeedState(
        activeTab: FeedTab.following,
        tabs: {
          FeedTab.following: FeedTabState(
            posts: [],
            viewMode: FeedViewMode.loading,
          ),
          FeedTab.discover: FeedTabState(
            posts: [],
            viewMode: FeedViewMode.loading,
          ),
        },
      );
    }

    final initial = FeedState(
      activeTab: FeedTab.following,
      tabs: {
        FeedTab.following: FeedTabState(
          posts: repo.initialPosts(FeedTab.following),
        ),
        FeedTab.discover: FeedTabState(
          posts: repo.initialPosts(FeedTab.discover),
        ),
      },
    );
    unawaited(
      _cacheFeedTab(FeedTab.following, initial.tabState(FeedTab.following).posts),
    );
    return initial;
  }

  Future<void> _loadLiveTab(FeedTab tab) async {
    final res = await ref.read(feedApiRepositoryProvider).getFeed(
          tab: tab.name,
        );
    switch (res) {
      case Success(data: final page):
        final mapped = page.items.map(_mapApiPost).toList(growable: false);
        _updateTab(
          tab,
          FeedTabState(
            posts: mapped,
            viewMode: mapped.isEmpty ? FeedViewMode.empty : FeedViewMode.normal,
            hasMore: page.hasMore,
            nextCursor: page.nextCursor,
          ),
        );
      case Failure(error: final error):
        _updateTab(
          tab,
          FeedTabState(
            posts: const [],
            viewMode: FeedViewMode.error,
            errorMessage: error.message,
          ),
        );
    }
  }

  FeedPost _mapApiPost(ApiPost p, {Uint8List? localPhotoBytes}) {
    final displayName = (p.authorUsername?.isNotEmpty == true)
        ? p.authorUsername!
        : (p.authorName.isNotEmpty ? p.authorName : 'Strider');
    final initial = displayName[0].toUpperCase();
    final postType = switch (p.type) {
      'milestone' => PostType.milestone,
      'badge' => PostType.badge,
      'walk' => PostType.walk,
      _ => PostType.photo,
    };
    final meta = p.meta;
    final walkDistanceM = (meta['distance_m'] as num?)?.toDouble();
    final walkDurationS = (meta['duration_s'] as num?)?.toInt();
    final walkSteps = (meta['steps'] as num?)?.toInt();
    final badgeName = meta['badge_name'] as String?;
    final badgeTierRaw = (meta['tier'] as String?)?.toLowerCase();
    final badgeTier = switch (badgeTierRaw) {
      'gold' => BadgeTier.gold,
      'silver' => BadgeTier.skyBlue,
      'bronze' => BadgeTier.streakOrange,
      _ => BadgeTier.primary,
    };
    final milestoneDays =
        p.streakDays ?? (meta['streak_days'] as num?)?.toInt();

    return FeedPost(
      id: p.id.toString(),
      type: postType,
      authorName: p.authorName.isNotEmpty ? p.authorName : displayName,
      authorHandle: '@${displayName.toLowerCase().replaceAll(' ', '_')}',
      authorInitial: initial,
      authorStreak: p.authorStreak > 0 ? p.authorStreak : (milestoneDays ?? 1),
      authorAccent:
          FriendAccent.values[p.authorId % FriendAccent.values.length],
      authorAvatarUrl: p.authorAvatarUrl,
      createdAt: (p.createdAt ?? DateTime.now().toUtc()).toLocal(),
      caption: p.caption ?? '',
      visibility: p.visibility == 'public'
          ? PostVisibility.public
          : PostVisibility.followers,
      likeCount: p.likesCount,
      isLiked: p.isLiked,
      serverCommentCount: p.commentsCount,
      photoBytes: localPhotoBytes,
      imageUrl: p.imageUrl,
      milestoneDays: milestoneDays,
      milestoneHeadline:
          milestoneDays != null ? '$milestoneDays-DAY STREAK!' : null,
      totalSteps: (meta['total_steps'] as num?)?.toInt(),
      badgeTitle: badgeName,
      badgeSubtitle: meta['badge_description'] as String?,
      badgeTier: badgeTier,
      walkDistanceKm: walkDistanceM != null ? walkDistanceM / 1000.0 : null,
      walkDurationMinutes:
          walkDurationS != null ? (walkDurationS / 60).round() : null,
      walkSteps: walkSteps,
    );
  }

  FeedComment _mapApiComment(ApiComment c, {int? currentUserId}) {
    final displayName = c.authorName.isNotEmpty
        ? c.authorName
        : (c.authorUsername ?? 'Strider');
    return FeedComment(
      id: c.id.toString(),
      authorName: displayName,
      authorInitial: displayName[0].toUpperCase(),
      authorStreak: c.authorStreak > 0 ? c.authorStreak : 1,
      authorAccent:
          FriendAccent.values[c.authorId % FriendAccent.values.length],
      text: c.body,
      createdAt: (c.createdAt ?? DateTime.now().toUtc()).toLocal(),
      likeCount: c.likesCount,
      isLiked: c.isLiked,
      isOwn: currentUserId != null && c.authorId == currentUserId,
      replies: c.replies
          .map((r) => _mapApiComment(r, currentUserId: currentUserId))
          .toList(growable: false),
    );
  }

  Future<void> loadPostById(String postId) async {
    final numericId = int.tryParse(postId);
    if (!_useLiveApi || numericId == null) return;
    final res = await ref.read(feedApiRepositoryProvider).getPost(numericId);
    if (!ref.mounted) return;
    if (res case Success(data: final apiPost)) {
      final mapped = _mapApiPost(apiPost);
      final current = state.tabState(FeedTab.following);
      if (state.postById(postId) == null) {
        _updateTab(
          FeedTab.following,
          current.copyWith(posts: [mapped, ...current.posts]),
        );
      }
    }
  }

  Future<void> loadCommentsForPost(String postId) async {
    final numericId = int.tryParse(postId);
    if (!_useLiveApi || numericId == null) return;
    final res = await ref
        .read(feedApiRepositoryProvider)
        .getComments(numericId);
    if (!ref.mounted) return;
    if (res case Success(data: final page)) {
      final currentUserId = ref.read(authControllerProvider).value?.user?.id;
      final mapped = page.items
          .map((c) => _mapApiComment(c, currentUserId: currentUserId))
          .toList(growable: false);
      _mapPostAcrossTabs(
        postId,
        (post) => post.copyWith(
          comments: mapped,
          serverCommentCount: mapped.length > (post.serverCommentCount ?? 0)
              ? mapped.length
              : post.serverCommentCount,
        ),
      );
    }
  }

  Future<void> deletePost(String postId) async {
    for (final tab in FeedTab.values) {
      final tabState = state.tabState(tab);
      _updateTab(
        tab,
        tabState.copyWith(
          posts: tabState.posts.where((p) => p.id != postId).toList(),
        ),
      );
    }
    final numericId = int.tryParse(postId);
    if (_useLiveApi && numericId != null) {
      await ref.read(feedApiRepositoryProvider).deletePost(numericId);
    }
  }

  void selectTab(FeedTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(activeTab: tab);
  }

  void setViewMode(FeedViewMode mode, {FeedTab? tab}) {
    final target = tab ?? state.activeTab;
    final current = state.tabState(target);
    _updateTab(
      target,
      current.copyWith(
        viewMode: mode,
        errorMessage: mode == FeedViewMode.error
            ? 'We couldn\'t load your walking feed. Check your connection and try again.'
            : null,
      ),
    );
  }

  Future<void> retry({FeedTab? tab}) async {
    final target = tab ?? state.activeTab;
    final current = state.tabState(target);
    _updateTab(target, current.copyWith(viewMode: FeedViewMode.loading));

    if (_useLiveApi) {
      await _loadLiveTab(target);
      return;
    }

    final repo = ref.read(feedRepositoryProvider);
    final fresh = await repo.refreshFeed(target);
    _updateTab(
      target,
      FeedTabState(
        posts: fresh,
        viewMode: FeedViewMode.normal,
        page: 1,
        hasMore: true,
      ),
    );
  }

  Future<void> refresh({FeedTab? tab}) async {
    final target = tab ?? state.activeTab;
    final current = state.tabState(target);
    if (current.isRefreshing) return;

    _updateTab(target, current.copyWith(isRefreshing: true));

    if (_useLiveApi) {
      await _loadLiveTab(target);
      return;
    }

    final repo = ref.read(feedRepositoryProvider);
    final refreshed = await repo.refreshFeed(target);

    // Preserve any user-created posts at the top while refreshing mock entries.
    final userCreated = current.posts
        .where((p) => p.id.startsWith('user_post_'))
        .toList();

    final merged = [...userCreated, ...refreshed];
    _updateTab(
      target,
      FeedTabState(
        posts: merged,
        viewMode: FeedViewMode.normal,
        isRefreshing: false,
        isLoadingMore: false,
        hasMore: true,
        page: 1,
      ),
    );
    unawaited(_cacheFeedTab(target, merged));
  }

  Future<void> loadMore({FeedTab? tab}) async {
    final target = tab ?? state.activeTab;
    final current = state.tabState(target);
    if (current.isLoadingMore ||
        !current.hasMore ||
        current.viewMode != FeedViewMode.normal) {
      return;
    }

    _updateTab(target, current.copyWith(isLoadingMore: true));

    if (_useLiveApi) {
      final res = await ref.read(feedApiRepositoryProvider).getFeed(
            tab: target.name,
            cursor: current.nextCursor,
          );
      final latest = state.tabState(target);
      switch (res) {
        case Success(data: final page):
          final existingIds = latest.posts.map((p) => p.id).toSet();
          final added = page.items
              .map(_mapApiPost)
              .where((p) => existingIds.add(p.id))
              .toList(growable: false);
          _updateTab(
            target,
            latest.copyWith(
              posts: [...latest.posts, ...added],
              isLoadingMore: false,
              hasMore: page.hasMore,
              nextCursor: page.nextCursor,
              clearNextCursor: page.nextCursor == null,
            ),
          );
        case Failure():
          _updateTab(target, latest.copyWith(isLoadingMore: false));
      }
      return;
    }

    final repo = ref.read(feedRepositoryProvider);
    final nextPage = current.page + 1;
    final morePosts = await repo.fetchPage(
      tab: target,
      page: nextPage,
      pageSize: 10,
    );

    final latest = state.tabState(target);
    _updateTab(
      target,
      latest.copyWith(
        posts: [...latest.posts, ...morePosts],
        isLoadingMore: false,
        hasMore: morePosts.length >= 10 && nextPage < repo.maxPages,
        page: nextPage,
      ),
    );
  }

  void toggleLike(String postId) {
    final before = state.postById(postId);
    final willLike = before != null ? !before.isLiked : true;

    _mapPostAcrossTabs(postId, (post) {
      final nextLiked = !post.isLiked;
      return post.copyWith(
        isLiked: nextLiked,
        likeCount: (post.likeCount + (nextLiked ? 1 : -1)).clamp(0, 999999),
      );
    });

    final numericId = int.tryParse(postId);
    if (_useLiveApi && numericId != null) {
      unawaited(() async {
        final repo = ref.read(feedApiRepositoryProvider);
        final res = willLike
            ? await repo.likePost(numericId)
            : await repo.unlikePost(numericId);
        if (res.isFailure && before != null) {
          // Roll back optimistic like on API failure.
          _mapPostAcrossTabs(postId, (_) => before);
        }
      }());
    }
  }

  /// Prepends a server-created [ApiPost] into Following (and Discover if Public).
  void prependServerPost(ApiPost apiPost, {Uint8List? localPhotoBytes}) {
    final mapped = _mapApiPost(apiPost, localPhotoBytes: localPhotoBytes);
    final following = state.tabState(FeedTab.following);
    _updateTab(
      FeedTab.following,
      following.copyWith(
        posts: [mapped, ...following.posts.where((p) => p.id != mapped.id)],
        viewMode: FeedViewMode.normal,
      ),
    );
    if (mapped.visibility == PostVisibility.public) {
      final discover = state.tabState(FeedTab.discover);
      _updateTab(
        FeedTab.discover,
        discover.copyWith(
          posts: [mapped, ...discover.posts.where((p) => p.id != mapped.id)],
          viewMode: FeedViewMode.normal,
        ),
      );
    }
  }

  void toggleCheer(String postId) {
    _mapPostAcrossTabs(postId, (post) {
      final nextCheered = !post.isCheered;
      return post.copyWith(
        isCheered: nextCheered,
        cheerCount: (post.cheerCount + (nextCheered ? 1 : -1)).clamp(0, 999999),
      );
    });
  }

  /// Creates and prepends a new user photo post to Following (and Discover when Public).
  FeedPost createPost({
    required String caption,
    required PostVisibility visibility,
    Uint8List? photoBytes,
    PostPhotoTheme photoTheme = PostPhotoTheme.goldenHour,
  }) {
    final profile = ref.read(profileSetupProvider);
    final home = ref.read(homeControllerProvider);
    final username = profile.username.trim().isEmpty
        ? MockData.defaultUsername
        : profile.username.trim();
    final initial = username[0].toUpperCase();

    final newPost = FeedPost(
      id: 'user_post_${++_idCounter}_${DateTime.now().millisecondsSinceEpoch}',
      type: PostType.photo,
      authorName: username,
      authorHandle: '@${username.toLowerCase().replaceAll(' ', '_')}',
      authorInitial: initial,
      authorStreak: home.currentStreak,
      authorAccent: FriendAccent.primary,
      createdAt: DateTime.now(),
      caption: caption.trim(),
      visibility: visibility,
      photoBytes: photoBytes,
      photoTheme: photoTheme,
      photoLocationLabel: 'Just shared',
    );

    final following = state.tabState(FeedTab.following);
    _updateTab(
      FeedTab.following,
      following.copyWith(
        posts: [newPost, ...following.posts],
        viewMode: FeedViewMode.normal,
      ),
    );

    if (visibility == PostVisibility.public) {
      final discover = state.tabState(FeedTab.discover);
      _updateTab(
        FeedTab.discover,
        discover.copyWith(
          posts: [newPost, ...discover.posts],
          viewMode: FeedViewMode.normal,
        ),
      );
    }

    return newPost;
  }

  /// Creates and prepends a new completed walk post to Following (and Discover when Public).
  FeedPost createWalkPost({
    required String routeName,
    required double distanceKm,
    required int durationMinutes,
    required int steps,
    required String caption,
    PostVisibility visibility = PostVisibility.public,
  }) {
    final profile = ref.read(profileSetupProvider);
    final home = ref.read(homeControllerProvider);
    final username = profile.username.trim().isEmpty
        ? MockData.defaultUsername
        : profile.username.trim();
    final initial = username[0].toUpperCase();

    final newPost = FeedPost(
      id: 'user_post_${++_idCounter}_${DateTime.now().millisecondsSinceEpoch}',
      type: PostType.walk,
      authorName: username,
      authorHandle: '@${username.toLowerCase().replaceAll(' ', '_')}',
      authorInitial: initial,
      authorStreak: home.currentStreak,
      authorAccent: FriendAccent.primary,
      createdAt: DateTime.now(),
      caption: caption.trim(),
      visibility: visibility,
      walkDistanceKm: distanceKm,
      walkDurationMinutes: durationMinutes,
      walkSteps: steps,
      walkRouteName: routeName.trim(),
    );

    final following = state.tabState(FeedTab.following);
    _updateTab(
      FeedTab.following,
      following.copyWith(
        posts: [newPost, ...following.posts],
        viewMode: FeedViewMode.normal,
      ),
    );

    if (visibility == PostVisibility.public) {
      final discover = state.tabState(FeedTab.discover);
      _updateTab(
        FeedTab.discover,
        discover.copyWith(
          posts: [newPost, ...discover.posts],
          viewMode: FeedViewMode.normal,
        ),
      );
    }

    return newPost;
  }

  /// Optimistically adds a top-level comment or nested reply.
  FeedComment addComment({
    required String postId,
    required String text,
    String? parentCommentId,
  }) {
    final profile = ref.read(profileSetupProvider);
    final home = ref.read(homeControllerProvider);
    final username = profile.username.trim().isEmpty
        ? MockData.defaultUsername
        : profile.username.trim();

    final comment = FeedComment(
      id: 'user_comment_${++_idCounter}_${DateTime.now().millisecondsSinceEpoch}',
      authorName: username,
      authorInitial: username[0].toUpperCase(),
      authorStreak: home.currentStreak,
      authorAccent: FriendAccent.primary,
      text: text.trim(),
      createdAt: DateTime.now(),
      isOwn: true,
    );

    _mapPostAcrossTabs(postId, (post) {
      if (parentCommentId == null) {
        return post.copyWith(
          comments: [comment, ...post.comments],
          serverCommentCount: (post.serverCommentCount ?? post.comments.length) + 1,
        );
      }

      final updated = post.comments.map((existing) {
        if (existing.id != parentCommentId) return existing;
        return existing.copyWith(replies: [...existing.replies, comment]);
      }).toList();
      return post.copyWith(
        comments: updated,
        serverCommentCount: (post.serverCommentCount ?? post.totalCommentCount) + 1,
      );
    });

    final numericPostId = int.tryParse(postId);
    if (_useLiveApi && numericPostId != null) {
      final numericParentId =
          parentCommentId != null ? int.tryParse(parentCommentId) : null;
      unawaited(() async {
        final res = await ref.read(feedApiRepositoryProvider).addComment(
              numericPostId,
              body: text.trim(),
              parentId: numericParentId,
            );
        if (!ref.mounted) return;
        if (res case Success(data: final created)) {
          final currentUserId =
              ref.read(authControllerProvider).value?.user?.id;
          final serverComment =
              _mapApiComment(created, currentUserId: currentUserId);
          _mapPostAcrossTabs(postId, (post) {
            if (parentCommentId == null) {
              return post.copyWith(
                comments: post.comments
                    .map((c) => c.id == comment.id ? serverComment : c)
                    .toList(),
              );
            }
            return post.copyWith(
              comments: post.comments.map((existing) {
                if (existing.id != parentCommentId) return existing;
                return existing.copyWith(
                  replies: existing.replies
                      .map((r) => r.id == comment.id ? serverComment : r)
                      .toList(),
                );
              }).toList(),
            );
          });
        }
      }());
    }

    return comment;
  }

  /// Optimistically removes a top-level comment or reply.
  void deleteComment({
    required String postId,
    required String commentId,
    String? parentCommentId,
  }) {
    _mapPostAcrossTabs(postId, (post) {
      if (parentCommentId == null) {
        return post.copyWith(
          comments: post.comments.where((c) => c.id != commentId).toList(),
          serverCommentCount:
              ((post.serverCommentCount ?? post.totalCommentCount) - 1)
                  .clamp(0, 999999),
        );
      }

      final updated = post.comments.map((existing) {
        if (existing.id != parentCommentId) return existing;
        return existing.copyWith(
          replies: existing.replies.where((r) => r.id != commentId).toList(),
        );
      }).toList();
      return post.copyWith(
        comments: updated,
        serverCommentCount:
            ((post.serverCommentCount ?? post.totalCommentCount) - 1)
                .clamp(0, 999999),
      );
    });

    final numericCommentId = int.tryParse(commentId);
    if (_useLiveApi && numericCommentId != null) {
      unawaited(
        ref.read(feedApiRepositoryProvider).deleteComment(numericCommentId),
      );
    }
  }

  /// Restores a previously deleted comment (used for Undo).
  void restoreComment({
    required String postId,
    required FeedComment comment,
    String? parentCommentId,
  }) {
    _mapPostAcrossTabs(postId, (post) {
      if (parentCommentId == null) {
        return post.copyWith(comments: [comment, ...post.comments]);
      }
      final updated = post.comments.map((existing) {
        if (existing.id != parentCommentId) return existing;
        return existing.copyWith(replies: [...existing.replies, comment]);
      }).toList();
      return post.copyWith(comments: updated);
    });
  }

  /// Toggles like on a top-level comment or nested reply.
  void toggleCommentLike({
    required String postId,
    required String commentId,
    String? parentCommentId,
  }) {
    bool? targetNextLiked;
    _mapPostAcrossTabs(postId, (post) {
      final updated = post.comments.map((comment) {
        if (parentCommentId == null && comment.id == commentId) {
          final nextLiked = !comment.isLiked;
          targetNextLiked = nextLiked;
          return comment.copyWith(
            isLiked: nextLiked,
            likeCount:
                (comment.likeCount + (nextLiked ? 1 : -1)).clamp(0, 999999),
          );
        }
        if (parentCommentId != null && comment.id == parentCommentId) {
          final updatedReplies = comment.replies.map((reply) {
            if (reply.id != commentId) return reply;
            final nextLiked = !reply.isLiked;
            targetNextLiked = nextLiked;
            return reply.copyWith(
              isLiked: nextLiked,
              likeCount:
                  (reply.likeCount + (nextLiked ? 1 : -1)).clamp(0, 999999),
            );
          }).toList();
          return comment.copyWith(replies: updatedReplies);
        }
        return comment;
      }).toList();

      return post.copyWith(comments: updated);
    });

    final numericCommentId = int.tryParse(commentId);
    if (_useLiveApi && numericCommentId != null && targetNextLiked != null) {
      final api = ref.read(feedApiRepositoryProvider);
      unawaited(
        targetNextLiked!
            ? api.likeComment(numericCommentId)
            : api.unlikeComment(numericCommentId),
      );
    }
  }

  Future<void> _cacheFeedTab(FeedTab tab, List<FeedPost> posts) async {
    try {
      final cache = ref.read(swrCacheServiceProvider);
      await cache.write<Map<String, dynamic>>(
        key: CacheKeys.feedTab(tab.name),
        value: {
          'tab': tab.name,
          'post_ids': posts.map((p) => p.id).toList(),
          'count': posts.length,
        },
        encode: (v) => v,
        staleAfter: _feedStaleAfter,
      );
    } catch (_) {
      // Safe no-op when Drift plugin isn't bound in headless widget tests.
    }
  }

  void _updateTab(FeedTab tab, FeedTabState next) {
    state = state.copyWith(
      tabs: {
        ...state.tabs,
        tab: next,
      },
    );
  }

  void _mapPostAcrossTabs(
    String postId,
    FeedPost Function(FeedPost post) transform,
  ) {
    final nextTabs = <FeedTab, FeedTabState>{};
    for (final entry in state.tabs.entries) {
      final updatedPosts = entry.value.posts.map((post) {
        return post.id == postId ? transform(post) : post;
      }).toList();
      nextTabs[entry.key] = entry.value.copyWith(posts: updatedPosts);
    }
    state = state.copyWith(tabs: nextTabs);
  }
}

final feedControllerProvider = NotifierProvider<FeedController, FeedState>(
  FeedController.new,
);
