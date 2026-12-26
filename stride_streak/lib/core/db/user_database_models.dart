import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Sync & validation lifecycle status of a local `step_days` row.
enum StepDaySyncStatus {
  pending,
  synced,
  held,
  rejected,
  failed;

  static StepDaySyncStatus parse(String raw) {
    return StepDaySyncStatus.values.firstWhere(
      (s) => s.name == raw.trim().toLowerCase(),
      orElse: () => StepDaySyncStatus.pending,
    );
  }
}

/// Hourly step bucket matching `{ "hour": 0..23, "steps": int }`.
@immutable
class HourlyStepBucket {
  const HourlyStepBucket({required this.hour, required this.steps});

  final int hour;
  final int steps;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'hour': hour,
        'steps': steps,
      };

  factory HourlyStepBucket.fromJson(Map<String, dynamic> json) {
    return HourlyStepBucket(
      hour: (json['hour'] as num).toInt(),
      steps: (json['steps'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HourlyStepBucket && other.hour == hour && other.steps == steps);

  @override
  int get hashCode => Object.hash(hour, steps);
}

/// Typed representation of a row in the Drift `step_days` table.
@immutable
class StepDayRow {
  const StepDayRow({
    required this.date,
    required this.totalSteps,
    this.distanceM,
    this.calories,
    this.activeMinutes,
    this.hourlyJson = '[]',
    this.source = 'pedometer',
    this.isManual = false,
    this.isCorrection = false,
    required this.contentHash,
    this.syncStatus = StepDaySyncStatus.pending,
    this.validationMessage,
    this.attempts = 0,
    this.lastAttemptAt,
    this.nextRetryAt,
    this.lastError,
    required this.updatedAt,
  });

  /// User's LOCAL date formatted as `yyyy-MM-dd` (Primary Key).
  final String date;
  final int totalSteps;
  final int? distanceM;
  final int? calories;
  final int? activeMinutes;
  final String hourlyJson;
  final String source;
  final bool isManual;
  final bool isCorrection;
  final String contentHash;
  final StepDaySyncStatus syncStatus;
  final String? validationMessage;
  final int attempts;
  final DateTime? lastAttemptAt;
  final DateTime? nextRetryAt;
  final String? lastError;
  final DateTime updatedAt;

  List<HourlyStepBucket> get hourly {
    try {
      final decoded = jsonDecode(hourlyJson);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (m) => HourlyStepBucket.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false);
      }
    } catch (_) {}
    return const <HourlyStepBucket>[];
  }

  bool get isCleanOrPending =>
      syncStatus == StepDaySyncStatus.synced ||
      syncStatus == StepDaySyncStatus.pending;

  bool get isHeld => syncStatus == StepDaySyncStatus.held;
  bool get isRejected => syncStatus == StepDaySyncStatus.rejected;

  /// Builds the exact payload object expected by `POST /api/v1/steps/sync`.
  Map<String, dynamic> toApiSyncJson() {
    final buckets = hourly;
    return <String, dynamic>{
      'date': date,
      'total_steps': totalSteps,
      if (distanceM != null) 'distance_m': distanceM,
      if (calories != null) 'calories': calories,
      if (activeMinutes != null) 'active_minutes': activeMinutes,
      'source': source,
      'is_manual': isManual,
      if (isCorrection) 'is_correction': true,
      if (buckets.isNotEmpty)
        'hourly': buckets.map((b) => b.toJson()).toList(growable: false),
    };
  }

  StepDayRow copyWith({
    int? totalSteps,
    int? distanceM,
    int? calories,
    int? activeMinutes,
    String? hourlyJson,
    String? source,
    bool? isManual,
    bool? isCorrection,
    String? contentHash,
    StepDaySyncStatus? syncStatus,
    String? validationMessage,
    bool clearValidationMessage = false,
    int? attempts,
    DateTime? lastAttemptAt,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    String? lastError,
    bool clearLastError = false,
    DateTime? updatedAt,
  }) {
    return StepDayRow(
      date: date,
      totalSteps: totalSteps ?? this.totalSteps,
      distanceM: distanceM ?? this.distanceM,
      calories: calories ?? this.calories,
      activeMinutes: activeMinutes ?? this.activeMinutes,
      hourlyJson: hourlyJson ?? this.hourlyJson,
      source: source ?? this.source,
      isManual: isManual ?? this.isManual,
      isCorrection: isCorrection ?? this.isCorrection,
      contentHash: contentHash ?? this.contentHash,
      syncStatus: syncStatus ?? this.syncStatus,
      validationMessage: clearValidationMessage
          ? null
          : (validationMessage ?? this.validationMessage),
      attempts: attempts ?? this.attempts,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      nextRetryAt: clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Deterministic SHA-256 content hash used for diff-based step syncing.
  static String computeContentHash({
    required String date,
    required int totalSteps,
    int? distanceM,
    int? calories,
    int? activeMinutes,
    required String source,
    required bool isManual,
    required List<HourlyStepBucket> hourly,
  }) {
    final sortedHourly = [...hourly]..sort((a, b) => a.hour.compareTo(b.hour));
    final canonical = jsonEncode(<String, dynamic>{
      'date': date,
      'total_steps': totalSteps,
      'distance_m': distanceM,
      'calories': calories,
      'active_minutes': activeMinutes,
      'source': source,
      'is_manual': isManual,
      'hourly': sortedHourly.map((b) => b.toJson()).toList(growable: false),
    });
    return sha256.convert(utf8.encode(canonical)).toString();
  }
}

/// Typed row in the Drift `cache_entries` table (SWR cache for Home/Streak).
@immutable
class UserCacheEntryRow {
  const UserCacheEntryRow({
    required this.key,
    required this.json,
    required this.fetchedAt,
  });

  final String key;
  final String json;
  final DateTime fetchedAt;

  bool isStaleAt(DateTime nowUtc, Duration maxAge) =>
      nowUtc.difference(fetchedAt) >= maxAge;
}

/// Queued walk awaiting upload when offline (`pending_walks` table).
@immutable
class PendingWalkRow {
  const PendingWalkRow({
    required this.id,
    required this.payloadJson,
    required this.attempts,
    required this.nextRetryAt,
    this.lastError,
    required this.createdAt,
  });

  final String id;
  final String payloadJson;
  final int attempts;
  final DateTime nextRetryAt;
  final String? lastError;
  final DateTime createdAt;
}
