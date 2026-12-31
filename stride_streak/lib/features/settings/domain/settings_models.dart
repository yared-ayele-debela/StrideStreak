import 'package:flutter/material.dart';

import '../../../core/mock/mock_data.dart';

/// User notification toggle preferences plus daily streak reminder time.
@immutable
class NotificationPreferences {
  const NotificationPreferences({
    this.streakReminders = true,
    this.cheers = true,
    this.follows = true,
    this.challenges = true,
    this.leagues = true,
    this.likesComments = true,
    this.reminderHour = 20,
    this.reminderMinute = 0,
  });

  final bool streakReminders;
  final bool cheers;
  final bool follows;
  final bool challenges;
  final bool leagues;
  final bool likesComments;
  final int reminderHour;
  final int reminderMinute;

  TimeOfDay get reminderTime =>
      TimeOfDay(hour: reminderHour, minute: reminderMinute);

  /// 24-hour `HH:MM` format required by Laravel `PATCH /me/notification-settings`.
  String get apiReminderTime =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';

  /// Formats the reminder time as e.g. `8:00 PM` without requiring BuildContext.
  String get formattedReminderTime {
    final period = reminderHour >= 12 ? 'PM' : 'AM';
    final hour12 = reminderHour % 12 == 0 ? 12 : reminderHour % 12;
    final minuteStr = reminderMinute.toString().padLeft(2, '0');
    return '$hour12:$minuteStr $period';
  }

  factory NotificationPreferences.fromApiJson(Map<String, dynamic> json) {
    var hour = 20;
    var minute = 0;
    final timeRaw = json['reminder_time'] as String?;
    if (timeRaw != null && timeRaw.contains(':')) {
      final parts = timeRaw.split(':');
      final parsedHour = int.tryParse(parts[0]);
      final parsedMin = parts.length > 1 ? int.tryParse(parts[1]) : 0;
      if (parsedHour != null && parsedHour >= 0 && parsedHour <= 23) {
        hour = parsedHour;
      }
      if (parsedMin != null && parsedMin >= 0 && parsedMin <= 59) {
        minute = parsedMin;
      }
    }
    return NotificationPreferences(
      streakReminders: json['streak_reminders'] as bool? ?? true,
      cheers: json['cheers'] as bool? ?? true,
      follows: json['follows'] as bool? ?? true,
      challenges: json['challenges'] as bool? ?? true,
      leagues: json['leagues'] as bool? ?? true,
      likesComments: json['likes_comments'] as bool? ?? true,
      reminderHour: hour,
      reminderMinute: minute,
    );
  }

  Map<String, dynamic> toApiJson() => <String, dynamic>{
        'streak_reminders': streakReminders,
        'cheers': cheers,
        'follows': follows,
        'challenges': challenges,
        'leagues': leagues,
        'likes_comments': likesComments,
        'reminder_time': apiReminderTime,
      };

  NotificationPreferences copyWith({
    bool? streakReminders,
    bool? cheers,
    bool? follows,
    bool? challenges,
    bool? leagues,
    bool? likesComments,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return NotificationPreferences(
      streakReminders: streakReminders ?? this.streakReminders,
      cheers: cheers ?? this.cheers,
      follows: follows ?? this.follows,
      challenges: challenges ?? this.challenges,
      leagues: leagues ?? this.leagues,
      likesComments: likesComments ?? this.likesComments,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
    );
  }
}

@immutable
class BlockedUser {
  const BlockedUser({
    required this.id,
    required this.name,
    required this.handle,
    required this.initial,
    required this.accent,
    required this.blockedAt,
  });

  final String id;
  final String name;
  final String handle;
  final String initial;
  final FriendAccent accent;
  final DateTime blockedAt;
}

@immutable
class SettingsState {
  const SettingsState({
    required this.notifications,
    required this.isPrivateAccount,
    required this.blockedUsers,
    this.email = 'strider@stridestreak.app',
    this.appVersion = '1.0.0',
    this.buildNumber = '1',
  });

  final NotificationPreferences notifications;
  final bool isPrivateAccount;
  final List<BlockedUser> blockedUsers;
  final String email;
  final String appVersion;
  final String buildNumber;

  SettingsState copyWith({
    NotificationPreferences? notifications,
    bool? isPrivateAccount,
    List<BlockedUser>? blockedUsers,
    String? email,
    String? appVersion,
    String? buildNumber,
  }) {
    return SettingsState(
      notifications: notifications ?? this.notifications,
      isPrivateAccount: isPrivateAccount ?? this.isPrivateAccount,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      email: email ?? this.email,
      appVersion: appVersion ?? this.appVersion,
      buildNumber: buildNumber ?? this.buildNumber,
    );
  }
}
