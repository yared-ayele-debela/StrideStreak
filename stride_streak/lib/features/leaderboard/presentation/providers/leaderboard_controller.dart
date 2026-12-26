import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../domain/leaderboard_models.dart';

@immutable
class LeaderboardState {
  const LeaderboardState({
    required this.activeTab,
    required this.viewMode,
    required this.currentTier,
    required this.leagueEntries,
    required this.globalEntries,
    required this.shuffleGeneration,
    required this.weekEndsAt,
  });

  final LeaderboardTab activeTab;
  final LeaderboardViewMode viewMode;
  final LeagueTier currentTier;
  final List<LeaderboardEntry> leagueEntries;
  final List<LeaderboardEntry> globalEntries;
  final int shuffleGeneration;
  final DateTime weekEndsAt;

  List<LeaderboardEntry> get friendsEntries {
    final filtered = leagueEntries
        .where((e) => e.isFriend || e.isMe)
        .toList();
    return List<LeaderboardEntry>.generate(
      filtered.length,
      (i) => filtered[i].copyWith(rank: i + 1),
    );
  }

  List<LeaderboardEntry> get activeEntries {
    switch (activeTab) {
      case LeaderboardTab.league:
        return leagueEntries;
      case LeaderboardTab.friends:
        return friendsEntries;
      case LeaderboardTab.global:
        return globalEntries;
    }
  }

  LeaderboardEntry? get myActiveEntry {
    for (final entry in activeEntries) {
      if (entry.isMe) return entry;
    }
    return null;
  }

  LeaderboardState copyWith({
    LeaderboardTab? activeTab,
    LeaderboardViewMode? viewMode,
    LeagueTier? currentTier,
    List<LeaderboardEntry>? leagueEntries,
    List<LeaderboardEntry>? globalEntries,
    int? shuffleGeneration,
    DateTime? weekEndsAt,
  }) {
    return LeaderboardState(
      activeTab: activeTab ?? this.activeTab,
      viewMode: viewMode ?? this.viewMode,
      currentTier: currentTier ?? this.currentTier,
      leagueEntries: leagueEntries ?? this.leagueEntries,
      globalEntries: globalEntries ?? this.globalEntries,
      shuffleGeneration: shuffleGeneration ?? this.shuffleGeneration,
      weekEndsAt: weekEndsAt ?? this.weekEndsAt,
    );
  }
}

class LeaderboardController extends Notifier<LeaderboardState> {
  final math.Random _random = math.Random(42);

  @override
  LeaderboardState build() {
    return LeaderboardState(
      activeTab: LeaderboardTab.league,
      viewMode: LeaderboardViewMode.normal,
      currentTier: LeagueTier.gold,
      leagueEntries: _generateLeagueEntries(),
      globalEntries: _generateGlobalEntries(),
      shuffleGeneration: 0,
      weekEndsAt: DateTime.now().add(
        const Duration(days: 2, hours: 14, minutes: 35, seconds: 18),
      ),
    );
  }

  void selectTab(LeaderboardTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(activeTab: tab);
  }

