import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/cheers_notifications_repository.dart';
import '../../domain/cheer_models.dart';

@immutable
class CheersState {
  const CheersState({
    required this.groups,
    required this.sentCheers,
  });

  final List<CheerInboxGroup> groups;
  final Map<String, CheerReaction> sentCheers;

  int get unreadCount => groups.where((g) => g.isUnread).length;

  CheerReaction? reactionFor(String targetId) => sentCheers[targetId];

  CheersState copyWith({
    List<CheerInboxGroup>? groups,
    Map<String, CheerReaction>? sentCheers,
  }) {
    return CheersState(
      groups: groups ?? this.groups,
      sentCheers: sentCheers ?? this.sentCheers,
    );
  }
}

class CheersController extends Notifier<CheersState> {
  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  CheersState build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    if (!config.useMocks && user != null) {
      unawaited(_hydrateFromServer());
      return const CheersState(groups: <CheerInboxGroup>[], sentCheers: {});
    }

    final now = DateTime.now();
    return CheersState(
      sentCheers: const {},
      groups: [
        CheerInboxGroup(
          id: 'cg_1',
          summary: 'Sara and 4 others cheered your 15-day streak!',
          senders: const [
            CheerSender(
              name: 'Sara',
              initial: 'S',
              accent: FriendAccent.streakOrange,
              reaction: CheerReaction.fire,
            ),
            CheerSender(
              name: 'Maya',
              initial: 'M',
              accent: FriendAccent.primary,
              reaction: CheerReaction.clap,
            ),
            CheerSender(
              name: 'Liam',
              initial: 'L',
              accent: FriendAccent.skyBlue,
              reaction: CheerReaction.muscle,
            ),
          ],
          reactions: const [
            CheerReaction.fire,
            CheerReaction.clap,
            CheerReaction.muscle,
            CheerReaction.heart,
          ],
          createdAt: now.subtract(const Duration(minutes: 12)),
          isUnread: true,
        ),
        CheerInboxGroup(
          id: 'cg_2',
          summary: 'Zoe and 2 others cheered your 10,000-step day!',
          senders: const [
            CheerSender(
              name: 'Zoe',
              initial: 'Z',
              accent: FriendAccent.gold,
              reaction: CheerReaction.heart,
            ),
            CheerSender(
              name: 'Noah',
              initial: 'N',
              accent: FriendAccent.skyBlue,
              reaction: CheerReaction.clap,
            ),
          ],
          reactions: const [CheerReaction.heart, CheerReaction.clap],
          createdAt: now.subtract(const Duration(hours: 2)),
          isUnread: true,
        ),
        CheerInboxGroup(
          id: 'cg_3',
          summary: 'Devon cheered your Botanical Ridge Loop walk!',
          senders: const [
            CheerSender(
              name: 'Devon',
              initial: 'D',
              accent: FriendAccent.primary,
              reaction: CheerReaction.muscle,
            ),
          ],
          reactions: const [CheerReaction.muscle],
          createdAt: now.subtract(const Duration(hours: 6)),
          isUnread: true,
        ),
        CheerInboxGroup(
          id: 'cg_4',
          summary: 'Aria and 6 others cheered your Gold League promotion!',
          senders: const [
            CheerSender(
              name: 'Aria',
              initial: 'A',
              accent: FriendAccent.skyBlue,
              reaction: CheerReaction.fire,
            ),
            CheerSender(
              name: 'Marcus',
              initial: 'M',
              accent: FriendAccent.gold,
              reaction: CheerReaction.clap,
            ),
            CheerSender(
              name: 'Elena',
              initial: 'E',
              accent: FriendAccent.streakOrange,
              reaction: CheerReaction.heart,
            ),
          ],
          reactions: const [
            CheerReaction.fire,
            CheerReaction.clap,
            CheerReaction.heart,
          ],
          createdAt: now.subtract(const Duration(days: 2)),
          isUnread: false,
        ),
      ],
    );
  }

  Future<void> _hydrateFromServer() async {
    final res = await ref
        .read(cheersNotificationsRepositoryProvider)
        .getReceivedCheerGroups();
    if (!ref.mounted) return;
    if (res case Success(data: final page)) {
      final mapped = page.items.map(_mapApiGroup).toList(growable: false);
      state = state.copyWith(groups: mapped);
    }
  }

  void sendCheer(
    String targetId, {
    CheerReaction reaction = CheerReaction.clap,
    int? postId,
  }) {
    state = state.copyWith(
      sentCheers: {
        ...state.sentCheers,
        targetId: reaction,
      },
    );
    final numericUserId = int.tryParse(targetId);
    if (_useLiveApi && numericUserId != null) {
      unawaited(
        ref.read(cheersNotificationsRepositoryProvider).sendCheer(
              numericUserId,
              type: reaction.name,
              postId: postId,
            ),
      );
    }
  }

  void markRead(String groupId) {
    state = state.copyWith(
      groups: state.groups
          .map((g) => g.id == groupId ? g.copyWith(isUnread: false) : g)
          .toList(),
    );
    if (_useLiveApi) {
      unawaited(ref.read(cheersNotificationsRepositoryProvider).markCheersRead());
      ref.read(unreadCountsProvider.notifier).clearCheers();
    }
  }

  void markAllRead() {
    state = state.copyWith(
      groups: state.groups.map((g) => g.copyWith(isUnread: false)).toList(),
    );
    if (_useLiveApi) {
      unawaited(ref.read(cheersNotificationsRepositoryProvider).markCheersRead());
      ref.read(unreadCountsProvider.notifier).clearCheers();
    }
  }

  void addMockIncomingCheer({
    required String senderName,
    required CheerReaction reaction,
  }) {
    final item = CheerInboxGroup(
      id: 'cg_${DateTime.now().millisecondsSinceEpoch}',
      summary: '$senderName sent you a ${reaction.label.toLowerCase()} cheer!',
      senders: [
        CheerSender(
          name: senderName,
          initial: senderName[0].toUpperCase(),
          accent: FriendAccent.streakOrange,
          reaction: reaction,
        ),
      ],
      reactions: [reaction],
      createdAt: DateTime.now(),
      isUnread: true,
    );
    state = state.copyWith(groups: [item, ...state.groups]);
  }

  static CheerReaction _parseReaction(String raw) {
    return switch (raw.toLowerCase()) {
      'clap' => CheerReaction.clap,
      'muscle' => CheerReaction.muscle,
      'heart' => CheerReaction.heart,
      _ => CheerReaction.fire,
    };
  }

  static CheerInboxGroup _mapApiGroup(ApiCheerGroup g) {
    final senders = g.cheers.map((c) {
      final name = c.senderName.isNotEmpty
          ? c.senderName
          : (c.senderUsername ?? 'Walker');
      return CheerSender(
        name: name,
        initial: name[0].toUpperCase(),
        accent: FriendAccent.values[c.senderId % FriendAccent.values.length],
        reaction: _parseReaction(c.type),
      );
    }).toList(growable: false);

    final reactions = senders.map((s) => s.reaction).toSet().toList();
    final firstName = senders.isNotEmpty ? senders.first.name : 'A friend';
    final others = (g.count - 1).clamp(0, 9999);
    final targetLabel = g.streakDays > 0
        ? 'your ${g.streakDays}-day streak!'
        : (g.postId != null ? 'your walk post!' : 'your steps!');
    final summary = others > 0
        ? '$firstName and $others others cheered $targetLabel'
        : '$firstName cheered $targetLabel';

    return CheerInboxGroup(
      id: '${g.date}_${g.targetKey}',
      summary: summary,
      senders: senders,
      reactions: reactions.isEmpty ? const [CheerReaction.fire] : reactions,
      createdAt: (g.latestAt ?? DateTime.now().toUtc()).toLocal(),
      isUnread: g.unreadCount > 0,
    );
  }
}

final cheersControllerProvider =
    NotifierProvider<CheersController, CheersState>(CheersController.new);

final cheersUnreadCountProvider = Provider<int>((ref) {
  final config = ref.watch(appConfigProvider);
  final user = ref.watch(authControllerProvider).value?.user;
  final localUnread = ref.watch(
    cheersControllerProvider.select((s) => s.unreadCount),
  );
  if (!config.useMocks && user != null) {
    final serverUnread = ref.watch(
      unreadCountsProvider.select((s) => s.unreadCheers),
    );
    return serverUnread > localUnread ? serverUnread : localUnread;
  }
  return localUnread;
});
