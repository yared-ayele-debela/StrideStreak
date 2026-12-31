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
    this.todaySteps = 0,
    this.streak = 0,
    this.isMe = false,
    this.rank = 0,
  });

  final int userId;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String status; // invited | accepted | declined
  final int totalSteps;
  final int todaySteps;
  final int streak;
  final bool isMe;
  final int rank; // 0 when not ranked yet (invited/declined)

  factory ApiChallengeParticipant.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? (json['user'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final streakMap = user['streak'] is Map
        ? (user['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return ApiChallengeParticipant(
      userId: (user['id'] ?? json['user_id'] as num?)?.toInt() ?? 0,
      name: (user['name'] ?? json['name'])?.toString() ?? '',
      username: (user['username'] ?? json['username'])?.toString(),
      avatarUrl: (user['avatar_url'] ?? json['avatar_url'])?.toString(),
      status: (json['status'] as String?) ?? 'accepted',
      totalSteps: (json['total_steps'] ?? json['steps'] as num?)?.toInt() ?? 0,
      todaySteps: (json['today_steps'] as num?)?.toInt() ?? 0,
      streak: (streakMap['current'] as num?)?.toInt() ?? 0,
      isMe: json['is_me'] as bool? ?? false,
      rank: (json['rank'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class ApiChallengeDayBreakdown {
  const ApiChallengeDayBreakdown({
    required this.date,
    required this.stepsByUserId,
  });

  final String date;
  final Map<int, int> stepsByUserId;

  factory ApiChallengeDayBreakdown.fromJson(Map<String, dynamic> json) {
    final raw = json['participants'];
    final map = <int, int>{};
    if (raw is List) {
      for (final item in raw.whereType<Map>()) {
        final uid = (item['user_id'] as num?)?.toInt();
        final steps = (item['steps'] as num?)?.toInt() ?? 0;
        if (uid != null) map[uid] = steps;
      }
    }
    return ApiChallengeDayBreakdown(
      date: (json['date'] as String?) ?? '',
      stepsByUserId: map,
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
    this.type = 'group',
    this.creatorId,
    this.creatorName,
    this.inviteCode,
    this.shareUrl,
    this.deepLink,
    this.startsAt,
    this.endsAt,
    this.winnerUserId,
    this.leaderId,
    this.isTie = false,
    this.timeLeftSeconds = 0,
    this.participantsCount = 0,
    this.myStatus,
    this.participants = const <ApiChallengeParticipant>[],
    this.daysBreakdown = const <ApiChallengeDayBreakdown>[],
  });

  final int id;
  final String title;
  final String status; // pending | active | completed | cancelled
  final int durationDays;
  final String type; // duel | group
  final int? creatorId;
  final String? creatorName;
  final String? inviteCode;
  final String? shareUrl;
  final String? deepLink;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? winnerUserId;
  final int? leaderId;
  final bool isTie;
  final int timeLeftSeconds;
  final int participantsCount;
  final String? myStatus;
  final List<ApiChallengeParticipant> participants;
  final List<ApiChallengeDayBreakdown> daysBreakdown;

  ApiChallenge copyWith({
    String? status,
    List<ApiChallengeParticipant>? participants,
  }) {
    return ApiChallenge(
      id: id,
      title: title,
      status: status ?? this.status,
      durationDays: durationDays,
      type: type,
      creatorId: creatorId,
      creatorName: creatorName,
      inviteCode: inviteCode,
      shareUrl: shareUrl,
      deepLink: deepLink,
      startsAt: startsAt,
      endsAt: endsAt,
      winnerUserId: winnerUserId,
      leaderId: leaderId,
      isTie: isTie,
      timeLeftSeconds: timeLeftSeconds,
      participantsCount: participantsCount,
      myStatus: myStatus,
      participants: participants ?? this.participants,
      daysBreakdown: daysBreakdown,
    );
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    // Parse date-only `YYYY-MM-DD` directly as UTC midnight to prevent local-tz shifts.
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) {
      return DateTime.tryParse('${raw}T00:00:00Z');
    }
    return DateTime.tryParse(raw)?.toUtc();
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
    final rawDays = data['days_breakdown'];
    final daysBreakdown = rawDays is List
        ? rawDays
              .whereType<Map>()
              .map(
                (m) => ApiChallengeDayBreakdown.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(growable: false)
        : const <ApiChallengeDayBreakdown>[];
    final creator = data['creator'] is Map
        ? (data['creator'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final startRaw = (data['starts_at'] ?? data['start_date'])?.toString();
    final endRaw = (data['ends_at'] ?? data['end_date'])?.toString();

    return ApiChallenge(
      id: (data['id'] as num?)?.toInt() ?? 0,
      title: (data['title'] ?? data['name'])?.toString() ?? 'Step Challenge',
      status: (data['status'] as String?) ?? 'active',
      durationDays: (data['duration_days'] as num?)?.toInt() ?? 7,
      type: (data['type'] as String?) ?? 'group',
      creatorId: (data['creator_id'] as num?)?.toInt(),
      creatorName: creator['name'] as String?,
      inviteCode: (data['invite_code'] ?? data['share_code'])?.toString(),
      shareUrl: data['share_url'] as String?,
      deepLink: data['deep_link'] as String?,
      startsAt: _parseDate(startRaw),
      endsAt: _parseDate(endRaw),
      winnerUserId:
          (data['winner_id'] ?? data['winner_user_id'] as num?)?.toInt(),
      leaderId: (data['leader_id'] as num?)?.toInt(),
      isTie: data['is_tie'] as bool? ?? false,
      timeLeftSeconds: (data['time_left_seconds'] as num?)?.toInt() ?? 0,
      participantsCount:
          (data['participants_count'] as num?)?.toInt() ?? participants.length,
      myStatus: data['my_status'] as String?,
      participants: participants,
      daysBreakdown: daysBreakdown,
    );
  }
}

@immutable
class ApiChallengeShareLink {
  const ApiChallengeShareLink({
    required this.code,
    required this.webUrl,
    required this.deepLink,
    this.challengeId,
  });

  final String code;
  final String webUrl;
  final String deepLink;
  final int? challengeId;

  factory ApiChallengeShareLink.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    return ApiChallengeShareLink(
      challengeId: (data['challenge_id'] as num?)?.toInt(),
      code: (data['code'] as String?) ?? '',
      webUrl: (data['share_url'] ?? data['web_url'] ?? data['url'])
              ?.toString() ??
          '',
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
    String? type,
    String? startDate,
  });

  Future<Result<ApiChallenge>> getChallenge(
    int challengeId, {
    CancelToken? cancelToken,
  });

  Future<Result<ApiChallenge>> resolveShareCode(
    String code, {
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
    String? type,
    String? startDate,
  }) {
    final resolvedType = type ?? (inviteeIds.length == 1 ? 'duel' : 'group');
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/challenges',
        data: <String, dynamic>{
          'name': title.trim(),
          'type': resolvedType,
          'duration_days': durationDays,
          'friend_ids': inviteeIds,
          if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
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
  Future<Result<ApiChallenge>> resolveShareCode(
    String code, {
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final origin = _api.dio.options.baseUrl
          .replaceAll(RegExp(r'/+$'), '')
          .replaceFirst(RegExp(r'/api/v1$'), '');
      final res = await _api.get<Map<String, dynamic>>(
        '$origin/c/${Uri.encodeComponent(code)}',
        options: ApiClient.publicOptions(),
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
    String? type,
    String? startDate,
  }) async => Success(
    ApiChallenge(
      id: 1,
      title: title,
      type: type ?? (inviteeIds.length == 1 ? 'duel' : 'group'),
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
  Future<Result<ApiChallenge>> resolveShareCode(
    String code, {
    CancelToken? cancelToken,
  }) async => Success(
    ApiChallenge(
      id: 125,
      title: 'Shared Challenge',
      status: 'pending',
      durationDays: 7,
      inviteCode: code,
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
