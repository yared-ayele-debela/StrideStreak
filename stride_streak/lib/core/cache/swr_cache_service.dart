import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Canonical Drift cache keys for Home, Streak, and Feed stale-while-revalidate.
abstract final class CacheKeys {
  static const String homeDashboard = 'home:dashboard';
  static String streakMonth(String yearMonth) => 'streak:$yearMonth';
  static String feedTab(String tabName) => 'feed:$tabName';
}

/// Stale-while-revalidate cache coordinator backed by [AppDatabase] (Drift).
///
/// Behavior:
///  1. Immediately yields any cached snapshot (even if stale) so screens render
///     without blocking on network latency.
///  2. If the entry is missing or older than [staleAfter], triggers [fetchFresh]
///     in the background, persists the updated payload to Drift, and notifies
///     [onFresh] when fresh data arrives.
class StaleWhileRevalidateCache {
  StaleWhileRevalidateCache(this._db);

  final AppDatabase _db;
  final Set<String> _inFlightRevalidations = <String>{};

  Future<T?> readCached<T>({
    required String key,
    required T Function(Map<String, dynamic> json) decode,
  }) async {
    try {
      final entry = await _db.readCache(key);
      if (entry == null) return null;
      final decoded = jsonDecode(entry.payloadJson);
      if (decoded is Map<String, dynamic>) {
        return decode(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> write<T>({
    required String key,
    required T value,
    required Map<String, dynamic> Function(T value) encode,
    required Duration staleAfter,
    DateTime? now,
  }) async {
    try {
      final jsonStr = jsonEncode(encode(value));
      await _db.writeCache(
        key: key,
        payloadJson: jsonStr,
        staleAfter: staleAfter,
        now: now,
      );
    } catch (_) {
      // Never block UI if local disk storage is temporarily unavailable.
    }
  }

  /// Reads cached data immediately and triggers background revalidation if
  /// missing or stale (deduplicated per key).
  Future<T?> readAndRevalidate<T>({
    required String key,
    required Duration staleAfter,
    required T Function(Map<String, dynamic> json) decode,
    required Map<String, dynamic> Function(T value) encode,
    required Future<T> Function() fetchFresh,
    void Function(T fresh)? onFresh,
    DateTime? now,
  }) async {
    final currentTime = (now ?? DateTime.now().toUtc());
    CacheEntryRecord? entry;
    T? cachedValue;

    try {
      entry = await _db.readCache(key);
      if (entry != null) {
        final decoded = jsonDecode(entry.payloadJson);
        if (decoded is Map<String, dynamic>) {
          cachedValue = decode(decoded);
        }
      }
    } catch (_) {
      entry = null;
    }

    final needsRefresh = entry == null || entry.isStaleAt(currentTime);
    if (needsRefresh && !_inFlightRevalidations.contains(key)) {
      _inFlightRevalidations.add(key);
      unawaited(
        _revalidate(
          key: key,
          staleAfter: staleAfter,
          encode: encode,
          fetchFresh: fetchFresh,
          onFresh: onFresh,
        ),
      );
    }

    return cachedValue;
  }

  Future<void> invalidate(String key) => _db.deleteCache(key);

  Future<void> _revalidate<T>({
    required String key,
    required Duration staleAfter,
    required Map<String, dynamic> Function(T value) encode,
    required Future<T> Function() fetchFresh,
    void Function(T fresh)? onFresh,
  }) async {
    try {
      final fresh = await fetchFresh();
      await write<T>(
        key: key,
        value: fresh,
        encode: encode,
        staleAfter: staleAfter,
      );
      onFresh?.call(fresh);
    } catch (error, stack) {
      debugPrint('SWR revalidation failed for "$key": $error\n$stack');
    } finally {
      _inFlightRevalidations.remove(key);
    }
  }
}

/// Singleton Drift database provider (overridable with [AppDatabase.inMemory] in tests).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.persistent();
  ref.onDispose(() {
    unawaited(db.close());
  });
  return db;
});

final swrCacheServiceProvider = Provider<StaleWhileRevalidateCache>((ref) {
  return StaleWhileRevalidateCache(ref.watch(appDatabaseProvider));
});
