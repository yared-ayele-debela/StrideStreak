import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../domain/walk_models.dart';

/// Abstraction over GPS hardware + desk simulator so walk recording is cleanly
/// testable and works both outdoors and at a desk.
abstract class WalkLocationService {
  Future<WalkPermissionStatus> checkPermissionStatus();

  Future<WalkPermissionStatus> requestPermission();

  Future<bool> openAppSettings();

  Future<bool> openLocationSettings();

  Future<WalkPoint?> getCurrentPoint();

  Stream<WalkPoint> watchRealPositions();

  Stream<WalkPoint> watchSimulatedPositions({
    Duration tickInterval = const Duration(milliseconds: 900),
    LatLng origin = kDefaultWalkCenter,
  });
}

class GeolocatorWalkLocationService implements WalkLocationService {
  GeolocatorWalkLocationService();

  @override
  Future<WalkPermissionStatus> checkPermissionStatus() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return WalkPermissionStatus.serviceDisabled;
      final permission = await Geolocator.checkPermission();
      return _mapPermission(permission);
    } on MissingPluginException {
      return WalkPermissionStatus.denied;
    } on PlatformException {
      return WalkPermissionStatus.denied;
    } catch (_) {
      return WalkPermissionStatus.denied;
    }
  }

  @override
  Future<WalkPermissionStatus> requestPermission() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return WalkPermissionStatus.serviceDisabled;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _mapPermission(permission);
    } on MissingPluginException {
      return WalkPermissionStatus.denied;
    } on PlatformException {
      return WalkPermissionStatus.denied;
    } catch (_) {
      return WalkPermissionStatus.denied;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<WalkPoint?> getCurrentPoint() async {
    try {
      final status = await checkPermissionStatus();
      if (status != WalkPermissionStatus.granted) return null;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return WalkPoint(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        timestamp: position.timestamp,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<WalkPoint> watchRealPositions() {
    try {
      final LocationSettings settings;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
          intervalDuration: const Duration(seconds: 2),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'StrideStreak Walk Active',
            notificationText: 'Recording your walk route in the foreground.',
            enableWakeLock: true,
          ),
        );
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        settings = AppleSettings(
          accuracy: LocationAccuracy.best,
          activityType: ActivityType.fitness,
          distanceFilter: 5,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
        );
      } else {
        settings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        );
      }

      return Geolocator.getPositionStream(locationSettings: settings).map(
        (position) => WalkPoint(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracyMeters: position.accuracy,
          timestamp: position.timestamp,
        ),
      );
    } catch (_) {
      return const Stream<WalkPoint>.empty();
    }
  }

  @override
  Stream<WalkPoint> watchSimulatedPositions({
    Duration tickInterval = const Duration(milliseconds: 900),
    LatLng origin = kDefaultWalkCenter,
  }) {
    final loop = _buildScenicLoop(origin);
    var stepIndex = 0;

    return Stream<WalkPoint>.periodic(tickInterval, (_) {
      final current = loop[stepIndex % loop.length];
      stepIndex++;

      // Inject an occasional poor-accuracy reading (>30 m) so the accuracy
      // drop filter is visibly exercised during desk testing.
      final isAccuracySpike = stepIndex > 3 && stepIndex % 7 == 0;
      final accuracy = isAccuracySpike
          ? 44.5
          : 5.5 + (stepIndex % 5) * 1.4;

      return WalkPoint(
        latitude: current.latitude + (isAccuracySpike ? 0.0008 : 0.0),
        longitude: current.longitude - (isAccuracySpike ? 0.0007 : 0.0),
        accuracyMeters: accuracy,
        timestamp: DateTime.now(),
      );
    });
  }

  WalkPermissionStatus _mapPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return WalkPermissionStatus.granted;
      case LocationPermission.deniedForever:
        return WalkPermissionStatus.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return WalkPermissionStatus.denied;
    }
  }

  static List<LatLng> _buildScenicLoop(LatLng origin) {
    // ~1.4 km organic loop around the origin (~28 m between successive points).
    const count = 48;
    const latRadius = 0.0021;
    const lngRadius = 0.0028;

    return List<LatLng>.generate(count, (i) {
      final theta = (i / count) * math.pi * 2;
      final wobble = 1.0 + 0.14 * math.sin(theta * 3);
      final lat = origin.latitude + math.sin(theta) * latRadius * wobble;
      final lng = origin.longitude + (math.cos(theta) - 1) * lngRadius * wobble;
      return LatLng(lat, lng);
    });
  }
}

