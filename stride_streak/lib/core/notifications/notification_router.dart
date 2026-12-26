import '../router/app_routes.dart';

/// Pure routing table translating push notification payloads (`type` + `id`)
/// into StrideStreak `go_router` locations.
abstract final class NotificationRouter {
  /// Resolves the target route for a notification [payload].
  ///
  /// Supported payload `type` values:
  /// - `streak_at_risk` -> Home (`/home`)
  /// - `cheer` -> Cheers inbox (`/cheers`)
  /// - `follower` -> User profile (`/profile/user/:userId`)
  /// - `follow_request` -> Follow requests (`/profile/requests`)
  /// - `like` / `comment` -> Post detail (`/feed/post/:postId`)
  /// - `challenge_invite` -> Challenge invite (`/challenges/invite/:id`)
  /// - `challenge_result` -> Challenge result (`/challenges/result/:id`)
  /// - `league_result` -> Leaderboard with result dialog (`/leaderboard?showResult=1`)
  /// - `badge_earned` -> Badge unlock celebration (`/profile/badge-unlock`)
  static String resolveRoute(Map<String, dynamic> payload) {
    final type = (payload['type']?.toString() ?? '').trim().toLowerCase();
    final id = _extractId(payload);

    switch (type) {
      case 'streak_at_risk':
        return AppRoutes.home;
      case 'cheer':
        return AppRoutes.cheersInbox;
      case 'follower':
        final userId = _str(payload['user_id']) ?? _str(payload['actor_id']) ?? id;
        return userId != null && userId.isNotEmpty
            ? AppRoutes.userProfilePath(userId)
            : AppRoutes.profile;
      case 'follow_request':
        return AppRoutes.followRequests;
      case 'like':
      case 'comment':
        final postId = _str(payload['post_id']) ?? id;
        return postId != null && postId.isNotEmpty
            ? AppRoutes.postDetailPath(postId)
            : AppRoutes.feed;
      case 'challenge_invite':
        final challengeId = _str(payload['challenge_id']) ?? id;
        return challengeId != null && challengeId.isNotEmpty
            ? AppRoutes.challengeInvitePath(challengeId)
            : AppRoutes.challenges;
      case 'challenge_result':
        final challengeId = _str(payload['challenge_id']) ?? id;
        final outcome = _str(payload['outcome']) ?? 'win';
        return challengeId != null && challengeId.isNotEmpty
            ? AppRoutes.challengeResultPath(challengeId, outcome: outcome)
            : AppRoutes.challenges;
      case 'league_result':
        return '${AppRoutes.leaderboard}?showResult=1';
      case 'badge_earned':
        return AppRoutes.badgeUnlock;
      default:
        return AppRoutes.notifications;
    }
  }

  static String? _extractId(Map<String, dynamic> payload) => _str(payload['id']);

  static String? _str(Object? raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }
}
