import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/user_database.dart';
import '../../../core/db/user_database_provider.dart';
import '../../../core/network/app_exception.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/network/result.dart';
import '../../auth/presentation/auth_controller.dart';
import 'health_reader.dart';
import 'steps_repository.dart';
import 'timezone_day_calculator.dart';

/// Trigger reason passed to [StepSyncService.sync].
enum StepSyncReason {
  appLaunch,
  appResume,
  pullToRefresh,
  connectivityRestored,
  login,
  backgroundWorkManager,
  manual,
}

enum StepSyncOutcomeStatus {
  synced,
  skippedDebounced,
  skippedNoChanges,
  skippedNoPermission,
  skippedUnavailable,
  deferredOffline,
  rateLimited,
  validationFailed,
  unauthorized,
  serverError,
  cancelledForLogout,
}

@immutable
class StepSyncOutcome {
  const StepSyncOutcome({
    required this.status,
    this.syncedDates = const <String>[],
    this.heldMessage,
    this.timezoneBanner,
    this.errorMessage,
  });

  final StepSyncOutcomeStatus status;
  final List<String> syncedDates;
  final String? heldMessage;
  final String? timezoneBanner;
  final String? errorMessage;
}

/// Offline-first, battery-friendly step sync engine.
///
/// Guarantees:
/// 1. Single-flight mutex with follow-up coalescing
/// 2. 30-second debounce after successful sync (bypassed by `pullToRefresh`)
/// 3. SHA-256 content-hash diffing (only changed or pending rows are uploaded)
/// 4. Batches up to 7 days in a single `POST /steps/sync` call
/// 5. Monotonic daily steps locally unless platform reports a user correction
///    (flagged with `is_correction: true`)
/// 6. Strict failure semantics for Network (30s/2m/10m/1h backoff), 429
///    (Retry-After), 422 (mark failed, never retry until hash changes), 401
///    (stop immediately), and 5xx (max 5 attempts then failed until next launch)
/// 7. Mid-sync logout cancellation
class StepSyncService {
  StepSyncService({
    required UserDatabase database,
    required HealthReader healthReader,
    required StepsRemoteDataSource remote,
    required ConnectivityService connectivity,
    DateTime Function()? clock,
    VoidCallback? onSyncCompleted,
    void Function(StepSyncOutcome outcome)? onOutcomeChanged,
  })  : _db = database,
        _healthReader = healthReader,
        _remote = remote,
        _connectivity = connectivity,
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _onSyncCompleted = onSyncCompleted,
        _onOutcomeChanged = onOutcomeChanged;

  static const Duration debounceWindow = Duration(seconds: 30);
  static const int maxBackfillDays = 7;
  static const int maxServerErrorAttempts = 5;

  /// Backoff schedule: 30s, 2m, 10m, 1h (capped at 1h).
  static const List<Duration> backoffSchedule = <Duration>[
    Duration(seconds: 30),
    Duration(minutes: 2),
    Duration(minutes: 10),
    Duration(hours: 1),
  ];

  static const String defaultHeldBanner =
      'Some steps look unusual and are being checked';

  final UserDatabase _db;
  final HealthReader _healthReader;
  final StepsRemoteDataSource _remote;
  final ConnectivityService _connectivity;
  final DateTime Function() _clock;
  final VoidCallback? _onSyncCompleted;
  final void Function(StepSyncOutcome outcome)? _onOutcomeChanged;

  bool _isSyncing = false;
  bool _cancelledForLogout = false;
  StepSyncReason? _coalescedFollowUp;
  String? _coalescedTimezone;
  DateTime? _lastSuccessfulSyncAt;
  CancelToken? _activeCancelToken;
  Completer<StepSyncOutcome>? _inFlightCompleter;

  bool get isSyncing => _isSyncing;
  DateTime? get lastSuccessfulSyncAt => _lastSuccessfulSyncAt;

  /// Computes the exponential backoff delay for 1-based [attemptNumber].
  static Duration computeBackoff(int attemptNumber) {
    final index = (attemptNumber - 1).clamp(0, backoffSchedule.length - 1);
    return backoffSchedule[index];
  }

