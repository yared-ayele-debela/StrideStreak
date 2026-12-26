import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/network/result.dart';

@immutable
class ApiChallengeParticipant {
  const ApiChallengeParticipant({
    required this.userId,
    required this.name,
    this.username,
    this.avatarUrl,
    required this.status,
    required this.totalSteps,
    this.rank = 1,
  });

  final int userId;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String status; // invited | accepted | declined
  final int totalSteps;
  final int rank;

  factory ApiChallengeParticipant.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? (json['user'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return ApiChallengeParticipant(
      userId: (user['id'] ?? json['user_id'] as num?)?.toInt() ?? 0,
      name: (user['name'] ?? json['name'])?.toString() ?? '',
      username: (user['username'] ?? json['username'])?.toString(),
      avatarUrl: (user['avatar_url'] ?? json['avatar_url'])?.toString(),
      status: (json['status'] as String?) ?? 'accepted',
      totalSteps: (json['total_steps'] ?? json['steps'] as num?)?.toInt() ?? 0,
      rank: (json['rank'] as num?)?.toInt() ?? 1,
    );
  }
}

@immutable
class ApiChallenge {
  const ApiChallenge({
    required this.id,
    required this.title,
    required this.status,
    required this.durationDays,
    this.inviteCode,
    this.startsAt,
    this.endsAt,
    this.winnerUserId,
    this.participants = const <ApiChallengeParticipant>[],
  });

  final int id;
  final String title;
  final String status; // pending | active | completed | cancelled
  final int durationDays;
  final String? inviteCode;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? winnerUserId;
  final List<ApiChallengeParticipant> participants;

  ApiChallenge copyWith({
    String? status,
    List<ApiChallengeParticipant>? participants,
  }) {
    return ApiChallenge(
      id: id,
      title: title,
      status: status ?? this.status,
      durationDays: durationDays,
      inviteCode: inviteCode,
      startsAt: startsAt,
      endsAt: endsAt,
      winnerUserId: winnerUserId,
      participants: participants ?? this.participants,
    );
  }

  factory ApiChallenge.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawParticipants = data['participants'];
    final participants = rawParticipants is List
        ? rawParticipants
              .whereType<Map>()
              .map(
                (m) => ApiChallengeParticipant.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(growable: false)
        : const <ApiChallengeParticipant>[];
    final startRaw = (data['starts_at'] ?? data['start_date'])?.toString();
    final endRaw = (data['ends_at'] ?? data['end_date'])?.toString();

    return ApiChallenge(
      id: (data['id'] as num?)?.toInt() ?? 0,
      title: (data['title'] ?? data['name'])?.toString() ?? 'Step Challenge',
      status: (data['status'] as String?) ?? 'active',
      durationDays: (data['duration_days'] as num?)?.toInt() ?? 7,
      inviteCode: (data['invite_code'] ?? data['share_code'])?.toString(),
      startsAt: startRaw != null ? DateTime.tryParse(startRaw)?.toUtc() : null,
      endsAt: endRaw != null ? DateTime.tryParse(endRaw)?.toUtc() : null,
      winnerUserId: (data['winner_user_id'] as num?)?.toInt(),
      participants: participants,
    );
  }
}

@immutable
class ApiChallengeShareLink {
  const ApiChallengeShareLink({
    required this.code,
    required this.webUrl,
    required this.deepLink,
  });

  final String code;
  final String webUrl;
  final String deepLink;

  factory ApiChallengeShareLink.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    return ApiChallengeShareLink(
      code: (data['code'] as String?) ?? '',
      webUrl: (data['web_url'] ?? data['url'])?.toString() ?? '',
      deepLink: (data['deep_link'] as String?) ?? '',
    );
  }
}

abstract interface class ChallengesRepository {
  Future<Result<Paginated<ApiChallenge>>> listChallenges({
    String? status,
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  });

  Future<Result<ApiChallenge>> createChallenge({
    required String title,
    required int durationDays,
    required List<int> inviteeIds,
  });

  Future<Result<ApiChallenge>> getChallenge(
    int challengeId, {
    CancelToken? cancelToken,
  });

