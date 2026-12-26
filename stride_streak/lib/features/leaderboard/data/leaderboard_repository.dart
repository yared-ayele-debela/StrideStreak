import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/result.dart';

@immutable
class ApiLeagueMember {
  const ApiLeagueMember({
    required this.id,
    required this.userId,
    required this.name,
    this.username,
    this.avatarUrl,
    required this.rank,
    required this.weeklySteps,
    this.isCurrentUser = false,
  });

  final int id;
  final int userId;
  final String name;
  final String? username;
  final String? avatarUrl;
  final int rank;
  final int weeklySteps;
  final bool isCurrentUser;

  ApiLeagueMember copyWith({int? rank, int? weeklySteps}) {
    return ApiLeagueMember(
      id: id,
      userId: userId,
      name: name,
      username: username,
      avatarUrl: avatarUrl,
      rank: rank ?? this.rank,
      weeklySteps: weeklySteps ?? this.weeklySteps,
      isCurrentUser: isCurrentUser,
    );
  }

  factory ApiLeagueMember.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? (json['user'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return ApiLeagueMember(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (user['id'] as num?)?.toInt() ??
          (json['user_id'] as num?)?.toInt() ??
          0,
      name: (user['name'] ?? json['name'])?.toString() ?? '',
      username: (user['username'] ?? json['username'])?.toString(),
      avatarUrl: (user['avatar_url'] ?? json['avatar_url'])?.toString(),
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      weeklySteps: (json['weekly_steps'] ?? json['steps'] as num?)?.toInt() ?? 0,
      isCurrentUser: json['is_me'] as bool? ?? false,
    );
  }
}

@immutable
class ApiLeagueCurrent {
  const ApiLeagueCurrent({
    required this.leagueId,
    required this.tierName,
    required this.tierRank,
    required this.timeLeftSeconds,
    required this.promotionZoneCount,
    required this.demotionZoneCount,
    required this.members,
    required this.fetchedAtUtc,
  });

  final int leagueId;
  final String tierName;
  final int tierRank;
  final int timeLeftSeconds;
  final int promotionZoneCount;
  final int demotionZoneCount;
  final List<ApiLeagueMember> members;
  final DateTime fetchedAtUtc;

  /// Remaining duration anchored to server `time_left_seconds`.
  Duration remainingAt(DateTime nowUtc) {
    final elapsed = nowUtc.difference(fetchedAtUtc).inSeconds;
    final remaining = (timeLeftSeconds - elapsed).clamp(0, 1 << 30);
    return Duration(seconds: remaining);
  }

  ApiLeagueCurrent copyWith({List<ApiLeagueMember>? members}) {
    return ApiLeagueCurrent(
      leagueId: leagueId,
      tierName: tierName,
      tierRank: tierRank,
      timeLeftSeconds: timeLeftSeconds,
      promotionZoneCount: promotionZoneCount,
      demotionZoneCount: demotionZoneCount,
      members: members ?? this.members,
      fetchedAtUtc: fetchedAtUtc,
    );
  }

  factory ApiLeagueCurrent.fromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAtUtc,
  }) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final tier = data['tier'] is Map
        ? (data['tier'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawMembers = data['members'] ?? data['standings'];
    final members = rawMembers is List
        ? rawMembers
            .whereType<Map>()
            .map(
              (m) => ApiLeagueMember.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <ApiLeagueMember>[];

    return ApiLeagueCurrent(
      leagueId: (data['id'] ?? data['league_id'] as num?)?.toInt() ?? 0,
      tierName: (tier['name'] ?? data['tier_name'])?.toString() ?? 'Bronze',
      tierRank: (tier['rank'] ?? data['tier_rank'] as num?)?.toInt() ?? 1,
      timeLeftSeconds: (data['time_left_seconds'] as num?)?.toInt() ?? 0,
      promotionZoneCount: (data['promotion_count'] as num?)?.toInt() ?? 5,
      demotionZoneCount: (data['demotion_count'] as num?)?.toInt() ?? 5,
      members: members,
      fetchedAtUtc: (fetchedAtUtc ?? DateTime.now()).toUtc(),
    );
  }
}

@immutable
class ApiLeagueResult {
  const ApiLeagueResult({
    required this.leagueMemberId,
    required this.outcome, // promoted | stayed | demoted
    required this.finalRank,
    required this.fromTier,
    required this.toTier,
    required this.weeklySteps,
  });

  final int leagueMemberId;
  final String outcome;
  final int finalRank;
  final String fromTier;
  final String toTier;
  final int weeklySteps;

  factory ApiLeagueResult.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    return ApiLeagueResult(
      leagueMemberId:
          (data['league_member_id'] ?? data['id'] as num?)?.toInt() ?? 0,
      outcome: (data['outcome'] as String?) ?? 'stayed',
      finalRank: (data['final_rank'] as num?)?.toInt() ?? 1,
      fromTier: (data['from_tier'] as String?) ?? 'Bronze',
      toTier: (data['to_tier'] as String?) ?? 'Bronze',
      weeklySteps: (data['weekly_steps'] as num?)?.toInt() ?? 0,
    );
  }
}

