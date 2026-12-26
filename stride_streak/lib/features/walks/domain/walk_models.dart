import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Maximum GPS horizontal accuracy accepted when recording a walk.
/// Points with accuracy worse than 30 m are dropped to keep the polyline clean.
const double kMaxWalkAccuracyMeters = 30.0;

/// Default map center used before a GPS fix is acquired (Golden Gate Park, SF).
const LatLng kDefaultWalkCenter = LatLng(37.7694, -122.4862);

/// Returns true when a GPS reading's accuracy is within the accepted 30 m limit.
bool isWalkAccuracyAcceptable(double accuracyMeters) {
  return accuracyMeters.isFinite &&
      accuracyMeters >= 0 &&
      accuracyMeters <= kMaxWalkAccuracyMeters;
}

/// Lifecycle state of an active walk recording.
enum WalkStatus { idle, recording, paused, completed }

/// Simplified location permission state for UI presentation.
enum WalkPermissionStatus {
  unknown,
  denied,
  deniedForever,
  serviceDisabled,
  granted,
}

@immutable
class WalkPoint {
  const WalkPoint({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime timestamp;

  LatLng get latLng => LatLng(latitude, longitude);
}

@immutable
class WalkSession {
  const WalkSession({
    required this.id,
    required this.title,
    required this.startedAt,
    required this.endedAt,
    required this.duration,
    required this.distanceMeters,
    required this.steps,
    required this.calories,
    required this.points,
    this.isSimulated = false,
    this.droppedPointsCount = 0,
  });

  final String id;
  final String title;
  final DateTime startedAt;
  final DateTime endedAt;
  final Duration duration;
  final double distanceMeters;
  final int steps;
  final int calories;
  final List<WalkPoint> points;
  final bool isSimulated;
  final int droppedPointsCount;

  double get distanceKm => distanceMeters / 1000.0;

  double? get paceMinutesPerKm =>
      computePaceMinutesPerKm(distanceMeters, duration);

  String get formattedDuration => formatWalkDuration(duration);

  String get formattedPace => formatWalkPace(distanceMeters, duration);

  List<LatLng> get latLngPoints => points.map((p) => p.latLng).toList();

  WalkSession copyWith({
    String? id,
    String? title,
    DateTime? startedAt,
    DateTime? endedAt,
    Duration? duration,
    double? distanceMeters,
    int? steps,
    int? calories,
    List<WalkPoint>? points,
    bool? isSimulated,
    int? droppedPointsCount,
  }) {
    return WalkSession(
      id: id ?? this.id,
      title: title ?? this.title,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      duration: duration ?? this.duration,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      steps: steps ?? this.steps,
      calories: calories ?? this.calories,
      points: points ?? this.points,
      isSimulated: isSimulated ?? this.isSimulated,
      droppedPointsCount: droppedPointsCount ?? this.droppedPointsCount,
    );
  }
}

/// Formats a walk duration as `MM:SS` or `H:MM:SS`.
String formatWalkDuration(Duration duration) {
  final totalSeconds = duration.inSeconds.clamp(0, 86400 * 7);
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}

/// Computes walking pace in minutes per kilometer, or null when distance is tiny.
double? computePaceMinutesPerKm(double distanceMeters, Duration duration) {
  if (distanceMeters < 20 || duration.inSeconds <= 0) return null;
  final km = distanceMeters / 1000.0;
  final minutes = duration.inSeconds / 60.0;
  return (minutes / km).clamp(1.0, 59.99);
}

/// Formats walking pace as `10'24"` (min/km) or `--'--"` before enough distance.
String formatWalkPace(double distanceMeters, Duration duration) {
  final pace = computePaceMinutesPerKm(distanceMeters, duration);
  if (pace == null) return "--'--\"";
  final wholeMinutes = pace.floor();
  final remainingSeconds = ((pace - wholeMinutes) * 60).round().clamp(0, 59);
  return "$wholeMinutes'${remainingSeconds.toString().padLeft(2, '0')}\"";
}

/// Estimates walking steps from GPS distance (~1,312 steps per km).
int estimateWalkSteps(double distanceMeters) {
  return (distanceMeters * 1.312).round();
}

/// Estimates walking calories burned from GPS distance (~62 kcal per km).
int estimateWalkCalories(double distanceMeters) {
  return (distanceMeters * 0.062).round();
}

/// Returns a friendly default walk title based on time of day.
String defaultWalkTitleForTime(DateTime time) {
  final hour = time.hour;
  if (hour < 11) return 'Morning Stride';
  if (hour < 15) return 'Midday Loop';
  if (hour < 19) return 'Afternoon Walk';
  return 'Evening Wind-Down';
}
