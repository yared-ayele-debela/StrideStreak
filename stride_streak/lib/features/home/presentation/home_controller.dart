import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/cache/swr_cache_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/db/user_database_models.dart';
import '../../../core/mock/mock_data.dart';
import '../../../core/network/result.dart';
import '../../../core/sync/offline_step_sync_queue.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../steps/data/step_sync_service.dart';
import '../../steps/data/steps_repository.dart';
import '../../steps/presentation/sync_status_provider.dart';
import '../data/home_streak_repository.dart';

const String kStreakFlameHeroTag = 'stride-streak-flame-hero';

/// Drives the Home dashboard:
/// - In signed-in live mode: watches local Drift `watchToday()` & `watchWeek()`
///   for instant updates, loads `GET /home` via SWR cache (showing skeletons
///   only when there is no cache), and reconciles after step syncs.
/// - Celebration (`HomeViewState.goalReached`) is ONLY triggered when the
///   server confirms goal met AND validation status is `clean` (never `held` or
///   `rejected`).
/// - In unauthenticated / mock / debug preview mode: keeps the existing mock
///   preview dashboard & debug switcher working identically.
class HomeController extends Notifier<HomeDashboardData> {
  static const Duration _homeStaleAfter = Duration(seconds: 30);
  static const Duration _streakStaleAfter = Duration(seconds: 60);

  StreamSubscription<StepDayRow?>? _todaySub;
  StreamSubscription<List<StepDayRow>>? _weekSub;
  bool _debugOverrideActive = false;

  @override
  HomeDashboardData build() {
    _todaySub?.cancel();
    _weekSub?.cancel();
    _debugOverrideActive = false;

    ref.onDispose(() {
      unawaited(_todaySub?.cancel());
      unawaited(_weekSub?.cancel());
    });

    final fallback = MockData.dashboardForState(HomeViewState.inProgress);
    final user = ref.watch(
      authControllerProvider.select((async) => async.value?.user),
    );
    final useMocks = ref.watch(appConfigProvider).useMocks;

    if (user != null && !useMocks) {
      _subscribeLocalSteps(user.timezone, user.effectiveDailyGoal);
      unawaited(_loadHomeSwr());
    } else {
      unawaited(_hydrateAndRevalidateFromDrift(fallback));
    }

    return fallback;
  }

  void setViewState(HomeViewState nextState) {
    _debugOverrideActive = true;
    final next = MockData.dashboardForState(nextState);
    state = next;
    if (nextState != HomeViewState.loading && nextState != HomeViewState.error) {
      unawaited(_persistSnapshot(next));
    }
  }

  /// Pull-to-refresh on Home: runs step sync (bypassing 30s debounce),
  /// reconciles with `GET /steps/today` & `GET /steps/week`, and refreshes
  /// `GET /home` + Streak cache.
  Future<void> pullToRefresh() async {
    _debugOverrideActive = false;
    final user = ref.read(authControllerProvider).value?.user;
    if (user == null || ref.read(appConfigProvider).useMocks) {
      return;
    }

    await ref.read(syncStatusProvider.notifier).triggerSync(
          reason: StepSyncReason.pullToRefresh,
          reconcile: true,
        );
    await _fetchFreshHome();
    ref.invalidate(streakOverviewProvider);
  }

  /// Retries after an error by briefly showing skeletons before restoring data.
  Future<void> retry() async {
    final user = ref.read(authControllerProvider).value?.user;
    if (user != null && !ref.read(appConfigProvider).useMocks && !_debugOverrideActive) {
      state = MockData.dashboardForState(HomeViewState.loading);
      await _fetchFreshHome();
      return;
    }

    state = MockData.dashboardForState(HomeViewState.loading);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    final fresh = MockData.dashboardForState(HomeViewState.inProgress);
    state = fresh;
    unawaited(_persistSnapshot(fresh));
  }

  Future<void> enqueueOfflineSteps(StepSyncPayload payload) async {
    final queue = ref.read(offlineStepSyncQueueProvider);
    await queue.enqueue(payload);
  }

  void _subscribeLocalSteps(String profileTimezone, int dailyGoal) {
    final stepsRepo = ref.read(stepsRepositoryProvider);

    _todaySub = stepsRepo
        .watchToday(profileTimezone: profileTimezone)
        .listen((todayRow) {
      if (_debugOverrideActive || todayRow == null) return;
      _applyLocalTodayRow(todayRow, dailyGoal);
    });

    _weekSub = stepsRepo
        .watchWeek(profileTimezone: profileTimezone)
        .listen((weekRows) {
      if (_debugOverrideActive || weekRows.isEmpty) return;
      _applyLocalWeekRows(weekRows, dailyGoal);
    });
  }

