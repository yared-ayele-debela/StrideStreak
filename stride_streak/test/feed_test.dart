import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/features/feed/data/mock_feed_repository.dart';
import 'package:stride_streak/features/feed/domain/feed_models.dart';
import 'package:stride_streak/features/feed/presentation/providers/feed_controller.dart';
import 'package:stride_streak/features/feed/presentation/widgets/badge_post_card.dart';
import 'package:stride_streak/features/feed/presentation/widgets/feed_skeleton_list.dart';
import 'package:stride_streak/features/feed/presentation/widgets/milestone_post_card.dart';
import 'package:stride_streak/features/feed/presentation/widgets/post_card.dart';
import 'package:stride_streak/features/feed/presentation/widgets/walk_post_card.dart';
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

  Widget buildFeedApp({
    Duration pageDelay = const Duration(milliseconds: 120),
    Duration refreshDelay = const Duration(milliseconds: 120),
  }) {
    return ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = createAppRouter(initialLocation: AppRoutes.feed);
          ref.onDispose(router.dispose);
          return router;
        }),
        feedRepositoryProvider.overrideWithValue(
          MockFeedRepository(
            pageDelay: pageDelay,
            refreshDelay: refreshDelay,
          ),
        ),
      ],
      child: const StrideStreakApp(),
    );
  }

  testWidgets(
    'Feed renders Following/Discover tabs, all 4 card variants, and like/cheer interactions',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildFeedApp());
      await pumpFor(tester, const Duration(milliseconds: 700));

      // Top tabs and initial PostCard
      expect(find.text('Following'), findsOneWidget);
      expect(find.text('Discover'), findsOneWidget);
      expect(find.byType(PostCard), findsWidgets);
      expect(find.text('Maya Chen'), findsOneWidget);

      // Tap animated like button on Maya Chen's post (34 -> 35)
      expect(find.text('34'), findsOneWidget);
      await tester.tap(find.text('34'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('35'), findsOneWidget);

      // Tap cheer button on Maya Chen's post
      await tester.tap(find.text('Cheer • 12'));
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(find.text('Cheered • 13'), findsOneWidget);

      // Scroll down to verify MilestonePostCard ("30-DAY STREAK!"), WalkPostCard, BadgePostCard
      final listFinder = find.byType(ListView).first;
      await tester.drag(listFinder, const Offset(0, -450));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.byType(MilestonePostCard), findsOneWidget);
      expect(find.text('30-DAY STREAK!'), findsOneWidget);
      expect(find.text('268,450 total steps'), findsOneWidget);

      await tester.drag(listFinder, const Offset(0, -600));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.byType(WalkPostCard), findsWidgets);
      expect(find.text('5.8 km'), findsWidgets);
      expect(find.text('54 min'), findsWidgets);

      await tester.drag(listFinder, const Offset(0, -500));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.byType(BadgePostCard), findsWidgets);
      expect(find.text('Early Bird Walker'), findsOneWidget);

      // Switch to Discover tab
      await tester.tap(find.text('Discover'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('Elena Rossi'), findsWidgets);
    },
  );

  testWidgets(
    'Comments sheet shows replies, likes comments, and optimistically adds & deletes',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildFeedApp());
      await pumpFor(tester, const Duration(milliseconds: 700));

      // Open comments bottom sheet on first post (3 total comments: 2 top-level + 1 reply)
      await tester.tap(find.bySemanticsLabel('Comments, 3'));
      await pumpFor(tester, const Duration(milliseconds: 450));

      expect(find.text('Comments (3)'), findsOneWidget);
      expect(find.text('Liam Ortiz'), findsOneWidget);
      expect(
        find.text('Do it! The breeze out there today is super refreshing.'),
        findsOneWidget,
      );

      // Like first comment (5 -> 6)
      await tester.tap(find.bySemanticsLabel('Like comment, 5 likes'));
      await pumpFor(tester, const Duration(milliseconds: 200));
      expect(find.bySemanticsLabel('Unlike comment, 6 likes'), findsOneWidget);

      // Optimistic add comment
      await tester.enterText(
        find.byType(TextField),
        'Keep crushing those steps!',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send comment'));
      await pumpFor(tester, const Duration(milliseconds: 300));

      expect(find.text('Comments (4)'), findsOneWidget);
      expect(find.text('Keep crushing those steps!'), findsOneWidget);

      // Optimistic delete own comment
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await pumpFor(tester, const Duration(milliseconds: 300));

      expect(find.text('Comments (3)'), findsOneWidget);
      expect(find.text('Keep crushing those steps!'), findsNothing);
    },
  );

  testWidgets(
    'FAB opens Create Post screen, toggles visibility, animates fake upload, and adds post',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildFeedApp());
      await pumpFor(tester, const Duration(milliseconds: 700));

      await tester.tap(find.byTooltip('Create post'));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Create Post'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);

      // Select Followers visibility & enter caption
      await tester.enterText(
        find.byType(TextField),
        'Brisk morning walk around the pond!',
      );
      await tester.ensureVisible(find.text('Followers'));
      await tester.tap(find.text('Followers'));
      await pumpFor(tester, const Duration(milliseconds: 200));

      await tester.ensureVisible(find.text('POST'));
      await tester.tap(find.text('POST'));
      await pumpFor(tester, const Duration(milliseconds: 250));

      // Upload progress bar is visible during fake upload
      expect(find.textContaining('%'), findsWidgets);

      // Finish upload & return to Feed with new post at top
      await pumpFor(tester, const Duration(milliseconds: 1200));
      expect(find.text('Brisk morning walk around the pond!'), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping a post opens Post Detail with Hero transition, and debug switcher exercises Empty/Error/Skeleton states',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildFeedApp());
      await pumpFor(tester, const Duration(milliseconds: 700));

      // Open Post Detail via Hero transition
      await tester.tap(find.text('Riverside Park Loop'));
      await pumpFor(tester, const Duration(milliseconds: 550));
      expect(find.text('Add comment'), findsOneWidget);
      expect(find.text('Comments (3)'), findsOneWidget);

      await tester.pageBack();
      await pumpFor(tester, const Duration(milliseconds: 450));

      // Debug state -> Empty -> Find friends switches to Discover
      await tester.tap(find.byTooltip('Switch feed debug state'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      await tester.tap(find.text('Empty'));
      await pumpFor(tester, const Duration(milliseconds: 350));

      expect(find.text('Follow friends to see their walks'), findsOneWidget);
      await tester.tap(find.text('FIND FRIENDS'));
      await pumpFor(tester, const Duration(milliseconds: 500));
      expect(find.text('Elena Rossi'), findsWidgets);

      // Debug state -> Skeletons
      await tester.tap(find.byTooltip('Switch feed debug state'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      await tester.tap(find.text('Skeletons'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.byType(FeedSkeletonList), findsOneWidget);

      // Debug state -> Error -> Retry restores feed
      await tester.tap(find.byTooltip('Switch feed debug state'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      await tester.tap(find.text('Error'));
      await pumpFor(tester, const Duration(milliseconds: 350));
      expect(find.text('Feed took a breather'), findsOneWidget);

      await tester.tap(find.text('RETRY'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('Elena Rossi'), findsWidgets);
    },
  );

  test('FeedController paginates 10 more posts on loadMore', () async {
    final container = ProviderContainer(
      overrides: [
        feedRepositoryProvider.overrideWithValue(
          const MockFeedRepository(
            pageDelay: Duration(milliseconds: 50),
            refreshDelay: Duration(milliseconds: 50),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(feedControllerProvider);
    expect(initial.tabState(FeedTab.following).posts.length, 10);

    await container.read(feedControllerProvider.notifier).loadMore();
    final afterPage2 = container.read(feedControllerProvider);
    expect(afterPage2.tabState(FeedTab.following).posts.length, 20);
    expect(afterPage2.tabState(FeedTab.following).page, 2);
  });
}
