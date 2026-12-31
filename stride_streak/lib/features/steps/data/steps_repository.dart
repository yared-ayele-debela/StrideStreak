import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/user_database.dart';
import '../../../core/db/user_database_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/app_exception.dart';
import '../../../core/network/result.dart';
import 'timezone_day_calculator.dart';

/// Server validation outcome returned per synced batch/day by `POST /steps/sync`.
@immutable
class StepSyncValidationResult {
  const StepSyncValidationResult({
    required this.status,
    required this.message,
    this.perDayStatus = const <String, ({String status, String? message})>{},
  });

  final String status; // clean | held | rejected
  final String message;
  final Map<String, ({String status, String? message})> perDayStatus;

  ({String status, String? message}) forDate(String date) {
    return perDayStatus[date] ?? (status: status, message: message);
  }
}

/// Summary returned by `GET /steps/today`.
@immutable
class ServerTodaySteps {
  const ServerTodaySteps({
    required this.date,
    required this.steps,
    required this.goal,
    required this.remaining,
    required this.percent,
    this.distanceM,
    this.calories,
    this.activeMinutes,
    this.source,
    this.isManual = false,
    this.syncedAt,
  });

  final String date;
  final int steps;
  final int goal;
  final int remaining;
  final double percent;
  final int? distanceM;
  final int? calories;
  final int? activeMinutes;
  final String? source;
  final bool isManual;
  final DateTime? syncedAt;

  factory ServerTodaySteps.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final syncedRaw = data['synced_at'] as String?;
    return ServerTodaySteps(
      date: (data['date'] as String?) ?? '',
      steps: (data['steps'] as num?)?.toInt() ?? 0,
      goal: (data['goal'] as num?)?.toInt() ?? 8000,
      remaining: (data['remaining'] as num?)?.toInt() ?? 0,
      percent: (data['percent'] as num?)?.toDouble() ?? 0,
      distanceM: (data['distance_m'] as num?)?.toInt(),
      calories: (data['calories'] as num?)?.toInt(),
      activeMinutes: (data['active_minutes'] as num?)?.toInt(),
      source: data['source'] as String?,
      isManual: data['is_manual'] as bool? ?? false,
      syncedAt: syncedRaw != null ? DateTime.tryParse(syncedRaw)?.toUtc() : null,
    );
  }
}

/// Remote API contract for steps endpoints (`POST /steps/sync`, `GET /steps/today`,
/// `GET /steps/week`, `GET /steps/month`).
abstract interface class StepsRemoteDataSource {
  Future<Result<StepSyncValidationResult>> syncDays(
    List<Map<String, dynamic>> days, {
    CancelToken? cancelToken,
  });

  Future<Result<ServerTodaySteps>> getToday({CancelToken? cancelToken});

  Future<Result<List<Map<String, dynamic>>>> getWeek({CancelToken? cancelToken});

  Future<Result<Map<String, dynamic>>> getMonth(
    String yearMonth, {
    CancelToken? cancelToken,
  });
}

class DioStepsRemoteDataSource implements StepsRemoteDataSource {
  const DioStepsRemoteDataSource(this._api);

  final ApiClient _api;

  @override
  Future<Result<StepSyncValidationResult>> syncDays(
    List<Map<String, dynamic>> days, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final response = await _api.post<Map<String, dynamic>>(
        '/steps/sync',
        data: days,
        cancelToken: cancelToken,
      );
      final body = response.data ?? const <String, dynamic>{};
      final rawValidation = body['validation'];
      final validationMap = rawValidation is Map
          ? rawValidation.map((k, v) => MapEntry(k.toString(), v))
          : const <String, dynamic>{};

      final topStatus = (validationMap['status'] as String?) ?? 'clean';
      final topMessage =
          (validationMap['message'] as String?) ?? 'Steps verified.';

      final perDay = <String, ({String status, String? message})>{};
      final rawData = body['data'];
      if (rawData is List) {
        for (final item in rawData) {
          if (item is Map) {
            final date = item['date']?.toString();
            final status = item['validation_status']?.toString() ?? topStatus;
            final message = item['validation_message']?.toString() ??
                (status == 'clean' ? null : topMessage);
            if (date != null && date.isNotEmpty) {
              perDay[date] = (status: status, message: message);
            }
          }
        }
      } else if (rawData is Map) {
        final date = rawData['date']?.toString();
        final status = rawData['validation_status']?.toString() ?? topStatus;
        if (date != null && date.isNotEmpty) {
          perDay[date] = (
            status: status,
            message: status == 'clean' ? null : topMessage,
          );
        }
      }

      return StepSyncValidationResult(
        status: topStatus,
        message: topMessage,
        perDayStatus: perDay,
      );
    });
  }

  @override
  Future<Result<ServerTodaySteps>> getToday({CancelToken? cancelToken}) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/steps/today',
        cancelToken: cancelToken,
      );
      return ServerTodaySteps.fromJson(
        response.data ?? const <String, dynamic>{},
      );
    });
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> getWeek({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/steps/week',
        cancelToken: cancelToken,
      );
      final data = response.data?['data'];
      final days = data is Map ? data['days'] : null;
      if (days is List) {
        return days
            .whereType<Map>()
            .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
            .toList(growable: false);
      }
      return const <Map<String, dynamic>>[];
    });
  }

  @override
  Future<Result<Map<String, dynamic>>> getMonth(
    String yearMonth, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/steps/month',
        queryParameters: <String, dynamic>{'month': yearMonth},
        cancelToken: cancelToken,
      );
      final data = response.data?['data'];
      if (data is Map) {
        return data.map((k, v) => MapEntry(k.toString(), v));
      }
      throw const UnknownException(message: 'Invalid month steps payload.');
    });
  }
}

