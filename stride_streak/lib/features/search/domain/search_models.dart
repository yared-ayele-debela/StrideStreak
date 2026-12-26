import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

enum FollowStatus { notFollowing, following, requested }

@immutable
class SocialUser {
  const SocialUser({
    required this.id,
    required this.name,
    required this.username,
    required this.bio,
    required this.initial,
    required this.accent,
    required this.streakDays,
    required this.followersCount,
    required this.followingCount,
    required this.totalSteps,
    this.isPrivate = false,
    this.followStatus = FollowStatus.notFollowing,
    this.isFollower = false,
  });

  final String id;
  final String name;
  final String username;
  final String bio;
  final String initial;
  final FriendAccent accent;
  final int streakDays;
  final int followersCount;
  final int followingCount;
  final int totalSteps;
  final bool isPrivate;
  final FollowStatus followStatus;
  final bool isFollower;

  SocialUser copyWith({
    FollowStatus? followStatus,
    int? followersCount,
    bool? isFollower,
    bool? isPrivate,
  }) {
    return SocialUser(
      id: id,
      name: name,
      username: username,
      bio: bio,
      initial: initial,
      accent: accent,
      streakDays: streakDays,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount,
      totalSteps: totalSteps,
      isPrivate: isPrivate ?? this.isPrivate,
      followStatus: followStatus ?? this.followStatus,
      isFollower: isFollower ?? this.isFollower,
    );
  }
}