  HomeDashboardData _cloneDashboard(
    HomeDashboardData current, {
    HomeViewState? viewState,
    int? steps,
    int? goal,
    double? distanceKm,
    int? calories,
    int? activeMinutes,
    int? currentStreak,
    int? longestStreak,
    int? weeklySteps,
    int? freezesAvailable,
    List<WeekDayProgress>? weekDays,
    DailyChallenge? todayChallenge,
    List<WalkingFriend>? friendsWalkingNow,
    String? errorMessage,
  }) {
    return HomeDashboardData(
      viewState: viewState ?? current.viewState,
      steps: steps ?? current.steps,
      goal: goal ?? current.goal,
      distanceKm: distanceKm ?? current.distanceKm,
      calories: calories ?? current.calories,
      activeMinutes: activeMinutes ?? current.activeMinutes,
      currentStreak: currentStreak ?? current.currentStreak,
      longestStreak: longestStreak ?? current.longestStreak,
      totalSteps: current.totalSteps,
      weeklySteps: weeklySteps ?? current.weeklySteps,
      freezesAvailable: freezesAvailable ?? current.freezesAvailable,
      maxFreezes: current.maxFreezes,
      weekDays: weekDays ?? current.weekDays,
      todayChallenge: todayChallenge ?? current.todayChallenge,
      friendsWalkingNow: friendsWalkingNow ?? current.friendsWalkingNow,
      freezeHistory: current.freezeHistory,
      nextMilestone: current.nextMilestone,
      errorMessage: errorMessage ?? current.errorMessage,
    );
  }

  void _applyLocalTodayRow(StepDayRow row, int dailyGoal) {
    final current = state;
    final effectiveGoal = current.goal > 0 ? current.goal : dailyGoal;
    // Local updates NEVER prematurely trigger celebration UI for held/rejected
    // steps (only clean server confirmation triggers goalReached).
    final viewState = row.isHeld || row.isRejected
        ? HomeViewState.inProgress
        : (row.totalSteps == 0 ? HomeViewState.notStarted : current.viewState);

    state = _cloneDashboard(
      current,
      viewState: viewState == HomeViewState.loading
          ? HomeViewState.inProgress
          : viewState,
      steps: row.totalSteps,
      goal: effectiveGoal,
      distanceKm: row.distanceM != null ? row.distanceM! / 1000.0 : null,
      calories: row.calories,
      activeMinutes: row.activeMinutes,
    );
  }

  void _applyLocalWeekRows(List<StepDayRow> rows, int dailyGoal) {
    if (rows.isEmpty) return;
    final latest = rows.last.date;
    var weeklyTotal = 0;
    final mapped = rows.map((r) {
      weeklyTotal += r.totalSteps;
      final parsed = DateTime.tryParse(r.date);
      final dayLetter = _weekdayLetter(parsed?.weekday ?? 1);
      final isToday = r.date == latest;
      final status = isToday
          ? (r.totalSteps >= dailyGoal && r.syncStatus == StepDaySyncStatus.synced
              ? DayStatus.goalMet
              : DayStatus.today)
          : (r.totalSteps >= dailyGoal ? DayStatus.goalMet : DayStatus.missed);
      return WeekDayProgress(
        shortLabel: dayLetter,
        dayOfMonth: parsed?.day ?? 1,
        status: status,
        steps: r.totalSteps,
      );
    }).toList(growable: false);

    state = _cloneDashboard(state, weekDays: mapped, weeklySteps: weeklyTotal);
  }

  Future<void> _loadHomeSwr() async {
    final repo = ref.read(homeStreakRepositoryProvider);
    final cached = await repo.readCachedHome();
    if (cached != null && !_debugOverrideActive) {
      _applyHomeDto(cached);
    } else if (!_debugOverrideActive) {
      state = MockData.dashboardForState(HomeViewState.loading);
    }
    await _fetchFreshHome();
  }

  Future<void> _fetchFreshHome() async {
    final repo = ref.read(homeStreakRepositoryProvider);
    final res = await repo.fetchHome();
    if (_debugOverrideActive) return;

    switch (res) {
      case Success(data: final dto):
        _applyHomeDto(dto);
      case Failure(error: final error):
        if (state.viewState == HomeViewState.loading) {
          state = _cloneDashboard(
            state,
            viewState: HomeViewState.error,
            errorMessage: error.message,
          );
        }
    }
  }

