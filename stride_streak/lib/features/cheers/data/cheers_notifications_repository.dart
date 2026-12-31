import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/network/result.dart';

@immutable
class ApiCheer {
  const ApiCheer({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.senderUsername,
    this.senderAvatarUrl,
    this.toUserId,
    this.postId,
    this.streakDays,
    this.date,
    required this.type, // clap | fire | muscle | heart
    this.isRead = false,
    this.readAt,
    this.createdAt,
  });

  final int id;
  final int senderId;
  final String senderName;
  final String? senderUsername;
  final String? senderAvatarUrl;
  final int? toUserId;
  final int? postId;
  final int? streakDays;
  final String? date;
  final String type;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? createdAt;

  factory ApiCheer.fromJson(Map<String, dynamic> json) {
    final rawSender = json['from_user'] ?? json['sender'];
    final sender = rawSender is Map
        ? rawSender.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final readRaw = json['read_at'] as String?;
    final readAt =
        readRaw != null ? DateTime.tryParse(readRaw)?.toUtc() : null;
    final createdRaw = json['created_at'] as String?;
    return ApiCheer(
      id: (json['id'] as num?)?.toInt() ?? 0,
      senderId: (sender['id'] ?? json['from_user_id'] ?? json['sender_id'] as num?)
              ?.toInt() ??
          0,
      senderName: (sender['name'] as String?) ?? '',
      senderUsername: sender['username'] as String?,
      senderAvatarUrl: sender['avatar_url'] as String?,
      toUserId: (json['to_user_id'] as num?)?.toInt(),
      postId: (json['post_id'] as num?)?.toInt(),
      streakDays: (json['streak_days'] as num?)?.toInt(),
      date: json['date'] as String?,
      type: (json['type'] as String?) ?? 'fire',
      isRead: json['read'] as bool? ?? readAt != null,
      readAt: readAt,
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
    );
  }
}

/// Grouped cheers entry returned by `GET /api/v1/cheers/received`.
@immutable
class ApiCheerGroup {
  const ApiCheerGroup({
    required this.date,
    required this.targetKey,
    this.postId,
    this.streakDays = 0,
    this.count = 0,
    this.unreadCount = 0,
    this.latestAt,
    this.cheers = const <ApiCheer>[],
  });

  final String date;
  final String targetKey;
  final int? postId;
  final int streakDays;
  final int count;
  final int unreadCount;
  final DateTime? latestAt;
  final List<ApiCheer> cheers;

