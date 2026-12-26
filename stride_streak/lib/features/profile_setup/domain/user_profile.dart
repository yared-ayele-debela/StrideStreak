import 'package:flutter/foundation.dart';

@immutable
class UserProfile {
  const UserProfile({
    this.username = '',
    this.bio = '',
    this.dailyStepGoal = 8000,
    this.avatarBytes,
    this.activityPermissionGranted = false,
    this.notificationsPermissionGranted = false,
  });

  final String username;
  final String bio;
  final int dailyStepGoal;
  final Uint8List? avatarBytes;
  final bool activityPermissionGranted;
  final bool notificationsPermissionGranted;

  UserProfile copyWith({
    String? username,
    String? bio,
    int? dailyStepGoal,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
    bool? activityPermissionGranted,
    bool? notificationsPermissionGranted,
  }) {
    return UserProfile(
      username: username ?? this.username,
      bio: bio ?? this.bio,
      dailyStepGoal: dailyStepGoal ?? this.dailyStepGoal,
      avatarBytes: clearAvatar ? null : (avatarBytes ?? this.avatarBytes),
      activityPermissionGranted:
          activityPermissionGranted ?? this.activityPermissionGranted,
      notificationsPermissionGranted:
          notificationsPermissionGranted ?? this.notificationsPermissionGranted,
    );
  }
}
