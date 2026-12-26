/// Route path constants for StrideStreak navigation.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String auth = '/auth';
  static const String profileSetup = '/profile-setup';
  static const String permissions = '/permissions';
  static const String success = '/success';

  // Bottom navigation shell tabs
  static const String home = '/home';
  static const String feed = '/feed';
  static const String leaderboard = '/leaderboard';
  static const String profile = '/profile';

  // Full-screen routes pushed over the shell
  static const String streakDetail = '/streak-detail';
  static const String celebration = '/celebration';
  static const String shareStreak = '/share-streak';
  static const String shareCard = '/share-card';
  static const String createPost = '/feed/create';
  static const String postDetail = '/feed/post/:postId';

  // Profile & Search
  static const String search = '/search';
  static const String userProfile = '/profile/user/:userId';
  static const String followRequests = '/profile/requests';
  static const String followersFollowing = '/profile/connections';
  static const String badges = '/profile/badges';
  static const String badgeUnlock = '/profile/badge-unlock';
  static const String editProfile = '/profile/edit';

  // Challenges
  static const String challenges = '/challenges';
  static const String createChallenge = '/challenges/create';
  static const String challengeInvite = '/challenges/invite/:challengeId';
  static const String challengeDetail = '/challenges/detail/:challengeId';
  static const String challengeResult = '/challenges/result/:challengeId';

  // Cheers & Notifications
  static const String cheersInbox = '/cheers';
  static const String notifications = '/notifications';

  // Walks & GPS tracking
  static const String startWalk = '/walks';
  static const String walkPermission = '/walks/permission';
  static const String walkRecording = '/walks/record';
  static const String walkSummary = '/walks/summary';
  static const String walkHistory = '/walks/history';

  // Settings
  static const String settings = '/settings';
  static const String settingsAccount = '/settings/account';
  static const String settingsNotifications = '/settings/notifications';
  static const String settingsPrivacy = '/settings/privacy';
  static const String settingsAppearance = '/settings/appearance';
  static const String settingsBlocked = '/settings/blocked';
  static const String settingsHelp = '/settings/help';
  static const String settingsAbout = '/settings/about';
  static const String settingsDeleteAccount = '/settings/delete-account';

  static String walkSummaryPath({String? walkId}) =>
      walkId == null ? walkSummary : '$walkSummary?walkId=$walkId';

  static String postDetailPath(String postId, {String scope = 'following'}) =>
      '/feed/post/$postId?scope=$scope';

  static String userProfilePath(
    String userId, {
    String? heroTag,
    String? displayName,
    int? streak,
    bool forcePrivate = false,
  }) {
    final params = <String, String>{};
    if (heroTag != null) params['hero'] = heroTag;
    if (displayName != null) params['name'] = displayName;
    if (streak != null) params['streak'] = '$streak';
    if (forcePrivate) params['private'] = '1';
    return Uri(
      path: '/profile/user/$userId',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  static String followersFollowingPath({int initialTab = 0}) =>
      '/profile/connections?tab=$initialTab';

  static String challengeInvitePath(String id) => '/challenges/invite/$id';
  static String challengeDetailPath(String id) => '/challenges/detail/$id';
  static String challengeResultPath(String id, {String outcome = 'win'}) =>
      '/challenges/result/$id?outcome=$outcome';

  static String shareCardPath({int? streakDays}) => streakDays == null
      ? shareCard
      : '$shareCard?days=$streakDays';
}
