import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/user_database.dart';
import '../../../core/db/user_database_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/result.dart';

/// DTO for `GET /api/v1/home` matching `HomeSummaryResource`.
@immutable
class HomeSummaryDto {
  const HomeSummaryDto({
    required this.date,
    required this.steps,
    required this.goal,
    required this.remainingSteps,
    required this.distanceM,
    required this.calories,
    required this.activeMinutes,
    required this.currentStreak,
    required this.longestStreak,
    required this.freezesAvailable,
    required this.streakAtRisk,
    required this.validationStatus,
    this.weekStrip = const <HomeWeekStripDayDto>[],
    this.activeChallengeTitle,
    this.activeChallengeSteps = 0,
    this.activeChallengeTarget = 0,
    this.friendsWalkingNow = const <Map<String, dynamic>>[],
    this.rawJson = const <String, dynamic>{},
  });

  final String date;
  final int steps;
  final int goal;
  final int remainingSteps;
  final int distanceM;
  final int calories;
  final int activeMinutes;
  final int currentStreak;
  final int longestStreak;
  final int freezesAvailable;
  final bool streakAtRisk;
  final String validationStatus; // clean | held | rejected
  final List<HomeWeekStripDayDto> weekStrip;
  final String? activeChallengeTitle;
  final int activeChallengeSteps;
  final int activeChallengeTarget;
  final List<Map<String, dynamic>> friendsWalkingNow;
  final Map<String, dynamic> rawJson;

  /// Goal celebration is ONLY allowed when the server confirms goal met AND
  /// validation status is `clean` (never for `held` or `rejected`).
  bool get isCleanGoalReached =>
      steps >= goal && goal > 0 && validationStatus == 'clean';

  factory HomeSummaryDto.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final today = _asMap(data['today']);
    final streak = _asMap(data['streak']);
    final challenge = _asMap(data['active_challenge']);
    final rawWeek = data['week_strip'];
    final week = rawWeek is List
        ? rawWeek
            .whereType<Map>()
            .map(
              (m) => HomeWeekStripDayDto.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <HomeWeekStripDayDto>[];

    final rawFriends = data['friends_walking_now'];
    final friends = rawFriends is List
        ? rawFriends
            .whereType<Map>()
            .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
            .toList(growable: false)
        : const <Map<String, dynamic>>[];

    final steps = (today['steps'] as num?)?.toInt() ?? 0;
    final goal = (today['goal'] as num?)?.toInt() ?? 8000;

    return HomeSummaryDto(
      date: (today['date'] as String?) ?? '',
      steps: steps,
      goal: goal,
      remainingSteps:
          (today['remaining_steps'] as num?)?.toInt() ?? (goal - steps).clamp(0, goal),
      distanceM: (today['distance_m'] as num?)?.toInt() ?? 0,
      calories: (today['calories'] as num?)?.toInt() ?? 0,
      activeMinutes: (today['active_minutes'] as num?)?.toInt() ?? 0,
      currentStreak: (streak['current'] as num?)?.toInt() ?? 0,
      longestStreak: (streak['longest'] as num?)?.toInt() ?? 0,
      freezesAvailable: (data['freezes_available'] as num?)?.toInt() ?? 0,
      streakAtRisk: data['streak_at_risk'] as bool? ?? false,
      validationStatus:
          (today['validation_status'] as String?) ?? 'clean',
      weekStrip: week,
      activeChallengeTitle:
          (challenge['name'] ?? challenge['title']) as String?,
      activeChallengeSteps: (challenge['my_steps'] as num?)?.toInt() ?? 0,
      activeChallengeTarget:
          ((challenge['target_steps'] ?? challenge['leader_steps']) as num?)
                  ?.toInt() ??
              0,
      friendsWalkingNow: friends,
      rawJson: data,
    );
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }
}

@immutable
class HomeWeekStripDayDto {
  const HomeWeekStripDayDto({
    required this.date,
    required this.dayLabel,
    required this.steps,
    required this.status,
    required this.isToday,
  });

  final String date;
  final String dayLabel;
  final int steps;
  final String status; // met | frozen | missed | today
  final bool isToday;

