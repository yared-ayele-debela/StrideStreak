import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import 'app_database_models.dart';

/// Web-compatible storage implementation matching the native Drift [AppDatabase]
/// API without importing `dart:ffi` / `sqlite3` FFI bindings.
///
/// Uses browser `localStorage` via [SharedPreferences] for persistent mode and
/// pure in-memory maps for [AppDatabase.inMemory].
class AppDatabase {
  AppDatabase._({required bool persist}) : _persist = persist;

  factory AppDatabase.persistent() => AppDatabase._(persist: true);

  factory AppDatabase.inMemory() => AppDatabase._(persist: false);

  static const String _cacheStorageKey = 'stridestreak_web_cache_entries_v1';
  static const String _queueStorageKey = 'stridestreak_web_pending_syncs_v1';

  final bool _persist;
  bool _hydrated = false;
  int _nextId = 1;
  final Map<String, CacheEntryRecord> _cache = <String, CacheEntryRecord>{};
  final Map<String, PendingStepSyncRecord> _pending =
      <String, PendingStepSyncRecord>{};

  Future<void> _ensureHydrated() async {
    if (_hydrated || !_persist) {
      _hydrated = true;
      return;
    }
    _hydrated = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(_cacheStorageKey);
      if (rawCache != null) {
        final decoded = jsonDecode(rawCache) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          final map = entry.value as Map<String, dynamic>;
          _cache[entry.key] = CacheEntryRecord.fromJson(map);
        }
      }

      final rawQueue = prefs.getString(_queueStorageKey);
      if (rawQueue != null) {
        final decoded = jsonDecode(rawQueue) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          final map = entry.value as Map<String, dynamic>;
          final record = PendingStepSyncRecord.fromJson(map);
          _pending[entry.key] = record;
          if (record.id >= _nextId) {
            _nextId = record.id + 1;
          }
        }
      }
    } catch (_) {
      // Fall back cleanly to in-memory state if browser storage is restricted.
    }
  }

  Future<void> _persistState() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheStorageKey,
        jsonEncode(_cache.map((k, v) => MapEntry(k, v.toJson()))),
      );
      await prefs.setString(
        _queueStorageKey,
        jsonEncode(_pending.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {
      // Ignore browser quota/privacy storage errors.
    }
  }

  Future<CacheEntryRecord?> readCache(String key) async {
    await _ensureHydrated();
    return _cache[key];
  }

  Future<void> writeCache({
    required String key,
    required String payloadJson,
    required Duration staleAfter,
    DateTime? now,
  }) async {
    await _ensureHydrated();
    _cache[key] = CacheEntryRecord(
      key: key,
      payloadJson: payloadJson,
      updatedAt: (now ?? DateTime.now()).toUtc(),
      staleAfter: staleAfter,
    );
    await _persistState();
  }

  Future<void> deleteCache(String key) async {
    await _ensureHydrated();
    _cache.remove(key);
    await _persistState();
  }

  /// Clears all user-scoped cached payloads and pending step sync rows on
  /// logout or session invalidation without touching app preferences.
  Future<void> clearAllUserData() async {
    await _ensureHydrated();
    _cache.clear();
    _pending.clear();
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheStorageKey);
      await prefs.remove(_queueStorageKey);
    } catch (_) {
      // Ignore browser storage errors.
    }
  }

  Future<void> upsertPendingStepSync({
    required String date,
    required int steps,
    int? distanceM,
    int? calories,
    int? activeMinutes,
    String source = 'pedometer',
    DateTime? now,
  }) async {
    await _ensureHydrated();
    final ts = (now ?? DateTime.now()).toUtc();
    final existing = _pending[date];
    if (existing == null) {
      _pending[date] = PendingStepSyncRecord(
        id: _nextId++,
        date: date,
        steps: steps,
        distanceM: distanceM,
        calories: calories,
        activeMinutes: activeMinutes,
        source: source,
        attempts: 0,
        nextRetryAt: ts,
        createdAt: ts,
      );
    } else {
      final nextRetry = existing.nextRetryAt.isBefore(ts)
          ? existing.nextRetryAt
          : ts;
      _pending[date] = PendingStepSyncRecord(
        id: existing.id,
        date: date,
        steps: math.max(existing.steps, steps),
        distanceM: distanceM ?? existing.distanceM,
        calories: calories ?? existing.calories,
        activeMinutes: activeMinutes ?? existing.activeMinutes,
        source: source,
        attempts: existing.attempts,
        nextRetryAt: nextRetry,
        createdAt: existing.createdAt,
        lastError: existing.lastError,
      );
    }
    await _persistState();
  }

  Future<List<PendingStepSyncRecord>> duePendingStepSyncs({DateTime? now}) async {
    await _ensureHydrated();
    final cutoff = (now ?? DateTime.now()).toUtc();
    final list = _pending.values
        .where((r) => !r.nextRetryAt.isAfter(cutoff))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  Future<List<PendingStepSyncRecord>> allPendingStepSyncs() async {
    await _ensureHydrated();
    final list = _pending.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  Future<void> deletePendingStepSync(String date) async {
    await _ensureHydrated();
    _pending.remove(date);
    await _persistState();
  }

  Future<void> markPendingStepSyncFailed({
    required String date,
    required int attempts,
    required DateTime nextRetryAt,
    required String error,
  }) async {
    await _ensureHydrated();
    final existing = _pending[date];
    if (existing == null) return;
    _pending[date] = PendingStepSyncRecord(
      id: existing.id,
      date: existing.date,
      steps: existing.steps,
      distanceM: existing.distanceM,
      calories: existing.calories,
      activeMinutes: existing.activeMinutes,
      source: existing.source,
      attempts: attempts,
      nextRetryAt: nextRetryAt.toUtc(),
      createdAt: existing.createdAt,
      lastError: error,
    );
    await _persistState();
  }

  Future<void> close() async {}
}
