import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cache/app_database.dart';
import '../cache/swr_cache_service.dart';

/// Payload representing a single calendar day's steps waiting to sync.
@immutable
class StepSyncPayload {
  const StepSyncPayload({
    required this.date,
    required this.steps,
    this.distanceM,
    this.calories,
    this.activeMinutes,
    this.source = 'pedometer',
  });

  final String date;
  final int steps;
  final int? distanceM;
  final int? calories;
  final int? activeMinutes;
  final String source;

  Map<String, dynamic> toApiJson() => {
    'date': date,
    'total_steps': steps,
    if (distanceM != null) 'distance_m': distanceM,
    if (calories != null) 'calories': calories,
    if (activeMinutes != null) 'active_minutes': activeMinutes,
    'source': source,
  };
}

/// Summary of an offline queue flush pass.
@immutable
class StepSyncFlushResult {
  const StepSyncFlushResult({
    required this.syncedCount,
    required this.failedCount,
    required this.remainingCount,
  });

  final int syncedCount;
  final int failedCount;
  final int remainingCount;
}

typedef StepSyncUploader = Future<void> Function(StepSyncPayload payload);

/// Durable Drift-backed offline step sync queue with exponential backoff.
///
/// Backoff schedule: 30s, 1m, 2m, 4m, 8m, 16m, 32m, capped at 60 minutes.
class OfflineStepSyncQueue {
  OfflineStepSyncQueue(this._db);

  static const Duration baseBackoff = Duration(seconds: 30);
  static const Duration maxBackoff = Duration(minutes: 60);

  final AppDatabase _db;

  /// Computes deterministic exponential backoff delay for retry [attempts] (>= 1).
  static Duration computeBackoff(int attempts) {
    final safeAttempts = math.max(1, attempts);
    final exponent = math.min(safeAttempts - 1, 10);
    final seconds = baseBackoff.inSeconds * (1 << exponent);
    return Duration(seconds: math.min(seconds, maxBackoff.inSeconds));
  }

  /// Persists a day's step count offline (merges monotonically per date).
  Future<void> enqueue(StepSyncPayload payload, {DateTime? now}) {
    return _db.upsertPendingStepSync(
      date: payload.date,
      steps: payload.steps,
      distanceM: payload.distanceM,
      calories: payload.calories,
      activeMinutes: payload.activeMinutes,
      source: payload.source,
      now: now,
    );
  }

  Future<List<PendingStepSyncRecord>> pendingItems() =>
      _db.allPendingStepSyncs();

  /// Uploads all due items. Succeeded items are deleted; failures increment
  /// `attempts` and schedule the next retry using exponential backoff.
  Future<StepSyncFlushResult> flush({
    required StepSyncUploader uploader,
    DateTime? now,
  }) async {
    final currentTime = (now ?? DateTime.now().toUtc());
    final dueItems = await _db.duePendingStepSyncs(now: currentTime);

    var synced = 0;
    var failed = 0;

    for (final item in dueItems) {
      final payload = StepSyncPayload(
        date: item.date,
        steps: item.steps,
        distanceM: item.distanceM,
        calories: item.calories,
        activeMinutes: item.activeMinutes,
        source: item.source,
      );

      try {
        await uploader(payload);
        await _db.deletePendingStepSync(item.date);
        synced++;
      } catch (error) {
        final nextAttempts = item.attempts + 1;
        final delay = computeBackoff(nextAttempts);
        await _db.markPendingStepSyncFailed(
          date: item.date,
          attempts: nextAttempts,
          nextRetryAt: currentTime.add(delay),
          error: error.toString(),
        );
        failed++;
      }
    }

    final remaining = (await _db.allPendingStepSyncs()).length;
    return StepSyncFlushResult(
      syncedCount: synced,
      failedCount: failed,
      remainingCount: remaining,
    );
  }

  /// Creates a production uploader targeting `POST /api/v1/steps/sync`.
  static StepSyncUploader dioUploader({
    required Dio dio,
    required Future<String?> Function() tokenProvider,
  }) {
    return (StepSyncPayload payload) async {
      final token = await tokenProvider();
      if (token == null || token.isEmpty) {
        throw StateError('No auth token available for step sync.');
      }
      final base = dio.options.baseUrl.replaceAll(RegExp(r'/+$'), '');
      final path = base.endsWith('/api/v1') ? '/steps/sync' : '/api/v1/steps/sync';
      await dio.post<void>(
        path,
        data: payload.toApiJson(),
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        ),
      );
    };
  }
}

final offlineStepSyncQueueProvider = Provider<OfflineStepSyncQueue>((ref) {
  return OfflineStepSyncQueue(ref.watch(appDatabaseProvider));
});
