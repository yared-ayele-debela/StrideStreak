import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

enum LeaderboardTab { league, friends, global }

enum LeaderboardViewMode { normal, loading, empty }

enum LeagueTier {
  bronze('Bronze League'),
  silver('Silver League'),
  gold('Gold League'),
  platinum('Platinum League'),
  diamond('Diamond League');

  const LeagueTier(this.label);

  final String label;

  LeagueTier get nextTier {
    final nextIndex = (index + 1).clamp(0, LeagueTier.values.length - 1);
    return LeagueTier.values[nextIndex];
  }

  LeagueTier get previousTier {
    final prevIndex = (index - 1).clamp(0, LeagueTier.values.length - 1);
    return LeagueTier.values[prevIndex];
  }
}

enum LeagueOutcome { promoted, stayed, demoted }

@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.id,
    required this.username,
    required this.initial,
    required this.accent,
    required this.weeklySteps,
    required this.rank,
    required this.previousRank,
    required this.streakDays,
    this.isMe = false,
    this.isFriend = false,
  });

  final String id;
  final String username;
  final String initial;
  final FriendAccent accent;
  final int weeklySteps;
  final int rank;
  final int previousRank;
  final int streakDays;
  final bool isMe;
  final bool isFriend;

  /// Positive means moved up in rank, negative means dropped.
  int get rankDelta => previousRank - rank;

  LeaderboardEntry copyWith({
    int? weeklySteps,
    int? rank,
    int? previousRank,
  }) {
    return LeaderboardEntry(
      id: id,
      username: username,
      initial: initial,
      accent: accent,
      weeklySteps: weeklySteps ?? this.weeklySteps,
      rank: rank ?? this.rank,
      previousRank: previousRank ?? this.previousRank,
      streakDays: streakDays,
      isMe: isMe,
      isFriend: isFriend,
    );
  }
}
