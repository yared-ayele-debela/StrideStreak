import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/network/paginated_notifier.dart';
import '../../../core/network/result.dart';

/// User summary returned by search, suggested, followers, following, and blocks.
@immutable
class ApiUserSummary {
  const ApiUserSummary({
    required this.id,
    required this.name,
    this.username,
    this.avatarUrl,
    this.bio,
    this.isPrivate = false,
    this.followersCount = 0,
    this.followingCount = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.followStatus = 'none',
  });

  final int id;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? bio;
  final bool isPrivate;
  final int followersCount;
  final int followingCount;
  final int currentStreak;
  final int longestStreak;
  final String followStatus; // none | pending | accepted | following

  ApiUserSummary copyWith({
    String? followStatus,
    int? followersCount,
  }) {
    return ApiUserSummary(
      id: id,
      name: name,
      username: username,
      avatarUrl: avatarUrl,
      bio: bio,
      isPrivate: isPrivate,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      followStatus: followStatus ?? this.followStatus,
    );
  }

  factory ApiUserSummary.fromJson(Map<String, dynamic> json) {
    final streak = json['streak'] is Map
        ? (json['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return ApiUserSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      username: json['username'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      isPrivate: json['is_private'] as bool? ?? false,
      followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (json['following_count'] as num?)?.toInt() ?? 0,
      currentStreak: (streak['current'] as num?)?.toInt() ?? 0,
      longestStreak: (streak['longest'] as num?)?.toInt() ?? 0,
      followStatus: (json['follow_status']?.toString()) ?? 'none',
    );
  }
}

@immutable
class ApiFollowRequest {
  const ApiFollowRequest({
    required this.id,
    required this.requester,
    this.createdAt,
  });

  final int id;
  final ApiUserSummary requester;
  final DateTime? createdAt;

  factory ApiFollowRequest.fromJson(Map<String, dynamic> json) {
    final rawUser = json['follower'] ?? json['user'] ?? json;
    final userMap = rawUser is Map
        ? rawUser.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final createdRaw = json['created_at'] as String?;
    return ApiFollowRequest(
      id: (json['id'] as num?)?.toInt() ?? 0,
      requester: ApiUserSummary.fromJson(userMap),
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
    );
  }
}

@immutable
class ApiRecentSearch {
  const ApiRecentSearch({
    required this.id,
    this.query,
    this.user,
    this.updatedAt,
  });

  final int id;
  final String? query;
  final ApiUserSummary? user;
  final DateTime? updatedAt;

  String get displayLabel => query ?? user?.username ?? user?.name ?? '';

  factory ApiRecentSearch.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final updatedRaw = json['updated_at'] as String?;
    return ApiRecentSearch(
      id: (json['id'] as num?)?.toInt() ?? 0,
      query: json['query'] as String?,
      user: userRaw is Map
          ? ApiUserSummary.fromJson(
              userRaw.map((k, v) => MapEntry(k.toString(), v)),
            )
          : null,
      updatedAt:
          updatedRaw != null ? DateTime.tryParse(updatedRaw)?.toUtc() : null,
    );
  }
}

abstract interface class SocialGraphRepository {
  Future<Result<Paginated<ApiUserSummary>>> searchUsers(
    String query, {
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  });

  Future<Result<List<ApiUserSummary>>> getSuggested({CancelToken? cancelToken});
  Future<Result<ApiUserSummary>> getUser(
    int userId, {
    CancelToken? cancelToken,
  });

  Future<Result<List<String>>> getRecentSearches({CancelToken? cancelToken});
  Future<Result<List<ApiRecentSearch>>> getRecentSearchItems({
    CancelToken? cancelToken,
  });
  Future<Result<void>> saveRecentSearch(String query, {int? searchedUserId});
  Future<Result<void>> deleteRecentSearch(int recentSearchId);
  Future<Result<void>> clearRecentSearches();
  Future<Result<List<Map<String, dynamic>>>> getFriendsWalkingNow({
    int limit = 15,
    CancelToken? cancelToken,
  });

  Future<Result<String>> followUser(int userId);
  Future<Result<void>> unfollowUser(int userId);

