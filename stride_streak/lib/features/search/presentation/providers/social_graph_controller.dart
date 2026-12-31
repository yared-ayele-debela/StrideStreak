import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../profile/data/profile_badges_repository.dart';
import '../../../profile/domain/badge_models.dart';
import '../../data/social_graph_repository.dart';
import '../../domain/search_models.dart';

@immutable
class SocialGraphState {
  const SocialGraphState({
    required this.users,
    required this.pendingRequestIds,
    required this.recentSearches,
    required this.badges,
    this.requestIdsByUserId = const <String, int>{},
    this.recentSearchIdsByTerm = const <String, int>{},
  });

  final List<SocialUser> users;
  final List<String> pendingRequestIds;
  final List<String> recentSearches;
  final List<ProfileBadge> badges;
  final Map<String, int> requestIdsByUserId;
  final Map<String, int> recentSearchIdsByTerm;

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
    Map<String, int>? requestIdsByUserId,
    Map<String, int>? recentSearchIdsByTerm,
  }) {
    return SocialGraphState(
      users: users ?? this.users,
      pendingRequestIds: pendingRequestIds ?? this.pendingRequestIds,
      recentSearches: recentSearches ?? this.recentSearches,
      badges: badges ?? this.badges,
      requestIdsByUserId: requestIdsByUserId ?? this.requestIdsByUserId,
      recentSearchIdsByTerm:
          recentSearchIdsByTerm ?? this.recentSearchIdsByTerm,
    );
  }
}

class SocialGraphController extends Notifier<SocialGraphState> {
  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  SocialGraphState build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    final isLive = !config.useMocks && user != null;

    if (isLive) {
      unawaited(_hydrateFromServer(user.id));
      return const SocialGraphState(
        users: <SocialUser>[],
        pendingRequestIds: <String>[],
        recentSearches: <String>[],
        badges: <ProfileBadge>[],
      );
    }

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

  Future<void> _hydrateFromServer(int currentUserId) async {
    final socialRepo = ref.read(socialGraphRepositoryProvider);
    final badgesRepo = ref.read(profileBadgesRepositoryProvider);

    final suggestedRes = await socialRepo.getSuggested();
    final followersRes = await socialRepo.getFollowers(currentUserId);
    final followingRes = await socialRepo.getFollowing(currentUserId);
    final requestsRes = await socialRepo.getFollowRequests();
    final recentRes = await socialRepo.getRecentSearchItems();
    final badgesRes = await badgesRepo.getBadges();

    if (!ref.mounted) return;

    final mergedUsers = <String, SocialUser>{};
    void upsert(SocialUser u) {
      final prev = mergedUsers[u.id];
      if (prev == null) {
        mergedUsers[u.id] = u;
      } else {
        mergedUsers[u.id] = prev.copyWith(
          followStatus: u.followStatus != FollowStatus.notFollowing
              ? u.followStatus
              : prev.followStatus,
          isFollower: prev.isFollower || u.isFollower,
          followersCount: u.followersCount > 0 ? u.followersCount : prev.followersCount,
        );
      }
    }

    if (suggestedRes case Success(data: final list)) {
      for (final u in list) {
        upsert(_mapApiUser(u));
      }
    }
    if (followersRes case Success(data: final page)) {
      for (final u in page.items) {
        upsert(_mapApiUser(u, isFollower: true));
      }
    }
    if (followingRes case Success(data: final page)) {
      for (final u in page.items) {
        upsert(_mapApiUser(u, forcedFollowStatus: FollowStatus.following));
      }
    }

    final pendingUserIds = <String>[];
    final reqMap = <String, int>{};
    if (requestsRes case Success(data: final page)) {
      for (final req in page.items) {
        final mapped = _mapApiUser(req.requester);
        upsert(mapped);
        pendingUserIds.add(mapped.id);
        reqMap[mapped.id] = req.id;
      }
    }

    final recentTerms = <String>[];
    final recentIdMap = <String, int>{};
    if (recentRes case Success(data: final items)) {
      for (final item in items) {
        final label = item.displayLabel.trim();
        if (label.isNotEmpty) {
          recentTerms.add(label);
          recentIdMap[label] = item.id;
        }
      }
    }

    final badges = switch (badgesRes) {
      Success(data: final list) => list.map(_mapApiBadge).toList(growable: false),
      Failure() => state.badges,
    };

    state = state.copyWith(
      users: mergedUsers.values.toList(growable: false),
      pendingRequestIds: pendingUserIds,
      requestIdsByUserId: reqMap,
      recentSearches: recentTerms,
      recentSearchIdsByTerm: recentIdMap,
      badges: badges,
    );
  }

