import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/db/user_database_models.dart';
import 'timezone_day_calculator.dart';

/// Platform availability of step/health services.
enum HealthAvailability {
  available,
  healthConnectNotInstalled,
  healthConnectUpdateRequired,
  noStepSensor,
  unsupportedPlatform,
}

/// Outcome of requesting step/health permissions.
enum HealthPermissionOutcome {
  granted,
  denied,
  permanentlyDenied,
  healthConnectNotInstalled,
  healthConnectUpdateRequired,
  noStepSensor,
}

/// Aggregated reading for a single local day in the user's profile timezone.
@immutable
class DailyHealthReading {
  const DailyHealthReading({
    required this.date,
    required this.totalSteps,
    this.distanceM,
    this.calories,
    this.activeMinutes,
    required this.source,
    this.isManual = false,
    this.hourly = const <HourlyStepBucket>[],
  });

  final String date;
  final int totalSteps;
  final int? distanceM;
  final int? calories;
  final int? activeMinutes;
  final String source;
  final bool isManual;
  final List<HourlyStepBucket> hourly;
}

/// Abstraction over Health Connect (Android) and HealthKit (iOS) so step sync
/// can be tested deterministically with fakes.
abstract interface class HealthReader {
  Future<HealthAvailability> checkAvailability();

  Future<HealthPermissionOutcome> requestPermissions();

  Future<bool> hasPermissions();

  Future<void> installOrUpdateHealthConnect();

  Future<bool> openDeviceSettings();

  Future<String> getDeviceTimezone();

  /// Reads steps, per-hour buckets, distance, active energy, active minutes,
  /// data source, and manual-entry metadata for [localDate] (`yyyy-MM-dd`)
  /// using [profileTimezone] day boundaries.
  Future<DailyHealthReading> readDay(
    String localDate, {
    required String profileTimezone,
  });

  /// Reads the last [days] (clamped 1..7) ending on profile today at [nowUtc].
  Future<List<DailyHealthReading>> readLastDays({
    required DateTime nowUtc,
    required String profileTimezone,
    int days = 7,
  });
}

/// Production [HealthReader] backed by `health` (Health Connect / HealthKit),
/// `permission_handler`, and `flutter_timezone`.
class PlatformHealthReader implements HealthReader {
  PlatformHealthReader({Health? health}) : _health = health ?? Health();

  final Health _health;
  bool _configured = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  String get _defaultSource {
    if (_isIOS) return 'healthkit';
    if (_isAndroid) return 'health_connect';
    return 'pedometer';
  }

  List<HealthDataType> get _readTypes {
    if (_isIOS) {
      return const <HealthDataType>[
        HealthDataType.STEPS,
        HealthDataType.DISTANCE_WALKING_RUNNING,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.EXERCISE_TIME,
      ];
    }
    return const <HealthDataType>[
      HealthDataType.STEPS,
      HealthDataType.DISTANCE_DELTA,
      HealthDataType.ACTIVE_ENERGY_BURNED,
    ];
  }

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthAvailability> checkAvailability() async {
    if (kIsWeb || (!_isAndroid && !_isIOS)) {
      return HealthAvailability.unsupportedPlatform;
    }

    try {
      await _ensureConfigured();
      if (_isAndroid) {
        final sdkStatus = await _health.getHealthConnectSdkStatus();
        switch (sdkStatus) {
          case HealthConnectSdkStatus.sdkAvailable:
            return HealthAvailability.available;
          case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
            return HealthAvailability.healthConnectUpdateRequired;
          case HealthConnectSdkStatus.sdkUnavailable:
          case null:
            return HealthAvailability.healthConnectNotInstalled;
        }
      }
      return HealthAvailability.available;
    } catch (e) {
      debugPrint('HealthReader.checkAvailability error: $e');
      return HealthAvailability.noStepSensor;
    }
  }

  @override
  Future<HealthPermissionOutcome> requestPermissions() async {
    final availability = await checkAvailability();
    switch (availability) {
      case HealthAvailability.healthConnectNotInstalled:
        return HealthPermissionOutcome.healthConnectNotInstalled;
      case HealthAvailability.healthConnectUpdateRequired:
        return HealthPermissionOutcome.healthConnectUpdateRequired;
      case HealthAvailability.noStepSensor:
      case HealthAvailability.unsupportedPlatform:
        return HealthPermissionOutcome.noStepSensor;
      case HealthAvailability.available:
        break;
    }

    try {
      if (_isAndroid) {
        final activityStatus = await Permission.activityRecognition.request();
        if (activityStatus.isPermanentlyDenied) {
          return HealthPermissionOutcome.permanentlyDenied;
        }
        if (!activityStatus.isGranted) {
          return HealthPermissionOutcome.denied;
        }
      }

      final types = _readTypes;
      final permissions = List<HealthDataAccess>.filled(
        types.length,
        HealthDataAccess.READ,
      );
      final granted = await _health.requestAuthorization(
        types,
        permissions: permissions,
      );

      if (_isAndroid && granted) {
        // Best-effort request for Health Connect background read permission.
        try {
          await _health.requestHealthDataInBackgroundAuthorization();
        } catch (_) {}
      }

      return granted
          ? HealthPermissionOutcome.granted
          : HealthPermissionOutcome.denied;
    } catch (e) {
      debugPrint('HealthReader.requestPermissions error: $e');
      return HealthPermissionOutcome.denied;
    }
  }

