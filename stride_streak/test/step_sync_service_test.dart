import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stride_streak/core/db/user_database.dart';
import 'package:stride_streak/core/network/app_exception.dart';
import 'package:stride_streak/core/network/connectivity_service.dart';
import 'package:stride_streak/core/network/result.dart';
import 'package:stride_streak/features/steps/data/health_reader.dart';
import 'package:stride_streak/features/steps/data/step_sync_service.dart';
import 'package:stride_streak/features/steps/data/steps_repository.dart';
import 'package:stride_streak/features/steps/data/timezone_day_calculator.dart';

class _FakeConnectivity implements ConnectivityService {
  _FakeConnectivity({this.online = true});

  bool online;
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();

  void setOnline(bool value) {
    online = value;
    _ctrl.add(value);
  }

  @override
  Future<bool> get isConnected async => online;

  @override
  Stream<bool> get onStatusChanged => _ctrl.stream;

  Future<void> dispose() => _ctrl.close();
}

class _FakeHealthReader implements HealthReader {
  HealthAvailability availability = HealthAvailability.available;
  bool permitted = true;
  String deviceTimezone = 'UTC';
  Map<String, DailyHealthReading> readingsByDate = <String, DailyHealthReading>{};

  @override
  Future<HealthAvailability> checkAvailability() async => availability;

  @override
  Future<bool> hasPermissions() async => permitted;

  @override
  Future<HealthPermissionOutcome> requestPermissions() async =>
      permitted ? HealthPermissionOutcome.granted : HealthPermissionOutcome.denied;

  @override
  Future<void> installOrUpdateHealthConnect() async {}

  @override
  Future<bool> openDeviceSettings() async => true;

  @override
  Future<String> getDeviceTimezone() async => deviceTimezone;

  @override
  Future<DailyHealthReading> readDay(
    String localDate, {
    required String profileTimezone,
  }) async {
    return readingsByDate[localDate] ??
        DailyHealthReading(
          date: localDate,
          totalSteps: 0,
          source: 'health_connect',
        );
  }

  @override
  Future<List<DailyHealthReading>> readLastDays({
    required DateTime nowUtc,
    required String profileTimezone,
    int days = 7,
  }) async {
    final dates = TimezoneDayCalculator.lastNDays(
      nowUtc,
      profileTimezone,
      days: days.clamp(1, 7),
    );
    return dates
        .where((d) => readingsByDate.containsKey(d))
        .map((d) => readingsByDate[d]!)
        .toList();
  }
}

class _FakeStepsRemote implements StepsRemoteDataSource {
  final List<List<Map<String, dynamic>>> sentBatches =
      <List<Map<String, dynamic>>>[];
  Future<Result<StepSyncValidationResult>> Function(
    List<Map<String, dynamic>> days,
    CancelToken? cancelToken,
  )? onSync;

  @override
  Future<Result<StepSyncValidationResult>> syncDays(
    List<Map<String, dynamic>> days, {
    CancelToken? cancelToken,
  }) async {
    sentBatches.add(days);
    if (onSync != null) return onSync!(days, cancelToken);
    return const Success<StepSyncValidationResult>(
      StepSyncValidationResult(status: 'clean', message: 'Steps verified.'),
    );
  }

  @override
  Future<Result<ServerTodaySteps>> getToday({CancelToken? cancelToken}) async =>
      const Success<ServerTodaySteps>(
        ServerTodaySteps(
          date: '2026-12-22',
          steps: 5000,
          goal: 8000,
          remaining: 3000,
          percent: 62.5,
        ),
      );

  @override
  Future<Result<List<Map<String, dynamic>>>> getWeek({
    CancelToken? cancelToken,
  }) async =>
      const Success<List<Map<String, dynamic>>>(<Map<String, dynamic>>[]);

  @override
  Future<Result<Map<String, dynamic>>> getMonth(
    String yearMonth, {
    CancelToken? cancelToken,
  }) async =>
      const Success<Map<String, dynamic>>(<String, dynamic>{});
}

