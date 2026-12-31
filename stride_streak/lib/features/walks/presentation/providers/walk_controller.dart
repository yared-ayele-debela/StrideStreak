import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/result.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../feed/domain/feed_models.dart';
import '../../../feed/presentation/providers/feed_controller.dart';
import '../../data/walk_location_service.dart';
import '../../data/walks_repository.dart';
import '../../domain/walk_models.dart';

/// Location service provider (overridable in tests).
final walkLocationServiceProvider = Provider<WalkLocationService>(
  (ref) => GeolocatorWalkLocationService(),
);

/// Optional factory for a custom [TileProvider] on [FlutterMap]. Defaults to
/// `null` (which uses `flutter_map`'s standard network OSM tile provider) and
/// can be overridden in widget tests to avoid live HTTP requests.
final walkMapTileProviderFactoryProvider = Provider<TileProvider Function()?>(
  (ref) => null,
);

/// Stores completed past walks (loads from `GET /walks` when authenticated,
/// falls back to mock routes in offline/mock mode).
class WalkHistoryController extends Notifier<List<WalkSession>> {
  bool get _useLiveApi {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    return !config.useMocks && user != null;
  }

  @override
  List<WalkSession> build() {
    final config = ref.watch(appConfigProvider);
    final user = ref.watch(authControllerProvider).value?.user;
    if (!config.useMocks && user != null) {
      unawaited(_hydrateFromServer());
      return const <WalkSession>[];
    }
    return seedMockWalkHistory();
  }

  Future<void> _hydrateFromServer() async {
    final res = await ref.read(walksRepositoryProvider).getWalks();
    if (!ref.mounted) return;
    if (res case Success(data: final page)) {
      final mapped = page.items.map(_mapApiWalk).toList(growable: false);
      state = mapped;
    }
  }

  static WalkSession _mapApiWalk(ApiWalk w) {
    final points = w.routePoints.asMap().entries.map((e) {
      final pt = e.value;
      return WalkPoint(
        latitude: (pt['lat'] as num?)?.toDouble() ?? kDefaultWalkCenter.latitude,
        longitude:
            (pt['lng'] as num?)?.toDouble() ?? kDefaultWalkCenter.longitude,
        accuracyMeters: (pt['acc'] as num?)?.toDouble() ?? 8.0,
        timestamp: w.startedAt.toLocal().add(Duration(seconds: e.key * 5)),
      );
    }).toList(growable: false);

    return WalkSession(
      id: w.id.toString(),
      title: w.title ?? defaultWalkTitleForTime(w.startedAt.toLocal()),
      startedAt: w.startedAt.toLocal(),
      endedAt: w.endedAt.toLocal(),
      duration: Duration(seconds: w.durationSeconds),
      distanceMeters: w.distanceM.toDouble(),
      steps: w.steps,
      calories: w.calories,
      points: points,
    );
  }

  void addWalk(WalkSession session) {
    state = [session, ...state];
  }

  void replaceWalkId(String oldId, String newId) {
    state = state
        .map((w) => w.id == oldId ? w.copyWith(id: newId) : w)
        .toList();
  }

  void deleteWalk(String id) {
    state = state.where((w) => w.id != id).toList();
    final numericId = int.tryParse(id);
    if (_useLiveApi && numericId != null) {
      unawaited(ref.read(walksRepositoryProvider).deleteWalk(numericId));
    }
  }

  WalkSession? findById(String id) {
    for (final session in state) {
      if (session.id == id) return session;
    }
    return null;
  }
}

final walkHistoryProvider =
    NotifierProvider<WalkHistoryController, List<WalkSession>>(
      WalkHistoryController.new,
    );

@immutable
class WalkRecorderState {
  const WalkRecorderState({
    this.status = WalkStatus.idle,
    this.points = const [],
    this.droppedPointsCount = 0,
    this.lastAccuracyMeters,
    this.elapsed = Duration.zero,
    this.distanceMeters = 0,
    this.useSimulator = false,
    this.currentLocation = kDefaultWalkCenter,
    this.permissionStatus = WalkPermissionStatus.unknown,
    this.isCheckingPermission = false,
    this.startedAt,
    this.completedSession,
    this.errorMessage,
  });

