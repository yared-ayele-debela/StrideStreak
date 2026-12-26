import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/user_database.dart';
import '../../../core/db/user_database_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/app_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/network/result.dart';
import '../../steps/data/step_sync_service.dart';

@immutable
class ApiWalk {
  const ApiWalk({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.distanceM,
    required this.durationSeconds,
    this.steps = 0,
    this.calories = 0,
    this.routePoints = const <Map<String, dynamic>>[],
    this.title,
  });

  final int id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceM;
  final int durationSeconds;
  final int steps;
  final int calories;
  final List<Map<String, dynamic>> routePoints;
  final String? title;

  factory ApiWalk.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawRoute = data['route'] ?? data['points'];
    final points = rawRoute is List
        ? rawRoute
              .whereType<Map>()
              .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
              .toList(growable: false)
        : const <Map<String, dynamic>>[];

    return ApiWalk(
      id: (data['id'] as num?)?.toInt() ?? 0,
      startedAt:
          DateTime.tryParse(data['started_at']?.toString() ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      endedAt:
          DateTime.tryParse(data['ended_at']?.toString() ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      distanceM: (data['distance_m'] as num?)?.toInt() ?? 0,
      durationSeconds: (() {
        final rawDuration = data['duration_s'] ?? data['duration_seconds'];
        return (rawDuration as num?)?.toInt() ?? 0;
      })(),
      steps: (data['steps'] as num?)?.toInt() ?? 0,
      calories: (data['calories'] as num?)?.toInt() ?? 0,
      routePoints: points,
      title: data['title'] as String?,
    );
  }
}

abstract interface class WalksRepository {
  /// Uploads a finished walk (`POST /walks`). On transient network/5xx failure,
  /// automatically queues the walk in Drift `pending_walks` for backoff retry!
  Future<Result<ApiWalk>> uploadOrQueueWalk({
    required String localId,
    required Map<String, dynamic> payload,
  });

  /// Flushes due offline-queued walks from Drift using the same exponential
  /// backoff schedule as [StepSyncService] (30s, 2m, 10m, 1h).
  Future<int> flushPendingWalks({DateTime? nowUtc});

  Future<Result<Paginated<ApiWalk>>> getWalks({
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<Map<String, dynamic>>> getStats({CancelToken? cancelToken});
  Future<Result<ApiWalk>> getWalk(int walkId, {CancelToken? cancelToken});
  Future<Result<void>> deleteWalk(int walkId);
  Future<Result<Map<String, dynamic>>> postWalkToFeed(
    int walkId, {
    String? caption,
    String visibility = 'followers',
  });
}

class RemoteWalksRepository implements WalksRepository {
  const RemoteWalksRepository({
    required ApiClient api,
    required UserDatabase db,
  }) : _api = api,
       _db = db;

  final ApiClient _api;
  final UserDatabase _db;

  @override
  Future<Result<ApiWalk>> uploadOrQueueWalk({
    required String localId,
    required Map<String, dynamic> payload,
  }) async {
    final result = await guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/walks',
        data: payload,
      );
      return ApiWalk.fromJson(res.data ?? const <String, dynamic>{});
    });

    if (result case Failure(
      error: final err,
    ) when err is NetworkException || err is ServerException) {
      await _db.pendingWalksDao.enqueue(
        id: localId,
        payloadJson: jsonEncode(payload),
      );
    }

    return result;
  }

  @override
  Future<int> flushPendingWalks({DateTime? nowUtc}) async {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final due = await _db.pendingWalksDao.getDue(nowUtc: now);
    var uploaded = 0;

    for (final row in due) {
      final payload = jsonDecode(row.payloadJson) as Map<String, dynamic>;
      final res = await guard(() async {
        final response = await _api.post<Map<String, dynamic>>(
          '/walks',
          data: payload,
        );
        return ApiWalk.fromJson(response.data ?? const <String, dynamic>{});
      });

      switch (res) {
        case Success():
          await _db.pendingWalksDao.delete(row.id);
          uploaded++;
        case Failure(error: final err):
          if (err is UnauthorizedException) {
            return uploaded;
          }
          final nextAttempt = row.attempts + 1;
          final backoff = StepSyncService.computeBackoff(nextAttempt);
          await _db.pendingWalksDao.markFailed(
            id: row.id,
            attempts: nextAttempt,
            nextRetryAt: now.add(backoff),
            error: err.message,
          );
      }
    }

    return uploaded;
  }

  @override
  Future<Result<Paginated<ApiWalk>>> getWalks({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/walks',
        queryParameters: <String, dynamic>{
          if (cursor != null) 'cursor': cursor,
        },
        cancelToken: cancelToken,
      );
      return Paginated<ApiWalk>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiWalk.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<Map<String, dynamic>>> getStats({CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/walks/stats',
        cancelToken: cancelToken,
      );
      final data = res.data?['data'] ?? res.data;
      return _asMap(data);
    });
  }

  @override
  Future<Result<ApiWalk>> getWalk(int walkId, {CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/walks/$walkId',
        cancelToken: cancelToken,
      );
      return ApiWalk.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<void>> deleteWalk(int walkId) =>
      guard(() => _api.delete<void>('/walks/$walkId'));

  @override
  Future<Result<Map<String, dynamic>>> postWalkToFeed(
    int walkId, {
    String? caption,
    String visibility = 'followers',
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/walks/$walkId/post',
        data: <String, dynamic>{
          'visibility': visibility,
          if (caption != null && caption.trim().isNotEmpty)
            'caption': caption.trim(),
        },
      );
      return _asMap(res.data?['data'] ?? res.data);
    });
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }
}

class MockWalksRepository implements WalksRepository {
  const MockWalksRepository();

  @override
  Future<Result<ApiWalk>> uploadOrQueueWalk({
    required String localId,
    required Map<String, dynamic> payload,
  }) async {
    final now = DateTime.now().toUtc();
    return Success(
      ApiWalk(
        id: 1,
        startedAt: now.subtract(const Duration(minutes: 20)),
        endedAt: now,
        distanceM: (payload['distance_m'] as num?)?.toInt() ?? 1500,
        durationSeconds: (payload['duration_seconds'] as num?)?.toInt() ?? 1200,
      ),
    );
  }

  @override
  Future<int> flushPendingWalks({DateTime? nowUtc}) async => 0;

  @override
  Future<Result<Paginated<ApiWalk>>> getWalks({
    String? cursor,
    CancelToken? cancelToken,
  }) async => Success(Paginated<ApiWalk>.empty());

  @override
  Future<Result<Map<String, dynamic>>> getStats({
    CancelToken? cancelToken,
  }) async => const Success(<String, dynamic>{});

  @override
  Future<Result<ApiWalk>> getWalk(
    int walkId, {
    CancelToken? cancelToken,
  }) async {
    final now = DateTime.now().toUtc();
    return Success(
      ApiWalk(
        id: walkId,
        startedAt: now.subtract(const Duration(minutes: 20)),
        endedAt: now,
        distanceM: 1500,
        durationSeconds: 1200,
      ),
    );
  }

  @override
  Future<Result<void>> deleteWalk(int walkId) async => const Success(null);

  @override
  Future<Result<Map<String, dynamic>>> postWalkToFeed(
    int walkId, {
    String? caption,
    String visibility = 'followers',
  }) async => const Success(<String, dynamic>{'id': 1});
}

final walksRepositoryProvider = Provider<WalksRepository>((ref) {
  return RemoteWalksRepository(
    api: ref.watch(apiClientProvider),
    db: ref.watch(userDatabaseProvider),
  );
});
