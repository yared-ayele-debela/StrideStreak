import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:stride_streak/core/mock/mock_data.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/features/home/presentation/home_controller.dart';
import 'package:stride_streak/features/auth/data/auth_repository.dart';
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

  /// Advances animations by [total] in small steps without hanging on infinite
  /// repeating flame animations.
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

  Widget buildApp({
    String initialLocation = AppRoutes.splash,
    Duration splashDelay = const Duration(milliseconds: 200),
    Duration authDelay = const Duration(milliseconds: 100),
  }) {
    return ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = createAppRouter(
            initialLocation: initialLocation,
            splashDelay: splashDelay,
          );
          ref.onDispose(router.dispose);
          return router;
        }),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(delay: authDelay),
        ),
      ],
      child: const StrideStreakApp(),
    );
  }

  testWidgets('Splash auto-navigates to Onboarding and traverses all 3 pages', (
    tester,
  ) async {
    setPhoneViewport(tester);
    await tester.pumpWidget(buildApp());
    expect(find.text('StrideStreak'), findsOneWidget);

    await pumpFor(tester, const Duration(milliseconds: 700));
    expect(find.text('Walk every day, build your streak'), findsOneWidget);

    await tester.tap(find.text('NEXT'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('Compete in weekly leagues'), findsOneWidget);

    await tester.tap(find.text('NEXT'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('Cheer on friends and share your wins'), findsOneWidget);

    await tester.tap(find.text('GET STARTED'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('Create your profile'), findsOneWidget);
  });

  testWidgets(
    'Auth validates inputs, toggles modes, fails on fail@test.com, and succeeds on valid email',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.auth));
      await pumpFor(tester, const Duration(milliseconds: 250));

      await tester.tap(find.text('CREATE ACCOUNT'));
      await tester.pump();
      expect(find.text('Enter your email address'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);

      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Welcome back!'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), FakeAuthRepository.failingTestEmail);
      await tester.enterText(fields.at(1), 'secret123');
      await tester.tap(find.text('SIGN IN'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(
        find.text(
          'We couldn\'t verify that account. Try a different email or password.',
        ),
        findsOneWidget,
      );

      await tester.enterText(fields.at(0), 'walker@example.com');
      await tester.tap(find.text('SIGN IN'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('Set up your profile'), findsOneWidget);
    },
  );

  testWidgets(
    'Profile Setup -> Permissions -> Success lands on Home shell tab',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(
        buildApp(initialLocation: AppRoutes.profileSetup),
      );
      await pumpFor(tester, const Duration(milliseconds: 450));

      await tester.tap(find.text('CONTINUE'));
      await tester.pump();
      expect(
        find.text('Choose a username so friends can find you'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'sunny_walker');
      await tester.tap(find.text('CONTINUE'));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('What keeps you moving?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Morning park walks');
      await tester.pump();
      expect(find.text('18 / 140'), findsOneWidget);

      await tester.tap(find.text('CONTINUE'));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Set your daily step goal'), findsOneWidget);
      await tester.tap(find.text('10,000'));
      await pumpFor(tester, const Duration(milliseconds: 400));

      await tester.tap(find.text('LOCK IN GOAL'));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Count your steps automatically'), findsOneWidget);
      await tester.tap(find.text('ALLOW'));
      await pumpFor(tester, const Duration(milliseconds: 1200));

      expect(find.text('Never lose your streak'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('You\'re ready!'), findsOneWidget);
      await tester.tap(find.text('LET\'S WALK!'));
      await pumpFor(tester, const Duration(milliseconds: 1000));

      expect(find.text('sunny_walker'), findsOneWidget);
      expect(find.text('2,580 steps to go'), findsOneWidget);
    },
  );

  testWidgets(
    'Home dashboard displays cards, debug switcher flips states, and tabs navigate',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.home));
      await pumpFor(tester, const Duration(milliseconds: 1100));

      // Default inProgress state
      expect(find.text('5,420'), findsOneWidget);
      expect(find.text('/ 8,000'), findsOneWidget);
      expect(find.text('2,580 steps to go'), findsOneWidget);
      expect(find.text('1 of 2 freezes available'), findsOneWidget);
      expect(find.text('Today\'s challenge'), findsOneWidget);

      // Switch to Streak at risk via controller
      final element = tester.element(find.byType(StrideStreakApp));
      final container = ProviderScope.containerOf(element);
      container
          .read(homeControllerProvider.notifier)
          .setViewState(HomeViewState.streakAtRisk);
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(
        find.text('2,300 steps to save your 12-day streak!'),
        findsOneWidget,
      );

      // Switch to Error -> Retry restores inProgress
      container
          .read(homeControllerProvider.notifier)
          .setViewState(HomeViewState.error);
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Steps sync paused'), findsOneWidget);

      await tester.tap(find.text('RETRY'));
      await pumpFor(tester, const Duration(milliseconds: 1200));
      expect(find.text('2,580 steps to go'), findsOneWidget);

      // Bottom navigation shell tabs
      await tester.tap(find.text('Feed'));
      await pumpFor(tester, const Duration(milliseconds: 450));
      expect(find.text('Following'), findsOneWidget);
      expect(find.text('Discover'), findsOneWidget);

      await tester.tap(find.text('Leaderboard'));
      await pumpFor(tester, const Duration(milliseconds: 450));
      expect(find.text('Gold League'), findsOneWidget);
      expect(find.text('Top 5 move up'), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await pumpFor(tester, const Duration(milliseconds: 450));
      expect(find.text('Edit Profile'), findsOneWidget);
    },
  );

  testWidgets(
    'Streak Detail switches months and Celebration shows Day 13 with Continue/Share',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(initialLocation: AppRoutes.home));
      await pumpFor(tester, const Duration(milliseconds: 1000));

      // Open Streak Detail via header flame pill
      await tester.tap(find.text('12'));
      await pumpFor(tester, const Duration(milliseconds: 900));
      expect(find.text('Streak Details'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Previous month'));
      await tester.tap(find.byTooltip('Previous month'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('November 2026'), findsOneWidget);

      // Back to Home -> switch to Goal reached -> open Celebration
      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 450));

      final element = tester.element(find.byType(StrideStreakApp));
      ProviderScope.containerOf(element)
          .read(homeControllerProvider.notifier)
          .setViewState(HomeViewState.goalReached);
      await pumpFor(tester, const Duration(milliseconds: 700));
      expect(find.text('CELEBRATE DAY 13!'), findsOneWidget);

      await tester.tap(find.text('CELEBRATE DAY 13!'));
      await pumpFor(tester, const Duration(milliseconds: 800));
      expect(find.text('Day 13!'), findsOneWidget);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(find.text('SHARE STREAK'), findsOneWidget);
    },
  );
}