  final WalkStatus status;
  final List<WalkPoint> points;
  final int droppedPointsCount;
  final double? lastAccuracyMeters;
  final Duration elapsed;
  final double distanceMeters;
  final bool useSimulator;
  final LatLng currentLocation;
  final WalkPermissionStatus permissionStatus;
  final bool isCheckingPermission;
  final DateTime? startedAt;
  final WalkSession? completedSession;
  final String? errorMessage;

  bool get isRecording => status == WalkStatus.recording;
  bool get isPaused => status == WalkStatus.paused;
  bool get isActive =>
      status == WalkStatus.recording || status == WalkStatus.paused;

  double get distanceKm => distanceMeters / 1000.0;
  String get formattedDuration => formatWalkDuration(elapsed);
  String get formattedPace => formatWalkPace(distanceMeters, elapsed);
  int get estimatedSteps => estimateWalkSteps(distanceMeters);
  int get estimatedCalories => estimateWalkCalories(distanceMeters);

  List<LatLng> get latLngPoints => points.map((p) => p.latLng).toList();

  WalkRecorderState copyWith({
    WalkStatus? status,
    List<WalkPoint>? points,
    int? droppedPointsCount,
    double? lastAccuracyMeters,
    bool clearLastAccuracy = false,
    Duration? elapsed,
    double? distanceMeters,
    bool? useSimulator,
    LatLng? currentLocation,
    WalkPermissionStatus? permissionStatus,
    bool? isCheckingPermission,
    DateTime? startedAt,
    bool clearStartedAt = false,
    WalkSession? completedSession,
    bool clearCompletedSession = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WalkRecorderState(
      status: status ?? this.status,
      points: points ?? this.points,
      droppedPointsCount: droppedPointsCount ?? this.droppedPointsCount,
      lastAccuracyMeters: clearLastAccuracy
          ? null
          : (lastAccuracyMeters ?? this.lastAccuracyMeters),
      elapsed: elapsed ?? this.elapsed,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      useSimulator: useSimulator ?? this.useSimulator,
      currentLocation: currentLocation ?? this.currentLocation,
      permissionStatus: permissionStatus ?? this.permissionStatus,
      isCheckingPermission: isCheckingPermission ?? this.isCheckingPermission,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      completedSession: clearCompletedSession
          ? null
          : (completedSession ?? this.completedSession),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class WalkRecorderController extends Notifier<WalkRecorderState> {
  static const Distance _distanceCalc = Distance();

  StreamSubscription<WalkPoint>? _positionSub;
  Timer? _elapsedTimer;
  int _sessionCounter = 0;

  @override
  WalkRecorderState build() {
    ref.onDispose(_stopTrackingStreams);
    return const WalkRecorderState();
  }

  /// Checks current location permission and refreshes the map preview center
  /// if permission is already granted.
  Future<WalkPermissionStatus> refreshPermissionAndLocation() async {
    state = state.copyWith(isCheckingPermission: true, clearError: true);
    final service = ref.read(walkLocationServiceProvider);
    final status = await service.checkPermissionStatus();
    var center = state.currentLocation;

    if (status == WalkPermissionStatus.granted) {
      final fix = await service.getCurrentPoint();
      if (fix != null && isWalkAccuracyAcceptable(fix.accuracyMeters)) {
        center = fix.latLng;
      }
    }

    state = state.copyWith(
      permissionStatus: status,
      currentLocation: center,
      isCheckingPermission: false,
    );
    return status;
  }

  /// Triggers the real OS location permission dialog via `geolocator`.
  Future<WalkPermissionStatus> requestLocationPermission() async {
    state = state.copyWith(isCheckingPermission: true, clearError: true);
    final service = ref.read(walkLocationServiceProvider);
    final status = await service.requestPermission();
    var center = state.currentLocation;

    if (status == WalkPermissionStatus.granted) {
      final fix = await service.getCurrentPoint();
      if (fix != null) {
        center = fix.latLng;
      }
    }

    state = state.copyWith(
      permissionStatus: status,
      currentLocation: center,
      isCheckingPermission: false,
    );
    return status;
  }

  Future<bool> openAppSettings() =>
      ref.read(walkLocationServiceProvider).openAppSettings();

  Future<bool> openLocationSettings() =>
      ref.read(walkLocationServiceProvider).openLocationSettings();

  /// Toggles between real `geolocator` GPS and the desk fake route simulator.
  /// If a walk is already active, seamlessly switches the live stream source.
  void setUseSimulator(bool enabled) {
    if (state.useSimulator == enabled) return;
    state = state.copyWith(useSimulator: enabled, clearError: true);
    if (state.isActive) {
      _subscribeToPositionStream();
    }
  }

  /// Starts a fresh walk recording using either real GPS or the desk simulator.
  Future<void> startWalk() async {
    _stopTrackingStreams();
    final now = DateTime.now();

    state = state.copyWith(
      status: WalkStatus.recording,
      points: const [],
      droppedPointsCount: 0,
      clearLastAccuracy: true,
      elapsed: Duration.zero,
      distanceMeters: 0,
      startedAt: now,
      clearCompletedSession: true,
      clearError: true,
    );

    // Seed an initial point quickly so the map immediately centers nicely.
    if (state.useSimulator) {
      _handleIncomingPoint(
        WalkPoint(
          latitude: state.currentLocation.latitude,
          longitude: state.currentLocation.longitude,
          accuracyMeters: 6.2,
          timestamp: now,
        ),
      );
    } else {
      final initial = await ref
          .read(walkLocationServiceProvider)
          .getCurrentPoint();
      if (initial != null && state.isRecording) {
        _handleIncomingPoint(initial);
      }
    }

    _startElapsedTimer();
    _subscribeToPositionStream();
  }

  void pauseWalk() {
    if (!state.isRecording) return;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    state = state.copyWith(status: WalkStatus.paused);
  }

  void resumeWalk() {
    if (!state.isPaused) return;
    state = state.copyWith(status: WalkStatus.recording);
    _startElapsedTimer();
  }

  /// Stops recording and finalizes a [WalkSession] for the Summary screen.
  WalkSession finishWalk() {
    _stopTrackingStreams();
    final now = DateTime.now();
    final started = state.startedAt ?? now.subtract(state.elapsed);
    final duration = state.elapsed.inSeconds > 0
        ? state.elapsed
        : const Duration(seconds: 1);

    final points = state.points.isNotEmpty
        ? state.points
        : [
            WalkPoint(
              latitude: state.currentLocation.latitude,
              longitude: state.currentLocation.longitude,
              accuracyMeters: 8.0,
              timestamp: started,
            ),
          ];

    final session = WalkSession(
      id: 'walk_${++_sessionCounter}_${now.millisecondsSinceEpoch}',
      title: defaultWalkTitleForTime(started),
      startedAt: started,
      endedAt: now,
      duration: duration,
      distanceMeters: state.distanceMeters,
      steps: estimateWalkSteps(state.distanceMeters),
      calories: estimateWalkCalories(state.distanceMeters),
      points: points,
      isSimulated: state.useSimulator,
      droppedPointsCount: state.droppedPointsCount,
    );

    state = state.copyWith(
      status: WalkStatus.completed,
      completedSession: session,
    );
    return session;
  }

  /// Discards the completed (or active) walk without saving it to history.
  void discardWalk() {
    _stopTrackingStreams();
    state = state.copyWith(
      status: WalkStatus.idle,
      points: const [],
      droppedPointsCount: 0,
      clearLastAccuracy: true,
      elapsed: Duration.zero,
      distanceMeters: 0,
      clearStartedAt: true,
      clearCompletedSession: true,
      clearError: true,
    );
  }

  /// Saves the completed walk locally, uploads it to the API, and optionally
  /// posts it to the Feed.
  Future<WalkSession?> saveCompletedWalk({
    required bool postToFeed,
    String? customTitle,
    PostVisibility visibility = PostVisibility.public,
  }) async {
    final completed = state.completedSession;
    if (completed == null) return null;

    final trimmedTitle = customTitle?.trim() ?? '';
    final finalized = trimmedTitle.isEmpty
        ? completed
        : completed.copyWith(title: trimmedTitle);

    ref.read(walkHistoryProvider.notifier).addWalk(finalized);

    final route = finalized.points
        .map(
          (point) => <String, dynamic>{
            'lat': point.latitude,
            'lng': point.longitude,
            't':
                point.timestamp
                    .difference(finalized.startedAt)
                    .inMilliseconds
                    .toDouble() /
                1000,
            'acc': point.accuracyMeters,
          },
        )
        .toList(growable: false);

    final uploadRes = await ref
        .read(walksRepositoryProvider)
        .uploadOrQueueWalk(
          localId: finalized.id,
          payload: <String, dynamic>{
            'started_at': finalized.startedAt.toUtc().toIso8601String(),
            'ended_at': finalized.endedAt.toUtc().toIso8601String(),
            'distance_m': finalized.distanceMeters.round(),
            'duration_s': finalized.duration.inSeconds,
            'steps': finalized.steps,
            'calories': finalized.calories,
            'route': route,
          },
        );

    int? serverWalkId;
    if (uploadRes case Success(data: final uploaded) when uploaded.id > 0) {
      serverWalkId = uploaded.id;
      ref
          .read(walkHistoryProvider.notifier)
          .replaceWalkId(finalized.id, uploaded.id.toString());
    }

    if (postToFeed) {
      final caption =
          'Logged ${finalized.distanceKm.toStringAsFixed(2)} km in ${finalized.formattedDuration} (${finalized.formattedPace} /km)!';
      final useLiveApi =
          !ref.read(appConfigProvider).useMocks &&
          ref.read(authControllerProvider).value?.user != null;
      if (useLiveApi && serverWalkId != null) {
        await ref.read(walksRepositoryProvider).postWalkToFeed(
              serverWalkId,
              caption: caption,
              visibility: visibility == PostVisibility.public
                  ? 'public'
                  : 'followers',
            );
      }
      ref
          .read(feedControllerProvider.notifier)
          .createWalkPost(
            routeName: finalized.title,
            distanceKm: finalized.distanceKm,
            durationMinutes: finalized.duration.inMinutes.clamp(1, 999),
            steps: finalized.steps,
            caption: caption,
            visibility: visibility,
          );
    }

    discardWalk();
    return finalized;
  }

  /// Exposed for deterministic unit/widget testing of GPS accuracy filtering.
  void ingestPointForTesting(WalkPoint point) => _handleIncomingPoint(point);

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!state.isRecording) return;
      state = state.copyWith(
        elapsed: state.elapsed + const Duration(seconds: 1),
      );
    });
  }

