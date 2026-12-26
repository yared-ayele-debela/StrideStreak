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
    this.earnedAt,
    this.progress = 0,
    this.target = 1,
    this.isEarned = false,
  });

  final int id;
  final String slug;
  final String name;
  final String description;
  final String? icon;
  final DateTime? earnedAt;
  final int progress;
  final int target;
  final bool isEarned;

  factory ApiBadge.fromJson(Map<String, dynamic> json) {
    final earnedRaw = json['earned_at'] as String?;
    final earnedAt =
        earnedRaw != null ? DateTime.tryParse(earnedRaw)?.toUtc() : null;
    return ApiBadge(
      id: (json['id'] as num?)?.toInt() ?? 0,
      slug: (json['slug'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      icon: json['icon'] as String?,
      earnedAt: earnedAt,
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      target: (json['target'] as num?)?.toInt() ?? 1,
      isEarned: json['is_earned'] as bool? ?? earnedAt != null,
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
    this.followStatus = 'none',
    this.followersCount = 0,
    this.followingCount = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalSteps = 0,
    this.access = PublicProfileAccess.visible,
  });

  final int id;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? bio;
  final bool isPrivate;
  final bool isLocked;
  final String followStatus;
  final int followersCount;
  final int followingCount;
  final int currentStreak;
  final int longestStreak;
  final int totalSteps;
  final PublicProfileAccess access;

  factory ApiPublicProfile.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final streak = data['streak'] is Map
        ? (data['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final isLocked = data['is_locked'] as bool? ??
        (data['is_private'] as bool? ?? false) &&
            (data['can_view_details'] == false);

    return ApiPublicProfile(
      id: (data['id'] as num?)?.toInt() ?? 0,
      name: (data['name'] as String?) ?? '',
      username: data['username'] as String?,
      avatarUrl: data['avatar_url'] as String?,
      bio: data['bio'] as String?,
      isPrivate: data['is_private'] as bool? ?? false,
      isLocked: isLocked,
      followStatus: (data['follow_status']?.toString()) ?? 'none',
      followersCount: (data['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (data['following_count'] as num?)?.toInt() ?? 0,
      currentStreak: (streak['current'] as num?)?.toInt() ?? 0,
      longestStreak: (streak['longest'] as num?)?.toInt() ?? 0,
      totalSteps: (data['total_steps'] as num?)?.toInt() ?? 0,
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