/// Offline-first steps repository exposing reactive Drift [Stream]s so the Home
/// screen updates immediately from local SQLite and reconciles with server state.
class StepsRepository {
  const StepsRepository({
    required UserDatabase database,
    required StepsRemoteDataSource remote,
  })  : _db = database,
        _remote = remote;

  final UserDatabase _db;
  final StepsRemoteDataSource _remote;

  /// Reactive stream of today's [StepDayRow] in [profileTimezone].
  Stream<StepDayRow?> watchToday({
    required String profileTimezone,
    DateTime? nowUtc,
  }) {
    final today = TimezoneDayCalculator.localDateString(
      nowUtc ?? DateTime.now().toUtc(),
      profileTimezone,
    );
    return _db.stepDaysDao.watchDay(today);
  }

  /// Reactive stream of the 7-day window ending on today in [profileTimezone].
  Stream<List<StepDayRow>> watchWeek({
    required String profileTimezone,
    DateTime? nowUtc,
  }) {
    final dates = TimezoneDayCalculator.lastNDays(
      nowUtc ?? DateTime.now().toUtc(),
      profileTimezone,
      days: 7,
    );
    return _db.stepDaysDao.watchRange(dates.first, dates.last);
  }

  /// Reactive stream of all stored days in a `yyyy-MM` calendar month.
  Stream<List<StepDayRow>> watchMonth(String yearMonth) {
    final range = TimezoneDayCalculator.monthDateRange(yearMonth);
    return _db.stepDaysDao.watchRange(range.startDate, range.endDate);
  }

  /// Reactive stream of pending rows awaiting upload.
  Stream<int> watchPendingCount() => _db.stepDaysDao.watchPendingCount();

  /// Reconciles local Drift rows with the server's authoritative view
  /// (`GET /steps/today` and `GET /steps/week`).
  Future<Result<ServerTodaySteps>> reconcileWithServer({
    CancelToken? cancelToken,
  }) async {
    final todayRes = await _remote.getToday(cancelToken: cancelToken);
    final weekRes = await _remote.getWeek(cancelToken: cancelToken);
    final nowUtc = DateTime.now().toUtc();

    if (weekRes case Success(data: final days)) {
      for (final day in days) {
        final date = day['date'] as String?;
        final steps = (day['steps'] as num?)?.toInt();
        if (date == null || steps == null) continue;

        final existing = await _db.stepDaysDao.getByDate(date);
        // Never overwrite unsynced pending rows that have newer local steps.
        if (existing != null &&
            existing.syncStatus == StepDaySyncStatus.pending &&
            existing.totalSteps >= steps) {
          continue;
        }

        final source =
            (day['source'] as String?) ?? existing?.source ?? 'pedometer';
        final isManual = day['is_manual'] as bool? ?? existing?.isManual ?? false;
        final distanceM =
            (day['distance_m'] as num?)?.toInt() ?? existing?.distanceM;
        final calories =
            (day['calories'] as num?)?.toInt() ?? existing?.calories;
        final activeMinutes =
            (day['active_minutes'] as num?)?.toInt() ?? existing?.activeMinutes;
        final hourly = existing?.hourly ?? const <HourlyStepBucket>[];
        final hash = StepDayRow.computeContentHash(
          date: date,
          totalSteps: steps,
          distanceM: distanceM,
          calories: calories,
          activeMinutes: activeMinutes,
          source: source,
          isManual: isManual,
          hourly: hourly,
        );

        final serverValidation = (day['validation_status'] as String?)
            ?.toLowerCase();
        final resolvedStatus = switch (serverValidation) {
          'held' => StepDaySyncStatus.held,
          'rejected' => StepDaySyncStatus.rejected,
          'clean' || 'approved' => StepDaySyncStatus.synced,
          _ => existing?.isHeld == true || existing?.isRejected == true
              ? existing!.syncStatus
              : StepDaySyncStatus.synced,
        };

        await _db.stepDaysDao.upsert(
          StepDayRow(
            date: date,
            totalSteps: steps,
            distanceM: distanceM,
            calories: calories,
            activeMinutes: activeMinutes,
            hourlyJson: existing?.hourlyJson ?? '[]',
            source: source,
            isManual: isManual,
            isCorrection: false,
            contentHash: hash,
            syncStatus: resolvedStatus,
            validationMessage: resolvedStatus == StepDaySyncStatus.synced
                ? null
                : existing?.validationMessage,
            attempts: 0,
            updatedAt: nowUtc,
          ),
        );
      }
    }

    return todayRes;
  }
}

final stepsRemoteDataSourceProvider = Provider<StepsRemoteDataSource>(
  (ref) => DioStepsRemoteDataSource(ref.watch(apiClientProvider)),
);

final stepsRepositoryProvider = Provider<StepsRepository>((ref) {
  return StepsRepository(
    database: ref.watch(userDatabaseProvider),
    remote: ref.watch(stepsRemoteDataSourceProvider),
  );
});
