import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../search/data/social_graph_repository.dart';
import '../../data/settings_repository.dart';
import '../../domain/settings_models.dart';

class SettingsController extends Notifier<SettingsState> {
  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  SettingsState build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    final isLive = !config.useMocks && user != null;

    if (isLive) {
      unawaited(_hydrateFromServer());
      return SettingsState(
        notifications: const NotificationPreferences(),
        isPrivateAccount: user.isPrivate,
        blockedUsers: const <BlockedUser>[],
        email: user.email,
      );
    }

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

  Future<void> _hydrateFromServer() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final socialRepo = ref.read(socialGraphRepositoryProvider);

    final notifRes = await settingsRepo.getNotificationSettings();
    if (!ref.mounted) return;
    if (notifRes case Success(data: final map) when map.isNotEmpty) {
      state = state.copyWith(
        notifications: NotificationPreferences.fromApiJson(map),
      );
    }

    final blockedRes = await socialRepo.getBlockedUsers();
    if (!ref.mounted) return;
    if (blockedRes case Success(data: final page)) {
      final now = DateTime.now();
      const accents = FriendAccent.values;
      final blocked = page.items
          .asMap()
          .entries
          .map((e) {
            final u = e.value;
            final displayName = u.name.isNotEmpty ? u.name : (u.username ?? 'Walker');
            final handle = '@${u.username ?? 'user_${u.id}'}';
            return BlockedUser(
              id: u.id.toString(),
              name: displayName,
              handle: handle,
              initial: displayName.isNotEmpty ? displayName[0].toUpperCase() : 'W',
              accent: accents[e.key % accents.length],
              blockedAt: now,
            );
          })
          .toList(growable: false);
      state = state.copyWith(blockedUsers: blocked);
    }
  }

  void _syncNotificationsToServer(NotificationPreferences next) {
    if (!_useLiveApi) return;
    unawaited(
      ref
          .read(settingsRepositoryProvider)
          .updateNotificationSettings(next.toApiJson()),
    );
  }

  void setStreakReminders(bool enabled) {
    final next = state.notifications.copyWith(streakReminders: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setCheers(bool enabled) {
    final next = state.notifications.copyWith(cheers: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setFollows(bool enabled) {
    final next = state.notifications.copyWith(follows: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setChallenges(bool enabled) {
    final next = state.notifications.copyWith(challenges: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setLeagues(bool enabled) {
    final next = state.notifications.copyWith(leagues: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setLikesComments(bool enabled) {
    final next = state.notifications.copyWith(likesComments: enabled);
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setReminderTime(TimeOfDay time) {
    final next = state.notifications.copyWith(
      reminderHour: time.hour,
      reminderMinute: time.minute,
    );
    state = state.copyWith(notifications: next);
    _syncNotificationsToServer(next);
  }

  void setPrivateAccount(bool isPrivate) {
    final prev = state.isPrivateAccount;
    state = state.copyWith(isPrivateAccount: isPrivate);
    if (!_useLiveApi) return;
    unawaited(() async {
      final res = await ref
          .read(socialGraphRepositoryProvider)
          .updatePrivacy(isPrivate: isPrivate);
      if (!ref.mounted) return;
      if (res is Failure) {
        state = state.copyWith(isPrivateAccount: prev);
      }
    }());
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

    final numericId = int.tryParse(id);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(socialGraphRepositoryProvider).unblockUser(numericId));
    }
    return removed;
  }

  void reblockUser(int index, BlockedUser user) {
    final next = [...state.blockedUsers];
    final clamped = index.clamp(0, next.length);
    next.insert(clamped, user);
    state = state.copyWith(blockedUsers: next);

    final numericId = int.tryParse(user.id);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(socialGraphRepositoryProvider).blockUser(numericId));
    }
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(
      SettingsController.new,
    );
