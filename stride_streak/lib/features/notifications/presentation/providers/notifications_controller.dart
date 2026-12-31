import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../cheers/data/cheers_notifications_repository.dart';
import '../../domain/notification_models.dart';

class NotificationsController extends Notifier<List<AppNotificationItem>> {
  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  List<AppNotificationItem> build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    if (!config.useMocks && user != null) {
      unawaited(_hydrateFromServer());
      return const <AppNotificationItem>[];
    }
    return _seedItems();
  }

  Future<void> _hydrateFromServer() async {
    final res = await ref
        .read(cheersNotificationsRepositoryProvider)
        .getNotifications();
    if (!ref.mounted) return;
    if (res case Success(data: final page)) {
      state = page.items.map(_mapApiItem).toList(growable: false);
    }
  }

  static AppNotificationItem _mapApiItem(ApiNotificationItem item) {
    final type = switch (item.type) {
      'new_follower' || 'follower' => AppNotificationType.newFollower,
      'follow_request' ||
      'follow_request_accepted' ||
      'request_accepted' =>
        AppNotificationType.followRequest,
      'like' || 'cheer' => AppNotificationType.like,
      'comment' || 'reply' => AppNotificationType.comment,
      'challenge_invite' ||
      'challenge_accepted' ||
      'challenge_completed' ||
      'challenge_result' =>
        AppNotificationType.challengeInvite,
      'league_result' => AppNotificationType.leagueResult,
      'badge_earned' || 'goal_reached' => AppNotificationType.badgeEarned,
      _ => AppNotificationType.streakAtRisk,
    };

    final group = item.section == 'today'
        ? NotificationTimeGroup.today
        : NotificationTimeGroup.thisWeek;

    final actor = item.actorName ?? item.actorUsername ?? item.title;
    final initial = actor.isNotEmpty ? actor[0].toUpperCase() : '!';
    final accentIdx = (item.actorId ?? item.id) % FriendAccent.values.length;

    return AppNotificationItem(
      id: item.id.toString(),
      type: type,
      title: item.title,
      body: item.body,
      actorInitial: initial,
      actorAccent: FriendAccent.values[accentIdx],
      createdAt: (item.createdAt ?? DateTime.now().toUtc()).toLocal(),
      group: group,
      isRead: item.isRead,
    );
  }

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
    final numericId = int.tryParse(id);
    if (_useLiveApi && numericId != null) {
      unawaited(
        ref
            .read(cheersNotificationsRepositoryProvider)
            .markNotificationRead(numericId),
      );
    }
  }

  void markAllRead() {
    state = state.map((item) => item.copyWith(isRead: true)).toList();
    if (_useLiveApi) {
      unawaited(
        ref
            .read(cheersNotificationsRepositoryProvider)
            .markAllNotificationsRead(),
      );
      ref.read(unreadCountsProvider.notifier).clearNotifications();
    }
  }

  void dismiss(String id) {
    state = state.where((item) => item.id != id).toList();
    final numericId = int.tryParse(id);
    if (_useLiveApi && numericId != null) {
      unawaited(
        ref
            .read(cheersNotificationsRepositoryProvider)
            .deleteNotification(numericId),
      );
    }
  }

  void restore(int index, AppNotificationItem item) {
    final next = [...state];
    final clamped = index.clamp(0, next.length);
    next.insert(clamped, item);
    state = next;
  }

  void clearAll() {
    state = const [];
    if (_useLiveApi) {
      unawaited(
        ref
            .read(cheersNotificationsRepositoryProvider)
            .markAllNotificationsRead(),
      );
      ref.read(unreadCountsProvider.notifier).clearNotifications();
    }
  }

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
