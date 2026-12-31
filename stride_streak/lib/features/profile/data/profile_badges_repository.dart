import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/friendly_error_mapper.dart';
import '../../../core/network/result.dart';

enum PublicProfileAccess { visible, privateLocked, notFound }

@immutable
class ApiBadge {
  const ApiBadge({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    this.icon,
    this.tier,
    this.ruleType,
    this.userBadgeId,
    this.earnedAt,
    this.seenAt,
    this.progress = 0,
    this.target = 1,
    this.progressPercent = 0,
    this.isEarned = false,
  });

  final int id;
  final String slug;
  final String name;
  final String description;
  final String? icon;
  final String? tier; // bronze | silver | gold
  final String? ruleType;
  final int? userBadgeId;
  final DateTime? earnedAt;
  final DateTime? seenAt;
  final int progress;
  final int target;
  final double progressPercent;
  final bool isEarned;

  factory ApiBadge.fromJson(Map<String, dynamic> json) {
    final earnedRaw = json['earned_at'] as String?;
    final earnedAt =
        earnedRaw != null ? DateTime.tryParse(earnedRaw)?.toUtc() : null;
    final seenRaw = json['seen_at'] as String?;
    final seenAt =
        seenRaw != null ? DateTime.tryParse(seenRaw)?.toUtc() : null;

    // Backend GET /badges returns `progress` as a Map { current, threshold, percent },
    // while GET /badges/unseen omits `progress` and tests may pass a flat num.
    final rawProgress = json['progress'];
    int progressCurrent = 0;
    int targetValue = (json['threshold'] ?? json['target'] as num?)?.toInt() ?? 1;
    double percentValue = 0;

    if (rawProgress is Map) {
      final pMap = rawProgress.map((k, v) => MapEntry(k.toString(), v));
      progressCurrent = (pMap['current'] as num?)?.toInt() ?? 0;
      targetValue = (pMap['threshold'] as num?)?.toInt() ?? targetValue;
      percentValue = (pMap['percent'] as num?)?.toDouble() ?? 0;
    } else if (rawProgress is num) {
      progressCurrent = rawProgress.toInt();
      percentValue =
          targetValue > 0 ? ((progressCurrent / targetValue) * 100).clamp(0, 100) : 0;
    }

    final isEarned = (json['earned'] ?? json['is_earned']) as bool? ??
        earnedAt != null;

    return ApiBadge(
      id: (json['id'] as num?)?.toInt() ?? 0,
      slug: (json['key'] ?? json['slug'])?.toString() ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      icon: json['icon'] as String?,
      tier: json['tier'] as String?,
      ruleType: json['rule_type'] as String?,
      userBadgeId: (json['user_badge_id'] as num?)?.toInt(),
      earnedAt: earnedAt,
      seenAt: seenAt,
      progress: progressCurrent,
      target: targetValue > 0 ? targetValue : 1,
      progressPercent: percentValue,
      isEarned: isEarned,
    );
  }
}

@immutable
class ApiPublicProfile {
  const ApiPublicProfile({
    required this.id,
    required this.name,
    this.username,
    this.avatarUrl,
    this.bio,
    this.isPrivate = false,
    this.isLocked = false,
    this.isFollowing = false,
    this.isBlocked = false,
    this.followStatus = 'none',
    this.followersCount = 0,
    this.followingCount = 0,
    this.postCount = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalSteps = 0,
    this.topBadges = const <ApiBadge>[],
    this.access = PublicProfileAccess.visible,
  });

  final int id;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? bio;
  final bool isPrivate;
  final bool isLocked;
  final bool isFollowing;
  final bool isBlocked;
  final String followStatus;
  final int followersCount;
  final int followingCount;
  final int postCount;
  final int currentStreak;
  final int longestStreak;
  final int totalSteps;
  final List<ApiBadge> topBadges;
  final PublicProfileAccess access;