  factory ApiCheerGroup.fromJson(Map<String, dynamic> json) {
    final rawCheers = json['cheers'];
    final cheers = rawCheers is List
        ? rawCheers
            .whereType<Map>()
            .map(
              (m) => ApiCheer.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <ApiCheer>[];
    final latestRaw = json['latest_at'] as String?;
    return ApiCheerGroup(
      date: (json['date'] as String?) ?? '',
      targetKey: (json['target_key'] as String?) ?? 'profile',
      postId: (json['post_id'] as num?)?.toInt(),
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? cheers.length,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      latestAt:
          latestRaw != null ? DateTime.tryParse(latestRaw)?.toUtc() : null,
      cheers: cheers,
    );
  }
}

@immutable
class ApiNotificationItem {
  const ApiNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.payload = const <String, dynamic>{},
    this.actorId,
    this.actorName,
    this.actorUsername,
    this.actorAvatarUrl,
    this.section = 'earlier',
    this.groupKey,
    this.read = false,
    this.readAt,
    this.createdAt,
  });

  final int id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final int? actorId;
  final String? actorName;
  final String? actorUsername;
  final String? actorAvatarUrl;
  final String section; // today | this_week | earlier
  final String? groupKey;
  final bool read;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => read || readAt != null;

  factory ApiNotificationItem.fromJson(Map<String, dynamic> json) {
    final payload = json['data'] is Map
        ? (json['data'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final actor = json['actor'] is Map
        ? (json['actor'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final readRaw = json['read_at'] as String?;
    final readAt =
        readRaw != null ? DateTime.tryParse(readRaw)?.toUtc() : null;
    final createdRaw = json['created_at'] as String?;
    return ApiNotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: (json['type'] as String?) ?? 'general',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      payload: payload,
      actorId: (actor['id'] as num?)?.toInt(),
      actorName: actor['name'] as String?,
      actorUsername: actor['username'] as String?,
      actorAvatarUrl: actor['avatar_url'] as String?,
      section: (json['section'] as String?) ?? 'earlier',
      groupKey: json['group_key'] as String?,
      read: json['read'] as bool? ?? readAt != null,
      readAt: readAt,
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
    );
  }
}

@immutable
class UnreadCountsState {
  const UnreadCountsState({
    this.unreadNotifications = 0,
    this.unreadCheers = 0,
    this.unseenBadges = 0,
  });

  final int unreadNotifications;
  final int unreadCheers;
  final int unseenBadges;

  int get totalSocialBadge => unreadNotifications + unreadCheers;

  UnreadCountsState copyWith({
    int? unreadNotifications,
    int? unreadCheers,
    int? unseenBadges,
  }) {
    return UnreadCountsState(
      unreadNotifications: unreadNotifications ?? this.unreadNotifications,
      unreadCheers: unreadCheers ?? this.unreadCheers,
      unseenBadges: unseenBadges ?? this.unseenBadges,
    );
  }
}

abstract interface class CheersNotificationsRepository {
  Future<Result<ApiCheer>> sendCheer(
    int userId, {
    String type = 'fire',
    int? postId,
  });
  Future<Result<Paginated<ApiCheer>>> getReceivedCheers({
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<Paginated<ApiCheerGroup>>> getReceivedCheerGroups({
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<int>> getUnreadCheersCount({CancelToken? cancelToken});
  Future<Result<void>> markCheersRead();

  Future<Result<Paginated<ApiNotificationItem>>> getNotifications({
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<int>> getUnreadNotificationsCount({CancelToken? cancelToken});
  Future<Result<void>> markNotificationRead(int notificationId);
  Future<Result<void>> markAllNotificationsRead();
  Future<Result<void>> deleteNotification(int notificationId);

  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  });
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> settings,
  );
}

class RemoteCheersNotificationsRepository
    implements CheersNotificationsRepository {
  const RemoteCheersNotificationsRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<ApiCheer>> sendCheer(
    int userId, {
    String type = 'fire',
    int? postId,
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/users/$userId/cheers',
        data: <String, dynamic>{
          'type': type,
          if (postId != null) 'post_id': postId,
        },
      );
      return ApiCheer.fromJson(_unwrap(res.data));
    });
  }

  @override
  Future<Result<Paginated<ApiCheer>>> getReceivedCheers({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/cheers/received',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      final body = res.data ?? const <String, dynamic>{};
      final rawData = body['data'];
      final flattened = <ApiCheer>[];
      if (rawData is List) {
        for (final item in rawData) {
          final map = _asMap(item);
          if (map['cheers'] is List) {
            final group = ApiCheerGroup.fromJson(map);
            flattened.addAll(group.cheers);
          } else {
            flattened.add(ApiCheer.fromJson(map));
          }
        }
      }
      final meta = _asMap(body['meta']);
      final nextCursor = meta['next_cursor'] as String?;
      return Paginated<ApiCheer>(
        items: flattened,
        nextCursor: nextCursor,
        hasMore: meta['has_more'] as bool? ?? (nextCursor != null),
      );
    });
  }

  @override
  Future<Result<Paginated<ApiCheerGroup>>> getReceivedCheerGroups({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/cheers/received',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiCheerGroup>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiCheerGroup.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<int>> getUnreadCheersCount({CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/cheers/unread-count',
        cancelToken: cancelToken,
      );
      final map = _unwrap(res.data);
      return (map['unread_count'] ?? map['count'] as num?)?.toInt() ?? 0;
    });
  }

  @override
  Future<Result<void>> markCheersRead() =>
      guard(() => _api.post<void>('/cheers/mark-read'));

  @override
  Future<Result<Paginated<ApiNotificationItem>>> getNotifications({
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/notifications',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiNotificationItem>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiNotificationItem.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<int>> getUnreadNotificationsCount({CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/notifications/unread-count',
        cancelToken: cancelToken,
      );
      final map = _unwrap(res.data);
      return (map['unread_count'] ?? map['count'] as num?)?.toInt() ?? 0;
    });
  }

  @override
  Future<Result<void>> markNotificationRead(int notificationId) =>
      guard(() => _api.post<void>('/notifications/$notificationId/read'));

  @override
  Future<Result<void>> markAllNotificationsRead() =>
      guard(() => _api.post<void>('/notifications/read-all'));

  @override
  Future<Result<void>> deleteNotification(int notificationId) =>
      guard(() => _api.delete<void>('/notifications/$notificationId'));

  @override
  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/me/notification-settings',
        cancelToken: cancelToken,
      );
      return _unwrap(res.data);
    });
  }

  @override
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> settings,
  ) {
    return guard(() async {
      final res = await _api.patch<Map<String, dynamic>>(
        '/me/notification-settings',
        data: settings,
      );
      return _unwrap(res.data);
    });
  }

  static Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }

  static Map<String, dynamic> _unwrap(Object? raw) {
    final map = _asMap(raw);
    return map['data'] is Map ? _asMap(map['data']) : map;
  }
}

