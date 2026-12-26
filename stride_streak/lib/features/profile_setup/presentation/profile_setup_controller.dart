import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/user_profile.dart';

class ProfileSetupController extends Notifier<UserProfile> {
  @override
  UserProfile build() => const UserProfile();

  void setUsername(String value) {
    state = state.copyWith(username: value.trim());
  }

  void setAvatarBytes(Uint8List? bytes) {
    state = state.copyWith(avatarBytes: bytes, clearAvatar: bytes == null);
  }

  void setBio(String value) {
    state = state.copyWith(bio: value.trim());
  }

  void setDailyStepGoal(int steps) {
    state = state.copyWith(dailyStepGoal: steps.clamp(2000, 20000));
  }

  void setActivityPermission(bool granted) {
    state = state.copyWith(activityPermissionGranted: granted);
  }

  void setNotificationsPermission(bool granted) {
    state = state.copyWith(notificationsPermissionGranted: granted);
  }

  void reset() {
    state = const UserProfile();
  }
}

final profileSetupProvider =
    NotifierProvider<ProfileSetupController, UserProfile>(
      ProfileSetupController.new,
    );