  void _applyHomeDto(HomeSummaryDto dto) {
    final current = state;
    final HomeViewState viewState;
    if (dto.isCleanGoalReached) {
      viewState = HomeViewState.goalReached;
    } else if (dto.streakAtRisk) {
      viewState = HomeViewState.streakAtRisk;
    } else if (dto.steps == 0) {
      viewState = HomeViewState.notStarted;
    } else {
      viewState = HomeViewState.inProgress;
    }

    var weeklyTotal = current.weeklySteps;
    final weekDays = dto.weekStrip.isEmpty
        ? current.weekDays
        : () {
            weeklyTotal = 0;
            return dto.weekStrip.map((d) {
              weeklyTotal += d.steps;
              final parsed = DateTime.tryParse(d.date);
              final status = switch (d.status) {
                'met' => DayStatus.goalMet,
                'frozen' => DayStatus.frozen,
                'today' => DayStatus.today,
                _ => DayStatus.missed,
              };
              return WeekDayProgress(
                shortLabel: d.dayLabel.isNotEmpty
                    ? d.dayLabel.substring(0, 1)
                    : _weekdayLetter(parsed?.weekday ?? 1),
                dayOfMonth: parsed?.day ?? 1,
                status: status,
                steps: d.steps,
              );
            }).toList(growable: false);
          }();

    final friendsWalkingNow = dto.friendsWalkingNow.asMap().entries.map((e) {
      final f = e.value;
      final id = (f['user_id'] ?? f['id'] ?? e.key).toString();
      final name = (f['name'] ?? f['username'] ?? 'Walker').toString();
      return WalkingFriend(
        id: id,
        name: name,
        initial: name.isNotEmpty ? name[0].toUpperCase() : 'W',
        stepsToday: (f['today_steps'] as num?)?.toInt() ?? 0,
        isWalkingNow: true,
        accent: FriendAccent.values[e.key % FriendAccent.values.length],
      );
    }).toList(growable: false);

    state = _cloneDashboard(
      current,
      viewState: viewState,
      steps: dto.steps,
      goal: dto.goal,
      currentStreak: dto.currentStreak,
      longestStreak: dto.longestStreak,
      freezesAvailable: dto.freezesAvailable,
      distanceKm: dto.distanceM / 1000.0,
      calories: dto.calories,
      activeMinutes: dto.activeMinutes,
      weeklySteps: weeklyTotal,
      weekDays: weekDays,
      friendsWalkingNow: friendsWalkingNow,
      todayChallenge: dto.activeChallengeTitle != null
          ? DailyChallenge(
              title: dto.activeChallengeTitle!,
              subtitle: 'Live challenge',
              currentValue: dto.activeChallengeSteps,
              targetValue: dto.activeChallengeTarget > 0
                  ? dto.activeChallengeTarget
                  : dto.goal,
              unitLabel: 'steps',
              rewardXp: 50,
            )
          : DailyChallenge(
              title: 'Daily Step Goal',
              subtitle: 'Hit your daily target to keep your streak alive',
              currentValue: dto.steps,
              targetValue: dto.goal > 0 ? dto.goal : 8000,
              unitLabel: 'steps',
              rewardXp: 50,
            ),
    );
  }

  String _weekdayLetter(int weekday) {
    const letters = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return letters[(weekday - 1).clamp(0, 6)];
  }

  Future<void> _hydrateAndRevalidateFromDrift(HomeDashboardData fallback) async {
    try {
      final cache = ref.read(swrCacheServiceProvider);
      final monthKey = _currentYearMonth();

      await cache.readAndRevalidate<Map<String, dynamic>>(
        key: CacheKeys.homeDashboard,
        staleAfter: _homeStaleAfter,
        decode: (json) => json,
        encode: (value) => value,
        fetchFresh: () async => _serializeDashboard(fallback),
      );

      await cache.readAndRevalidate<Map<String, dynamic>>(
        key: CacheKeys.streakMonth(monthKey),
        staleAfter: _streakStaleAfter,
        decode: (json) => json,
        encode: (value) => value,
        fetchFresh: () async => {
          'month': monthKey,
          'current_streak': fallback.currentStreak,
          'freezes_available': fallback.freezesAvailable,
          'steps': fallback.steps,
          'goal': fallback.goal,
        },
      );
    } catch (_) {}
  }

  Future<void> _persistSnapshot(HomeDashboardData data) async {
    try {
      final cache = ref.read(swrCacheServiceProvider);
      await cache.write<Map<String, dynamic>>(
        key: CacheKeys.homeDashboard,
        value: _serializeDashboard(data),
        encode: (v) => v,
        staleAfter: _homeStaleAfter,
      );
    } catch (_) {}
  }

  Map<String, dynamic> _serializeDashboard(HomeDashboardData data) => {
        'view_state': data.viewState.name,
        'steps': data.steps,
        'goal': data.goal,
        'current_streak': data.currentStreak,
        'freezes_available': data.freezesAvailable,
        'distance_km': data.distanceKm,
        'calories': data.calories,
        'active_minutes': data.activeMinutes,
      };

  String _currentYearMonth() {
    final now = DateTime.now().toUtc();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}

final homeControllerProvider =
    NotifierProvider<HomeController, HomeDashboardData>(HomeController.new);
