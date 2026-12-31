import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/challenges_repository.dart';
import '../../domain/challenge_models.dart';

class ChallengesController extends Notifier<List<WalkChallenge>> {
  int _counter = 200;

  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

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
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    if (!config.useMocks && user != null) {
      unawaited(_hydrateFromServer(user.id));
      return const <WalkChallenge>[];
    }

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

  Future<void> _hydrateFromServer(int currentUserId) async {
    final repo = ref.read(challengesRepositoryProvider);
    final activeRes = await repo.listChallenges(status: 'active');
    final invitesRes = await repo.listChallenges(status: 'invites');
    final pastRes = await repo.listChallenges(status: 'past');
    if (!ref.mounted) return;

    final merged = <String, WalkChallenge>{};
    void addAll(Result<dynamic> res, ChallengeStatus bucket) {
      if (res case Success(data: final page)) {
        for (final ApiChallenge c in page.items as List<ApiChallenge>) {
          merged[c.id.toString()] = _mapApiChallenge(
            c,
            currentUserId: currentUserId,
            forcedStatus: bucket,
          );
        }
      }
    }

    addAll(activeRes, ChallengeStatus.active);
    addAll(invitesRes, ChallengeStatus.invite);
    addAll(pastRes, ChallengeStatus.past);

    state = merged.values.toList(growable: false);
  }

  Future<WalkChallenge?> loadChallengeDetail(String idOrCode) async {
    if (!_useLiveApi) return byId(idOrCode);
    final currentUserId = ref.read(authControllerProvider).value?.user?.id ?? 0;
    final repo = ref.read(challengesRepositoryProvider);
    final numericId = int.tryParse(idOrCode);

    final res = numericId != null
        ? await repo.getChallenge(numericId)
        : await repo.resolveShareCode(idOrCode);
    if (!ref.mounted) return null;

    if (res case Success(data: final apiChallenge)) {
      // If resolved via share code, fetch full detail if we got a valid numeric ID.
      ApiChallenge full = apiChallenge;
      if (numericId == null && apiChallenge.id > 0) {
        final detailRes = await repo.getChallenge(apiChallenge.id);
        if (!ref.mounted) return null;
        if (detailRes case Success(data: final detail)) {
          full = detail;
        }
      }
      final mapped = _mapApiChallenge(full, currentUserId: currentUserId);
      final idx = state.indexWhere((c) => c.id == mapped.id);
      if (idx >= 0) {
        final next = [...state];
        next[idx] = mapped;
        state = next;
      } else {
        state = [mapped, ...state];
      }
      return mapped;
    }
    return byId(idOrCode);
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
    final numericId = int.tryParse(challengeId);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(challengesRepositoryProvider).acceptChallenge(numericId));
    }
  }

  void declineInvite(String challengeId) {
    state = state.where((c) => c.id != challengeId).toList();
    final numericId = int.tryParse(challengeId);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(challengesRepositoryProvider).declineChallenge(numericId));
    }
  }

  void cancelChallenge(String challengeId) {
    state = state.where((c) => c.id != challengeId).toList();
    final numericId = int.tryParse(challengeId);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(challengesRepositoryProvider).cancelChallenge(numericId));
    }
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

    if (_useLiveApi) {
      final friendIds = friends
          .map((f) => int.tryParse(f.id))
          .whereType<int>()
          .toList(growable: false);
      if (friendIds.isNotEmpty) {
        final currentUserId =
            ref.read(authControllerProvider).value?.user?.id ?? 0;
        unawaited(() async {
          final res = await ref
              .read(challengesRepositoryProvider)
              .createChallenge(
                title: name.trim(),
                durationDays: durationDays,
                inviteeIds: friendIds,
                type: friendIds.length == 1 ? 'duel' : 'group',
              );
          if (!ref.mounted) return;
          if (res case Success(data: final serverChallenge)) {
            final mapped = _mapApiChallenge(
              serverChallenge,
              currentUserId: currentUserId,
            );
            state = state.map((c) => c.id == id ? mapped : c).toList();
          }
        }());
      }
    }

    return created;
  }

  static WalkChallenge _mapApiChallenge(
    ApiChallenge c, {
    required int currentUserId,
    ChallengeStatus? forcedStatus,
  }) {
    final status = forcedStatus ??
        switch (c.status) {
          'pending' => ChallengeStatus.invite,
          'completed' || 'cancelled' => ChallengeStatus.past,
          _ => c.myStatus == 'invited'
              ? ChallengeStatus.invite
              : ChallengeStatus.active,
        };

    final ChallengeOutcome? outcome;
    if (status == ChallengeStatus.past) {
      if (c.isTie) {
        outcome = ChallengeOutcome.tie;
      } else if (c.winnerUserId != null && c.winnerUserId == currentUserId) {
        outcome = ChallengeOutcome.win;
      } else {
        outcome = ChallengeOutcome.loss;
      }
    } else {
      outcome = null;
    }

    final participants = c.participants.map((p) {
      final isMe = p.isMe || p.userId == currentUserId;
      final name = isMe
          ? 'You'
          : (p.name.isNotEmpty ? p.name : (p.username ?? 'Walker'));
      final daily = c.daysBreakdown.isEmpty
          ? <int>[p.todaySteps > 0 ? p.todaySteps : p.totalSteps]
          : c.daysBreakdown
              .map((d) => d.stepsByUserId[p.userId] ?? 0)
              .toList(growable: false);
      return ChallengeParticipant(
        id: p.userId.toString(),
        name: name,
        initial: name[0].toUpperCase(),
        accent: FriendAccent.values[p.userId % FriendAccent.values.length],
        steps: p.totalSteps,
        dailySteps: daily,
        isMe: isMe,
      );
    }).toList(growable: false);

    final daysLeft = c.timeLeftSeconds > 0
        ? (c.timeLeftSeconds / 86400).ceil()
        : (status == ChallengeStatus.past ? 0 : c.durationDays);

    final creatorName = c.creatorName;
    return WalkChallenge(
      id: c.id.toString(),
      name: c.title,
      durationDays: c.durationDays,
      daysLeft: daysLeft,
      targetSteps: c.durationDays * 8000,
      status: status,
      outcome: outcome,
      inviterName: creatorName,
      inviterInitial:
          creatorName != null && creatorName.isNotEmpty
              ? creatorName[0].toUpperCase()
              : null,
      participants: participants,
    );
  }
}

final challengesControllerProvider =
    NotifierProvider<ChallengesController, List<WalkChallenge>>(
      ChallengesController.new,
    );
