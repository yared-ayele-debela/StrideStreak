import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../domain/notification_models.dart';

class NotificationsController extends Notifier<List<AppNotificationItem>> {
  @override
  List<AppNotificationItem> build() => _seedItems();

  List<AppNotificationItem> _seedItems() {
    final now = DateTime.now();
    return [
      AppNotificationItem(
        id: 'n_1',
        type: AppNotificationType.streakAtRisk,
        title: 'Streak at risk',
        body: '2,300 steps left tonight to save your 12-day streak!',
        actorInitial: '!',
        actorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(minutes: 10)),
        group: NotificationTimeGroup.today,
      ),
      AppNotificationItem(
        id: 'n_2',
        type: AppNotificationType.followRequest,
        title: 'Follow request',
        body: 'Elena Rossi requested to follow your walks.',
        actorInitial: 'E',
        actorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(minutes: 34)),
        group: NotificationTimeGroup.today,
      ),
      AppNotificationItem(
        id: 'n_3',
        type: AppNotificationType.challengeInvite,
        title: 'Challenge invite',
        body: 'Liam Ortiz invited you to "Weekend 25K Sprint".',
        actorInitial: 'L',
        actorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
        group: NotificationTimeGroup.today,
      ),
      AppNotificationItem(
        id: 'n_4',
        type: AppNotificationType.like,
        title: 'New like',
        body: 'Maya Chen liked your Riverside Park Loop photo.',
        actorInitial: 'M',
        actorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(hours: 3)),
        group: NotificationTimeGroup.today,
        isRead: true,
      ),
      AppNotificationItem(
        id: 'n_5',
        type: AppNotificationType.comment,
        title: 'New comment',
        body: 'Zoe Patel commented: "Early bird crew undefeated 🔥"',
        actorInitial: 'Z',
        actorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        group: NotificationTimeGroup.thisWeek,
      ),
      AppNotificationItem(
        id: 'n_6',
        type: AppNotificationType.newFollower,
        title: 'New follower',
        body: 'Noah Brooks started following you.',
        actorInitial: 'N',
        actorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(days: 2)),
        group: NotificationTimeGroup.thisWeek,
        isRead: true,
      ),
      AppNotificationItem(
        id: 'n_7',
        type: AppNotificationType.leagueResult,
        title: 'League result',
        body: 'You finished #3 in Silver League and promoted to Gold!',
        actorInitial: 'G',
        actorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(days: 3)),
        group: NotificationTimeGroup.thisWeek,
        isRead: true,
      ),
      AppNotificationItem(
        id: 'n_8',
        type: AppNotificationType.badgeEarned,
        title: 'Badge earned',
        body: 'You unlocked the "Early Bird Walker" badge!',
        actorInitial: 'B',
        actorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(days: 4)),
        group: NotificationTimeGroup.thisWeek,
        isRead: true,
      ),
    ];
  }

  void markRead(String id) {
    state = state
        .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
        .toList();
  }

  void dismiss(String id) {
    state = state.where((item) => item.id != id).toList();
  }

  void restore(int index, AppNotificationItem item) {
    final next = [...state];
    final clamped = index.clamp(0, next.length);
    next.insert(clamped, item);
    state = next;
  }

  void clearAll() => state = const [];

  void restoreSamples() => state = _seedItems();

  void prependPreview({
    required AppNotificationType type,
    required String title,
    required String body,
  }) {
    final item = AppNotificationItem(
      id: 'n_debug_${DateTime.now().millisecondsSinceEpoch}',
      type: type,
      title: title,
      body: body,
      actorInitial: title[0].toUpperCase(),
      actorAccent: FriendAccent.streakOrange,
      createdAt: DateTime.now(),
      group: NotificationTimeGroup.today,
      isRead: false,
    );
    state = [item, ...state];
  }
}

final notificationsControllerProvider =
    NotifierProvider<NotificationsController, List<AppNotificationItem>>(
      NotificationsController.new,
    );
