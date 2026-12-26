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
    this.reminderHour = 20,
    this.reminderMinute = 0,
  });

  final bool streakReminders;
  final bool cheers;
  final bool follows;
  final bool challenges;
  final bool leagues;
  final int reminderHour;
  final int reminderMinute;

  TimeOfDay get reminderTime =>
      TimeOfDay(hour: reminderHour, minute: reminderMinute);

  /// Formats the reminder time as e.g. `8:00 PM` without requiring BuildContext.
  String get formattedReminderTime {
    final period = reminderHour >= 12 ? 'PM' : 'AM';
    final hour12 = reminderHour % 12 == 0 ? 12 : reminderHour % 12;
    final minuteStr = reminderMinute.toString().padLeft(2, '0');
    return '$hour12:$minuteStr $period';
  }

  NotificationPreferences copyWith({
    bool? streakReminders,
    bool? cheers,
    bool? follows,
    bool? challenges,
    bool? leagues,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return NotificationPreferences(
      streakReminders: streakReminders ?? this.streakReminders,
      cheers: cheers ?? this.cheers,
      follows: follows ?? this.follows,
      challenges: challenges ?? this.challenges,
      leagues: leagues ?? this.leagues,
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
