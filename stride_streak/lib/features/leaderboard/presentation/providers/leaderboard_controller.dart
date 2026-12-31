import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/leaderboard_repository.dart';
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
    this.serverFriendsEntries,
    this.unseenResult,
    this.promotionZoneSize = 5,
    this.demotionZoneSize = 5,
  });

  final LeaderboardTab activeTab;
  final LeaderboardViewMode viewMode;
  final LeagueTier currentTier;
  final List<LeaderboardEntry> leagueEntries;
  final List<LeaderboardEntry> globalEntries;
  final List<LeaderboardEntry>? serverFriendsEntries;
  final ApiLeagueResult? unseenResult;
  final int promotionZoneSize;
  final int demotionZoneSize;
  final int shuffleGeneration;
  final DateTime weekEndsAt;

  List<LeaderboardEntry> get friendsEntries {
    if (serverFriendsEntries != null) {
      return serverFriendsEntries!;
    }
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
    List<LeaderboardEntry>? serverFriendsEntries,
    ApiLeagueResult? unseenResult,
    bool clearUnseenResult = false,
    int? promotionZoneSize,
    int? demotionZoneSize,
    int? shuffleGeneration,
    DateTime? weekEndsAt,
  }) {
    return LeaderboardState(
      activeTab: activeTab ?? this.activeTab,
      viewMode: viewMode ?? this.viewMode,
      currentTier: currentTier ?? this.currentTier,
      leagueEntries: leagueEntries ?? this.leagueEntries,
      globalEntries: globalEntries ?? this.globalEntries,
      serverFriendsEntries: serverFriendsEntries ?? this.serverFriendsEntries,
      unseenResult:
          clearUnseenResult ? null : (unseenResult ?? this.unseenResult),
      promotionZoneSize: promotionZoneSize ?? this.promotionZoneSize,
      demotionZoneSize: demotionZoneSize ?? this.demotionZoneSize,
      shuffleGeneration: shuffleGeneration ?? this.shuffleGeneration,
      weekEndsAt: weekEndsAt ?? this.weekEndsAt,
    );
  }
}

class LeaderboardController extends Notifier<LeaderboardState> {
  final math.Random _random = math.Random(42);

  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  LeaderboardState build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    if (!config.useMocks && user != null) {
      unawaited(_hydrateFromServer(user.id));
      return LeaderboardState(
        activeTab: LeaderboardTab.league,
        viewMode: LeaderboardViewMode.loading,
        currentTier: LeagueTier.bronze,
        leagueEntries: const <LeaderboardEntry>[],
        globalEntries: const <LeaderboardEntry>[],
        serverFriendsEntries: const <LeaderboardEntry>[],
        shuffleGeneration: 0,
        weekEndsAt: DateTime.now().add(const Duration(days: 3)),
      );
    }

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

  Future<void> _hydrateFromServer(int currentUserId) async {
    final repo = ref.read(leaderboardRepositoryProvider);

    final leagueRes = await repo.getCurrentLeague();
    final friendsRes = await repo.getFriendsLeaderboard();
    final globalRes = await repo.getGlobalLeaderboard();
    final resultRes = await repo.getLatestUnseenResult();

    if (!ref.mounted) return;

    var tier = state.currentTier;
    var weekEndsAt = state.weekEndsAt;
    var leagueEntries = state.leagueEntries;
    var promoSize = state.promotionZoneSize;
    var demoSize = state.demotionZoneSize;

    if (leagueRes case Success(data: final league)) {
      tier = _parseTier(league.tierName);
      if (league.timeLeftSeconds > 0) {
        weekEndsAt = DateTime.now().add(
          Duration(seconds: league.timeLeftSeconds),
        );
      }
      promoSize = league.promotionZoneCount;
      demoSize = league.demotionZoneCount;
      leagueEntries = league.members
          .map((m) => _mapApiMember(m, currentUserId: currentUserId))
          .toList(growable: false);
    }

    final friendsEntries = switch (friendsRes) {
      Success(data: final list) => list
          .map(
            (m) => _mapApiMember(
              m,
              currentUserId: currentUserId,
              isFriend: true,
            ),
          )
          .toList(growable: false),
      Failure() => state.serverFriendsEntries ?? const <LeaderboardEntry>[],
    };

    final globalEntries = switch (globalRes) {
      Success(data: final list) => list
          .map((m) => _mapApiMember(m, currentUserId: currentUserId))
          .toList(growable: false),
      Failure() => state.globalEntries,
    };

    final unseenResult = switch (resultRes) {
      Success(data: final r) => r,
      Failure() => null,
    };

    final hasAny =
        leagueEntries.isNotEmpty ||
        friendsEntries.isNotEmpty ||
        globalEntries.isNotEmpty;

    state = state.copyWith(
      viewMode: hasAny ? LeaderboardViewMode.normal : LeaderboardViewMode.empty,
      currentTier: tier,
      weekEndsAt: weekEndsAt,
      leagueEntries: leagueEntries,
      serverFriendsEntries: friendsEntries,
      globalEntries: globalEntries,
      unseenResult: unseenResult,
      promotionZoneSize: promoSize,
      demotionZoneSize: demoSize,
    );
  }

  Future<void> markLatestResultSeen() async {
    final result = state.unseenResult;
    state = state.copyWith(clearUnseenResult: true);
    if (_useLiveApi && result != null && result.leagueMemberId > 0) {
      await ref
          .read(leaderboardRepositoryProvider)
          .markResultSeen(result.leagueMemberId);
    }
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

  static LeagueTier _parseTier(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'silver' || 'silver league' => LeagueTier.silver,
      'gold' || 'gold league' => LeagueTier.gold,
      'platinum' || 'platinum league' => LeagueTier.platinum,
      'diamond' || 'diamond league' => LeagueTier.diamond,
      _ => LeagueTier.bronze,
    };
  }

  static LeaderboardEntry _mapApiMember(
    ApiLeagueMember m, {
    required int currentUserId,
    bool isFriend = false,
  }) {
    final isMe = m.isCurrentUser || m.userId == currentUserId;
    final displayName = isMe
        ? (m.name.isNotEmpty ? '${m.name} (You)' : 'You')
        : (m.name.isNotEmpty ? m.name : (m.username ?? 'Walker'));
    final rank = m.rank > 0 ? m.rank : 1;
    // rankChange = prevRank - rank => prevRank = rank + rankChange
    final prevRank = (rank + m.rankChange).clamp(1, 100000);
    return LeaderboardEntry(
      id: m.userId.toString(),
      username: displayName,
      initial: displayName.isNotEmpty ? displayName[0].toUpperCase() : 'W',
      accent: FriendAccent.values[m.userId % FriendAccent.values.length],
      weeklySteps: m.weeklySteps,
      rank: rank,
      previousRank: prevRank,
      streakDays: m.streak,
      isMe: isMe,
      isFriend: isFriend,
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
