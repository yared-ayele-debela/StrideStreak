import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:stride_streak/core/router/app_router.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/features/walks/data/walk_location_service.dart';
import 'package:stride_streak/features/walks/domain/walk_models.dart';
import 'package:stride_streak/features/walks/presentation/providers/walk_controller.dart';
import 'package:stride_streak/features/walks/presentation/widgets/mini_route_thumbnail.dart';
import 'package:stride_streak/main.dart';

/// 1x1 transparent PNG used by [_MemoryTestTileProvider] so FlutterMap renders
/// cleanly in widget tests without hitting live OpenStreetMap servers.
final Uint8List _kTransparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _MemoryTestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_kTransparentPng);
  }
}

class _FakeWalkLocationService extends GeolocatorWalkLocationService {
  _FakeWalkLocationService({
    this.initialStatus = WalkPermissionStatus.denied,
    this.requestResult = WalkPermissionStatus.granted,
  });

  WalkPermissionStatus initialStatus;
  WalkPermissionStatus requestResult;
  int requestCalls = 0;

  @override
  Future<WalkPermissionStatus> checkPermissionStatus() async => initialStatus;

  @override
  Future<WalkPermissionStatus> requestPermission() async {
    requestCalls++;
    initialStatus = requestResult;
    return requestResult;
  }

  @override
  Future<WalkPoint?> getCurrentPoint() async => WalkPoint(
    latitude: kDefaultWalkCenter.latitude,
    longitude: kDefaultWalkCenter.longitude,
    accuracyMeters: 6.5,
    timestamp: DateTime.now(),
  );

  @override
  Stream<WalkPoint> watchSimulatedPositions({
    Duration tickInterval = const Duration(milliseconds: 900),
    LatLng origin = kDefaultWalkCenter,
  }) {
    return super.watchSimulatedPositions(
      tickInterval: const Duration(milliseconds: 120),
      origin: origin,
    );
  }
}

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

  Widget buildApp(
    String initialLocation, {
    _FakeWalkLocationService? service,
  }) {
    return ProviderScope(
      key: ValueKey(initialLocation),
      overrides: [
        walkLocationServiceProvider.overrideWithValue(
          service ?? _FakeWalkLocationService(),
        ),
        walkMapTileProviderFactoryProvider.overrideWithValue(
          () => _MemoryTestTileProvider(),
        ),
        appRouterProvider.overrideWith((ref) {
          final router = createAppRouter(initialLocation: initialLocation);
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const StrideStreakApp(),
    );
  }

  test('drops GPS points with accuracy above 30 m and keeps accurate points', () async {
    final container = ProviderContainer(
      overrides: [
        walkLocationServiceProvider.overrideWithValue(
          _FakeWalkLocationService(initialStatus: WalkPermissionStatus.granted),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(walkRecorderProvider.notifier);
    notifier.setUseSimulator(false);
    await notifier.startWalk();

    final baseTime = DateTime.now();
    notifier.ingestPointForTesting(
      WalkPoint(
        latitude: 37.7694,
        longitude: -122.4862,
        accuracyMeters: 8.0,
        timestamp: baseTime,
      ),
    );
    // Noisy point (> 30 m) MUST be dropped
    notifier.ingestPointForTesting(
      WalkPoint(
        latitude: 37.7750,
        longitude: -122.4950,
        accuracyMeters: 38.5,
        timestamp: baseTime.add(const Duration(seconds: 2)),
      ),
    );
    // Boundary point (exactly 30.0 m) is accepted
    notifier.ingestPointForTesting(
      WalkPoint(
        latitude: 37.7704,
        longitude: -122.4862,
        accuracyMeters: 30.0,
        timestamp: baseTime.add(const Duration(seconds: 4)),
      ),
    );

    final state = container.read(walkRecorderProvider);
    expect(state.droppedPointsCount, 1);
    expect(state.points.length, greaterThanOrEqualTo(2));
    expect(
      state.points.every((p) => p.accuracyMeters <= kMaxWalkAccuracyMeters),
      isTrue,
    );
    expect(state.distanceMeters, greaterThan(80));
    expect(state.distanceMeters, lessThan(200));

    notifier.discardWalk();
  });

  testWidgets(
    'Start Walk -> Simulator recording -> Pause -> Stop confirm -> Summary -> Post to feed',
    (tester) async {
      setPhoneViewport(tester);
      await tester.pumpWidget(buildApp(AppRoutes.startWalk));
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Start a Walk'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);

      // Enable simulator programmatically via controller for headless test
      final element = tester.element(find.byType(StrideStreakApp));
      ProviderScope.containerOf(element)
          .read(walkRecorderProvider.notifier)
          .setUseSimulator(true);
      await pumpFor(tester, const Duration(milliseconds: 250));

      // Start walk -> opens full-screen recording map
      await tester.tap(find.text('START'));
      await pumpFor(tester, const Duration(milliseconds: 1100));

      expect(find.text('RECORDING'), findsOneWidget);
      expect(find.text('DISTANCE'), findsOneWidget);
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('PACE'), findsOneWidget);

      // Pause state shows banner and flips button to Resume
      await tester.tap(find.text('PAUSE'));
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(find.text('PAUSED'), findsOneWidget);
      expect(find.text('Walk paused — tap Resume to continue'), findsOneWidget);
      expect(find.text('RESUME'), findsOneWidget);

      // Stop shows confirmation dialog
      await tester.tap(find.text('STOP'));
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(find.text('End this walk?'), findsOneWidget);

      // Confirm Finish -> Summary screen with animated route & 5 stats
      await tester.tap(find.text('FINISH'));
      await pumpFor(tester, const Duration(milliseconds: 900));

      expect(find.text('Walk Summary'), findsOneWidget);
      expect(find.text('Distance'), findsOneWidget);
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('Pace'), findsOneWidget);
      expect(find.text('Steps'), findsOneWidget);
      expect(find.text('Calories'), findsOneWidget);
      expect(find.text('POST TO FEED'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);

      // Post to feed navigates to Feed tab with the newly posted walk
      await tester.ensureVisible(find.text('POST TO FEED'));
      await tester.tap(find.text('POST TO FEED'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('Following'), findsOneWidget);
    },
  );

  testWidgets(
    'Location permission explainer requests real permission & Walk History shows route thumbnails',
    (tester) async {
      setPhoneViewport(tester);
      final fakeService = _FakeWalkLocationService(
        initialStatus: WalkPermissionStatus.denied,
        requestResult: WalkPermissionStatus.granted,
      );

      await tester.pumpWidget(
        buildApp(AppRoutes.walkPermission, service: fakeService),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      expect(find.text('Map every walk accurately'), findsOneWidget);
      expect(find.text('ALLOW LOCATION ACCESS'), findsOneWidget);

      await tester.tap(find.text('ALLOW LOCATION ACCESS'));
      await pumpFor(tester, const Duration(milliseconds: 300));
      expect(fakeService.requestCalls, 1);

      // Walk History list displays seeded walks with MiniRouteThumbnail
      await tester.pumpWidget(buildApp(AppRoutes.walkHistory));
      await pumpFor(tester, const Duration(milliseconds: 600));

      expect(find.text('Walk History'), findsOneWidget);
      expect(find.text('Botanical Meadow Loop'), findsOneWidget);
      expect(find.byType(MiniRouteThumbnail), findsWidgets);

      // Tapping a walk opens its replay detail screen
      await tester.tap(find.text('Botanical Meadow Loop'));
      await pumpFor(tester, const Duration(milliseconds: 600));
      expect(find.text('Walk Detail'), findsOneWidget);
      expect(find.text('Replay'), findsOneWidget);
    },
  );
}