  factory HomeWeekStripDayDto.fromJson(Map<String, dynamic> json) {
    return HomeWeekStripDayDto(
      date: (json['date'] as String?) ?? '',
      dayLabel: (json['day_label'] as String?) ?? '',
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'missed',
      isToday: json['is_today'] as bool? ?? false,
    );
  }
}

/// DTO for `GET /api/v1/streak?month=YYYY-MM`.
@immutable
class StreakFreezeHistoryDto {
  const StreakFreezeHistoryDto({
    required this.id,
    this.earnedAt,
    this.usedOn,
    this.earnedForStreak,
  });

  final int id;
  final String? earnedAt;
  final String? usedOn;
  final int? earnedForStreak;

  factory StreakFreezeHistoryDto.fromJson(Map<String, dynamic> json) {
    return StreakFreezeHistoryDto(
      id: (json['id'] as num?)?.toInt() ?? 0,
      earnedAt: json['earned_at'] as String?,
      usedOn: json['used_on'] as String?,
      earnedForStreak: (json['earned_for_streak'] as num?)?.toInt(),
    );
  }
}

@immutable
class StreakOverviewDto {
  const StreakOverviewDto({
    required this.current,
    required this.longest,
    required this.totalSteps,
    required this.freezesAvailable,
    required this.month,
    required this.history,
    this.lastGoalDate,
    this.nextMilestoneTarget = 7,
    this.nextMilestoneRemaining = 7,
    this.nextMilestoneProgressPercent = 0,
    this.freezeHistory = const <StreakFreezeHistoryDto>[],
    this.rawJson = const <String, dynamic>{},
  });

  final int current;
  final int longest;
  final int totalSteps;
  final int freezesAvailable;
  final String month;
  final List<StreakCalendarDayDto> history;
  final String? lastGoalDate;
  final int nextMilestoneTarget;
  final int nextMilestoneRemaining;
  final double nextMilestoneProgressPercent;
  final List<StreakFreezeHistoryDto> freezeHistory;
  final Map<String, dynamic> rawJson;

  factory StreakOverviewDto.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawHistory = data['history'];
    final history = rawHistory is List
        ? rawHistory
            .whereType<Map>()
            .map(
              (m) => StreakCalendarDayDto.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <StreakCalendarDayDto>[];
    final rawFreezes = data['freeze_history'];
    final freezeHistory = rawFreezes is List
        ? rawFreezes
            .whereType<Map>()
            .map(
              (m) => StreakFreezeHistoryDto.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <StreakFreezeHistoryDto>[];
    final milestone = data['next_milestone'] is Map
        ? (data['next_milestone'] as Map)
            .map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};

    return StreakOverviewDto(
      current: (data['current'] as num?)?.toInt() ?? 0,
      longest: (data['longest'] as num?)?.toInt() ?? 0,
      totalSteps: (data['total_steps'] as num?)?.toInt() ?? 0,
      freezesAvailable: (data['freezes_available'] as num?)?.toInt() ?? 0,
      month: (data['month'] as String?) ?? '',
      history: history,
      lastGoalDate: data['last_goal_date'] as String?,
      nextMilestoneTarget: (milestone['target'] as num?)?.toInt() ?? 7,
      nextMilestoneRemaining: (milestone['remaining'] as num?)?.toInt() ?? 0,
      nextMilestoneProgressPercent:
          (milestone['progress_percent'] as num?)?.toDouble() ?? 0,
      freezeHistory: freezeHistory,
      rawJson: data,
    );
  }
}

@immutable
class StreakCalendarDayDto {
  const StreakCalendarDayDto({
    required this.date,
    required this.status,
    required this.isProvisional,
  });

  final String date;
  final String? status; // met | frozen | missed | null
  final bool isProvisional;

  factory StreakCalendarDayDto.fromJson(Map<String, dynamic> json) {
    return StreakCalendarDayDto(
      date: (json['date'] as String?) ?? '',
      status: json['status'] as String?,
      isProvisional: json['is_provisional'] as bool? ?? false,
    );
  }
}

abstract interface class HomeStreakRepository {
  Future<HomeSummaryDto?> readCachedHome();
  Future<Result<HomeSummaryDto>> fetchHome({CancelToken? cancelToken});
  Future<StreakOverviewDto?> readCachedStreak(String yearMonth);
  Future<Result<StreakOverviewDto>> fetchStreak(
    String yearMonth, {
    CancelToken? cancelToken,
  });
}

