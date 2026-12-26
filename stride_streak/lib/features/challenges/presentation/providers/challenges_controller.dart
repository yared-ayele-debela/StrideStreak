import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../domain/challenge_models.dart';

class ChallengesController extends Notifier<List<WalkChallenge>> {
  int _counter = 200;

  static const List<ChallengeParticipant> selectableFriends = [
    ChallengeParticipant(
      id: 'f_maya',
      name: 'Maya Chen',
      initial: 'M',
      accent: FriendAccent.primary,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
    ChallengeParticipant(
      id: 'f_liam',
      name: 'Liam Ortiz',
      initial: 'L',
      accent: FriendAccent.skyBlue,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
    ChallengeParticipant(
      id: 'f_zoe',
      name: 'Zoe Patel',
      initial: 'Z',
      accent: FriendAccent.streakOrange,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
    ChallengeParticipant(
      id: 'f_noah',
      name: 'Noah Brooks',
      initial: 'N',
      accent: FriendAccent.gold,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
    ChallengeParticipant(
      id: 'f_aria',
      name: 'Aria Kim',
      initial: 'A',
      accent: FriendAccent.skyBlue,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
    ChallengeParticipant(
      id: 'f_devon',
      name: 'Devon Park',
      initial: 'D',
      accent: FriendAccent.primary,
      steps: 0,
      dailySteps: [0, 0, 0, 0, 0, 0, 0],
    ),
  ];

  @override
  List<WalkChallenge> build() {
    return const [
      WalkChallenge(
        id: '123',
        name: 'Weekday 50K Duel',
        durationDays: 7,
        daysLeft: 2,
        targetSteps: 50000,
        status: ChallengeStatus.active,
        rewardBadgeTitle: 'Duel Champion',
        participants: [
          ChallengeParticipant(
            id: 'me',
            name: 'You',
            initial: 'Y',
            accent: FriendAccent.primary,
            steps: 34200,
            dailySteps: [6800, 7200, 6400, 7900, 5900],
            isMe: true,
          ),
          ChallengeParticipant(
            id: 'f_maya',
            name: 'Maya Chen',
            initial: 'M',
            accent: FriendAccent.streakOrange,
            steps: 34500,
            dailySteps: [7100, 6900, 7400, 6500, 6600],
          ),
        ],
      ),
      WalkChallenge(
        id: '124',
        name: 'Park Crew 7-Day Sprint',
        durationDays: 7,
        daysLeft: 4,
        targetSteps: 60000,
        status: ChallengeStatus.active,
        rewardBadgeTitle: 'Squad Leader',
        participants: [
          ChallengeParticipant(
            id: 'f_zoe',
            name: 'Zoe Patel',
            initial: 'Z',
            accent: FriendAccent.streakOrange,
            steps: 28900,
            dailySteps: [9800, 9400, 9700],
          ),
          ChallengeParticipant(
            id: 'me',
            name: 'You',
            initial: 'Y',
            accent: FriendAccent.primary,
            steps: 28600,
            dailySteps: [9200, 9600, 9800],
            isMe: true,
          ),
          ChallengeParticipant(
            id: 'f_liam',
            name: 'Liam Ortiz',
            initial: 'L',
            accent: FriendAccent.skyBlue,
            steps: 24300,
            dailySteps: [8100, 7800, 8400],
          ),
          ChallengeParticipant(
            id: 'f_noah',
            name: 'Noah Brooks',
            initial: 'N',
            accent: FriendAccent.gold,
            steps: 21500,
            dailySteps: [7000, 7300, 7200],
          ),
        ],
      ),
      WalkChallenge(
        id: '125',
        name: 'Weekend 25K Sprint',
        durationDays: 3,
        daysLeft: 3,
        targetSteps: 25000,
        status: ChallengeStatus.invite,
        inviterName: 'Liam Ortiz',
        inviterInitial: 'L',
        inviterAccent: FriendAccent.skyBlue,
        rewardBadgeTitle: 'Weekend Sprinter',
        participants: [
          ChallengeParticipant(
            id: 'f_liam',
            name: 'Liam Ortiz',
            initial: 'L',
            accent: FriendAccent.skyBlue,
            steps: 2400,
            dailySteps: [2400],
          ),
          ChallengeParticipant(
            id: 'me',
            name: 'You',
            initial: 'Y',
            accent: FriendAccent.primary,
            steps: 0,
            dailySteps: [0],
            isMe: true,
          ),
        ],
      ),
      WalkChallenge(
        id: '126',
        name: 'December Trail 100K',
        durationDays: 14,
        daysLeft: 0,
        targetSteps: 100000,
        status: ChallengeStatus.past,
        outcome: ChallengeOutcome.win,
        rewardBadgeTitle: '100K Finisher',
        participants: [
          ChallengeParticipant(
            id: 'me',
            name: 'You',
            initial: 'Y',
            accent: FriendAccent.primary,
            steps: 104820,
            dailySteps: [8200, 7900, 8400, 9100, 7600, 8800, 9200],
            isMe: true,
          ),
          ChallengeParticipant(
            id: 'f_noah',
            name: 'Noah Brooks',
            initial: 'N',
            accent: FriendAccent.gold,
            steps: 98410,
            dailySteps: [7500, 7100, 8000, 8200, 7400, 7900, 8500],
          ),
        ],
      ),
      WalkChallenge(
        id: '127',
        name: 'Autumn 3-Day Dash',
        durationDays: 3,
        daysLeft: 0,
        targetSteps: 30000,
        status: ChallengeStatus.past,
        outcome: ChallengeOutcome.tie,
        rewardBadgeTitle: 'Photo Finish',
        participants: [
          ChallengeParticipant(
            id: 'me',
            name: 'You',
            initial: 'Y',
            accent: FriendAccent.primary,
            steps: 31200,
            dailySteps: [10400, 10200, 10600],
            isMe: true,
          ),
          ChallengeParticipant(
            id: 'f_aria',
            name: 'Aria Kim',
            initial: 'A',
            accent: FriendAccent.skyBlue,
            steps: 31200,
            dailySteps: [10100, 10500, 10600],
          ),
        ],
      ),
    ];
  }

  WalkChallenge? byId(String id) {
    for (final c in state) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Adds [delta] fake steps to the current user in [challengeId] and updates
  /// the latest day bar so progress bars, charts, and the leader crown animate.
  void addStepsToMe(String challengeId, {int delta = 500}) {
    state = state.map((challenge) {
      if (challenge.id != challengeId) return challenge;
      final updatedParticipants = challenge.participants.map((p) {
        if (!p.isMe) return p;
        final nextDaily = [...p.dailySteps];
        if (nextDaily.isEmpty) {
          nextDaily.add(delta);
        } else {
          nextDaily[nextDaily.length - 1] += delta;
        }
        return p.copyWith(
          steps: p.steps + delta,
          dailySteps: nextDaily,
        );
      }).toList();
      return challenge.copyWith(participants: updatedParticipants);
    }).toList();
  }

  void acceptInvite(String challengeId) {
    state = state
        .map(
          (c) => c.id == challengeId
              ? c.copyWith(status: ChallengeStatus.active)
              : c,
        )
        .toList();
  }

  void declineInvite(String challengeId) {
    state = state.where((c) => c.id != challengeId).toList();
  }

  WalkChallenge createChallenge({
    required String name,
    required int durationDays,
    required List<ChallengeParticipant> friends,
  }) {
    final id = '${++_counter}';
    final me = const ChallengeParticipant(
      id: 'me',
      name: 'You',
      initial: 'Y',
      accent: FriendAccent.primary,
      steps: 1200,
      dailySteps: [1200],
      isMe: true,
    );
    final seededFriends = friends
        .map((f) => f.copyWith(steps: 900, dailySteps: const [900]))
        .toList();

    final created = WalkChallenge(
      id: id,
      name: name.trim(),
      durationDays: durationDays,
      daysLeft: durationDays,
      targetSteps: durationDays * 8000,
      status: ChallengeStatus.active,
      participants: [me, ...seededFriends],
    );
    state = [created, ...state];
    return created;
  }
}

final challengesControllerProvider =
    NotifierProvider<ChallengesController, List<WalkChallenge>>(
      ChallengesController.new,
    );
