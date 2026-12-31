import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/network/paginated_notifier.dart';
import '../../../core/network/result.dart';

@immutable
class ApiPost {
  const ApiPost({
    required this.id,
    required this.type,
    required this.authorId,
    required this.authorName,
    this.authorUsername,
    this.authorAvatarUrl,
    this.authorStreak = 0,
    this.caption,
    this.imageUrl,
    this.visibility = 'followers',
    this.streakDays,
    this.meta = const <String, dynamic>{},
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLiked = false,
    this.createdAt,
  });

  final int id;
  final String type; // manual | photo | milestone | badge | walk
  final int authorId;
  final String authorName;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final int authorStreak;
  final String? caption;
  final String? imageUrl;
  final String visibility;
  final int? streakDays;
  final Map<String, dynamic> meta;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final DateTime? createdAt;

  ApiPost copyWith({
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
  }) {
    return ApiPost(
      id: id,
      type: type,
      authorId: authorId,
      authorName: authorName,
      authorUsername: authorUsername,
      authorAvatarUrl: authorAvatarUrl,
      authorStreak: authorStreak,
      caption: caption,
      imageUrl: imageUrl,
      visibility: visibility,
      streakDays: streakDays,
      meta: meta,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt,
    );
  }

  factory ApiPost.fromJson(Map<String, dynamic> json) {
    final rawAuthor = json['author'] ?? json['user'];
    final author = rawAuthor is Map
        ? rawAuthor.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final authorStreakMap = author['streak'] is Map
        ? (author['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final meta = json['meta'] is Map
        ? (json['meta'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final createdRaw = json['created_at'] as String?;
    return ApiPost(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: (json['type'] as String?) ?? 'manual',
      authorId: (author['id'] as num?)?.toInt() ??
          (json['user_id'] as num?)?.toInt() ??
          0,
      authorName: (author['name'] as String?) ?? '',
      authorUsername: author['username'] as String?,
      authorAvatarUrl: author['avatar_url'] as String?,
      authorStreak: (authorStreakMap['current'] as num?)?.toInt() ??
          (author['streak'] is num ? (author['streak'] as num).toInt() : 0),
      caption: json['caption'] as String?,
      imageUrl: (json['image_url'] ?? json['photo_url']) as String?,
      visibility: (json['visibility'] as String?) ?? 'followers',
      streakDays: (json['streak_days'] as num?)?.toInt(),
      meta: meta,
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (json['comments_count'] as num?)?.toInt() ?? 0,
      isLiked:
          (json['liked_by_me'] ?? json['is_liked']) as bool? ?? false,
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
    );
  }
}

@immutable
class ApiComment {
  const ApiComment({
    required this.id,
    required this.postId,
    this.parentId,
    required this.authorId,
    required this.authorName,
    this.authorUsername,
    this.authorAvatarUrl,
    this.authorStreak = 0,
    required this.body,
    this.likesCount = 0,
    this.repliesCount = 0,
    this.replies = const <ApiComment>[],
    this.isLiked = false,
    this.createdAt,
  });

  final int id;
  final int postId;
  final int? parentId;
  final int authorId;
  final String authorName;
  final String? authorUsername;
  final String? authorAvatarUrl;
  final int authorStreak;
  final String body;
  final int likesCount;
  final int repliesCount;
  final List<ApiComment> replies;
  final bool isLiked;
  final DateTime? createdAt;

  ApiComment copyWith({
    int? likesCount,
    bool? isLiked,
    List<ApiComment>? replies,
  }) {
    return ApiComment(
      id: id,
      postId: postId,
      parentId: parentId,
      authorId: authorId,
      authorName: authorName,
      authorUsername: authorUsername,
      authorAvatarUrl: authorAvatarUrl,
      authorStreak: authorStreak,
      body: body,
      likesCount: likesCount ?? this.likesCount,
      repliesCount: repliesCount,
      replies: replies ?? this.replies,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt,
    );
  }

  factory ApiComment.fromJson(Map<String, dynamic> json) {
    final rawAuthor = json['author'] ?? json['user'];
    final author = rawAuthor is Map
        ? rawAuthor.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final authorStreakMap = author['streak'] is Map
        ? (author['streak'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawReplies = json['replies'];
    final replies = rawReplies is List
        ? rawReplies
            .whereType<Map>()
            .map(
              (m) => ApiComment.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false)
        : const <ApiComment>[];
    final createdRaw = json['created_at'] as String?;
    return ApiComment(
      id: (json['id'] as num?)?.toInt() ?? 0,
      postId: (json['post_id'] as num?)?.toInt() ?? 0,
      parentId: (json['parent_id'] as num?)?.toInt(),
      authorId: (author['id'] as num?)?.toInt() ?? 0,
      authorName: (author['name'] as String?) ?? '',
      authorUsername: author['username'] as String?,
      authorAvatarUrl: author['avatar_url'] as String?,
      authorStreak: (authorStreakMap['current'] as num?)?.toInt() ?? 0,
      body: (json['body'] as String?) ?? '',
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
      repliesCount: (json['replies_count'] as num?)?.toInt() ?? replies.length,
      replies: replies,
      isLiked: (json['liked_by_me'] ?? json['is_liked']) as bool? ?? false,
      createdAt:
          createdRaw != null ? DateTime.tryParse(createdRaw)?.toUtc() : null,
    );
  }
}

abstract interface class FeedApiRepository {
  Future<Result<Paginated<ApiPost>>> getFeed({
    String tab = 'following',
    String? cursor,
    int perPage = 15,
    CancelToken? cancelToken,
  });

  Future<Result<ApiPost>> getPost(int postId, {CancelToken? cancelToken});

  Future<Result<ApiPost>> createPost({
    String? caption,
    String visibility = 'followers',
    Uint8List? imageBytes,
    String filename = 'post.jpg',
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  });

  Future<Result<void>> deletePost(int postId);
  Future<Result<void>> likePost(int postId);
  Future<Result<void>> unlikePost(int postId);

  Future<Result<Paginated<ApiComment>>> getComments(
    int postId, {
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<ApiComment>> addComment(
    int postId, {
    required String body,
    int? parentId,
  });
  Future<Result<void>> deleteComment(int commentId);
  Future<Result<Paginated<ApiComment>>> getReplies(
    int commentId, {
    String? cursor,
    CancelToken? cancelToken,
  });
  Future<Result<void>> likeComment(int commentId);
  Future<Result<void>> unlikeComment(int commentId);

  Future<Result<Paginated<ApiPost>>> getUserPosts(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  });
}

class RemoteFeedApiRepository implements FeedApiRepository {
  const RemoteFeedApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<Paginated<ApiPost>>> getFeed({
    String tab = 'following',
    String? cursor,
    int perPage = 15,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/feed',
        queryParameters: <String, dynamic>{
          'tab': tab,
          'per_page': perPage,
          if (cursor != null) 'cursor': cursor,
        },
        cancelToken: cancelToken,
      );
      return Paginated<ApiPost>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiPost.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<ApiPost>> getPost(int postId, {CancelToken? cancelToken}) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/posts/$postId',
        cancelToken: cancelToken,
      );
      return ApiPost.fromJson(_unwrap(res.data));
    });
  }

  @override
  Future<Result<ApiPost>> createPost({
    String? caption,
    String visibility = 'followers',
    Uint8List? imageBytes,
    String filename = 'post.jpg',
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final formData = FormData.fromMap(<String, dynamic>{
        'visibility': visibility,
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
        if (imageBytes != null)
          'image': MultipartFile.fromBytes(
            imageBytes,
            filename: filename,
            contentType: _mediaTypeForFilename(filename),
          ),
      });
      final res = await _api.post<Map<String, dynamic>>(
        '/posts',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
        onSendProgress: onSendProgress,
        cancelToken: cancelToken,
      );
      return ApiPost.fromJson(_unwrap(res.data));
    });
  }

  @override
  Future<Result<void>> deletePost(int postId) =>
      guard(() => _api.delete<void>('/posts/$postId'));

  @override
  Future<Result<void>> likePost(int postId) =>
      guard(() => _api.post<void>('/posts/$postId/like'));

  @override
  Future<Result<void>> unlikePost(int postId) =>
      guard(() => _api.delete<void>('/posts/$postId/like'));

  @override
  Future<Result<Paginated<ApiComment>>> getComments(
    int postId, {
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/posts/$postId/comments',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiComment>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiComment.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<ApiComment>> addComment(
    int postId, {
    required String body,
    int? parentId,
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/posts/$postId/comments',
        data: <String, dynamic>{
          'body': body.trim(),
          if (parentId != null) 'parent_id': parentId,
        },
      );
      return ApiComment.fromJson(_unwrap(res.data));
    });
  }

  @override
  Future<Result<void>> deleteComment(int commentId) =>
      guard(() => _api.delete<void>('/comments/$commentId'));

  @override
  Future<Result<Paginated<ApiComment>>> getReplies(
    int commentId, {
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/comments/$commentId/replies',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiComment>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiComment.fromJson(_asMap(raw)),
      );
    });
  }

