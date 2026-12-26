import 'package:flutter_riverpod/misc.dart' show Override;

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/google_sign_in_service.dart';
import '../../features/challenges/data/challenges_repository.dart';
import '../../features/cheers/data/cheers_notifications_repository.dart';
import '../../features/feed/data/feed_repository.dart';
import '../../features/home/data/home_streak_repository.dart';
import '../../features/leaderboard/data/leaderboard_repository.dart';
import '../../features/profile/data/profile_badges_repository.dart';
import '../../features/search/data/social_graph_repository.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/walks/data/walks_repository.dart';
import 'app_config.dart';

/// Builds root [ProviderScope] overrides driven by [AppConfig].
///
/// When `--dart-define=USE_MOCKS=true` is enabled, ALL feature repositories
/// cleanly switch to offline mock implementations through Riverpod overrides.
List<Override> buildAppProviderOverrides(AppConfig config) {
  return <Override>[
    appConfigProvider.overrideWithValue(config),
    if (config.useMocks) ...<Override>[
      authRepositoryProvider.overrideWithValue(MockAuthRepository()),
      googleSignInServiceProvider.overrideWithValue(
        const _MockGoogleSignInService(),
      ),
      homeStreakRepositoryProvider.overrideWithValue(
        const MockHomeStreakRepository(),
      ),
      socialGraphRepositoryProvider.overrideWithValue(
        const MockSocialGraphRepository(),
      ),
      profileBadgesRepositoryProvider.overrideWithValue(
        const MockProfileBadgesRepository(),
      ),
      feedApiRepositoryProvider.overrideWithValue(
        const MockFeedApiRepository(),
      ),
      leaderboardRepositoryProvider.overrideWithValue(
        const MockLeaderboardRepository(),
      ),
      challengesRepositoryProvider.overrideWithValue(
        const MockChallengesRepository(),
      ),
      cheersNotificationsRepositoryProvider.overrideWithValue(
        const MockCheersNotificationsRepository(),
      ),
      walksRepositoryProvider.overrideWithValue(const MockWalksRepository()),
      settingsRepositoryProvider.overrideWithValue(
        const MockSettingsRepository(),
      ),
    ],
  ];
}

class _MockGoogleSignInService implements GoogleSignInService {
  const _MockGoogleSignInService();

  @override
  Future<String?> obtainIdToken() async => 'mock_google_id_token_1234567890';

  @override
  Future<void> signOut() async {}
}