  Future<Result<ApiChallenge>> acceptChallenge(int challengeId);
  Future<Result<void>> declineChallenge(int challengeId);
  Future<Result<void>> cancelChallenge(int challengeId);
  Future<Result<void>> inviteUsers(int challengeId, List<int> userIds);
  Future<Result<ApiChallengeShareLink>> getShareLink(int challengeId);
}

class RemoteChallengesRepository implements ChallengesRepository {
  const RemoteChallengesRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<Paginated<ApiChallenge>>> listChallenges({
    String? status,
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/challenges',
        queryParameters: <String, dynamic>{
          if (status != null) 'status': status,
          'per_page': perPage,
          if (cursor != null) 'cursor': cursor,
        },
        cancelToken: cancelToken,
      );
      return Paginated<ApiChallenge>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiChallenge.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<ApiChallenge>> createChallenge({
    required String title,
    required int durationDays,
    required List<int> inviteeIds,
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/challenges',
        data: <String, dynamic>{
          'name': title.trim(),
          'duration_days': durationDays,
          'friend_ids': inviteeIds,
        },
      );
      return ApiChallenge.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<ApiChallenge>> getChallenge(
    int challengeId, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/challenges/$challengeId',
        cancelToken: cancelToken,
      );
      return ApiChallenge.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<ApiChallenge>> acceptChallenge(int challengeId) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/challenges/$challengeId/accept',
      );
      return ApiChallenge.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<void>> declineChallenge(int challengeId) =>
      guard(() => _api.post<void>('/challenges/$challengeId/decline'));

  @override
  Future<Result<void>> cancelChallenge(int challengeId) =>
      guard(() => _api.post<void>('/challenges/$challengeId/cancel'));

  @override
  Future<Result<void>> inviteUsers(int challengeId, List<int> userIds) {
    return guard(() async {
      await _api.post<void>(
        '/challenges/$challengeId/invite',
        data: <String, dynamic>{'friend_ids': userIds},
      );
    });
  }

  @override
  Future<Result<ApiChallengeShareLink>> getShareLink(int challengeId) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/challenges/$challengeId/share',
      );
      return ApiChallengeShareLink.fromJson(
        res.data ?? const <String, dynamic>{},
      );
    });
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }
}

class MockChallengesRepository implements ChallengesRepository {
  const MockChallengesRepository();

  @override
  Future<Result<Paginated<ApiChallenge>>> listChallenges({
    String? status,
    String? cursor,
    int perPage = 20,
    CancelToken? cancelToken,
  }) async => Success(Paginated<ApiChallenge>.empty());

  @override
  Future<Result<ApiChallenge>> createChallenge({
    required String title,
    required int durationDays,
    required List<int> inviteeIds,
  }) async => Success(
    ApiChallenge(
      id: 1,
      title: title,
      status: 'pending',
      durationDays: durationDays,
    ),
  );

  @override
  Future<Result<ApiChallenge>> getChallenge(
    int challengeId, {
    CancelToken? cancelToken,
  }) async => Success(
    ApiChallenge(
      id: challengeId,
      title: 'Weekend Sprint',
      status: 'active',
      durationDays: 3,
    ),
  );

  @override
  Future<Result<ApiChallenge>> acceptChallenge(int challengeId) async =>
      Success(
        ApiChallenge(
          id: challengeId,
          title: 'Weekend Sprint',
          status: 'active',
          durationDays: 3,
        ),
      );

  @override
  Future<Result<void>> declineChallenge(int challengeId) async =>
      const Success(null);

  @override
  Future<Result<void>> cancelChallenge(int challengeId) async =>
      const Success(null);

  @override
  Future<Result<void>> inviteUsers(int challengeId, List<int> userIds) async =>
      const Success(null);

  @override
  Future<Result<ApiChallengeShareLink>> getShareLink(int challengeId) async =>
      Success(
        ApiChallengeShareLink(
          code: 'DEMO$challengeId',
          webUrl: 'https://stridestreak.app/c/DEMO$challengeId',
          deepLink: 'stridestreak://challenge/$challengeId',
        ),
      );
}

final challengesRepositoryProvider = Provider<ChallengesRepository>((ref) {
  return RemoteChallengesRepository(ref.watch(apiClientProvider));
});