  /// Cancels any active sync when the user logs out so stale rows are never
  /// written after user data is wiped.
  void cancelForLogout() {
    _cancelledForLogout = true;
    _coalescedFollowUp = null;
    _lastSuccessfulSyncAt = null;
    final token = _activeCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('User logged out');
    }
  }

  /// Resets logout cancellation flag after a fresh login.
  void resetForLogin() {
    _cancelledForLogout = false;
    _lastSuccessfulSyncAt = null;
  }

  /// Single entry point for all step synchronization triggers.
  Future<StepSyncOutcome> sync({
    required StepSyncReason reason,
    required String profileTimezone,
  }) async {
    if (_cancelledForLogout && reason != StepSyncReason.login) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.cancelledForLogout,
      );
    }
    if (reason == StepSyncReason.login) {
      _cancelledForLogout = false;
    }

    // 1. Mutex + coalescing: if already syncing, coalesce into ONE follow-up run.
    if (_isSyncing) {
      if (_coalescedFollowUp != StepSyncReason.pullToRefresh) {
        _coalescedFollowUp = reason;
        _coalescedTimezone = profileTimezone;
      }
      return _inFlightCompleter!.future;
    }

    // 2. Debounce: ignore triggers within 30s of last successful sync except pullToRefresh.
    final now = _clock().toUtc();
    if (reason != StepSyncReason.pullToRefresh &&
        reason != StepSyncReason.login &&
        _lastSuccessfulSyncAt != null &&
        now.difference(_lastSuccessfulSyncAt!) < debounceWindow) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.skippedDebounced,
      );
    }

    _isSyncing = true;
    final completer = Completer<StepSyncOutcome>();
    _inFlightCompleter = completer;

    StepSyncOutcome outcome;
    try {
      outcome = await _runSingleSync(
        reason: reason,
        profileTimezone: profileTimezone,
      );
    } catch (e) {
      debugPrint('StepSyncService unexpected error: $e');
      outcome = StepSyncOutcome(
        status: StepSyncOutcomeStatus.serverError,
        errorMessage: e.toString(),
      );
    } finally {
      _isSyncing = false;
      _activeCancelToken = null;
      _inFlightCompleter = null;
    }

    if (!completer.isCompleted) {
      completer.complete(outcome);
    }
    _onOutcomeChanged?.call(outcome);

    // Execute coalesced follow-up run (at most one) if not logged out.
    if (!_cancelledForLogout && _coalescedFollowUp != null) {
      final followUpReason = _coalescedFollowUp!;
      final followUpTz = _coalescedTimezone ?? profileTimezone;
      _coalescedFollowUp = null;
      _coalescedTimezone = null;
      return sync(reason: followUpReason, profileTimezone: followUpTz);
    }

    return outcome;
  }

  Future<StepSyncOutcome> _runSingleSync({
    required StepSyncReason reason,
    required String profileTimezone,
  }) async {
    final nowUtc = _clock().toUtc();

    if (reason == StepSyncReason.appLaunch) {
      await _db.stepDaysDao.resetTransientFailures();
    }

    // Detect timezone mismatch (user travelling) without blocking sync.
    String? timezoneBanner;
    try {
      final deviceTz = await _healthReader.getDeviceTimezone();
      timezoneBanner = TimezoneDayCalculator.compareTimezones(
        profileTimezone: profileTimezone,
        deviceTimezone: deviceTz,
        nowUtc: nowUtc,
      ).bannerMessage;
    } catch (_) {}

    // Check health availability & permissions (handles revoked permission & no sensor).
    final availability = await _healthReader.checkAvailability();
    if (availability != HealthAvailability.available) {
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.skippedUnavailable,
        timezoneBanner: timezoneBanner,
      );
    }

    final permitted = await _healthReader.hasPermissions();
    if (!permitted) {
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.skippedNoPermission,
        timezoneBanner: timezoneBanner,
      );
    }

    // Read last 7 days in profileTimezone and diff against Drift step_days.
    final readings = await _healthReader.readLastDays(
      nowUtc: nowUtc,
      profileTimezone: profileTimezone,
      days: maxBackfillDays,
    );

    if (_cancelledForLogout) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.cancelledForLogout,
      );
    }

    for (final reading in readings) {
      if (_cancelledForLogout) {
        return const StepSyncOutcome(
          status: StepSyncOutcomeStatus.cancelledForLogout,
        );
      }
      await _mergeReadingIntoLocalDb(reading, nowUtc);
    }

    // Select up to 7 pending/due days to upload in ONE batch.
    final ignoreBackoff = reason == StepSyncReason.pullToRefresh ||
        reason == StepSyncReason.connectivityRestored ||
        reason == StepSyncReason.appLaunch ||
        reason == StepSyncReason.login;

    final dueRows = await _db.stepDaysDao.getDueForSync(
      nowUtc: nowUtc,
      ignoreBackoff: ignoreBackoff,
      limit: maxBackfillDays,
    );

    if (dueRows.isEmpty) {
      _lastSuccessfulSyncAt = nowUtc;
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.skippedNoChanges,
        timezoneBanner: timezoneBanner,
      );
    }

    // Check network reachability before issuing the batch POST.
    final isOnline = await _connectivity.isConnected;
    if (!isOnline) {
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.deferredOffline,
        timezoneBanner: timezoneBanner,
      );
    }

    if (_cancelledForLogout) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.cancelledForLogout,
      );
    }

    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final payload = dueRows.map((r) => r.toApiSyncJson()).toList(growable: false);
    final result = await _remote.syncDays(payload, cancelToken: cancelToken);

    if (_cancelledForLogout) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.cancelledForLogout,
      );
    }

    return switch (result) {
      Success(data: final validation) => await _handleSyncSuccess(
          dueRows: dueRows,
          validation: validation,
          nowUtc: _clock().toUtc(),
          timezoneBanner: timezoneBanner,
        ),
      Failure(error: final error) => await _handleSyncFailure(
          dueRows: dueRows,
          error: error,
          nowUtc: _clock().toUtc(),
          timezoneBanner: timezoneBanner,
        ),
    };
  }

  Future<void> _mergeReadingIntoLocalDb(
    DailyHealthReading reading,
    DateTime nowUtc,
  ) async {
    final existing = await _db.stepDaysDao.getByDate(reading.date);
    final hourlyJson = jsonEncode(
      reading.hourly.map((b) => b.toJson()).toList(growable: false),
    );
    final newHash = StepDayRow.computeContentHash(
      date: reading.date,
      totalSteps: reading.totalSteps,
      distanceM: reading.distanceM,
      calories: reading.calories,
      activeMinutes: reading.activeMinutes,
      source: reading.source,
      isManual: reading.isManual,
      hourly: reading.hourly,
    );

    // Diff-based: if nothing changed and row isn't pending, skip DB write.
    if (existing != null && existing.contentHash == newHash) {
      return;
    }

    // Monotonic rule: local steps never decrease unless the health platform
    // explicitly reports fewer steps after a user correction -> set is_correction.
    final isPlatformCorrection =
        existing != null && reading.totalSteps < existing.totalSteps;

    await _db.stepDaysDao.upsert(
      StepDayRow(
        date: reading.date,
        totalSteps: reading.totalSteps,
        distanceM: reading.distanceM ?? existing?.distanceM,
        calories: reading.calories ?? existing?.calories,
        activeMinutes: reading.activeMinutes ?? existing?.activeMinutes,
        hourlyJson: hourlyJson,
        source: reading.source,
        isManual: reading.isManual,
        isCorrection: isPlatformCorrection,
        contentHash: newHash,
        syncStatus: StepDaySyncStatus.pending,
        validationMessage: null,
        attempts: 0,
        lastAttemptAt: existing?.lastAttemptAt,
        nextRetryAt: null,
        lastError: null,
        updatedAt: nowUtc,
      ),
    );
  }

  Future<StepSyncOutcome> _handleSyncSuccess({
    required List<StepDayRow> dueRows,
    required StepSyncValidationResult validation,
    required DateTime nowUtc,
    String? timezoneBanner,
  }) async {
    String? heldMessage;

    for (final row in dueRows) {
      final dayValidation = validation.forDate(row.date);
      final nextStatus = switch (dayValidation.status.toLowerCase()) {
        'held' => StepDaySyncStatus.held,
        'rejected' => StepDaySyncStatus.rejected,
        _ => StepDaySyncStatus.synced,
      };

      if (nextStatus == StepDaySyncStatus.held) {
        heldMessage = dayValidation.message?.trim().isNotEmpty == true
            ? dayValidation.message
            : defaultHeldBanner;
      }

      await _db.stepDaysDao.upsert(
        row.copyWith(
          isCorrection: false,
          syncStatus: nextStatus,
          validationMessage:
              nextStatus == StepDaySyncStatus.synced ? null : dayValidation.message,
          clearValidationMessage: nextStatus == StepDaySyncStatus.synced,
          attempts: 0,
          lastAttemptAt: nowUtc,
          clearNextRetryAt: true,
          clearLastError: true,
          updatedAt: nowUtc,
        ),
      );
    }

    _lastSuccessfulSyncAt = nowUtc;
    _onSyncCompleted?.call();

    return StepSyncOutcome(
      status: StepSyncOutcomeStatus.synced,
      syncedDates: dueRows.map((r) => r.date).toList(growable: false),
      heldMessage: heldMessage,
      timezoneBanner: timezoneBanner,
    );
  }

  Future<StepSyncOutcome> _handleSyncFailure({
    required List<StepDayRow> dueRows,
    required AppException error,
    required DateTime nowUtc,
    String? timezoneBanner,
  }) async {
    // 401 -> stop immediately; let AuthInterceptor / AuthController handle it.
    if (error is UnauthorizedException) {
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.unauthorized,
        errorMessage: error.message,
        timezoneBanner: timezoneBanner,
      );
    }

    // 429 -> respect Retry-After header.
    if (error is RateLimitException) {
      final wait = error.retryAfter ?? backoffSchedule.first;
      final retryAt = nowUtc.add(wait);
      for (final row in dueRows) {
        await _db.stepDaysDao.upsert(
          row.copyWith(
            syncStatus: StepDaySyncStatus.pending,
            lastAttemptAt: nowUtc,
            nextRetryAt: retryAt,
            lastError: '429: ${error.message}',
            updatedAt: nowUtc,
          ),
        );
      }
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.rateLimited,
        errorMessage: error.message,
        timezoneBanner: timezoneBanner,
      );
    }

    // 422 -> mark affected days failed with server message; DO NOT retry until data changes.
    if (error is ValidationException) {
      final affectedIndices = _extractAffectedDayIndices(error.fieldErrors);
      for (int i = 0; i < dueRows.length; i++) {
        final row = dueRows[i];
        final isAffected =
            affectedIndices.isEmpty || affectedIndices.contains(i);
        if (!isAffected) continue;

        final dayMsg = _messageForDayIndex(error, i);
        await _db.stepDaysDao.upsert(
          row.copyWith(
            syncStatus: StepDaySyncStatus.failed,
            validationMessage: dayMsg,
            attempts: row.attempts + 1,
            lastAttemptAt: nowUtc,
            clearNextRetryAt: true,
            lastError: '422: $dayMsg',
            updatedAt: nowUtc,
          ),
        );
      }
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.validationFailed,
        errorMessage: error.message,
        timezoneBanner: timezoneBanner,
      );
    }

    // NetworkException -> keep pending with exponential backoff (30s, 2m, 10m, 1h).
    if (error is NetworkException) {
      for (final row in dueRows) {
        final nextAttempts = row.attempts + 1;
        final retryAt = nowUtc.add(computeBackoff(nextAttempts));
        await _db.stepDaysDao.upsert(
          row.copyWith(
            syncStatus: StepDaySyncStatus.pending,
            attempts: nextAttempts,
            lastAttemptAt: nowUtc,
            nextRetryAt: retryAt,
            lastError: error.message,
            updatedAt: nowUtc,
          ),
        );
      }
      return StepSyncOutcome(
        status: StepSyncOutcomeStatus.deferredOffline,
        errorMessage: error.message,
        timezoneBanner: timezoneBanner,
      );
    }

    // 5xx / other -> backoff retry up to max 5 attempts, then mark failed
    // (automatically reset on next app launch).
    for (final row in dueRows) {
      final nextAttempts = row.attempts + 1;
      final exhausted = nextAttempts >= maxServerErrorAttempts;
      await _db.stepDaysDao.upsert(
        row.copyWith(
          syncStatus:
              exhausted ? StepDaySyncStatus.failed : StepDaySyncStatus.pending,
          attempts: nextAttempts,
          lastAttemptAt: nowUtc,
          nextRetryAt: exhausted
              ? null
              : nowUtc.add(computeBackoff(nextAttempts)),
          clearNextRetryAt: exhausted,
          lastError: error.message,
          updatedAt: nowUtc,
        ),
      );
    }

    return StepSyncOutcome(
      status: StepSyncOutcomeStatus.serverError,
      errorMessage: error.message,
      timezoneBanner: timezoneBanner,
    );
  }

  Set<int> _extractAffectedDayIndices(Map<String, List<String>> fieldErrors) {
    final indices = <int>{};
    final pattern = RegExp(r'^days\.(\d+)(?:\.|$)');
    for (final key in fieldErrors.keys) {
      final match = pattern.firstMatch(key);
      if (match != null) {
        final idx = int.tryParse(match.group(1)!);
        if (idx != null) indices.add(idx);
      }
    }
    return indices;
  }

  String _messageForDayIndex(ValidationException error, int index) {
    final prefix = 'days.$index.';
    for (final entry in error.fieldErrors.entries) {
      if (entry.key == 'days.$index' || entry.key.startsWith(prefix)) {
        if (entry.value.isNotEmpty) return entry.value.first;
      }
    }
    return error.message;
  }
}

/// Provider exposing [StepSyncService] wired to the current user's Drift DB,
/// [HealthReader], [StepsRemoteDataSource], and [ConnectivityService].
final stepSyncServiceProvider = Provider<StepSyncService>((ref) {
  final service = StepSyncService(
    database: ref.watch(userDatabaseProvider),
    healthReader: ref.watch(healthReaderProvider),
    remote: ref.watch(stepsRemoteDataSourceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );

  // Automatically trigger retry when connectivity returns while signed in.
  final connSub = ref.watch(connectivityServiceProvider).onStatusChanged.listen(
    (isOnline) {
      if (!isOnline) return;
      final user = ref.read(authControllerProvider).value?.user;
      if (user == null) return;
      unawaited(
        service.sync(
          reason: StepSyncReason.connectivityRestored,
          profileTimezone: user.timezone,
        ),
      );
    },
  );

  ref.onDispose(() {
    unawaited(connSub.cancel());
  });
  return service;
});