class MockCheersNotificationsRepository
    implements CheersNotificationsRepository {
  const MockCheersNotificationsRepository();

  @override
  Future<Result<ApiCheer>> sendCheer(
    int userId, {
    String type = 'fire',
    int? postId,
  }) async =>
      Success(
        ApiCheer(
          id: 1,
          senderId: 1,
          senderName: 'You',
          toUserId: userId,
          postId: postId,
          type: type,
        ),
      );

  @override
  Future<Result<Paginated<ApiCheer>>> getReceivedCheers({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiCheer>.empty());

  @override
  Future<Result<Paginated<ApiCheerGroup>>> getReceivedCheerGroups({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiCheerGroup>.empty());

  @override
  Future<Result<int>> getUnreadCheersCount({CancelToken? cancelToken}) async =>
      const Success(0);

  @override
  Future<Result<void>> markCheersRead() async => const Success(null);

  @override
  Future<Result<Paginated<ApiNotificationItem>>> getNotifications({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiNotificationItem>.empty());

  @override
  Future<Result<int>> getUnreadNotificationsCount({
    CancelToken? cancelToken,
  }) async =>
      const Success(0);

  @override
  Future<Result<void>> markNotificationRead(int notificationId) async =>
      const Success(null);

  @override
  Future<Result<void>> markAllNotificationsRead() async => const Success(null);

  @override
  Future<Result<void>> deleteNotification(int notificationId) async =>
      const Success(null);

  @override
  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  }) async =>
      const Success(<String, dynamic>{});

  @override
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> settings,
  ) async =>
      Success(settings);
}

final cheersNotificationsRepositoryProvider =
    Provider<CheersNotificationsRepository>((ref) {
  return RemoteCheersNotificationsRepository(ref.watch(apiClientProvider));
});

/// Keeps bottom-bar badge counters synchronized from server endpoints on resume
/// and from Reverb `users.{id}` events in real time.
class UnreadCountsController extends Notifier<UnreadCountsState> {
  @override
  UnreadCountsState build() => const UnreadCountsState();

  Future<void> refreshFromServer() async {
    final repo = ref.read(cheersNotificationsRepositoryProvider);
    final results = await Future.wait<Result<int>>([
      repo.getUnreadNotificationsCount(),
      repo.getUnreadCheersCount(),
    ]);
    state = state.copyWith(
      unreadNotifications: results[0].dataOrNull ?? state.unreadNotifications,
      unreadCheers: results[1].dataOrNull ?? state.unreadCheers,
    );
  }

  void syncFromServerCounts({int? unreadNotifications, int? unreadCheers}) {
    state = state.copyWith(
      unreadNotifications: unreadNotifications ?? state.unreadNotifications,
      unreadCheers: unreadCheers ?? state.unreadCheers,
    );
  }

  void incrementCheers({int delta = 1}) {
    state = state.copyWith(unreadCheers: state.unreadCheers + delta);
  }

  void incrementNotifications({int delta = 1}) {
    state = state.copyWith(
      unreadNotifications: state.unreadNotifications + delta,
    );
  }

  void incrementUnseenBadges({int delta = 1}) {
    state = state.copyWith(unseenBadges: state.unseenBadges + delta);
  }

  void clearCheers() => state = state.copyWith(unreadCheers: 0);
  void clearNotifications() => state = state.copyWith(unreadNotifications: 0);
}

final unreadCountsProvider =
    NotifierProvider<UnreadCountsController, UnreadCountsState>(
  UnreadCountsController.new,
);