  Future<void> searchRemote(String query) async {
    final trimmed = query.trim();
    if (!_useLiveApi || trimmed.length < 2) return;
    final res = await ref.read(socialGraphRepositoryProvider).searchUsers(trimmed);
    if (!ref.mounted) return;
    if (res case Success(data: final page)) {
      final byId = <String, SocialUser>{
        for (final u in state.users) u.id: u,
      };
      for (final u in page.items) {
        final mapped = _mapApiUser(u);
        byId[mapped.id] = mapped;
      }
      state = state.copyWith(users: byId.values.toList(growable: false));
    }
  }

  Future<void> loadPublicProfile(int userId) async {
    if (!_useLiveApi) return;
    final res = await ref
        .read(profileBadgesRepositoryProvider)
        .getPublicProfile(userId);
    if (!ref.mounted) return;
    if (res case Success(data: final profile)) {
      if (profile.access == PublicProfileAccess.notFound) return;
      final mapped = SocialUser(
        id: profile.id.toString(),
        name: profile.name.isNotEmpty ? profile.name : (profile.username ?? 'Walker'),
        username: profile.username ?? 'user_${profile.id}',
        bio: profile.bio ?? '',
        initial: (profile.name.isNotEmpty ? profile.name[0] : 'W').toUpperCase(),
        accent: FriendAccent.values[profile.id % FriendAccent.values.length],
        streakDays: profile.currentStreak,
        followersCount: profile.followersCount,
        followingCount: profile.followingCount,
        totalSteps: profile.totalSteps,
        isPrivate: profile.isPrivate || profile.isLocked,
        followStatus: _parseFollowStatus(profile.followStatus),
      );
      final existingIdx = state.users.indexWhere((u) => u.id == mapped.id);
      final next = [...state.users];
      if (existingIdx >= 0) {
        next[existingIdx] = mapped;
      } else {
        next.add(mapped);
      }
      state = state.copyWith(users: next);
    }
  }

