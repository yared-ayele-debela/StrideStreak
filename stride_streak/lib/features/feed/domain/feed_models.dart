import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

/// Top-level feed tabs.
enum FeedTab { following, discover }

/// Switchable UI states for each feed tab (normal, skeleton loading, empty, error).
enum FeedViewMode { normal, loading, empty, error }

/// Supported feed post variants.
enum PostType { photo, milestone, badge, walk }

/// Visibility setting for user-created posts.
enum PostVisibility { public, followers }

/// Visual artwork theme for mock photo posts when no local image bytes exist.
enum PostPhotoTheme {
  sunrisePark,
  coastalTrail,
  cityBridge,
  forestPath,
  goldenHour,
  mountainRidge,
}

/// Visual tier styling for badge-earned posts.
enum BadgeTier { gold, skyBlue, primary, streakOrange }

/// Icon choice for badge-earned posts.
enum BadgeEmblem { trophy, sunrise, bolt, mountain, shield }

@immutable
class FeedComment {
  const FeedComment({
    required this.id,
    required this.authorName,
    required this.authorInitial,
    required this.authorStreak,
    required this.authorAccent,
    required this.text,
    required this.createdAt,
    this.likeCount = 0,
    this.isLiked = false,
    this.isOwn = false,
    this.replies = const [],
  });

  final String id;
  final String authorName;
  final String authorInitial;
  final int authorStreak;
  final FriendAccent authorAccent;
  final String text;
  final DateTime createdAt;
  final int likeCount;
  final bool isLiked;
  final bool isOwn;
  final List<FeedComment> replies;

  FeedComment copyWith({
    String? id,
    String? authorName,
    String? authorInitial,
    int? authorStreak,
    FriendAccent? authorAccent,
    String? text,
    DateTime? createdAt,
    int? likeCount,
    bool? isLiked,
    bool? isOwn,
    List<FeedComment>? replies,
  }) {
    return FeedComment(
      id: id ?? this.id,
      authorName: authorName ?? this.authorName,
      authorInitial: authorInitial ?? this.authorInitial,
      authorStreak: authorStreak ?? this.authorStreak,
      authorAccent: authorAccent ?? this.authorAccent,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      isOwn: isOwn ?? this.isOwn,
      replies: replies ?? this.replies,
    );
  }
}

@immutable
class FeedPost {
  const FeedPost({
    required this.id,
    required this.type,
    required this.authorName,
    required this.authorHandle,
    required this.authorInitial,
    required this.authorStreak,
    required this.authorAccent,
    this.authorAvatarUrl,
    required this.createdAt,
    required this.caption,
    this.visibility = PostVisibility.public,
    this.likeCount = 0,
    this.isLiked = false,
    this.cheerCount = 0,
    this.isCheered = false,
    this.comments = const [],
    this.serverCommentCount,
    this.photoTheme = PostPhotoTheme.sunrisePark,
    this.photoBytes,
    this.imageUrl,
    this.photoLocationLabel,
    this.milestoneDays,
    this.milestoneHeadline,
    this.totalSteps,
    this.badgeTitle,
    this.badgeSubtitle,
    this.badgeTier = BadgeTier.gold,
    this.badgeEmblem = BadgeEmblem.trophy,
    this.walkDistanceKm,
    this.walkDurationMinutes,
    this.walkSteps,
    this.walkRouteName,
  });

  final String id;
  final PostType type;
  final String authorName;
  final String authorHandle;
  final String authorInitial;
  final int authorStreak;
  final FriendAccent authorAccent;
  final String? authorAvatarUrl;
  final DateTime createdAt;
  final String caption;
  final PostVisibility visibility;
  final int likeCount;
  final bool isLiked;
  final int cheerCount;
  final bool isCheered;
  final List<FeedComment> comments;
  final int? serverCommentCount;

  // Photo post fields
  final PostPhotoTheme photoTheme;
  final Uint8List? photoBytes;
  final String? imageUrl;
  final String? photoLocationLabel;

  // Milestone post fields
  final int? milestoneDays;
  final String? milestoneHeadline;
  final int? totalSteps;

  // Badge post fields
  final String? badgeTitle;
  final String? badgeSubtitle;
  final BadgeTier badgeTier;
  final BadgeEmblem badgeEmblem;