  @override
  Future<bool> hasPermissions() async {
    final availability = await checkAvailability();
    if (availability != HealthAvailability.available) return false;

    try {
      if (_isAndroid) {
        final activityGranted = await Permission.activityRecognition.isGranted;
        if (!activityGranted) return false;
      }
      final types = _readTypes;
      final permissions = List<HealthDataAccess>.filled(
        types.length,
        HealthDataAccess.READ,
      );
      final result = await _health.hasPermissions(
        types,
        permissions: permissions,
      );
      // On iOS HealthKit privacy policy may return null for read permissions;
      // treat null as allowed so read queries can proceed.
      return result ?? _isIOS;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> installOrUpdateHealthConnect() async {
    if (!_isAndroid) return;
    try {
      await _ensureConfigured();
      await _health.installHealthConnect();
    } catch (e) {
      debugPrint('HealthReader.installOrUpdateHealthConnect failed: $e');
    }
  }

  @override
  Future<bool> openDeviceSettings() => openAppSettings();

  @override
  Future<String> getDeviceTimezone() async {
    try {
      return await FlutterTimezone.getLocalTimezone();
    } catch (_) {
      return 'UTC';
    }
  }

  @override
  Future<DailyHealthReading> readDay(
    String localDate, {
    required String profileTimezone,
  }) async {
    await _ensureConfigured();
    final bounds = TimezoneDayCalculator.dayBoundsUtc(
      localDate,
      profileTimezone,
    );

    final rawPoints = await _health.getHealthDataFromTypes(
      types: _readTypes,
      startTime: bounds.startUtc,
      endTime: bounds.endUtc,
    );
    final points = _health.removeDuplicates(rawPoints);

    final hourlyTotals = <int, int>{};
    var stepsSum = 0;
    var distanceMeters = 0.0;
    var caloriesSum = 0.0;
    var activeMinutesSum = 0.0;
    var hasManualEntry = false;

    for (final point in points) {
      if (point.recordingMethod == RecordingMethod.manual) {
        hasManualEntry = true;
      }

      final numeric = _extractNumericValue(point.value);
      if (numeric <= 0) continue;

      switch (point.type) {
        case HealthDataType.STEPS:
          final count = numeric.round();
          stepsSum += count;
          final hour = TimezoneDayCalculator.hourInTimezone(
            point.dateFrom.toUtc(),
            profileTimezone,
          );
          hourlyTotals[hour] = (hourlyTotals[hour] ?? 0) + count;
        case HealthDataType.DISTANCE_DELTA:
        case HealthDataType.DISTANCE_WALKING_RUNNING:
          distanceMeters += numeric;
        case HealthDataType.ACTIVE_ENERGY_BURNED:
          caloriesSum += numeric;
        case HealthDataType.EXERCISE_TIME:
          activeMinutesSum += numeric;
        default:
          break;
      }
    }

    // Prefer platform aggregate step count when higher & non-manual to avoid
    // multi-source double-counting / under-counting discrepancies.
    try {
      final aggregateSteps = await _health.getTotalStepsInInterval(
        bounds.startUtc,
        bounds.endUtc,
      );
      if (aggregateSteps != null && aggregateSteps > stepsSum) {
        stepsSum = aggregateSteps;
      }
    } catch (_) {}

    final sortedBuckets = hourlyTotals.entries
        .map((e) => HourlyStepBucket(hour: e.key, steps: e.value))
        .toList()
      ..sort((a, b) => a.hour.compareTo(b.hour));

    return DailyHealthReading(
      date: localDate,
      totalSteps: stepsSum,
      distanceM: distanceMeters > 0 ? distanceMeters.round() : null,
      calories: caloriesSum > 0 ? caloriesSum.round() : null,
      activeMinutes: activeMinutesSum > 0 ? activeMinutesSum.round() : null,
      source: hasManualEntry ? 'manual' : _defaultSource,
      isManual: hasManualEntry,
      hourly: sortedBuckets,
    );
  }

  @override
  Future<List<DailyHealthReading>> readLastDays({
    required DateTime nowUtc,
    required String profileTimezone,
    int days = 7,
  }) async {
    // Strictly never read more than 7 days per sync.
    final clampedDays = days.clamp(1, 7);
    final dates = TimezoneDayCalculator.lastNDays(
      nowUtc,
      profileTimezone,
      days: clampedDays,
    );

    final readings = <DailyHealthReading>[];
    for (final date in dates) {
      readings.add(await readDay(date, profileTimezone: profileTimezone));
    }
    return readings;
  }

  static double _extractNumericValue(HealthValue value) {
    if (value is NumericHealthValue) {
      return value.numericValue.toDouble();
    }
    return 0.0;
  }
}

final healthReaderProvider = Provider<HealthReader>(
  (ref) => PlatformHealthReader(),
);
