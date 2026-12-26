import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stride_streak/core/cache/app_database.dart';
import 'package:stride_streak/core/cache/swr_cache_service.dart';
import 'package:stride_streak/core/sync/offline_step_sync_queue.dart';
import 'package:stride_streak/core/theme/theme.dart';
import 'package:stride_streak/core/widgets/widgets.dart';

void main() {
  group('Drift StaleWhileRevalidateCache', () {
    late AppDatabase db;
    late StaleWhileRevalidateCache cache;

    setUp(() {
      db = AppDatabase.inMemory();
      cache = StaleWhileRevalidateCache(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('returns stale cached entry immediately and revalidates in background', () async {
      final t0 = DateTime.utc(2026, 12, 20, 10, 0, 0);
      await cache.write<Map<String, dynamic>>(
        key: CacheKeys.homeDashboard,
        value: {'steps': 4200},
        encode: (v) => v,
        staleAfter: const Duration(seconds: 30),
        now: t0,
      );

      final freshCompleter = Completer<Map<String, dynamic>>();

      // 60 seconds later -> entry is stale; should immediately return 4200 and fetch 8500
      final cached = await cache.readAndRevalidate<Map<String, dynamic>>(
        key: CacheKeys.homeDashboard,
        staleAfter: const Duration(seconds: 30),
        now: t0.add(const Duration(seconds: 60)),
        decode: (json) => json,
        encode: (v) => v,
        fetchFresh: () async => {'steps': 8500},
        onFresh: freshCompleter.complete,
      );

      expect(cached?['steps'], 4200);

      final fresh = await freshCompleter.future;
      expect(fresh['steps'], 8500);

      // Next cached read reflects the refreshed value persisted in Drift
      final persisted = await cache.readCached<Map<String, dynamic>>(
        key: CacheKeys.homeDashboard,
        decode: (json) => json,
      );
      expect(persisted?['steps'], 8500);
    });
  });

  group('OfflineStepSyncQueue', () {
    late AppDatabase db;
    late OfflineStepSyncQueue queue;

    setUp(() {
      db = AppDatabase.inMemory();
      queue = OfflineStepSyncQueue(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('computes capped exponential backoff schedule', () {
      expect(OfflineStepSyncQueue.computeBackoff(1), const Duration(seconds: 30));
      expect(OfflineStepSyncQueue.computeBackoff(2), const Duration(minutes: 1));
      expect(OfflineStepSyncQueue.computeBackoff(3), const Duration(minutes: 2));
      expect(OfflineStepSyncQueue.computeBackoff(4), const Duration(minutes: 4));
      expect(OfflineStepSyncQueue.computeBackoff(9), const Duration(minutes: 60));
    });

    test('merges steps monotonically per date, backs off on failure, and drains on recovery', () async {
      final t0 = DateTime.utc(2026, 12, 20, 12, 0, 0);

      await queue.enqueue(
        const StepSyncPayload(date: '2026-12-20', steps: 5000),
        now: t0,
      );
      // Lower offline value must NOT overwrite higher count
      await queue.enqueue(
        const StepSyncPayload(date: '2026-12-20', steps: 3200),
        now: t0,
      );
      // Higher value merges cleanly
      await queue.enqueue(
        const StepSyncPayload(date: '2026-12-20', steps: 7400),
        now: t0,
      );

      var items = await queue.pendingItems();
      expect(items.length, 1);
      expect(items.first.steps, 7400);

      // First flush fails -> attempts = 1, nextRetryAt = t0 + 30s
      final failedRes = await queue.flush(
        now: t0,
        uploader: (_) async => throw Exception('offline'),
      );
      expect(failedRes.syncedCount, 0);
      expect(failedRes.failedCount, 1);
      expect(failedRes.remainingCount, 1);

      // Flush 10s later -> not due yet (skips upload)
      var uploadCalls = 0;
      final skippedRes = await queue.flush(
        now: t0.add(const Duration(seconds: 10)),
        uploader: (_) async {
          uploadCalls++;
        },
      );
      expect(uploadCalls, 0);
      expect(skippedRes.remainingCount, 1);

      // Flush 35s later -> due & succeeds -> queue empty
      final uploadedPayloads = <StepSyncPayload>[];
      final successRes = await queue.flush(
        now: t0.add(const Duration(seconds: 35)),
        uploader: (payload) async => uploadedPayloads.add(payload),
      );
      expect(successRes.syncedCount, 1);
      expect(successRes.remainingCount, 0);
      expect(uploadedPayloads.single.steps, 7400);
    });
  });

  testWidgets('RetryErrorView displays error state and invokes retry callback', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: RetryErrorView(
            title: 'Connection lost',
            message: 'Could not sync your steps.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Connection lost'), findsOneWidget);
    await tester.tap(find.byType(PrimaryButton));
    expect(retried, isTrue);
  });
}