  Future<Result<Paginated<ApiFollowRequest>>> getFollowRequests({
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<void>> acceptFollowRequest(int requestId);
  Future<Result<void>> declineFollowRequest(int requestId);

  Future<Result<Paginated<ApiUserSummary>>> getFollowers(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<Paginated<ApiUserSummary>>> getFollowing(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  });

  Future<Result<void>> blockUser(int userId);
  Future<Result<void>> unblockUser(int userId);
  Future<Result<Paginated<ApiUserSummary>>> getBlockedUsers({
    String? cursor,
    CancelToken? cancelToken,
  });

  Future<Result<void>> reportUser(int userId, {required String reason, String? details});
  Future<Result<bool>> updatePrivacy({required bool isPrivate});
}

class RemoteSocialGraphRepository implements SocialGraphRepository {
  const RemoteSocialGraphRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<Paginated<ApiUserSummary>>> searchUsers(
    String query, {
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/search',
        queryParameters: <String, dynamic>{
          'q': query.trim(),
          'per_page': perPage,
          if (cursor != null) 'cursor': cursor,
        },
        cancelToken: cancelToken,
      );
      return Paginated<ApiUserSummary>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiUserSummary.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<List<ApiUserSummary>>> getSuggested({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/suggested',
        cancelToken: cancelToken,
      );
      final list = res.data?['data'];
      if (list is List) {
        return list
            .map((e) => ApiUserSummary.fromJson(_asMap(e)))
            .toList(growable: false);
      }
      return const <ApiUserSummary>[];
    });
  }

  @override
  Future<Result<ApiUserSummary>> getUser(
    int userId, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/$userId',
        cancelToken: cancelToken,
      );
      return ApiUserSummary.fromJson(_asMap(res.data?['data'] ?? res.data));
    });
  }

  @override
  Future<Result<List<String>>> getRecentSearches({CancelToken? cancelToken}) async {
    final res = await getRecentSearchItems(cancelToken: cancelToken);
    return switch (res) {
      Success(data: final items) => Success(
          items
              .map((e) => e.displayLabel)
              .where((s) => s.isNotEmpty)
              .toList(growable: false),
        ),
      Failure(error: final err) => Failure(err),
    };
  }

  @override
  Future<Result<List<ApiRecentSearch>>> getRecentSearchItems({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/me/recent-searches',
        cancelToken: cancelToken,
      );
      final list = res.data?['data'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map((e) => ApiRecentSearch.fromJson(_asMap(e)))
            .toList(growable: false);
      }
      return const <ApiRecentSearch>[];
    });
  }

  @override
  Future<Result<void>> saveRecentSearch(String query, {int? searchedUserId}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty && searchedUserId == null) {
      return Future.value(const Success(null));
    }
    return guard(() async {
      await _api.post<Map<String, dynamic>>(
        '/me/recent-searches',
        data: <String, dynamic>{
          if (trimmed.isNotEmpty)
            'query': trimmed.length > 80 ? trimmed.substring(0, 80) : trimmed,
          if (searchedUserId != null) 'searched_user_id': searchedUserId,
        },
      );
    });
  }

  @override
  Future<Result<void>> deleteRecentSearch(int recentSearchId) {
    return guard(() async {
      await _api.delete<void>('/me/recent-searches/$recentSearchId');
    });
  }

  @override
  Future<Result<void>> clearRecentSearches() {
    return guard(() async {
      await _api.delete<void>('/me/recent-searches');
    });
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> getFriendsWalkingNow({
    int limit = 15,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/friends/walking-now',
        queryParameters: <String, dynamic>{'limit': limit.clamp(1, 50)},
        cancelToken: cancelToken,
      );
      final list = res.data?['data'];
      if (list is List) {
        return list.whereType<Map>().map(_asMap).toList(growable: false);
      }
      return const <Map<String, dynamic>>[];
    });
  }

  @override
  Future<Result<String>> followUser(int userId) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>('/users/$userId/follow');
      final data = _asMap(res.data?['data'] ?? res.data);
      return (data['status']?.toString()) ?? 'accepted';
    });
  }

  @override
  Future<Result<void>> unfollowUser(int userId) {
    return guard(() async {
      await _api.delete<void>('/users/$userId/follow');
    });
  }

  @override
  Future<Result<Paginated<ApiFollowRequest>>> getFollowRequests({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/follow-requests',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiFollowRequest>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiFollowRequest.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<void>> acceptFollowRequest(int requestId) {
    return guard(() async {
      await _api.post<void>('/follow-requests/$requestId/accept');
    });
  }

  @override
  Future<Result<void>> declineFollowRequest(int requestId) {
    return guard(() async {
      await _api.post<void>('/follow-requests/$requestId/decline');
    });
  }

  @override
  Future<Result<Paginated<ApiUserSummary>>> getFollowers(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/$userId/followers',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiUserSummary>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiUserSummary.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<Paginated<ApiUserSummary>>> getFollowing(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/$userId/following',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiUserSummary>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiUserSummary.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<void>> blockUser(int userId) {
    return guard(() async {
      await _api.post<void>('/users/$userId/block');
    });
  }

  @override
  Future<Result<void>> unblockUser(int userId) {
    return guard(() async {
      await _api.delete<void>('/users/$userId/block');
    });
  }

  @override
  Future<Result<Paginated<ApiUserSummary>>> getBlockedUsers({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/me/blocked',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiUserSummary>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiUserSummary.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<void>> reportUser(
    int userId, {
    required String reason,
    String? details,
  }) {
    return guard(() async {
      await _api.post<void>(
        '/users/$userId/report',
        data: <String, dynamic>{
          'reason': reason,
          if (details != null && details.trim().isNotEmpty)
            'note': details.trim(),
        },
      );
    });
  }

  @override
  Future<Result<bool>> updatePrivacy({required bool isPrivate}) {
    return guard(() async {
      final res = await _api.patch<Map<String, dynamic>>(
        '/me/privacy',
        data: <String, dynamic>{'is_private': isPrivate},
      );
      final data = _asMap(res.data?['data'] ?? res.data);
      return data['is_private'] as bool? ?? isPrivate;
    });
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }
}

class MockSocialGraphRepository implements SocialGraphRepository {
  const MockSocialGraphRepository();

  static const _mockUsers = <ApiUserSummary>[
    ApiUserSummary(
      id: 101,
      name: 'Maya Lin',
      username: 'maya_strides',
      currentStreak: 19,
      followersCount: 124,
      followingCount: 88,
    ),
    ApiUserSummary(
      id: 102,
      name: 'Liam O\'Connor',
      username: 'liam_walks',
      isPrivate: true,
      currentStreak: 11,
      followersCount: 42,
      followingCount: 39,
    ),
  ];

  @override
  Future<Result<Paginated<ApiUserSummary>>> searchUsers(
    String query, {
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  }) async {
    final q = query.trim().toLowerCase();
    final filtered = _mockUsers
        .where(
          (u) =>
              u.name.toLowerCase().contains(q) ||
              (u.username?.toLowerCase().contains(q) ?? false),
        )
        .toList();
    return Success(Paginated(items: filtered, hasMore: false));
  }

  @override
  Future<Result<List<ApiUserSummary>>> getSuggested({
    CancelToken? cancelToken,
  }) async =>
      const Success(_mockUsers);

  @override
  Future<Result<ApiUserSummary>> getUser(
    int userId, {
    CancelToken? cancelToken,
  }) async =>
      Success(_mockUsers.firstWhere((u) => u.id == userId, orElse: () => _mockUsers.first));

  @override
  Future<Result<List<String>>> getRecentSearches({
    CancelToken? cancelToken,
  }) async =>
      const Success(<String>['maya', 'liam']);

  @override
  Future<Result<List<ApiRecentSearch>>> getRecentSearchItems({
    CancelToken? cancelToken,
  }) async =>
      const Success(<ApiRecentSearch>[
        ApiRecentSearch(id: 1, query: 'maya'),
        ApiRecentSearch(id: 2, query: 'liam'),
      ]);

  @override
  Future<Result<void>> saveRecentSearch(
    String query, {
    int? searchedUserId,
  }) async =>
      const Success(null);

  @override
  Future<Result<void>> deleteRecentSearch(int recentSearchId) async =>
      const Success(null);

  @override
  Future<Result<void>> clearRecentSearches() async => const Success(null);

  @override
  Future<Result<List<Map<String, dynamic>>>> getFriendsWalkingNow({
    int limit = 15,
    CancelToken? cancelToken,
  }) async =>
      const Success(<Map<String, dynamic>>[]);

  @override
  Future<Result<String>> followUser(int userId) async =>
      const Success('accepted');

  @override
  Future<Result<void>> unfollowUser(int userId) async => const Success(null);

  @override
  Future<Result<Paginated<ApiFollowRequest>>> getFollowRequests({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiFollowRequest>.empty());

  @override
  Future<Result<void>> acceptFollowRequest(int requestId) async =>
      const Success(null);

  @override
  Future<Result<void>> declineFollowRequest(int requestId) async =>
      const Success(null);

  @override
  Future<Result<Paginated<ApiUserSummary>>> getFollowers(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      const Success(Paginated(items: _mockUsers, hasMore: false));

  @override
  Future<Result<Paginated<ApiUserSummary>>> getFollowing(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      const Success(Paginated(items: _mockUsers, hasMore: false));

  @override
  Future<Result<void>> blockUser(int userId) async => const Success(null);

  @override
  Future<Result<void>> unblockUser(int userId) async => const Success(null);

  @override
  Future<Result<Paginated<ApiUserSummary>>> getBlockedUsers({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiUserSummary>.empty());

  @override
  Future<Result<void>> reportUser(
    int userId, {
    required String reason,
    String? details,
  }) async =>
      const Success(null);

  @override
  Future<Result<bool>> updatePrivacy({required bool isPrivate}) async =>
      Success(isPrivate);
}

final socialGraphRepositoryProvider = Provider<SocialGraphRepository>((ref) {
  return RemoteSocialGraphRepository(ref.watch(apiClientProvider));
});

/// Cursor-paginated followers notifier using the shared [PaginatedNotifier].
class FollowersPaginatedNotifier extends PaginatedNotifier<ApiUserSummary> {
  FollowersPaginatedNotifier(this.userId);
  final int userId;

  @override
  String idOf(ApiUserSummary item) => item.id.toString();

  @override
  Future<Result<Paginated<ApiUserSummary>>> fetchPage({
    String? cursor,
    required CancelToken cancelToken,
  }) {
    return ref.read(socialGraphRepositoryProvider).getFollowers(
          userId,
          cursor: cursor,
          cancelToken: cancelToken,
        );
  }
}

final followersPaginatedProvider = AsyncNotifierProvider.autoDispose
    .family<FollowersPaginatedNotifier, PaginatedState<ApiUserSummary>, int>(
  FollowersPaginatedNotifier.new,
);