/// Seeded walk history sessions with realistic multi-point routes so the
/// Walk History list and Summary replay work immediately.
List<WalkSession> seedMockWalkHistory() {
  final now = DateTime.now();

  List<WalkPoint> makeRoute(
    List<LatLng> coords,
    DateTime start,
    Duration total,
  ) {
    final stepSec = total.inSeconds ~/ math.max(1, coords.length - 1);
    return List<WalkPoint>.generate(coords.length, (i) {
      return WalkPoint(
        latitude: coords[i].latitude,
        longitude: coords[i].longitude,
        accuracyMeters: 6.0 + (i % 4) * 1.5,
        timestamp: start.add(Duration(seconds: i * stepSec)),
      );
    });
  }

  final parkLoopStart = now.subtract(const Duration(hours: 5));
  const parkLoopDuration = Duration(minutes: 34, seconds: 18);
  final parkLoopPoints = makeRoute(
    const [
      LatLng(37.7694, -122.4862),
      LatLng(37.7706, -122.4851),
      LatLng(37.7717, -122.4834),
      LatLng(37.7722, -122.4809),
      LatLng(37.7714, -122.4785),
      LatLng(37.7698, -122.4778),
      LatLng(37.7684, -122.4796),
      LatLng(37.7679, -122.4824),
      LatLng(37.7685, -122.4849),
      LatLng(37.7694, -122.4862),
    ],
    parkLoopStart,
    parkLoopDuration,
  );

  final waterfrontStart = now.subtract(const Duration(days: 1, hours: 3));
  const waterfrontDuration = Duration(minutes: 48, seconds: 42);
  final waterfrontPoints = makeRoute(
    const [
      LatLng(37.8065, -122.4230),
      LatLng(37.8069, -122.4268),
      LatLng(37.8066, -122.4315),
      LatLng(37.8058, -122.4368),
      LatLng(37.8052, -122.4419),
      LatLng(37.8048, -122.4472),
      LatLng(37.8056, -122.4518),
      LatLng(37.8049, -122.4464),
      LatLng(37.8055, -122.4408),
      LatLng(37.8062, -122.4332),
      LatLng(37.8065, -122.4258),
    ],
    waterfrontStart,
    waterfrontDuration,
  );

  final ridgeStart = now.subtract(const Duration(days: 3, hours: 2));
  const ridgeDuration = Duration(minutes: 26, seconds: 10);
  final ridgePoints = makeRoute(
    const [
      LatLng(37.7598, -122.4472),
      LatLng(37.7610, -122.4455),
      LatLng(37.7626, -122.4446),
      LatLng(37.7634, -122.4424),
      LatLng(37.7621, -122.4402),
      LatLng(37.7604, -122.4415),
      LatLng(37.7595, -122.4443),
      LatLng(37.7598, -122.4472),
    ],
    ridgeStart,
    ridgeDuration,
  );

  final sunriseStart = now.subtract(const Duration(days: 5, hours: 4));
  const sunriseDuration = Duration(minutes: 19, seconds: 55);
  final sunrisePoints = makeRoute(
    const [
      LatLng(37.7749, -122.4394),
      LatLng(37.7758, -122.4372),
      LatLng(37.7764, -122.4348),
      LatLng(37.7755, -122.4328),
      LatLng(37.7742, -122.4342),
      LatLng(37.7745, -122.4371),
    ],
    sunriseStart,
    sunriseDuration,
  );

  return [
    WalkSession(
      id: 'walk_hist_1',
      title: 'Botanical Meadow Loop',
      startedAt: parkLoopStart,
      endedAt: parkLoopStart.add(parkLoopDuration),
      duration: parkLoopDuration,
      distanceMeters: 3180,
      steps: 4172,
      calories: 197,
      points: parkLoopPoints,
    ),
    WalkSession(
      id: 'walk_hist_2',
      title: 'Marina Waterfront Out & Back',
      startedAt: waterfrontStart,
      endedAt: waterfrontStart.add(waterfrontDuration),
      duration: waterfrontDuration,
      distanceMeters: 4650,
      steps: 6101,
      calories: 288,
      points: waterfrontPoints,
    ),
    WalkSession(
      id: 'walk_hist_3',
      title: 'Twin Peaks Ridge Stroll',
      startedAt: ridgeStart,
      endedAt: ridgeStart.add(ridgeDuration),
      duration: ridgeDuration,
      distanceMeters: 2420,
      steps: 3175,
      calories: 150,
      points: ridgePoints,
    ),
    WalkSession(
      id: 'walk_hist_4',
      title: 'Sunrise Espresso Walk',
      startedAt: sunriseStart,
      endedAt: sunriseStart.add(sunriseDuration),
      duration: sunriseDuration,
      distanceMeters: 1840,
      steps: 2414,
      calories: 114,
      points: sunrisePoints,
    ),
  ];
}