void main() {
  group('TimezoneDayCalculator', () {
    test('UTC+3 user walking across midnight maps 21:30 UTC to next local day', () {
      // 2026-12-21 21:30 UTC == 2026-12-22 00:30 in Africa/Addis_Ababa (UTC+3).
      final instant = DateTime.utc(2026, 12, 21, 21, 30);
      expect(
        TimezoneDayCalculator.localDateString(instant, 'Africa/Addis_Ababa'),
        '2026-12-22',
      );
      expect(
        TimezoneDayCalculator.hourInTimezone(instant, 'Africa/Addis_Ababa'),
        0,
      );

      final bounds = TimezoneDayCalculator.dayBoundsUtc(
        '2026-12-22',
        'Africa/Addis_Ababa',
      );
      expect(bounds.startUtc, DateTime.utc(2026, 12, 21, 21, 0));
      expect(bounds.endUtc, DateTime.utc(2026, 12, 22, 21, 0));
    });

    test('detects timezone mismatch when travelling and clamps lastNDays to 7', () {
      final instant = DateTime.utc(2026, 12, 22, 12, 0);
      final cmp = TimezoneDayCalculator.compareTimezones(
        profileTimezone: 'America/New_York',
        deviceTimezone: 'Asia/Tokyo',
        nowUtc: instant,
      );
      expect(cmp.hasMismatch, isTrue);
      expect(cmp.bannerMessage, contains('America/New_York'));
      expect(cmp.bannerMessage, contains('Asia/Tokyo'));

      final dates = TimezoneDayCalculator.lastNDays(
        instant,
        'America/New_York',
        days: 14,
      );
      expect(dates, hasLength(7));
    });
  });

  group('StepSyncService', () {
    late UserDatabase db;
    late _FakeHealthReader reader;
    late _FakeStepsRemote remote;
    late _FakeConnectivity connectivity;
    late DateTime now;

    setUp(() {
      db = UserDatabase.inMemory(userId: 1);
      reader = _FakeHealthReader();
      remote = _FakeStepsRemote();
      connectivity = _FakeConnectivity(online: true);
      now = DateTime.utc(2026, 12, 22, 12, 0);
    });

    tearDown(() async {
      await db.close();
      await connectivity.dispose();
    });

    StepSyncService buildService({VoidCallback? onCompleted}) {
      return StepSyncService(
        database: db,
        healthReader: reader,
        remote: remote,
        connectivity: connectivity,
        clock: () => now,
        onSyncCompleted: onCompleted,
      );
    }

    test('diffing, batching 3 offline days in ONE request, and idempotency', () async {
      connectivity.online = false;
      reader.readingsByDate = {
        '2026-12-20': const DailyHealthReading(
          date: '2026-12-20',
          totalSteps: 7200,
          source: 'health_connect',
          hourly: [HourlyStepBucket(hour: 9, steps: 7200)],
        ),
        '2026-12-21': const DailyHealthReading(
          date: '2026-12-21',
          totalSteps: 9100,
          source: 'health_connect',
        ),
        '2026-12-22': const DailyHealthReading(
          date: '2026-12-22',
          totalSteps: 4300,
          source: 'health_connect',
          isManual: true,
        ),
      };

      final service = buildService();
      final offlineRes = await service.sync(
        reason: StepSyncReason.appLaunch,
        profileTimezone: 'UTC',
      );
      expect(offlineRes.status, StepSyncOutcomeStatus.deferredOffline);
      expect(remote.sentBatches, isEmpty);
      expect(await db.stepDaysDao.countPending(), 3);

      // Reconnect -> sends all 3 days in ONE single batch request.
      connectivity.online = true;
      final onlineRes = await service.sync(
        reason: StepSyncReason.connectivityRestored,
        profileTimezone: 'UTC',
      );
      expect(onlineRes.status, StepSyncOutcomeStatus.synced);
      expect(remote.sentBatches, hasLength(1));
      expect(remote.sentBatches.single, hasLength(3));
      expect(remote.sentBatches.single.last['is_manual'], isTrue);
      expect(await db.stepDaysDao.countPending(), 0);

      // Re-running after 30s with unchanged data makes ZERO network calls (diff-based).
      now = now.add(const Duration(seconds: 40));
      final secondRes = await service.sync(
        reason: StepSyncReason.appResume,
        profileTimezone: 'UTC',
      );
      expect(secondRes.status, StepSyncOutcomeStatus.skippedNoChanges);
      expect(remote.sentBatches, hasLength(1));
    });

    test('debounce skips within 30s except pullToRefresh; correction flag on decrease', () async {
      reader.readingsByDate = {
        '2026-12-22': const DailyHealthReading(
          date: '2026-12-22',
          totalSteps: 6000,
          source: 'healthkit',
        ),
      };
      final service = buildService();
      await service.sync(
        reason: StepSyncReason.appLaunch,
        profileTimezone: 'UTC',
      );
      expect(remote.sentBatches, hasLength(1));

      // Within 30s -> debounced.
      now = now.add(const Duration(seconds: 10));
      final debounced = await service.sync(
        reason: StepSyncReason.appResume,
        profileTimezone: 'UTC',
      );
      expect(debounced.status, StepSyncOutcomeStatus.skippedDebounced);

      // Pull-to-refresh bypasses debounce + sends correction flag if health platform lowered steps.
      reader.readingsByDate['2026-12-22'] = const DailyHealthReading(
        date: '2026-12-22',
        totalSteps: 5400,
        source: 'healthkit',
      );
      final ptr = await service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      expect(ptr.status, StepSyncOutcomeStatus.synced);
      expect(remote.sentBatches, hasLength(2));
      expect(remote.sentBatches.last.single['total_steps'], 5400);
      expect(remote.sentBatches.last.single['is_correction'], isTrue);
    });

    test('mutex coalesces concurrent triggers into one follow-up run', () async {
      reader.readingsByDate = {
        '2026-12-22': const DailyHealthReading(
          date: '2026-12-22',
          totalSteps: 3000,
          source: 'health_connect',
        ),
      };

      final firstGate = Completer<void>();
      var callCount = 0;
      remote.onSync = (days, _) async {
        callCount++;
        if (callCount == 1) {
          await firstGate.future;
          // Simulate new steps arriving while first sync was in flight.
          reader.readingsByDate['2026-12-22'] = const DailyHealthReading(
            date: '2026-12-22',
            totalSteps: 3500,
            source: 'health_connect',
          );
        }
        return const Success(
          StepSyncValidationResult(status: 'clean', message: 'ok'),
        );
      };

      final service = buildService();
      final f1 = service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      // Trigger two extra syncs while f1 is running -> coalesced into ONE follow-up.
      final f2 = service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      final f3 = service.sync(
        reason: StepSyncReason.appResume,
        profileTimezone: 'UTC',
      );

      firstGate.complete();
      await Future.wait([f1, f2, f3]);

      // Exactly 2 total API calls (initial + 1 coalesced follow-up), never 3.
      expect(callCount, 2);
      expect((await db.stepDaysDao.getByDate('2026-12-22'))?.totalSteps, 3500);
    });

    test('handles Network backoff (30s/2m/10m/1h), 429 Retry-After, 422 stop-until-changed, 401, and held status', () async {
      expect(StepSyncService.computeBackoff(1), const Duration(seconds: 30));
      expect(StepSyncService.computeBackoff(2), const Duration(minutes: 2));
      expect(StepSyncService.computeBackoff(3), const Duration(minutes: 10));
      expect(StepSyncService.computeBackoff(4), const Duration(hours: 1));
      expect(StepSyncService.computeBackoff(9), const Duration(hours: 1));

      reader.readingsByDate = {
        '2026-12-22': const DailyHealthReading(
          date: '2026-12-22',
          totalSteps: 5000,
          source: 'health_connect',
        ),
      };

      // 429 respects Retry-After
      remote.onSync = (_, _) async => const Failure(
            RateLimitException(retryAfter: Duration(seconds: 90)),
          );
      final service = buildService();
      final r429 = await service.sync(
        reason: StepSyncReason.manual,
        profileTimezone: 'UTC',
      );
      expect(r429.status, StepSyncOutcomeStatus.rateLimited);
      final row429 = await db.stepDaysDao.getByDate('2026-12-22');
      expect(row429?.nextRetryAt, now.add(const Duration(seconds: 90)));

      // 422 marks failed and does NOT retry until data changes
      remote.onSync = (_, _) async => const Failure(
            ValidationException(
              message: 'Date cannot be in the future',
              fieldErrors: {
                'days.0.date': ['Date cannot be in the future'],
              },
            ),
          );
      final r422 = await service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      expect(r422.status, StepSyncOutcomeStatus.validationFailed);
      final row422 = await db.stepDaysDao.getByDate('2026-12-22');
      expect(row422?.syncStatus, StepDaySyncStatus.failed);
      final batchesBefore = remote.sentBatches.length;

      // Retry without data change -> skipped!
      await service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      expect(remote.sentBatches.length, batchesBefore);

      // Once data changes -> re-syncs and stores "held" validation status!
      reader.readingsByDate['2026-12-22'] = const DailyHealthReading(
        date: '2026-12-22',
        totalSteps: 65000,
        source: 'health_connect',
      );
      remote.onSync = (_, _) async => const Success(
            StepSyncValidationResult(
              status: 'held',
              message: 'Some steps look unusual and are being checked',
            ),
          );
      final rHeld = await service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      expect(rHeld.status, StepSyncOutcomeStatus.synced);
      expect(rHeld.heldMessage, contains('unusual'));
      expect(
        (await db.stepDaysDao.getByDate('2026-12-22'))?.syncStatus,
        StepDaySyncStatus.held,
      );

      // 401 stops immediately without corrupting local state
      reader.readingsByDate['2026-12-22'] = const DailyHealthReading(
        date: '2026-12-22',
        totalSteps: 66000,
        source: 'health_connect',
      );
      remote.onSync = (_, _) async => const Failure(UnauthorizedException());
      final r401 = await service.sync(
        reason: StepSyncReason.pullToRefresh,
        profileTimezone: 'UTC',
      );
      expect(r401.status, StepSyncOutcomeStatus.unauthorized);
    });

    test('handles revoked permissions, unavailable Health Connect, and logout cancellation', () async {
      reader.availability = HealthAvailability.healthConnectNotInstalled;
      final service = buildService();
      expect(
        (await service.sync(
          reason: StepSyncReason.appLaunch,
          profileTimezone: 'UTC',
        ))
            .status,
        StepSyncOutcomeStatus.skippedUnavailable,
      );

      reader.availability = HealthAvailability.available;
      reader.permitted = false;
      expect(
        (await service.sync(
          reason: StepSyncReason.appLaunch,
          profileTimezone: 'UTC',
        ))
            .status,
        StepSyncOutcomeStatus.skippedNoPermission,
      );

      reader.permitted = true;
      service.cancelForLogout();
      expect(
        (await service.sync(
          reason: StepSyncReason.appResume,
          profileTimezone: 'UTC',
        ))
            .status,
        StepSyncOutcomeStatus.cancelledForLogout,
      );
    });

    test('StepsRepository.watchToday emits reactive updates from Drift', () async {
      final repo = StepsRepository(database: db, remote: remote);
      final emitted = <int?>[];
      final sub = repo
          .watchToday(profileTimezone: 'UTC', nowUtc: now)
          .listen((row) => emitted.add(row?.totalSteps));
      addTearDown(sub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.stepDaysDao.upsert(
        StepDayRow(
          date: '2026-12-22',
          totalSteps: 4820,
          contentHash: 'h1',
          updatedAt: now,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(emitted, containsAllInOrder(<int?>[null, 4820]));
    });
  });
}
