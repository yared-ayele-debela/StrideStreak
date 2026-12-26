import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_screen.dart';
import '../../features/challenges/domain/challenge_models.dart';
import '../../features/challenges/presentation/screens/challenge_detail_screen.dart';
import '../../features/challenges/presentation/screens/challenge_invite_screen.dart';
import '../../features/challenges/presentation/screens/challenge_result_screen.dart';
import '../../features/challenges/presentation/screens/challenges_list_screen.dart';
import '../../features/challenges/presentation/screens/create_challenge_screen.dart';
import '../../features/cheers/presentation/screens/cheers_inbox_screen.dart';
import '../../features/feed/presentation/screens/create_post_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/feed/presentation/screens/post_detail_screen.dart';
import '../../features/home/presentation/celebration_screen.dart';
import '../../features/home/presentation/home_controller.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/streak_detail_screen.dart';
import '../../features/leaderboard/presentation/screens/leaderboard_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/profile/presentation/screens/badge_unlock_screen.dart';
import '../../features/profile/presentation/screens/badges_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/follow_requests_screen.dart';
import '../../features/profile/presentation/screens/followers_following_screen.dart';
import '../../features/profile/presentation/screens/my_profile_screen.dart';
import '../../features/profile/presentation/screens/user_profile_screen.dart';
import '../../features/profile_setup/presentation/permissions_screen.dart';
import '../../features/profile_setup/presentation/profile_setup_controller.dart';
import '../../features/profile_setup/presentation/profile_setup_screen.dart';
import '../../features/profile_setup/presentation/success_screen.dart';
import '../../features/search/presentation/screens/search_screen.dart';
import '../../features/settings/presentation/screens/account_settings_screen.dart';
import '../../features/settings/presentation/screens/appearance_settings_screen.dart';
import '../../features/settings/presentation/screens/blocked_users_screen.dart';
import '../../features/settings/presentation/screens/delete_account_screen.dart';
import '../../features/settings/presentation/screens/help_about_screens.dart';
import '../../features/settings/presentation/screens/notification_settings_screen.dart';
import '../../features/settings/presentation/screens/privacy_settings_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/share_card/presentation/screens/share_card_preview_screen.dart';
import '../../features/walks/presentation/screens/location_permission_screen.dart';
import '../../features/walks/presentation/screens/start_walk_screen.dart';
import '../../features/walks/presentation/screens/walk_history_screen.dart';
import '../../features/walks/presentation/screens/walk_recording_screen.dart';
import '../../features/walks/presentation/screens/walk_summary_screen.dart';
import '../deep_links/deep_link_service.dart';
import '../mock/mock_data.dart';
import '../widgets/main_nav_shell.dart';
import 'app_routes.dart';
import 'auth_router_notifier.dart';