  // Walk post fields
  final double? walkDistanceKm;
  final int? walkDurationMinutes;
  final int? walkSteps;
  final String? walkRouteName;

  /// Total count of top-level comments plus nested replies.
  int get totalCommentCount {
    final loaded = comments.fold<int>(
      0,
      (sum, comment) => sum + 1 + comment.replies.length,
    );
    final server = serverCommentCount ?? 0;
    return loaded > server ? loaded : server;
  }

  /// Stable Hero tag for transitioning the post media into [PostDetailScreen].
  String heroTag(String scope) => 'feed-post-hero-$scope-$id';

  FeedPost copyWith({
    String? id,
    PostType? type,
    String? authorName,
    String? authorHandle,
    String? authorInitial,
    int? authorStreak,
    FriendAccent? authorAccent,
    String? authorAvatarUrl,
    DateTime? createdAt,
    String? caption,
    PostVisibility? visibility,
    int? likeCount,
    bool? isLiked,
    int? cheerCount,
    bool? isCheered,
    List<FeedComment>? comments,
    int? serverCommentCount,
    PostPhotoTheme? photoTheme,
    Uint8List? photoBytes,
    String? imageUrl,
    String? photoLocationLabel,
    int? milestoneDays,
    String? milestoneHeadline,
    int? totalSteps,
    String? badgeTitle,
    String? badgeSubtitle,
    BadgeTier? badgeTier,
    BadgeEmblem? badgeEmblem,
    double? walkDistanceKm,
    int? walkDurationMinutes,
    int? walkSteps,
    String? walkRouteName,
  }) {
    return FeedPost(
      id: id ?? this.id,
      type: type ?? this.type,
      authorName: authorName ?? this.authorName,
      authorHandle: authorHandle ?? this.authorHandle,
      authorInitial: authorInitial ?? this.authorInitial,
      authorStreak: authorStreak ?? this.authorStreak,
      authorAccent: authorAccent ?? this.authorAccent,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      createdAt: createdAt ?? this.createdAt,
      caption: caption ?? this.caption,
      visibility: visibility ?? this.visibility,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      cheerCount: cheerCount ?? this.cheerCount,
      isCheered: isCheered ?? this.isCheered,
      comments: comments ?? this.comments,
      serverCommentCount: serverCommentCount ?? this.serverCommentCount,
      photoTheme: photoTheme ?? this.photoTheme,
      photoBytes: photoBytes ?? this.photoBytes,
      imageUrl: imageUrl ?? this.imageUrl,
      photoLocationLabel: photoLocationLabel ?? this.photoLocationLabel,
      milestoneDays: milestoneDays ?? this.milestoneDays,
      milestoneHeadline: milestoneHeadline ?? this.milestoneHeadline,
      totalSteps: totalSteps ?? this.totalSteps,
      badgeTitle: badgeTitle ?? this.badgeTitle,
      badgeSubtitle: badgeSubtitle ?? this.badgeSubtitle,
      badgeTier: badgeTier ?? this.badgeTier,
      badgeEmblem: badgeEmblem ?? this.badgeEmblem,
      walkDistanceKm: walkDistanceKm ?? this.walkDistanceKm,
      walkDurationMinutes: walkDurationMinutes ?? this.walkDurationMinutes,
      walkSteps: walkSteps ?? this.walkSteps,
      walkRouteName: walkRouteName ?? this.walkRouteName,
    );
  }
}

@immutable
class FeedTabState {
  const FeedTabState({
    required this.posts,
    this.viewMode = FeedViewMode.normal,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.nextCursor,
    this.errorMessage,
  });

  final List<FeedPost> posts;
  final FeedViewMode viewMode;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? nextCursor;
  final String? errorMessage;

  FeedTabState copyWith({
    List<FeedPost>? posts,
    FeedViewMode? viewMode,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? nextCursor,
    bool clearNextCursor = false,
    String? errorMessage,
  }) {
    return FeedTabState(
      posts: posts ?? this.posts,
      viewMode: viewMode ?? this.viewMode,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Formats relative timestamps like `Just now`, `12m ago`, `3h ago`, `2d ago`.
String formatRelativeTime(DateTime createdAt, {DateTime? reference}) {
  final now = reference ?? DateTime.now();
  final diff = now.difference(createdAt);

  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  final weeks = (diff.inDays / 7).floor();
  return '${weeks}w ago';
}