  void toggleFollow(String userId) {
    final target = state.userById(userId);
    final prevUsers = state.users;
    final wasFollowingOrRequested =
        target != null && target.followStatus != FollowStatus.notFollowing;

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
          followersCount: (u.followersCount + (willFollow ? 1 : -1)).clamp(0, 1 << 30),
        );
      }).toList(),
    );

    final numericId = int.tryParse(userId);
    if (!_useLiveApi || numericId == null) return;

    unawaited(() async {
      final repo = ref.read(socialGraphRepositoryProvider);
      if (wasFollowingOrRequested) {
        final res = await repo.unfollowUser(numericId);
        if (!ref.mounted) return;
        if (res is Failure) state = state.copyWith(users: prevUsers);
      } else {
        final res = await repo.followUser(numericId);
        if (!ref.mounted) return;
        switch (res) {
          case Success(data: final serverStatus):
            final mappedStatus = _parseFollowStatus(serverStatus);
            state = state.copyWith(
              users: state.users
                  .map((u) => u.id == userId ? u.copyWith(followStatus: mappedStatus) : u)
                  .toList(),
            );
          case Failure():
            state = state.copyWith(users: prevUsers);
        }
      }
    }());
  }

  void acceptFollowRequest(String userId) {
    final requestId = state.requestIdsByUserId[userId];
    state = state.copyWith(
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
      users: state.users
          .map((u) => u.id == userId ? u.copyWith(isFollower: true) : u)
          .toList(),
    );
    if (_useLiveApi && requestId != null) {
      unawaited(
        ref.read(socialGraphRepositoryProvider).acceptFollowRequest(requestId),
      );
    }
  }

  void declineFollowRequest(String userId) {
    final requestId = state.requestIdsByUserId[userId];
    state = state.copyWith(
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
    );
    if (_useLiveApi && requestId != null) {
      unawaited(
        ref.read(socialGraphRepositoryProvider).declineFollowRequest(requestId),
      );
    }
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
    if (_useLiveApi) {
      unawaited(
        ref.read(socialGraphRepositoryProvider).saveRecentSearch(cleaned),
      );
    }
  }

  void removeRecentSearch(String term) {
    final searchId = state.recentSearchIdsByTerm[term];
    state = state.copyWith(
      recentSearches: state.recentSearches.where((t) => t != term).toList(),
    );
    if (_useLiveApi && searchId != null) {
      unawaited(
        ref.read(socialGraphRepositoryProvider).deleteRecentSearch(searchId),
      );
    }
  }

  void clearRecentSearches() {
    state = state.copyWith(
      recentSearches: const <String>[],
      recentSearchIdsByTerm: const <String, int>{},
    );
    if (_useLiveApi) {
      unawaited(ref.read(socialGraphRepositoryProvider).clearRecentSearches());
    }
  }

  void blockUser(String userId) {
    state = state.copyWith(
      users: state.users.where((u) => u.id != userId).toList(),
      pendingRequestIds:
          state.pendingRequestIds.where((id) => id != userId).toList(),
    );
    final numericId = int.tryParse(userId);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(socialGraphRepositoryProvider).blockUser(numericId));
    }
  }

  Future<void> reportUser(
    String userId, {
    String reason = 'inappropriate',
    String? note,
  }) async {
    final numericId = int.tryParse(userId);
    if (!_useLiveApi || numericId == null) return;
    await ref
        .read(socialGraphRepositoryProvider)
        .reportUser(numericId, reason: reason, details: note);
  }

  static FollowStatus _parseFollowStatus(String raw) {
    return switch (raw.toLowerCase()) {
      'following' || 'accepted' => FollowStatus.following,
      'pending' || 'requested' => FollowStatus.requested,
      _ => FollowStatus.notFollowing,
    };
  }

  static SocialUser _mapApiUser(
    ApiUserSummary u, {
    bool isFollower = false,
    FollowStatus? forcedFollowStatus,
  }) {
    final displayName = u.name.isNotEmpty ? u.name : (u.username ?? 'Walker');
    return SocialUser(
      id: u.id.toString(),
      name: displayName,
      username: u.username ?? 'user_${u.id}',
      bio: u.bio ?? '',
      initial: displayName.isNotEmpty ? displayName[0].toUpperCase() : 'W',
      accent: FriendAccent.values[u.id % FriendAccent.values.length],
      streakDays: u.currentStreak,
      followersCount: u.followersCount,
      followingCount: u.followingCount,
      totalSteps: 0,
      isPrivate: u.isPrivate,
      followStatus: forcedFollowStatus ?? _parseFollowStatus(u.followStatus),
      isFollower: isFollower,
    );
  }

  static ProfileBadge _mapApiBadge(ApiBadge b) {
    final tier = switch ((b.tier ?? '').toLowerCase()) {
      'gold' => BadgeTier.gold,
      'silver' => BadgeTier.skyBlue,
      'bronze' => BadgeTier.streakOrange,
      _ => BadgeTier.primary,
    };
    final icon = switch ((b.icon ?? '').toLowerCase()) {
      'flame' || 'fire' => Icons.local_fire_department_rounded,
      'trophy' => Icons.emoji_events_rounded,
      'footprints' || 'walk' => Icons.directions_walk_rounded,
      'bolt' => Icons.bolt_rounded,
      'star' || 'crown' => Icons.workspace_premium_rounded,
      _ => Icons.military_tech_rounded,
    };
    return ProfileBadge(
      id: b.id.toString(),
      title: b.name,
      description: b.description,
      icon: icon,
      tier: tier,
      isEarned: b.isEarned,
      earnedDate: b.earnedAt,
      progressCurrent: b.progress,
      progressTarget: b.target > 0 ? b.target : 1,
    );
  }
}

final socialGraphProvider =
    NotifierProvider<SocialGraphController, SocialGraphState>(
      SocialGraphController.new,
    );