  factory ApiPublicProfile.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final streak = data['streak'] is Map
        ? (data['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    // Backend returns HTTP 200 with `locked: true` for non-follower private profiles.
    final isLocked = (data['locked'] ?? data['is_locked']) as bool? ??
        (data['is_private'] as bool? ?? false) &&
            (data['can_view_details'] == false);
    final rawBadges = data['top_badges'];
    final topBadges = rawBadges is List
        ? rawBadges
            .whereType<Map>()
            .map(
              (m) => ApiBadge.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <ApiBadge>[];

    return ApiPublicProfile(
      id: (data['id'] as num?)?.toInt() ?? 0,
      name: (data['name'] as String?) ?? '',
      username: data['username'] as String?,
      avatarUrl: data['avatar_url'] as String?,
      bio: data['bio'] as String?,
      isPrivate: data['is_private'] as bool? ?? false,
      isLocked: isLocked,
      isFollowing: data['is_following'] as bool? ?? false,
      isBlocked: data['is_blocked'] as bool? ?? false,
      followStatus: (data['follow_status']?.toString()) ?? 'none',
      followersCount: (data['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (data['following_count'] as num?)?.toInt() ?? 0,
      postCount: (data['post_count'] as num?)?.toInt() ?? 0,
      currentStreak: (streak['current'] as num?)?.toInt() ?? 0,
      longestStreak: (streak['longest'] as num?)?.toInt() ?? 0,
      totalSteps: (data['total_steps'] as num?)?.toInt() ?? 0,
      topBadges: topBadges,
      access: isLocked
          ? PublicProfileAccess.privateLocked
          : PublicProfileAccess.visible,
    );
  }
}

abstract interface class ProfileBadgesRepository {
  Future<Result<ApiPublicProfile>> getPublicProfile(
    int userId, {
    CancelToken? cancelToken,
  });
  Future<Result<List<ApiBadge>>> getUserBadges(
    int userId, {
    CancelToken? cancelToken,
  });
  Future<Result<List<ApiBadge>>> getBadges({CancelToken? cancelToken});
  Future<Result<List<ApiBadge>>> getUnseenBadges({CancelToken? cancelToken});
  Future<Result<void>> markBadgeSeen(int badgeId);
}

class RemoteProfileBadgesRepository implements ProfileBadgesRepository {
  const RemoteProfileBadgesRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<ApiPublicProfile>> getPublicProfile(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    final res = await guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/users/$userId/profile',
        cancelToken: cancelToken,
      );
      return ApiPublicProfile.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    });

    // Map 403/404 on private/blocked profiles gracefully to structured access state.
    if (res case Failure(error: final err)
        when FriendlyErrorMapper.isPrivateOrBlockedProfileError(err)) {
      return Success<ApiPublicProfile>(
        ApiPublicProfile(
          id: userId,
          name: '',
          isPrivate: err.statusCode == 403,
          isLocked: err.statusCode == 403,
          access: err.statusCode == 403
              ? PublicProfileAccess.privateLocked
              : PublicProfileAccess.notFound,
        ),
      );
    }
    return res;
  }

  @override
  Future<Result<List<ApiBadge>>> getUserBadges(
    int userId, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/$userId/badges',
        cancelToken: cancelToken,
      );
      return _parseBadges(res.data?['data']);
    });
  }

  @override
  Future<Result<List<ApiBadge>>> getBadges({CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/badges',
        cancelToken: cancelToken,
      );
      return _parseBadges(res.data?['data']);
    });
  }

  @override
  Future<Result<List<ApiBadge>>> getUnseenBadges({CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/badges/unseen',
        cancelToken: cancelToken,
      );
      return _parseBadges(res.data?['data']);
    });
  }

  @override
  Future<Result<void>> markBadgeSeen(int badgeId) {
    return guard(() async {
      await _api.post<void>('/badges/$badgeId/seen');
    });
  }

  static List<ApiBadge> _parseBadges(Object? raw) {
    if (raw is! List) return const <ApiBadge>[];
    return raw
        .whereType<Map>()
        .map(
          (m) => ApiBadge.fromJson(m.map((k, v) => MapEntry(k.toString(), v))),
        )
        .toList(growable: false);
  }
}

class MockProfileBadgesRepository implements ProfileBadgesRepository {
  const MockProfileBadgesRepository();

  @override
  Future<Result<ApiPublicProfile>> getPublicProfile(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    return Success(
      ApiPublicProfile(
        id: userId,
        name: 'Maya Lin',
        username: 'maya_strides',
        currentStreak: 19,
        longestStreak: 28,
        followersCount: 124,
        followingCount: 88,
      ),
    );
  }

  @override
  Future<Result<List<ApiBadge>>> getUserBadges(
    int userId, {
    CancelToken? cancelToken,
  }) =>
      getBadges(cancelToken: cancelToken);

  @override
  Future<Result<List<ApiBadge>>> getBadges({CancelToken? cancelToken}) async {
    return const Success(<ApiBadge>[
      ApiBadge(
        id: 1,
        slug: 'streak_7',
        name: '7-Day Flame',
        description: 'Maintain a 7-day walking streak',
        progress: 7,
        target: 7,
        isEarned: true,
      ),
    ]);
  }

  @override
  Future<Result<List<ApiBadge>>> getUnseenBadges({
    CancelToken? cancelToken,
  }) async =>
      const Success(<ApiBadge>[]);

  @override
  Future<Result<void>> markBadgeSeen(int badgeId) async => const Success(null);
}

final profileBadgesRepositoryProvider = Provider<ProfileBadgesRepository>((ref) {
  return RemoteProfileBadgesRepository(ref.watch(apiClientProvider));
});

final publicProfileProvider =
    FutureProvider.autoDispose.family<ApiPublicProfile, int>((ref, userId) async {
  final cancelToken = CancelToken();
  ref.onDispose(() {
    if (!cancelToken.isCancelled) cancelToken.cancel('disposed');
  });
  final res = await ref
      .watch(profileBadgesRepositoryProvider)
      .getPublicProfile(userId, cancelToken: cancelToken);
  return switch (res) {
    Success(data: final profile) => profile,
    Failure(error: final err) => throw err,
  };
});

final badgesProvider = FutureProvider.autoDispose<List<ApiBadge>>((ref) async {
  final cancelToken = CancelToken();
  ref.onDispose(() {
    if (!cancelToken.isCancelled) cancelToken.cancel('disposed');
  });
  final res = await ref
      .watch(profileBadgesRepositoryProvider)
      .getBadges(cancelToken: cancelToken);
  return switch (res) {
    Success(data: final list) => list,
    Failure(error: final err) => throw err,
  };
});

final unseenBadgesProvider =
    FutureProvider.autoDispose<List<ApiBadge>>((ref) async {
  final cancelToken = CancelToken();
  ref.onDispose(() {
    if (!cancelToken.isCancelled) cancelToken.cancel('disposed');
  });
  final res = await ref
      .watch(profileBadgesRepositoryProvider)
      .getUnseenBadges(cancelToken: cancelToken);
  return switch (res) {
    Success(data: final list) => list,
    Failure(error: final err) => throw err,
  };
});
