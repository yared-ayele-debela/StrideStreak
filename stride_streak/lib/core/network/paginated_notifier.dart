import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/theme.dart';
import 'app_exception.dart';
import 'friendly_error_mapper.dart';
import 'paginated.dart';
import 'result.dart';

/// State container for cursor-paginated lists.
@immutable
class PaginatedState<T> {
  const PaginatedState({
    this.items = const [],
    this.nextCursor,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<T> items;
  final String? nextCursor;
  final bool hasMore;
  final bool isLoadingMore;
  final String? loadMoreError;

  PaginatedState<T> copyWith({
    List<T>? items,
    String? nextCursor,
    bool clearNextCursor = false,
    bool? hasMore,
    bool? isLoadingMore,
    String? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return PaginatedState<T>(
      items: items ?? this.items,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// Reusable Riverpod [AsyncNotifier] for cursor-paginated lists across all
/// features:
/// - Pull-to-refresh (`refresh()`)
/// - Load-more at 80% scroll (`maybeLoadMore(metrics)` / `loadMore()`)
/// - De-duplication by item ID (`idOf`)
/// - Error-on-load-more with inline retry (`loadMoreError`)
/// - Automatic [CancelToken] cancellation on dispose or refresh
abstract class PaginatedNotifier<T> extends AsyncNotifier<PaginatedState<T>> {
  CancelToken? _activeCancelToken;

  /// Extracts the stable unique ID of [item] for deduplication & optimistic updates.
  String idOf(T item);

  /// Fetches a single cursor page from the feature repository.
  Future<Result<Paginated<T>>> fetchPage({
    String? cursor,
    required CancelToken cancelToken,
  });

  @override
  Future<PaginatedState<T>> build() async {
    ref.onDispose(_cancelActive);
    return _loadInitial();
  }

  Future<PaginatedState<T>> _loadInitial() async {
    _cancelActive();
    final token = CancelToken();
    _activeCancelToken = token;

    final result = await fetchPage(cursor: null, cancelToken: token);
    return switch (result) {
      Success(data: final page) => PaginatedState<T>(
          items: _dedupe(page.items),
          nextCursor: page.nextCursor,
          hasMore: page.hasMore,
        ),
      Failure(error: final error) => throw error,
    };
  }

  /// Pull-to-refresh replacing the list from the first cursor.
  Future<void> refresh() async {
    _cancelActive();
    final token = CancelToken();
    _activeCancelToken = token;

    final result = await fetchPage(cursor: null, cancelToken: token);
    if (token.isCancelled) return;

    switch (result) {
      case Success(data: final page):
        state = AsyncData<PaginatedState<T>>(
          PaginatedState<T>(
            items: _dedupe(page.items),
            nextCursor: page.nextCursor,
            hasMore: page.hasMore,
          ),
        );
      case Failure(error: final error):
        if (error.code == 'CANCELLED') return;
        if (!state.hasValue) {
          state = AsyncError<PaginatedState<T>>(error, StackTrace.current);
        }
    }
  }

  /// Triggers [loadMore] when scroll position reaches >= 80% of max extent.
  void maybeLoadMore(ScrollMetrics metrics) {
    if (metrics.maxScrollExtent <= 0) return;
    if (metrics.pixels >= metrics.maxScrollExtent * 0.8) {
      loadMore();
    }
  }

  /// Appends the next cursor page, deduplicating by [idOf]. On failure, keeps
  /// existing items visible and exposes `loadMoreError` for inline retry.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData<PaginatedState<T>>(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );

    final token = CancelToken();
    _activeCancelToken = token;
    final result = await fetchPage(
      cursor: current.nextCursor,
      cancelToken: token,
    );
    if (token.isCancelled) return;

    final latest = state.value ?? current;
    switch (result) {
      case Success(data: final page):
        state = AsyncData<PaginatedState<T>>(
          latest.copyWith(
            items: _dedupe(<T>[...latest.items, ...page.items]),
            nextCursor: page.nextCursor,
            clearNextCursor: page.nextCursor == null,
            hasMore: page.hasMore,
            isLoadingMore: false,
            clearLoadMoreError: true,
          ),
        );
      case Failure(error: final error):
        if (error.code == 'CANCELLED') return;
        state = AsyncData<PaginatedState<T>>(
          latest.copyWith(
            isLoadingMore: false,
            loadMoreError: FriendlyErrorMapper.messageFor(error),
          ),
        );
    }
  }

  /// Optimistically updates a single item matching [id] in place.
  void updateItemById(String id, T Function(T current) updater) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData<PaginatedState<T>>(
      current.copyWith(
        items: current.items
            .map((item) => idOf(item) == id ? updater(item) : item)
            .toList(growable: false),
      ),
    );
  }

  /// Optimistically removes an item by [id].
  void removeItemById(String id) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData<PaginatedState<T>>(
      current.copyWith(
        items: current.items
            .where((item) => idOf(item) != id)
            .toList(growable: false),
      ),
    );
  }

  /// Prepends a newly created item at index 0 (deduplicated).
  void prependItem(T item) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData<PaginatedState<T>>(
      current.copyWith(items: _dedupe(<T>[item, ...current.items])),
    );
  }

  List<T> _dedupe(List<T> source) {
    final seen = <String>{};
    final result = <T>[];
    for (final item in source) {
      if (seen.add(idOf(item))) {
        result.add(item);
      }
    }
    return result;
  }

  void _cancelActive() {
    final token = _activeCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('PaginatedNotifier disposed or refreshed');
    }
    _activeCancelToken = null;
  }
}

/// Inline footer row rendered at the bottom of paginated lists for loading
/// spinners and error-on-load-more retry actions.
class PaginatedLoadMoreFooter extends StatelessWidget {
  const PaginatedLoadMoreFooter({
    super.key,
    required this.isLoadingMore,
    required this.errorMessage,
    required this.onRetry,
  });

  final bool isLoadingMore;
  final String? errorMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    if (errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.md,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                errorMessage!,
                style: textTheme.bodySmall?.copyWith(color: colors.error),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Helper to execute an optimistic mutation with automatic rollback & snackbar
/// feedback on failure.
Future<bool> runOptimisticAction<T>({
  required T Function() readSnapshot,
  required void Function() applyOptimistic,
  required void Function(T previous) rollback,
  required Future<Result<dynamic>> Function() remoteCall,
  void Function(String friendlyMessage)? onFailureMessage,
  String? errorContextHint,
}) async {
  final snapshot = readSnapshot();
  applyOptimistic();
  final result = await remoteCall();
  if (result case Failure(error: final error)) {
    rollback(snapshot);
    onFailureMessage?.call(
      FriendlyErrorMapper.messageFor(error, contextHint: errorContextHint),
    );
    return false;
  }
  return true;
}

/// Convenience helper for mapping any caught error into a user-friendly string.
String friendlyErrorText(Object error, {String? contextHint}) {
  if (error is AppException) {
    return FriendlyErrorMapper.messageFor(error, contextHint: contextHint);
  }
  return 'Something went wrong. Please try again.';
}
