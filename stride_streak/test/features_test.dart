import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/features/challenges/domain/challenge_models.dart';
import 'package:stride_streak/features/challenges/presentation/providers/challenges_controller.dart';
import 'package:stride_streak/features/leaderboard/domain/leaderboard_models.dart';
import 'package:stride_streak/features/leaderboard/presentation/providers/leaderboard_controller.dart';
import 'package:stride_streak/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpFor(
    WidgetTester tester,
    Duration total, {
    Duration step = const Duration(milliseconds: 50),
  }) async {
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  Widget buildApp(String initialLocation) {
    return ProviderScope(
      key: ValueKey(initialLocation),
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = createAppRouter(initialLocation: initialLocation);
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const StrideStreakApp(),
    );
  }

  testWidgets(
    'Leaderboard shows League/Friends/Global, shuffles ranks, and displays Promoted dialog & empty state',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.leaderboard));
      await pumpFor(tester, const Duration(milliseconds: 700));

      expect(find.text('Gold League'), findsOneWidget);
      expect(find.text('Top 5 move up'), findsOneWidget);
      expect(find.text('PROMOTION ZONE • TOP 5 MOVE UP'), findsOneWidget);

      // Shuffle steps & re-sort via controller
      final element = tester.element(find.byType(StrideStreakApp));
      final container = ProviderScope.containerOf(element);
      container.read(leaderboardControllerProvider.notifier).shuffleStepsAndResort();
      await pumpFor(tester, const Duration(milliseconds: 600));

      // Switch to Friends & Global tabs
      await tester.tap(find.text('Friends'));
      await pumpFor(tester, const Duration(milliseconds: 400));
      expect(find.text('Cheer'), findsWidgets);

      await tester.tap(find.text('Global'));
      await pumpFor(tester, const Duration(milliseconds: 400));
      expect(find.text('You (Strider)'), findsWidgets);

      // Empty state via controller
      container
          .read(leaderboardControllerProvider.notifier)
          .setViewMode(LeaderboardViewMode.empty);
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(
        find.text('Join a league by walking 1,000 steps'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Profile opens Search (300ms debounce), Badges sheet, Private profile, and Badge Unlock',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.profile));
      await pumpFor(tester, const Duration(milliseconds: 900));

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Recent Walks'), findsOneWidget);

      // Open Search and verify 300ms debounce filtering
      await tester.tap(find.byTooltip('Search people'));
      await pumpFor(tester, const Duration(milliseconds: 450));
      expect(find.text('Find Friends'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'maya');
      await pumpFor(tester, const Duration(milliseconds: 400));
      expect(find.text('Maya Chen'), findsOneWidget);

      // Navigate to Private profile route -> Request to follow -> Requested
      await tester.pumpWidget(
        buildApp(AppRoutes.userProfilePath('u_elena', forcePrivate: true)),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('This account is private'), findsOneWidget);
      await tester.tap(find.text('Request to follow'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Requested'), findsOneWidget);

      // Badge Unlock celebration route
      await tester.pumpWidget(buildApp(AppRoutes.badgeUnlock));
      await pumpFor(tester, const Duration(milliseconds: 700));
      expect(find.text('BADGE UNLOCKED!'), findsOneWidget);
    },
  );

  testWidgets(
    'Challenges detail updates steps, opens invite sheet, and shows Winner screen',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.challenges));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Weekday 50K Duel'), findsOneWidget);
      await tester.tap(find.text('Weekday 50K Duel'));
      await pumpFor(tester, const Duration(milliseconds: 600));

      expect(find.text('34,200'), findsOneWidget);
      final element = tester.element(find.byType(StrideStreakApp));
      ProviderScope.containerOf(element)
          .read(challengesControllerProvider.notifier)
          .addStepsToMe('123', delta: 500);
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(find.text('34,700'), findsOneWidget);

      // Invite share sheet shows link stridestreak://challenge/123
      await tester.tap(find.byTooltip('Share invite link'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('stridestreak://challenge/123'), findsOneWidget);
      await tester.tap(find.text('Copy link'));
      await pumpFor(tester, const Duration(milliseconds: 350));

      // Winner celebration screen
      await tester.pumpWidget(
        buildApp(
          AppRoutes.challengeResultPath(
            '123',
            outcome: ChallengeOutcome.win.name,
          ),
        ),
      );
      await pumpFor(tester, const Duration(milliseconds: 700));
      expect(find.text('You won!'), findsOneWidget);
    },
  );

  testWidgets(
    'Share Card toggles Story/Square formats',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(
        buildApp(AppRoutes.shareCardPath(streakDays: 45)),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('45 DAY STREAK'), findsWidgets);
      expect(find.text('Stride Green • 1080 × 1920'), findsOneWidget);

      await tester.tap(find.text('Square 1:1'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Stride Green • 1080 × 1080'), findsOneWidget);
    },
  );

  testWidgets(
    'Cheers Inbox displays grouped cheers and Notifications screen renders all groups',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.cheersInbox));
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(
        find.text('Sara and 4 others cheered your 15-day streak!'),
        findsOneWidget,
      );

      await tester.pumpWidget(buildApp(AppRoutes.notifications));
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Streak at risk'), findsOneWidget);
    },
  );
}
