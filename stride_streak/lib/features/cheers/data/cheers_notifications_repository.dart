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
    required this.type, // clap | fire | muscle | heart
    this.readAt,
    this.createdAt,
  });

  final int id;
  final int senderId;
  final String senderName;
  final String? senderUsername;
  final String? senderAvatarUrl;
  final String type;
  final DateTime? readAt;
  final DateTime? createdAt;

  factory ApiCheer.fromJson(Map<String, dynamic> json) {
    final sender = json['sender'] is Map
        ? (json['sender'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final readRaw = json['read_at'] as String?;
    final createdRaw = json['created_at'] as String?;
    return ApiCheer(
      id: (json['id'] as num?)?.toInt() ?? 0,
      senderId: (sender['id'] ?? json['sender_id'] as num?)?.toInt() ?? 0,
      senderName: (sender['name'] as String?) ?? '',
      senderUsername: sender['username'] as String?,
      senderAvatarUrl: sender['avatar_url'] as String?,
      type: (json['type'] as String?) ?? 'fire',
      readAt: readRaw != null ? DateTime.tryParse(readRaw)?.toUtc() : null,
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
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
    this.readAt,
    this.createdAt,
  });

  final int id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  factory ApiNotificationItem.fromJson(Map<String, dynamic> json) {
    final payload = json['data'] is Map
        ? (json['data'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final readRaw = json['read_at'] as String?;
    final createdRaw = json['created_at'] as String?;
    return ApiNotificationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: (json['type'] as String?) ?? 'general',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      payload: payload,
      readAt: readRaw != null ? DateTime.tryParse(readRaw)?.toUtc() : null,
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
  Future<Result<ApiCheer>> sendCheer(int userId, {String type = 'fire'});
  Future<Result<Paginated<ApiCheer>>> getReceivedCheers({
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
  Future<Result<ApiCheer>> sendCheer(int userId, {String type = 'fire'}) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/users/$userId/cheers',
        data: <String, dynamic>{'type': type},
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
      return Paginated<ApiCheer>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiCheer.fromJson(_asMap(raw)),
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
  Future<Result<ApiCheer>> sendCheer(int userId, {String type = 'fire'}) async =>
      Success(ApiCheer(id: 1, senderId: 1, senderName: 'You', type: type));

  @override
  Future<Result<Paginated<ApiCheer>>> getReceivedCheers({
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiCheer>.empty());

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
