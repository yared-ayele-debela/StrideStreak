import 'dart:async';

import 'user_database_models.dart';

/// Web-compatible in-memory [UserDatabase] matching the native Drift API.
class UserDatabase {
  UserDatabase._({this.userId});

  factory UserDatabase.forUser(int userId) => UserDatabase._(userId: userId);
  factory UserDatabase.inMemory({int userId = 0}) =>
      UserDatabase._(userId: userId);

  final int? userId;
  final Map<String, StepDayRow> _stepDays = <String, StepDayRow>{};
  final Map<String, UserCacheEntryRow> _cache = <String, UserCacheEntryRow>{};
  final Map<String, PendingWalkRow> _pendingWalks = <String, PendingWalkRow>{};

  final StreamController<void> _stepDaysSignal =
      StreamController<void>.broadcast();

  late final StepDaysDao stepDaysDao = StepDaysDao(this);
  late final CacheEntriesDao cacheEntriesDao = CacheEntriesDao(this);
  late final PendingWalksDao pendingWalksDao = PendingWalksDao(this);

  void _notifyStepDays() {
    if (!_stepDaysSignal.isClosed) _stepDaysSignal.add(null);
  }

  Future<void> clearAllUserData() async {
    _stepDays.clear();
    _cache.clear();
    _pendingWalks.clear();
    _notifyStepDays();
  }

  static Future<void> deleteUserDatabaseFile(int userId) async {}

  Future<void> close() async {
    await _stepDaysSignal.close();
  }
}

class StepDaysDao {
  const StepDaysDao(this._db);

  final UserDatabase _db;

  Future<StepDayRow?> getByDate(String date) async => _db._stepDays[date];

  Future<List<StepDayRow>> getRange(String startDate, String endDate) async {
    final rows = _db._stepDays.values
        .where((r) => r.date.compareTo(startDate) >= 0 && r.date.compareTo(endDate) <= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return rows;
  }

  Future<List<StepDayRow>> getAll() async {
    final rows = _db._stepDays.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return rows;
  }

  Stream<StepDayRow?> watchDay(String date) async* {
    yield await getByDate(date);
    await for (final _ in _db._stepDaysSignal.stream) {
      yield await getByDate(date);
    }
  }

  Stream<List<StepDayRow>> watchRange(String startDate, String endDate) async* {
    yield await getRange(startDate, endDate);
    await for (final _ in _db._stepDaysSignal.stream) {
      yield await getRange(startDate, endDate);
    }
  }

  Stream<int> watchPendingCount() async* {
    yield await countPending();
    await for (final _ in _db._stepDaysSignal.stream) {
      yield await countPending();
    }
  }

  Future<int> countPending() async => _db._stepDays.values
      .where((r) => r.syncStatus == StepDaySyncStatus.pending)
      .length;

  Future<void> upsert(StepDayRow row) async {
    _db._stepDays[row.date] = row;
    _db._notifyStepDays();
  }

  Future<List<StepDayRow>> getDueForSync({
    required DateTime nowUtc,
    bool ignoreBackoff = false,
    int limit = 7,
  }) async {
    final rows = _db._stepDays.values.where((r) {
      if (r.syncStatus != StepDaySyncStatus.pending) return false;
      if (ignoreBackoff) return true;
      return r.nextRetryAt == null || !r.nextRetryAt!.isAfter(nowUtc);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return rows.take(limit).toList().reversed.toList();
  }

  Future<void> resetTransientFailures() async {
    for (final entry in _db._stepDays.entries.toList()) {
      final r = entry.value;
      if (r.syncStatus == StepDaySyncStatus.failed &&
          (r.lastError == null || !r.lastError!.startsWith('422:'))) {
        _db._stepDays[entry.key] = r.copyWith(
          syncStatus: StepDaySyncStatus.pending,
          attempts: 0,
          clearNextRetryAt: true,
        );
      }
    }
    _db._notifyStepDays();
  }
}

class CacheEntriesDao {
  const CacheEntriesDao(this._db);

  final UserDatabase _db;

  Future<UserCacheEntryRow?> read(String key) async => _db._cache[key];

  Future<void> write({
    required String key,
    required String json,
    DateTime? fetchedAt,
  }) async {
    _db._cache[key] = UserCacheEntryRow(
      key: key,
      json: json,
      fetchedAt: (fetchedAt ?? DateTime.now()).toUtc(),
    );
  }

  Future<void> delete(String key) async {
    _db._cache.remove(key);
  }
}

class PendingWalksDao {
  const PendingWalksDao(this._db);

  final UserDatabase _db;

  Future<void> enqueue({
    required String id,
    required String payloadJson,
    DateTime? nowUtc,
  }) async {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    _db._pendingWalks[id] = PendingWalkRow(
      id: id,
      payloadJson: payloadJson,
      attempts: 0,
      nextRetryAt: ts,
      createdAt: ts,
    );
  }

  Future<List<PendingWalkRow>> getDue({DateTime? nowUtc}) async {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    return _db._pendingWalks.values
        .where((r) => !r.nextRetryAt.isAfter(ts))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<List<PendingWalkRow>> getAll() async {
    return _db._pendingWalks.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> markFailed({
    required String id,
    required int attempts,
    required DateTime nextRetryAt,
    required String error,
  }) async {
    final existing = _db._pendingWalks[id];
    if (existing == null) return;
    _db._pendingWalks[id] = PendingWalkRow(
      id: existing.id,
      payloadJson: existing.payloadJson,
      attempts: attempts,
      nextRetryAt: nextRetryAt.toUtc(),
      lastError: error,
      createdAt: existing.createdAt,
    );
  }

  Future<void> delete(String id) async {
    _db._pendingWalks.remove(id);
  }
}
