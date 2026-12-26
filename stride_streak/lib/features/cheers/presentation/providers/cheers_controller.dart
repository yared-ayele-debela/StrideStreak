import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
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
  @override
  CheersState build() {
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

  void sendCheer(
    String targetId, {
    CheerReaction reaction = CheerReaction.clap,
  }) {
    state = state.copyWith(
      sentCheers: {
        ...state.sentCheers,
        targetId: reaction,
      },
    );
  }

  void markRead(String groupId) {
    state = state.copyWith(
      groups: state.groups
          .map((g) => g.id == groupId ? g.copyWith(isUnread: false) : g)
          .toList(),
    );
  }

  void markAllRead() {
    state = state.copyWith(
      groups: state.groups.map((g) => g.copyWith(isUnread: false)).toList(),
    );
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
}

final cheersControllerProvider =
    NotifierProvider<CheersController, CheersState>(CheersController.new);

final cheersUnreadCountProvider = Provider<int>((ref) {
  return ref.watch(cheersControllerProvider.select((s) => s.unreadCount));
});