class RemoteHomeStreakRepository implements HomeStreakRepository {
  const RemoteHomeStreakRepository({
    required ApiClient api,
    required UserDatabase db,
  })  : _api = api,
        _db = db;

  static const String homeCacheKey = 'home_summary_v1';
  static String streakCacheKey(String ym) => 'streak_overview_$ym';

  final ApiClient _api;
  final UserDatabase _db;

  @override
  Future<HomeSummaryDto?> readCachedHome() async {
    try {
      final entry = await _db.cacheEntriesDao.read(homeCacheKey);
      if (entry == null) return null;
      final decoded = jsonDecode(entry.json);
      if (decoded is Map<String, dynamic>) {
        return HomeSummaryDto.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Result<HomeSummaryDto>> fetchHome({CancelToken? cancelToken}) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/home',
        cancelToken: cancelToken,
      );
      final dto = HomeSummaryDto.fromJson(
        response.data ?? const <String, dynamic>{},
      );
      await _db.cacheEntriesDao.write(
        key: homeCacheKey,
        json: jsonEncode(dto.rawJson),
      );
      return dto;
    });
  }

  @override
  Future<StreakOverviewDto?> readCachedStreak(String yearMonth) async {
    try {
      final entry = await _db.cacheEntriesDao.read(streakCacheKey(yearMonth));
      if (entry == null) return null;
      final decoded = jsonDecode(entry.json);
      if (decoded is Map<String, dynamic>) {
        return StreakOverviewDto.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Result<StreakOverviewDto>> fetchStreak(
    String yearMonth, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/streak',
        queryParameters: <String, dynamic>{'month': yearMonth},
        cancelToken: cancelToken,
      );
      final dto = StreakOverviewDto.fromJson(
        response.data ?? const <String, dynamic>{},
      );
      await _db.cacheEntriesDao.write(
        key: streakCacheKey(yearMonth),
        json: jsonEncode(dto.rawJson),
      );
      return dto;
    });
  }
}

class MockHomeStreakRepository implements HomeStreakRepository {
  const MockHomeStreakRepository();

  @override
  Future<HomeSummaryDto?> readCachedHome() async => null;

  @override
  Future<Result<HomeSummaryDto>> fetchHome({CancelToken? cancelToken}) async {
    return const Success<HomeSummaryDto>(
      HomeSummaryDto(
        date: '2026-12-22',
        steps: 5420,
        goal: 8000,
        remainingSteps: 2580,
        distanceM: 4100,
        calories: 245,
        activeMinutes: 48,
        currentStreak: 12,
        longestStreak: 19,
        freezesAvailable: 1,
        streakAtRisk: false,
        validationStatus: 'clean',
      ),
    );
  }

  @override
  Future<StreakOverviewDto?> readCachedStreak(String yearMonth) async => null;

  @override
  Future<Result<StreakOverviewDto>> fetchStreak(
    String yearMonth, {
    CancelToken? cancelToken,
  }) async {
    return Success<StreakOverviewDto>(
      StreakOverviewDto(
        current: 12,
        longest: 19,
        totalSteps: 142300,
        freezesAvailable: 1,
        month: yearMonth,
        history: const <StreakCalendarDayDto>[],
      ),
    );
  }
}

final homeStreakRepositoryProvider = Provider<HomeStreakRepository>((ref) {
  return RemoteHomeStreakRepository(
    api: ref.watch(apiClientProvider),
    db: ref.watch(userDatabaseProvider),
  );
});

/// Monthly streak provider (`GET /streak?month=YYYY-MM`) with Drift SWR cache.
final streakOverviewProvider =
    FutureProvider.family<StreakOverviewDto, String>((ref, yearMonth) async {
  final repo = ref.watch(homeStreakRepositoryProvider);
  final cancelToken = CancelToken();
  ref.onDispose(() {
    if (!cancelToken.isCancelled) cancelToken.cancel('disposed');
  });

  final res = await repo.fetchStreak(yearMonth, cancelToken: cancelToken);
  return switch (res) {
    Success(data: final dto) => dto,
    Failure(error: final error) =>
      (await repo.readCachedStreak(yearMonth)) ?? (throw error),
  };
});