abstract interface class LeaderboardRepository {
  Future<Result<ApiLeagueCurrent>> getCurrentLeague({CancelToken? cancelToken});
  Future<Result<List<Map<String, dynamic>>>> getLeagueHistory({
    CancelToken? cancelToken,
  });
  Future<Result<ApiLeagueResult?>> getLatestUnseenResult({
    CancelToken? cancelToken,
  });
  Future<Result<void>> markResultSeen(int leagueMemberId);
  Future<Result<List<ApiLeagueMember>>> getFriendsLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  });
  Future<Result<List<ApiLeagueMember>>> getGlobalLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  });
}

class RemoteLeaderboardRepository implements LeaderboardRepository {
  const RemoteLeaderboardRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<ApiLeagueCurrent>> getCurrentLeague({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/league/current',
        cancelToken: cancelToken,
      );
      return ApiLeagueCurrent.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> getLeagueHistory({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/league/history',
        cancelToken: cancelToken,
      );
      final list = res.data?['data'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
            .toList(growable: false);
      }
      return const <Map<String, dynamic>>[];
    });
  }

  @override
  Future<Result<ApiLeagueResult?>> getLatestUnseenResult({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/league/result/latest',
        cancelToken: cancelToken,
      );
      final data = res.data?['data'];
      if (data == null) return null;
      return ApiLeagueResult.fromJson(res.data!);
    });
  }

  @override
  Future<Result<void>> markResultSeen(int leagueMemberId) {
    return guard(
      () => _api.post<void>('/league/result/$leagueMemberId/seen'),
    );
  }

  @override
  Future<Result<List<ApiLeagueMember>>> getFriendsLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/leaderboard/friends',
        queryParameters: <String, dynamic>{'period': period},
        cancelToken: cancelToken,
      );
      return _parseMembers(res.data?['data']);
    });
  }

  @override
  Future<Result<List<ApiLeagueMember>>> getGlobalLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/leaderboard/global',
        queryParameters: <String, dynamic>{'period': period},
        cancelToken: cancelToken,
      );
      return _parseMembers(res.data?['data']);
    });
  }

  static List<ApiLeagueMember> _parseMembers(Object? raw) {
    if (raw is! List) return const <ApiLeagueMember>[];
    return raw
        .whereType<Map>()
        .map(
          (m) => ApiLeagueMember.fromJson(
            m.map((k, v) => MapEntry(k.toString(), v)),
          ),
        )
        .toList(growable: false);
  }
}

class MockLeaderboardRepository implements LeaderboardRepository {
  const MockLeaderboardRepository();

  @override
  Future<Result<ApiLeagueCurrent>> getCurrentLeague({
    CancelToken? cancelToken,
  }) async {
    return Success(
      ApiLeagueCurrent(
        leagueId: 1,
        tierName: 'Gold',
        tierRank: 3,
        timeLeftSeconds: 259200,
        promotionZoneCount: 5,
        demotionZoneCount: 5,
        members: const <ApiLeagueMember>[],
        fetchedAtUtc: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> getLeagueHistory({
    CancelToken? cancelToken,
  }) async =>
      const Success(<Map<String, dynamic>>[]);

  @override
  Future<Result<ApiLeagueResult?>> getLatestUnseenResult({
    CancelToken? cancelToken,
  }) async =>
      const Success(null);

  @override
  Future<Result<void>> markResultSeen(int leagueMemberId) async =>
      const Success(null);

  @override
  Future<Result<List<ApiLeagueMember>>> getFriendsLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  }) async =>
      const Success(<ApiLeagueMember>[]);

  @override
  Future<Result<List<ApiLeagueMember>>> getGlobalLeaderboard({
    String period = 'week',
    CancelToken? cancelToken,
  }) async =>
      const Success(<ApiLeagueMember>[]);
}

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return RemoteLeaderboardRepository(ref.watch(apiClientProvider));
});

/// Live league state supporting in-place rank reordering from Reverb events.
class CurrentLeagueNotifier extends AsyncNotifier<ApiLeagueCurrent> {
  @override
  Future<ApiLeagueCurrent> build() async {
    final token = CancelToken();
    ref.onDispose(() {
      if (!token.isCancelled) token.cancel('disposed');
    });
    final res = await ref
        .watch(leaderboardRepositoryProvider)
        .getCurrentLeague(cancelToken: token);
    return switch (res) {
      Success(data: final league) => league,
      Failure(error: final err) => throw err,
    };
  }

  /// Applies an in-place rank/step update pushed from Reverb `leagues.{id}`.
  void applyRealtimeRankUpdate({
    required int userId,
    required int weeklySteps,
  }) {
    final current = state.value;
    if (current == null) return;
    final updated = current.members
        .map(
          (m) => m.userId == userId ? m.copyWith(weeklySteps: weeklySteps) : m,
        )
        .toList()
      ..sort((a, b) => b.weeklySteps.compareTo(a.weeklySteps));
    final reranked = <ApiLeagueMember>[
      for (int i = 0; i < updated.length; i++) updated[i].copyWith(rank: i + 1),
    ];
    state = AsyncData<ApiLeagueCurrent>(current.copyWith(members: reranked));
  }
}

final currentLeagueProvider =
    AsyncNotifierProvider.autoDispose<CurrentLeagueNotifier, ApiLeagueCurrent>(
  CurrentLeagueNotifier.new,
);