  void _subscribeToPositionStream() {
    _positionSub?.cancel();
    final service = ref.read(walkLocationServiceProvider);
    final stream = state.useSimulator
        ? service.watchSimulatedPositions(origin: state.currentLocation)
        : service.watchRealPositions();

    _positionSub = stream.listen(
      _handleIncomingPoint,
      onError: (Object error) {
        state = state.copyWith(
          errorMessage:
              'GPS signal interrupted. Switch to Desk Simulator or move outdoors.',
        );
      },
    );
  }

  void _handleIncomingPoint(WalkPoint point) {
    if (!state.isRecording) return;

    // Enforce the 30 m GPS accuracy threshold.
    if (!isWalkAccuracyAcceptable(point.accuracyMeters)) {
      state = state.copyWith(
        droppedPointsCount: state.droppedPointsCount + 1,
        lastAccuracyMeters: point.accuracyMeters,
      );
      return;
    }

    final existing = state.points;
    var addedDistance = 0.0;
    if (existing.isNotEmpty) {
      final previous = existing.last;
      final segment = _distanceCalc.as(
        LengthUnit.Meter,
        previous.latLng,
        point.latLng,
      );
      // Ignore tiny GPS jitter (< 1.5 m) while keeping real steps.
      if (segment < 1.5 && existing.length > 1) {
        state = state.copyWith(
          lastAccuracyMeters: point.accuracyMeters,
          currentLocation: point.latLng,
        );
        return;
      }
      addedDistance = segment;
    }

    state = state.copyWith(
      points: [...existing, point],
      distanceMeters: state.distanceMeters + addedDistance,
      lastAccuracyMeters: point.accuracyMeters,
      currentLocation: point.latLng,
      clearError: true,
    );
  }

  void _stopTrackingStreams() {
    _positionSub?.cancel();
    _positionSub = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }
}

final walkRecorderProvider =
    NotifierProvider<WalkRecorderController, WalkRecorderState>(
      WalkRecorderController.new,
    );
