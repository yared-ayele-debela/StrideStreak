import 'package:flutter/foundation.dart';

/// Debug-switchable UI states for the Home tab.
enum HomeViewState {
  notStarted,
  inProgress,
  goalReached,
  streakAtRisk,
  loading,
  error,
}

/// Visual status for a day on the weekly strip or monthly streak calendar.
enum DayStatus { goalMet, frozen, missed, today, upcoming }

/// Semantic accent choice resolved against [AppColorsExtension] in the UI.
enum FriendAccent { primary, skyBlue, streakOrange, gold }

@immutable
class WeekDayProgress {
  const WeekDayProgress({
    required this.shortLabel,
    required this.dayOfMonth,
    required this.steps,
    required this.status,
  });

  final String shortLabel;
  final int dayOfMonth;
  final int steps;
  final DayStatus status;
}

@immutable
class DailyChallenge {
  const DailyChallenge({
    required this.title,
    required this.subtitle,
    required this.currentValue,
    required this.targetValue,
    required this.unitLabel,
    required this.rewardXp,
  });

  final String title;
  final String subtitle;
  final int currentValue;
  final int targetValue;
  final String unitLabel;
  final int rewardXp;

  double get progress =>
      targetValue <= 0 ? 0 : (currentValue / targetValue).clamp(0.0, 1.0);
}

@immutable
class WalkingFriend {
  const WalkingFriend({
    required this.id,
    required this.name,
    required this.initial,
    required this.stepsToday,
    required this.isWalkingNow,
    required this.accent,
  });

  final String id;
  final String name;
  final String initial;
  final int stepsToday;
  final bool isWalkingNow;
  final FriendAccent accent;
}

@immutable
class FreezeHistoryEntry {
  const FreezeHistoryEntry({
    required this.date,
    required this.note,
    required this.streakPreserved,
  });

  final DateTime date;
  final String note;
  final int streakPreserved;
}

@immutable
class StreakMilestone {
  const StreakMilestone({
    required this.title,
    required this.targetDays,
    required this.rewardLabel,
  });

  final String title;
  final int targetDays;
  final String rewardLabel;
}

@immutable
class HomeDashboardData {
  const HomeDashboardData({
    required this.viewState,
    required this.steps,
    required this.goal,
    required this.distanceKm,
    required this.calories,
    required this.activeMinutes,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalSteps,
    required this.weeklySteps,
    required this.freezesAvailable,
    required this.maxFreezes,
    required this.weekDays,
    required this.todayChallenge,
    required this.friendsWalkingNow,
    required this.freezeHistory,
    required this.nextMilestone,
    required this.errorMessage,
  });

  final HomeViewState viewState;
  final int steps;
  final int goal;
  final double distanceKm;
  final int calories;
  final int activeMinutes;
  final int currentStreak;
  final int longestStreak;
  final int totalSteps;
  final int weeklySteps;
  final int freezesAvailable;
  final int maxFreezes;
  final List<WeekDayProgress> weekDays;
  final DailyChallenge todayChallenge;
  final List<WalkingFriend> friendsWalkingNow;
  final List<FreezeHistoryEntry> freezeHistory;
  final StreakMilestone nextMilestone;
  final String? errorMessage;

  int get remainingSteps => (goal - steps).clamp(0, goal);
  double get progress => goal <= 0 ? 0 : (steps / goal).clamp(0.0, 1.0);
  bool get isGoalReached => steps >= goal && goal > 0;
}

/// Centralized UI-only mock data for Home, Streak Detail, and Celebration flows.
abstract final class MockData {
  static const int defaultDailyGoal = 8000;
  static const String defaultUsername = 'Strider';

  static const List<WalkingFriend> friendsWalkingNow = [
    WalkingFriend(
      id: 'f1',
      name: 'Maya',
      initial: 'M',
      stepsToday: 6840,
      isWalkingNow: true,
      accent: FriendAccent.primary,
    ),
    WalkingFriend(
      id: 'f2',
      name: 'Liam',
      initial: 'L',
      stepsToday: 5190,
      isWalkingNow: true,
      accent: FriendAccent.skyBlue,
    ),
    WalkingFriend(
      id: 'f3',
      name: 'Zoe',
      initial: 'Z',
      stepsToday: 9210,
      isWalkingNow: true,
      accent: FriendAccent.streakOrange,
    ),
    WalkingFriend(
      id: 'f4',
      name: 'Noah',
      initial: 'N',
      stepsToday: 4430,
      isWalkingNow: true,
      accent: FriendAccent.gold,
    ),
    WalkingFriend(
      id: 'f5',
      name: 'Aria',
      initial: 'A',
      stepsToday: 7650,
      isWalkingNow: false,
      accent: FriendAccent.skyBlue,
    ),
  ];

  static final List<FreezeHistoryEntry> freezeHistory = [
    FreezeHistoryEntry(
      date: DateTime(2026, 12, 16),
      note: 'Auto-applied • Rainy rest day',
      streakPreserved: 10,
    ),
    FreezeHistoryEntry(
      date: DateTime(2026, 11, 29),
      note: 'Auto-applied • Travel day',
      streakPreserved: 19,
    ),
    FreezeHistoryEntry(
      date: DateTime(2026, 11, 11),
      note: 'Auto-applied • Recovery day',
      streakPreserved: 8,
    ),
  ];

