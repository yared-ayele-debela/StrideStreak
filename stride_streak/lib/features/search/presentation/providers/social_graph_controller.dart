import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../profile/domain/badge_models.dart';
import '../../domain/search_models.dart';

@immutable
class SocialGraphState {
  const SocialGraphState({
    required this.users,
    required this.pendingRequestIds,
    required this.recentSearches,
    required this.badges,
  });

  final List<SocialUser> users;
  final List<String> pendingRequestIds;
  final List<String> recentSearches;
  final List<ProfileBadge> badges;

  List<SocialUser> get followers => users.where((u) => u.isFollower).toList();

  List<SocialUser> get following =>
      users.where((u) => u.followStatus == FollowStatus.following).toList();

  List<SocialUser> get pendingRequests =>
      users.where((u) => pendingRequestIds.contains(u.id)).toList();

  SocialUser? userById(String id) {
    for (final u in users) {
      if (u.id == id) return u;
    }
    return null;
  }

  SocialGraphState copyWith({
    List<SocialUser>? users,
    List<String>? pendingRequestIds,
    List<String>? recentSearches,
    List<ProfileBadge>? badges,
  }) {
    return SocialGraphState(
      users: users ?? this.users,
      pendingRequestIds: pendingRequestIds ?? this.pendingRequestIds,
      recentSearches: recentSearches ?? this.recentSearches,
      badges: badges ?? this.badges,
    );
  }
}

class SocialGraphController extends Notifier<SocialGraphState> {
  @override
  SocialGraphState build() {
    return SocialGraphState(
      recentSearches: const ['maya', '30 day', 'trail', 'devon'],
      pendingRequestIds: const ['u_elena', 'u_sora'],
      users: const [
        SocialUser(
          id: 'u_maya',
          name: 'Maya Chen',
          username: 'maya_walks',
          bio: 'Sunrise park loops, oat lattes, and chasing 10k every day.',
          initial: 'M',
          accent: FriendAccent.primary,
          streakDays: 24,
          followersCount: 148,
          followingCount: 92,
          totalSteps: 612480,
          followStatus: FollowStatus.following,
          isFollower: true,
        ),
        SocialUser(
          id: 'u_zoe',
          name: 'Zoe Patel',
          username: 'zoe_strides',
          bio: '30-day streak strong. Catch me on the hilltop trail!',
          initial: 'Z',
          accent: FriendAccent.streakOrange,
          streakDays: 30,
          followersCount: 214,
          followingCount: 118,
          totalSteps: 894120,
          followStatus: FollowStatus.following,
          isFollower: true,
        ),
        SocialUser(
          id: 'u_liam',
          name: 'Liam Ortiz',
          username: 'liam_onfoot',
          bio: 'Lunch break power walker & botanical garden explorer.',
          initial: 'L',
          accent: FriendAccent.skyBlue,
          streakDays: 19,
          followersCount: 97,
          followingCount: 84,
          totalSteps: 482900,
          followStatus: FollowStatus.following,
          isFollower: true,
        ),
        SocialUser(
          id: 'u_devon',
          name: 'Devon Park',
          username: 'devon_miles',
          bio: 'Diamond league walker. Pine trails and podcasts.',
          initial: 'D',
          accent: FriendAccent.primary,
          streakDays: 42,
          followersCount: 312,
          followingCount: 140,
          totalSteps: 1245800,
          followStatus: FollowStatus.notFollowing,
          isFollower: true,
        ),
        SocialUser(
          id: 'u_elena',
          name: 'Elena Rossi',
          username: 'elena_treks',
          bio: 'Private walking journal for close friends and family.',
          initial: 'E',
          accent: FriendAccent.streakOrange,
          streakDays: 30,
          followersCount: 64,
          followingCount: 51,
          totalSteps: 540300,
          isPrivate: true,
          followStatus: FollowStatus.notFollowing,
        ),
        SocialUser(
          id: 'u_sora',
          name: 'Sora Takahashi',
          username: 'sora_steps',
          bio: 'Misty morning forest walks and weekend hill climbs.',
          initial: 'S',
          accent: FriendAccent.skyBlue,
          streakDays: 27,
          followersCount: 185,
          followingCount: 109,
          totalSteps: 721900,
          followStatus: FollowStatus.notFollowing,
        ),
        SocialUser(
          id: 'u_noah',
          name: 'Noah Brooks',
          username: 'noah_steps',
          bio: 'Early bird crew. 8k before 9 AM!',
          initial: 'N',
          accent: FriendAccent.gold,
          streakDays: 15,
          followersCount: 73,
          followingCount: 68,
          totalSteps: 365400,
          followStatus: FollowStatus.following,
          isFollower: true,
        ),
      ],
      badges: [
        ProfileBadge(
          id: 'b_1',
          title: '7-Day Flame',
          description: 'Hit your daily step goal for 7 consecutive days.',
          icon: Icons.local_fire_department_rounded,
          tier: BadgeTier.streakOrange,
          isEarned: true,
          earnedDate: DateTime(2026, 11, 22),
          progressCurrent: 7,
          progressTarget: 7,
        ),
        ProfileBadge(
          id: 'b_2',
          title: 'Early Bird',
          description: 'Logged 3,000+ steps before 8 AM for 5 mornings.',
          icon: Icons.wb_sunny_rounded,
          tier: BadgeTier.gold,
          isEarned: true,
          earnedDate: DateTime(2026, 12, 4),
          progressCurrent: 5,
          progressTarget: 5,
        ),
        ProfileBadge(
          id: 'b_3',
          title: '10K Club',
          description: 'Crossed 10,000 steps in a single day.',
          icon: Icons.bolt_rounded,
          tier: BadgeTier.primary,
          isEarned: true,
          earnedDate: DateTime(2026, 12, 11),
          progressCurrent: 10000,
          progressTarget: 10000,
        ),
        ProfileBadge(
          id: 'b_4',
          title: 'Gold League',
          description: 'Promoted into the weekly Gold League.',
          icon: Icons.emoji_events_rounded,
          tier: BadgeTier.skyBlue,
          isEarned: true,
          earnedDate: DateTime(2026, 12, 14),
          progressCurrent: 1,
          progressTarget: 1,
        ),
        const ProfileBadge(
          id: 'b_5',
          title: '30-Day Legend',
          description: 'Keep your walking streak alive for 30 straight days.',
          icon: Icons.whatshot_rounded,
          tier: BadgeTier.streakOrange,
          isEarned: false,
          progressCurrent: 12,
          progressTarget: 30,
        ),
        const ProfileBadge(
          id: 'b_6',
          title: '500K Explorer',
          description: 'Reach 500,000 lifetime steps on StrideStreak.',
          icon: Icons.terrain_rounded,
          tier: BadgeTier.primary,
          isEarned: false,
          progressCurrent: 424040,
          progressTarget: 500000,
        ),
        const ProfileBadge(
          id: 'b_7',
          title: 'Cheer Captain',
          description: 'Send 50 cheers to encourage your walking crew.',
          icon: Icons.celebration_rounded,
          tier: BadgeTier.gold,
          isEarned: false,
          progressCurrent: 34,
          progressTarget: 50,
        ),
        const ProfileBadge(
          id: 'b_8',
          title: 'Diamond Crown',
          description: 'Finish Top 3 in the weekly Diamond League.',
          icon: Icons.diamond_rounded,
          tier: BadgeTier.skyBlue,
          isEarned: false,
          progressCurrent: 0,
          progressTarget: 1,
        ),
      ],
    );
  }