/// Builds a [GoRouter] with onboarding routes, a 4-tab [StatefulShellRoute],
/// and full-screen feature overlays.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.splash,
  Duration splashDelay = const Duration(milliseconds: 1800),
  Listenable? refreshListenable,
  GoRouterRedirect? redirect,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: redirect,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: SplashScreen(autoNavigateDelay: splashDelay),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.auth,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const AuthScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileSetup,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const ProfileSetupScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const PermissionsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.success,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const SuccessScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainNavShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  duration: const Duration(milliseconds: 360),
                  child: const HomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.feed,
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const FeedScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.leaderboard,
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const LeaderboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                pageBuilder: (context, state) => _fadePage(
                  state: state,
                  child: const MyProfileScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.streakDetail,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const StreakDetailScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.celebration,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          duration: const Duration(milliseconds: 360),
          child: const CelebrationScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.shareStreak,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const _ShareCardRouteBridge(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.shareCard,
        pageBuilder: (context, state) {
          final daysParam = int.tryParse(
            state.uri.queryParameters['days'] ?? '',
          );
          return _slideFadePage(
            state: state,
            child: _ShareCardRouteBridge(overrideDays: daysParam),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.createPost,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const CreatePostScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.postDetail,
        pageBuilder: (context, state) {
          final postId = state.pathParameters['postId'] ?? '';
          final scope = state.uri.queryParameters['scope'] ?? 'following';
          return _fadePage(
            state: state,
            duration: const Duration(milliseconds: 360),
            child: PostDetailScreen(
              postId: postId,
              heroScope: scope,
            ),
          );
        },
      ),
      // Search & Profile sub-screens
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.search,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const SearchScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.userProfile,
        pageBuilder: (context, state) {
          final userId = state.pathParameters['userId'] ?? '';
          final q = state.uri.queryParameters;
          return _fadePage(
            state: state,
            duration: const Duration(milliseconds: 340),
            child: UserProfileScreen(
              userId: userId,
              heroTag: q['hero'],
              fallbackName: q['name'],
              fallbackStreak: int.tryParse(q['streak'] ?? ''),
              forcePrivate: q['private'] == '1',
            ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.followRequests,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const FollowRequestsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.followersFollowing,
        pageBuilder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return _slideFadePage(
            state: state,
            child: FollowersFollowingScreen(initialTab: tab),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.badges,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const BadgesScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.badgeUnlock,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          duration: const Duration(milliseconds: 380),
          child: const BadgeUnlockScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.editProfile,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const EditProfileScreen(),
        ),
      ),
      // Challenges
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.challenges,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const ChallengesListScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.createChallenge,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const CreateChallengeScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/c/:code',
        pageBuilder: (context, state) {
          final code = (state.pathParameters['code'] ?? '').trim();
          final validCode = RegExp(r'^[A-Za-z0-9_-]{4,32}$').hasMatch(code);
          return _slideFadePage(
            state: state,
            child: validCode
                ? ChallengeInviteScreen(challengeId: code)
                : const DeepLinkErrorScreen(
                    title: 'Invite link expired or invalid',
                    message:
                        'This challenge link is no longer valid or belongs to a private group.',
                  ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.challengeInvite,
        pageBuilder: (context, state) {
          final id = state.pathParameters['challengeId'] ?? '';
          return _slideFadePage(
            state: state,
            child: ChallengeInviteScreen(challengeId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.challengeDetail,
        pageBuilder: (context, state) {
          final id = state.pathParameters['challengeId'] ?? '';
          return _slideFadePage(
            state: state,
            child: ChallengeDetailScreen(challengeId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.challengeResult,
        pageBuilder: (context, state) {
          final id = state.pathParameters['challengeId'] ?? '';
          final outcomeName = state.uri.queryParameters['outcome'] ?? 'win';
          final outcome = ChallengeOutcome.values.firstWhere(
            (o) => o.name == outcomeName,
            orElse: () => ChallengeOutcome.win,
          );
          return _fadePage(
            state: state,
            duration: const Duration(milliseconds: 360),
            child: ChallengeResultScreen(challengeId: id, outcome: outcome),
          );
        },
      ),
      // Cheers & Notifications
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.cheersInbox,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const CheersInboxScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.notifications,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      // Walks & GPS tracking
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.startWalk,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const StartWalkScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.walkPermission,
        pageBuilder: (context, state) => _slideUpPage(
          state: state,
          child: const LocationPermissionScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.walkRecording,
        pageBuilder: (context, state) => _fadePage(
          state: state,
          duration: const Duration(milliseconds: 340),
          child: const WalkRecordingScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.walkSummary,
        pageBuilder: (context, state) {
          final walkId = state.uri.queryParameters['walkId'];
          return _slideFadePage(
            state: state,
            child: WalkSummaryScreen(walkId: walkId),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.walkHistory,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const WalkHistoryScreen(),
        ),
      ),
      // Settings
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settings,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsAccount,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const AccountSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsNotifications,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const NotificationSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsPrivacy,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const PrivacySettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsAppearance,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const AppearanceSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsBlocked,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const BlockedUsersScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsHelp,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const HelpSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsAbout,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const AboutSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settingsDeleteAccount,
        pageBuilder: (context, state) => _slideFadePage(
          state: state,
          child: const DeleteAccountScreen(),
        ),
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRouterNotifier = ref.watch(authRouterNotifierProvider);
  final router = createAppRouter(
    refreshListenable: authRouterNotifier,
    redirect: authRouterNotifier.redirect,
  );
  ref.onDispose(router.dispose);
  return router;
});

class _ShareCardRouteBridge extends ConsumerWidget {
  const _ShareCardRouteBridge({this.overrideDays});

  final int? overrideDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileSetupProvider);
    final home = ref.watch(homeControllerProvider);
    final username = profile.username.isEmpty
        ? MockData.defaultUsername
        : profile.username;

    return ShareCardPreviewScreen(
      username: username,
      initialStreakDays: overrideDays ?? home.currentStreak,
      weeklySteps: home.weeklySteps,
      avatarBytes: profile.avatarBytes,
    );
  }
}

CustomTransitionPage<void> _fadePage({
  required GoRouterState state,
  required Widget child,
  Duration duration = const Duration(milliseconds: 320),
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ),
        child: child,
      );
    },
  );
}

CustomTransitionPage<void> _slideFadePage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0.08, 0),
        end: Offset.zero,
      ).animate(curved);

      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

CustomTransitionPage<void> _slideUpPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.14),
        end: Offset.zero,
      ).animate(curved);

      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}