  static HomeDashboardData dashboardForState(HomeViewState state) {
    const goal = defaultDailyGoal;
    final bool reached = state == HomeViewState.goalReached;
    final int streak = reached ? 13 : 12;

    final int steps;
    final double distanceKm;
    final int calories;
    final int activeMinutes;
    final DailyChallenge challenge;

    switch (state) {
      case HomeViewState.notStarted:
        steps = 0;
        distanceKm = 0.0;
        calories = 0;
        activeMinutes = 0;
        challenge = const DailyChallenge(
          title: 'Morning Kickoff',
          subtitle: 'Log your first 1,500 steps before noon',
          currentValue: 0,
          targetValue: 1500,
          unitLabel: 'steps',
          rewardXp: 50,
        );
      case HomeViewState.inProgress:
      case HomeViewState.loading:
      case HomeViewState.error:
        steps = 5420;
        distanceKm = 4.1;
        calories = 245;
        activeMinutes = 48;
        challenge = const DailyChallenge(
          title: 'Sunset Stride',
          subtitle: 'Walk 2,000 steps in one brisk outing',
          currentValue: 1350,
          targetValue: 2000,
          unitLabel: 'steps',
          rewardXp: 50,
        );
      case HomeViewState.streakAtRisk:
        // 8,000 - 5,700 = 2,300 steps remaining to save the 12-day streak.
        steps = 5700;
        distanceKm = 4.3;
        calories = 260;
        activeMinutes = 51;
        challenge = const DailyChallenge(
          title: 'Beat Midnight',
          subtitle: 'Finish your remaining 2,300 steps tonight',
          currentValue: 1100,
          targetValue: 2300,
          unitLabel: 'steps',
          rewardXp: 75,
        );
      case HomeViewState.goalReached:
        steps = 8450;
        distanceKm = 6.4;
        calories = 385;
        activeMinutes = 74;
        challenge = const DailyChallenge(
          title: 'Sunset Stride',
          subtitle: 'Completed! Bonus XP unlocked for today',
          currentValue: 2000,
          targetValue: 2000,
          unitLabel: 'steps',
          rewardXp: 50,
        );
    }

    final weekDays = <WeekDayProgress>[
      const WeekDayProgress(
        shortLabel: 'Mon',
        dayOfMonth: 14,
        steps: 2410,
        status: DayStatus.missed,
      ),
      const WeekDayProgress(
        shortLabel: 'Tue',
        dayOfMonth: 15,
        steps: 9140,
        status: DayStatus.goalMet,
      ),
      const WeekDayProgress(
        shortLabel: 'Wed',
        dayOfMonth: 16,
        steps: 3120,
        status: DayStatus.frozen,
      ),
      const WeekDayProgress(
        shortLabel: 'Thu',
        dayOfMonth: 17,
        steps: 8310,
        status: DayStatus.goalMet,
      ),
      WeekDayProgress(
        shortLabel: 'Fri',
        dayOfMonth: 18,
        steps: steps,
        status: reached ? DayStatus.goalMet : DayStatus.today,
      ),
      const WeekDayProgress(
        shortLabel: 'Sat',
        dayOfMonth: 19,
        steps: 0,
        status: DayStatus.upcoming,
      ),
      const WeekDayProgress(
        shortLabel: 'Sun',
        dayOfMonth: 20,
        steps: 0,
        status: DayStatus.upcoming,
      ),
    ];

    return HomeDashboardData(
      viewState: state,
      steps: steps,
      goal: goal,
      distanceKm: distanceKm,
      calories: calories,
      activeMinutes: activeMinutes,
      currentStreak: streak,
      longestStreak: 27,
      totalSteps: 418620 + steps,
      weeklySteps: 38240 + steps,
      freezesAvailable: 1,
      maxFreezes: 2,
      weekDays: weekDays,
      todayChallenge: challenge,
      friendsWalkingNow: friendsWalkingNow,
      freezeHistory: freezeHistory,
      nextMilestone: const StreakMilestone(
        title: '14-Day Trailblazer',
        targetDays: 14,
        rewardLabel: '+1 Streak Freeze',
      ),
      errorMessage: state == HomeViewState.error
          ? 'We couldn\'t sync today\'s steps. Check your connection and try again.'
          : null,
    );
  }

  /// Generates deterministic mock calendar statuses for a given [year] and
  /// [month] so switching months on the Streak Detail screen shows realistic data.
  static Map<int, DayStatus> monthlyStatuses(
    int year,
    int month, {
    required bool todayGoalReached,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final now = DateTime(2026, 12, 18);
    final isCurrentMonth = year == now.year && month == now.month;
    final isFutureMonth =
        year > now.year || (year == now.year && month > now.month);

    final map = <int, DayStatus>{};
    for (var day = 1; day <= daysInMonth; day++) {
      if (isFutureMonth || (isCurrentMonth && day > now.day)) {
        map[day] = DayStatus.upcoming;
        continue;
      }

      if (isCurrentMonth && day == now.day) {
        map[day] = todayGoalReached ? DayStatus.goalMet : DayStatus.today;
        continue;
      }

      if (isCurrentMonth && day == 16) {
        map[day] = DayStatus.frozen;
        continue;
      }

      if (isCurrentMonth && day >= 7 && day <= 17) {
        map[day] = DayStatus.goalMet;
        continue;
      }

      // Deterministic pattern for earlier dates across months.
      final seed = (year * 31 + month * 17 + day * 13) % 11;
      if (seed == 0 || seed == 5) {
        map[day] = DayStatus.missed;
      } else if (seed == 3) {
        map[day] = DayStatus.frozen;
      } else {
        map[day] = DayStatus.goalMet;
      }
    }

    return map;
  }
}
