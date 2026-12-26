import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

/// All notification categories supported on the Notifications screen.
enum AppNotificationType {
  newFollower,
  followRequest,
  like,
  comment,
  challengeInvite,
  leagueResult,
  badgeEarned,
  streakAtRisk,
}

/// Time grouping header for notifications.
enum NotificationTimeGroup { today, thisWeek }

@immutable
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.actorInitial,
    required this.actorAccent,
    required this.createdAt,
    required this.group,
    this.isRead = false,
  });

  final String id;
  final AppNotificationType type;
  final String title;
  final String body;
  final String actorInitial;
  final FriendAccent actorAccent;
  final DateTime createdAt;
  final NotificationTimeGroup group;
  final bool isRead;

  AppNotificationItem copyWith({
    bool? isRead,
  }) {
    return AppNotificationItem(
      id: id,
      type: type,
      title: title,
      body: body,
      actorInitial: actorInitial,
      actorAccent: actorAccent,
      createdAt: createdAt,
      group: group,
      isRead: isRead ?? this.isRead,
    );
  }
}