  void toggleFollow(String userId) {
    state = state.copyWith(
      users: state.users.map((u) {
        if (u.id != userId) return u;
        if (u.isPrivate) {
          final nextStatus = u.followStatus == FollowStatus.notFollowing
              ? FollowStatus.requested
              : FollowStatus.notFollowing;
          return u.copyWith(followStatus: nextStatus);
        }
        final willFollow = u.followStatus != FollowStatus.following;
        return u.copyWith(
          followStatus: willFollow
              ? FollowStatus.following
              : FollowStatus.notFollowing,
          followersCount: u.followersCount + (willFollow ? 1 : -1),
        );
      }).toList(),
    );
  }

  void acceptFollowRequest(String userId) {
    state = state.copyWith(
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
      users: state.users
          .map((u) => u.id == userId ? u.copyWith(isFollower: true) : u)
          .toList(),
    );
  }

  void declineFollowRequest(String userId) {
    state = state.copyWith(
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
    );
  }

  void addRecentSearch(String term) {
    final cleaned = term.trim();
    if (cleaned.isEmpty) return;
    final next = [
      cleaned,
      ...state.recentSearches.where(
        (t) => t.toLowerCase() != cleaned.toLowerCase(),
      ),
    ].take(8).toList();
    state = state.copyWith(recentSearches: next);
  }

  void removeRecentSearch(String term) {
    state = state.copyWith(
      recentSearches: state.recentSearches.where((t) => t != term).toList(),
    );
  }

  void blockUser(String userId) {
    state = state.copyWith(
      users: state.users.where((u) => u.id != userId).toList(),
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
    );
  }
}

final socialGraphProvider =
    NotifierProvider<SocialGraphController, SocialGraphState>(
      SocialGraphController.new,
    );
