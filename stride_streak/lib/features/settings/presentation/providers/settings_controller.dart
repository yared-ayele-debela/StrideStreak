import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../domain/settings_models.dart';

class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final now = DateTime.now();
    return SettingsState(
      notifications: const NotificationPreferences(),
      isPrivateAccount: false,
      blockedUsers: [
        BlockedUser(
          id: 'blk_1',
          name: 'Jordan Vance',
          handle: '@jordan_v',
          initial: 'J',
          accent: FriendAccent.skyBlue,
          blockedAt: now.subtract(const Duration(days: 4)),
        ),
        BlockedUser(
          id: 'blk_2',
          name: 'Alex Mercer',
          handle: '@amercer_runs',
          initial: 'A',
          accent: FriendAccent.streakOrange,
          blockedAt: now.subtract(const Duration(days: 12)),
        ),
        BlockedUser(
          id: 'blk_3',
          name: 'Chris Nolan',
          handle: '@chris_walks',
          initial: 'C',
          accent: FriendAccent.gold,
          blockedAt: now.subtract(const Duration(days: 28)),
        ),
      ],
    );
  }

  void setStreakReminders(bool enabled) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(streakReminders: enabled),
    );
  }

  void setCheers(bool enabled) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(cheers: enabled),
    );
  }

  void setFollows(bool enabled) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(follows: enabled),
    );
  }

  void setChallenges(bool enabled) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(challenges: enabled),
    );
  }

  void setLeagues(bool enabled) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(leagues: enabled),
    );
  }

  void setReminderTime(TimeOfDay time) {
    state = state.copyWith(
      notifications: state.notifications.copyWith(
        reminderHour: time.hour,
        reminderMinute: time.minute,
      ),
    );
  }

  void setPrivateAccount(bool isPrivate) {
    state = state.copyWith(isPrivateAccount: isPrivate);
  }

  BlockedUser? unblockUser(String id) {
    BlockedUser? removed;
    final remaining = <BlockedUser>[];
    for (final user in state.blockedUsers) {
      if (user.id == id) {
        removed = user;
      } else {
        remaining.add(user);
      }
    }
    state = state.copyWith(blockedUsers: remaining);
    return removed;
  }

  void reblockUser(int index, BlockedUser user) {
    final next = [...state.blockedUsers];
    final clamped = index.clamp(0, next.length);
    next.insert(clamped, user);
    state = state.copyWith(blockedUsers: next);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(
      SettingsController.new,
    );
