import 'package:flutter/foundation.dart';

/// Cursor-paginated response envelope matching StrideStreak's Laravel contract:
/// ```json
/// {
///   "data": [ ... ],
///   "meta": {
///     "next_cursor": "eyJpZCI6MTB9",
///     "has_more": true
///   }
/// }
/// ```
@immutable
class Paginated<T> {
  const Paginated({
    required this.items,
    this.nextCursor,
    required this.hasMore,
  });

  factory Paginated.empty() =>
      Paginated<T>(items: const [], nextCursor: null, hasMore: false);

  factory Paginated.fromJson(
    Map<String, dynamic> json,
    T Function(Object? rawItem) fromJsonT,
  ) {
    final rawData = json['data'];
    final items = rawData is List
        ? rawData.map(fromJsonT).toList(growable: false)
        : <T>[];

    final rawMeta = json['meta'];
    final meta = rawMeta is Map<String, dynamic>
        ? rawMeta
        : const <String, dynamic>{};

    final nextCursor = meta['next_cursor'] as String?;
    final hasMore = meta['has_more'] as bool? ?? (nextCursor != null);

    return Paginated<T>(
      items: items,
      nextCursor: nextCursor,
      hasMore: hasMore,
    );
  }

  final List<T> items;
  final String? nextCursor;
  final bool hasMore;

  Map<String, dynamic> toJson(Object? Function(T item) toJsonT) {
    return <String, dynamic>{
      'data': items.map(toJsonT).toList(growable: false),
      'meta': <String, dynamic>{
        'next_cursor': nextCursor,
        'has_more': hasMore,
      },
    };
  }

  Paginated<T> copyWith({
    List<T>? items,
    String? nextCursor,
    bool clearNextCursor = false,
    bool? hasMore,
  }) {
    return Paginated<T>(
      items: items ?? this.items,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      hasMore: hasMore ?? this.hasMore,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Paginated<T> &&
        listEquals(other.items, items) &&
        other.nextCursor == nextCursor &&
        other.hasMore == hasMore;
  }

  @override
  int get hashCode => Object.hash(Object.hashAll(items), nextCursor, hasMore);
}