  void setViewMode(LeaderboardViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  void setTier(LeagueTier tier) {
    state = state.copyWith(currentTier: tier);
  }

  /// Debug action: shuffles steps for league & global users and re-sorts so
  /// rows animate cleanly to their new positions with updated up/down arrows.
  void shuffleStepsAndResort() {
    final nextLeague = _shuffleList(state.leagueEntries);
    final nextGlobal = _shuffleList(state.globalEntries);
    state = state.copyWith(
      leagueEntries: nextLeague,
      globalEntries: nextGlobal,
      shuffleGeneration: state.shuffleGeneration + 1,
      viewMode: LeaderboardViewMode.normal,
    );
  }

  List<LeaderboardEntry> _shuffleList(List<LeaderboardEntry> source) {
    final adjusted = source.map((entry) {
      final delta = (_random.nextInt(14000) - 5500);
      final nextSteps = (entry.weeklySteps + delta).clamp(4200, 125000);
      return entry.copyWith(
        weeklySteps: nextSteps,
        previousRank: entry.rank,
      );
    }).toList();

    adjusted.sort((a, b) => b.weeklySteps.compareTo(a.weeklySteps));
    return List<LeaderboardEntry>.generate(
      adjusted.length,
      (i) => adjusted[i].copyWith(rank: i + 1),
    );
  }

  List<LeaderboardEntry> _generateLeagueEntries() {
    const names = [
      'Zoe Patel',
      'Devon Park',
      'Maya Chen',
      'Marcus Bell',
      'Elena Rossi',
      'Liam Ortiz',
      'Sora Takahashi',
      'Priya Nair',
      'Noah Brooks',
      'Aria Kim',
      'Lucas Meyer',
      'Chloe Grant',
      'Mateo Silva',
      'You (Strider)',
      'Hannah Cole',
      'Omar Farooq',
      'Tessa Lind',
      'Julian Reed',
      'Nadia Popov',
      'Caleb Ross',
      'Amara Okafor',
      'Leo Vance',
      'Freya Holm',
      'Kieran Shaw',
      'Mei Lin',
      'Owen Hayes',
      'Ruby Alvarez',
      'Samir Khan',
      'Clara Weiss',
      'Theo Martin',
    ];

    const friendIndices = {0, 1, 2, 4, 5, 8, 9};
    const deltas = [2, -1, 1, 0, 3, -2, 1, 0, -1, 2];

    return List<LeaderboardEntry>.generate(names.length, (i) {
      final name = names[i];
      final isMe = i == 13;
      final steps = 78400 - (i * 1920) + ((i % 3) * 145);
      final rank = i + 1;
      final prevRank = (rank + deltas[i % deltas.length]).clamp(1, names.length);

      return LeaderboardEntry(
        id: isMe ? 'me' : 'league_u_$i',
        username: name,
        initial: isMe ? 'Y' : name[0].toUpperCase(),
        accent: FriendAccent.values[i % FriendAccent.values.length],
        weeklySteps: steps,
        rank: rank,
        previousRank: prevRank,
        streakDays: 34 - (i % 25),
        isMe: isMe,
        isFriend: friendIndices.contains(i),
      );
    });
  }

  List<LeaderboardEntry> _generateGlobalEntries() {
    const prefixes = [
      'Alex',
      'Jordan',
      'Taylor',
      'Morgan',
      'Riley',
      'Casey',
      'Avery',
      'Quinn',
      'Harper',
      'Rowan',
    ];
    const suffixes = [
      'Strides',
      'Miles',
      'Walker',
      'Trail',
      'Pace',
      'Steps',
      'Trek',
      'Runner',
      'Roam',
      'Peak',
    ];

    return List<LeaderboardEntry>.generate(100, (i) {
      final isMe = i == 41;
      final name = isMe
          ? 'You (Strider)'
          : '${prefixes[i % prefixes.length]} ${suffixes[(i ~/ 10) % suffixes.length]}';
      final steps = 118500 - (i * 780) + ((i % 4) * 95);
      final rank = i + 1;
      final prevRank = (rank + ((i % 5) - 2)).clamp(1, 100);

      return LeaderboardEntry(
        id: isMe ? 'me' : 'global_u_$i',
        username: name,
        initial: isMe ? 'Y' : name[0].toUpperCase(),
        accent: FriendAccent.values[i % FriendAccent.values.length],
        weeklySteps: steps,
        rank: rank,
        previousRank: prevRank,
        streakDays: 65 - (i % 45),
        isMe: isMe,
        isFriend: i < 5,
      );
    });
  }
}

final leaderboardControllerProvider =
    NotifierProvider<LeaderboardController, LeaderboardState>(
      LeaderboardController.new,
    );