  @override
  Future<Result<void>> likeComment(int commentId) =>
      guard(() => _api.post<void>('/comments/$commentId/like'));

  @override
  Future<Result<void>> unlikeComment(int commentId) =>
      guard(() => _api.delete<void>('/comments/$commentId/like'));

  @override
  Future<Result<Paginated<ApiPost>>> getUserPosts(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/users/$userId/posts',
        queryParameters: <String, dynamic>{if (cursor != null) 'cursor': cursor},
        cancelToken: cancelToken,
      );
      return Paginated<ApiPost>.fromJson(
        res.data ?? const <String, dynamic>{},
        (raw) => ApiPost.fromJson(_asMap(raw)),
      );
    });
  }

  static DioMediaType _mediaTypeForFilename(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return DioMediaType('image', 'png');
    if (lower.endsWith('.webp')) return DioMediaType('image', 'webp');
    return DioMediaType('image', 'jpeg');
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

class MockFeedApiRepository implements FeedApiRepository {
  const MockFeedApiRepository();

  @override
  Future<Result<Paginated<ApiPost>>> getFeed({
    String tab = 'following',
    String? cursor,
    int perPage = 15,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiPost>.empty());

  @override
  Future<Result<ApiPost>> getPost(int postId, {CancelToken? cancelToken}) async =>
      Success(ApiPost(id: postId, type: 'photo', authorId: 1, authorName: 'Walker'));

  @override
  Future<Result<ApiPost>> createPost({
    String? caption,
    String visibility = 'followers',
    Uint8List? imageBytes,
    String filename = 'post.jpg',
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    onSendProgress?.call(100, 100);
    return Success(
      ApiPost(
        id: DateTime.now().millisecondsSinceEpoch,
        type: 'photo',
        authorId: 1,
        authorName: 'You',
        caption: caption,
        visibility: visibility,
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<Result<void>> deletePost(int postId) async => const Success(null);

  @override
  Future<Result<void>> likePost(int postId) async => const Success(null);

  @override
  Future<Result<void>> unlikePost(int postId) async => const Success(null);

  @override
  Future<Result<Paginated<ApiComment>>> getComments(
    int postId, {
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiComment>.empty());

  @override
  Future<Result<ApiComment>> addComment(
    int postId, {
    required String body,
    int? parentId,
  }) async =>
      Success(
        ApiComment(
          id: DateTime.now().millisecondsSinceEpoch,
          postId: postId,
          parentId: parentId,
          authorId: 1,
          authorName: 'You',
          body: body,
          createdAt: DateTime.now().toUtc(),
        ),
      );

  @override
  Future<Result<void>> deleteComment(int commentId) async => const Success(null);

  @override
  Future<Result<Paginated<ApiComment>>> getReplies(
    int commentId, {
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiComment>.empty());

  @override
  Future<Result<void>> likeComment(int commentId) async => const Success(null);

  @override
  Future<Result<void>> unlikeComment(int commentId) async => const Success(null);

  @override
  Future<Result<Paginated<ApiPost>>> getUserPosts(
    int userId, {
    String? cursor,
    CancelToken? cancelToken,
  }) async =>
      Success(Paginated<ApiPost>.empty());
}

final feedApiRepositoryProvider = Provider<FeedApiRepository>((ref) {
  return RemoteFeedApiRepository(ref.watch(apiClientProvider));
});

/// Cursor-paginated feed notifier (`following` or `discover`) with optimistic
/// like/unlike + rollback and in-place realtime count updates.
class ApiFeedPaginatedNotifier extends PaginatedNotifier<ApiPost> {
  ApiFeedPaginatedNotifier(this.tab);
  final String tab;

  @override
  String idOf(ApiPost item) => item.id.toString();

  @override
  Future<Result<Paginated<ApiPost>>> fetchPage({
    String? cursor,
    required CancelToken cancelToken,
  }) {
    return ref.read(feedApiRepositoryProvider).getFeed(
          tab: tab,
          cursor: cursor,
          cancelToken: cancelToken,
        );
  }

  /// Optimistically toggles like with automatic rollback & friendly error message.
  Future<bool> toggleLike(
    int postId, {
    void Function(String message)? onError,
  }) async {
    final current = state.value;
    if (current == null) return false;
    final target = current.items.where((p) => p.id == postId).firstOrNull;
    if (target == null) return false;

    final nextLiked = !target.isLiked;
    return runOptimisticAction<PaginatedState<ApiPost>>(
      readSnapshot: () => current,
      applyOptimistic: () {
        updateItemById(
          postId.toString(),
          (p) => p.copyWith(
            isLiked: nextLiked,
            likesCount: (p.likesCount + (nextLiked ? 1 : -1)).clamp(0, 1 << 30),
          ),
        );
      },
      rollback: (prev) => state = AsyncData<PaginatedState<ApiPost>>(prev),
      remoteCall: () => nextLiked
          ? ref.read(feedApiRepositoryProvider).likePost(postId)
          : ref.read(feedApiRepositoryProvider).unlikePost(postId),
      onFailureMessage: onError,
    );
  }

  /// Updates like/comment counters in place from Reverb `posts.{id}` events.
  void applyRealtimeCounts(int postId, {int? likesCount, int? commentsCount}) {
    updateItemById(
      postId.toString(),
      (p) => p.copyWith(
        likesCount: likesCount ?? p.likesCount,
        commentsCount: commentsCount ?? p.commentsCount,
      ),
    );
  }
}

final apiFeedPaginatedProvider = AsyncNotifierProvider.autoDispose
    .family<ApiFeedPaginatedNotifier, PaginatedState<ApiPost>, String>(
  ApiFeedPaginatedNotifier.new,
);
