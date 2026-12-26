import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

enum ChallengeStatus { active, invite, past }

enum ChallengeOutcome { win, loss, tie }

@immutable
class ChallengeParticipant {
  const ChallengeParticipant({
    required this.id,
    required this.name,
    required this.initial,
    required this.accent,
    required this.steps,
    required this.dailySteps,
    this.isMe = false,
  });

  final String id;
  final String name;
  final String initial;
  final FriendAccent accent;
  final int steps;
  final List<int> dailySteps;
  final bool isMe;

  ChallengeParticipant copyWith({
    int? steps,
    List<int>? dailySteps,
  }) {
    return ChallengeParticipant(
      id: id,
      name: name,
      initial: initial,
      accent: accent,
      steps: steps ?? this.steps,
      dailySteps: dailySteps ?? this.dailySteps,
      isMe: isMe,
    );
  }
}

@immutable
class WalkChallenge {
  const WalkChallenge({
    required this.id,
    required this.name,
    required this.durationDays,
    required this.daysLeft,
    required this.targetSteps,
    required this.status,
    required this.participants,
    this.inviterName,
    this.inviterInitial,
    this.inviterAccent = FriendAccent.skyBlue,
    this.outcome,
    this.rewardBadgeTitle = 'Challenge Champ',
  });

  final String id;
  final String name;
  final int durationDays;
  final int daysLeft;
  final int targetSteps;
  final ChallengeStatus status;
  final List<ChallengeParticipant> participants;
  final String? inviterName;
  final String? inviterInitial;
  final FriendAccent inviterAccent;
  final ChallengeOutcome? outcome;
  final String rewardBadgeTitle;

  bool get isHeadToHead => participants.length == 2;
  bool get isGroup => participants.length > 2;

  List<ChallengeParticipant> get sortedParticipants {
    final copy = [...participants];
    copy.sort((a, b) => b.steps.compareTo(a.steps));
    return copy;
  }

  ChallengeParticipant get leader => sortedParticipants.first;

  WalkChallenge copyWith({
    ChallengeStatus? status,
    List<ChallengeParticipant>? participants,
    ChallengeOutcome? outcome,
  }) {
    return WalkChallenge(
      id: id,
      name: name,
      durationDays: durationDays,
      daysLeft: daysLeft,
      targetSteps: targetSteps,
      status: status ?? this.status,
      participants: participants ?? this.participants,
      inviterName: inviterName,
      inviterInitial: inviterInitial,
      inviterAccent: inviterAccent,
      outcome: outcome ?? this.outcome,
      rewardBadgeTitle: rewardBadgeTitle,
    );
  }
}
