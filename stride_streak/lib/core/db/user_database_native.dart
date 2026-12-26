import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'user_database_models.dart';

/// Per-user local SQLite database powered by Drift.
///
/// One database file (`stridestreak_user_<userId>.sqlite`) is created per
/// signed-in user and deleted/wiped on logout so accounts on a shared device
/// never leak step history or cached responses.
///
/// Tables:
/// - `step_days`: offline-first step sync state & per-day server validation
/// - `cache_entries`: SWR JSON cache for Home summary & Streak responses
/// - `pending_walks`: offline walk upload queue with exponential backoff
class UserDatabase extends GeneratedDatabase {
  UserDatabase(super.e, {this.userId, this.filePath});

  factory UserDatabase.forUser(int userId) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final dbName = 'stridestreak_user_$userId.sqlite';
    return UserDatabase(
      _openUserConnection(dbName),
      userId: userId,
    );
  }

  factory UserDatabase.inMemory({int userId = 0}) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return UserDatabase(NativeDatabase.memory(), userId: userId);
  }

  final int? userId;
  final String? filePath;

  final StreamController<void> _stepDaysSignal =
      StreamController<void>.broadcast();
  final StreamController<void> _cacheSignal =
      StreamController<void>.broadcast();

  late final StepDaysDao stepDaysDao = StepDaysDao(this);
  late final CacheEntriesDao cacheEntriesDao = CacheEntriesDao(this);
  late final PendingWalksDao pendingWalksDao = PendingWalksDao(this);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await customStatement('''
            CREATE TABLE IF NOT EXISTS step_days (
              date TEXT PRIMARY KEY NOT NULL,
              total_steps INTEGER NOT NULL,
              distance_m INTEGER,
              calories INTEGER,
              active_minutes INTEGER,
              hourly_json TEXT NOT NULL DEFAULT '[]',
              source TEXT NOT NULL DEFAULT 'pedometer',
              is_manual INTEGER NOT NULL DEFAULT 0,
              is_correction INTEGER NOT NULL DEFAULT 0,
              content_hash TEXT NOT NULL,
              sync_status TEXT NOT NULL DEFAULT 'pending',
              validation_message TEXT,
              attempts INTEGER NOT NULL DEFAULT 0,
              last_attempt_at INTEGER,
              next_retry_at INTEGER,
              last_error TEXT,
              updated_at INTEGER NOT NULL
            )
          ''');

          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_step_days_status '
            'ON step_days (sync_status, next_retry_at)',
          );

          await customStatement('''
            CREATE TABLE IF NOT EXISTS cache_entries (
              key TEXT PRIMARY KEY NOT NULL,
              json TEXT NOT NULL,
              fetched_at INTEGER NOT NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE IF NOT EXISTS pending_walks (
              id TEXT PRIMARY KEY NOT NULL,
              payload_json TEXT NOT NULL,
              attempts INTEGER NOT NULL DEFAULT 0,
              next_retry_at INTEGER NOT NULL,
              last_error TEXT,
              created_at INTEGER NOT NULL
            )
          ''');
        },
      );

  void _notifyStepDaysChanged() {
    if (!_stepDaysSignal.isClosed) _stepDaysSignal.add(null);
  }

  void _notifyCacheChanged() {
    if (!_cacheSignal.isClosed) _cacheSignal.add(null);
  }

  /// Wipes all tables inside this user's database.
  Future<void> clearAllUserData() async {
    await customStatement('DELETE FROM step_days');
    await customStatement('DELETE FROM cache_entries');
    await customStatement('DELETE FROM pending_walks');
    _notifyStepDaysChanged();
    _notifyCacheChanged();
  }

  /// Deletes the on-disk SQLite database file for [userId] after logout.
  static Future<void> deleteUserDatabaseFile(int userId) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'stridestreak_user_$userId.sqlite'));
      if (await file.exists()) {
        await file.delete();
      }
      for (final suffix in const ['-wal', '-shm', '-journal']) {
        final aux = File('${file.path}$suffix');
        if (await aux.exists()) await aux.delete();
      }
    } catch (_) {
      // Safe fallback in headless tests without path_provider.
    }
  }

  @override
  Future<void> close() async {
    await _stepDaysSignal.close();
    await _cacheSignal.close();
    await super.close();
  }
}

/// Typed DAO for `step_days` with reactive Streams (`watchDay`, `watchRange`,
/// `watchPendingCount`).
class StepDaysDao {
  const StepDaysDao(this._db);

  final UserDatabase _db;

  Future<StepDayRow?> getByDate(String date) async {
    final rows = await _db.customSelect(
      'SELECT * FROM step_days WHERE date = ? LIMIT 1',
      variables: [Variable.withString(date)],
    ).get();
    if (rows.isEmpty) return null;
    return _mapRow(rows.first);
  }

  Future<List<StepDayRow>> getRange(String startDate, String endDate) async {
    final rows = await _db.customSelect(
      'SELECT * FROM step_days WHERE date >= ? AND date <= ? ORDER BY date ASC',
      variables: [
        Variable.withString(startDate),
        Variable.withString(endDate),
      ],
    ).get();
    return rows.map(_mapRow).toList(growable: false);
  }

  Future<List<StepDayRow>> getAll() async {
    final rows = await _db
        .customSelect('SELECT * FROM step_days ORDER BY date ASC')
        .get();
    return rows.map(_mapRow).toList(growable: false);
  }

  Stream<T> _reactiveQuery<T>(Future<T> Function() loader) {
    late StreamController<T> controller;
    StreamSubscription<void>? sub;

    Future<void> emit() async {
      if (controller.isClosed) return;
      try {
        final value = await loader();
        if (!controller.isClosed) controller.add(value);
      } catch (_) {}
    }

    controller = StreamController<T>(
      onListen: () {
        unawaited(emit());
        sub = _db._stepDaysSignal.stream.listen(
          (_) => unawaited(emit()),
          onDone: () {
            if (!controller.isClosed) unawaited(controller.close());
          },
        );
      },
      onCancel: () async {
        await sub?.cancel();
        sub = null;
      },
    );
    return controller.stream;
  }

  /// Reactive stream of a single local date (`yyyy-MM-dd`).
  Stream<StepDayRow?> watchDay(String date) =>
      _reactiveQuery(() => getByDate(date));

  /// Reactive stream of an inclusive `[startDate, endDate]` range.
  Stream<List<StepDayRow>> watchRange(String startDate, String endDate) =>
      _reactiveQuery(() => getRange(startDate, endDate));

  /// Reactive count of rows awaiting synchronization (`pending`).
  Stream<int> watchPendingCount() => _reactiveQuery(countPending);

  Future<int> countPending() async {
    final rows = await _db.customSelect(
      "SELECT COUNT(*) AS cnt FROM step_days WHERE sync_status = 'pending'",
    ).get();
    return rows.isEmpty ? 0 : rows.first.read<int>('cnt');
  }

  Future<void> upsert(StepDayRow row) async {
    await _db.customStatement(
      '''
      INSERT INTO step_days (
        date, total_steps, distance_m, calories, active_minutes, hourly_json,
        source, is_manual, is_correction, content_hash, sync_status,
        validation_message, attempts, last_attempt_at, next_retry_at,
        last_error, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(date) DO UPDATE SET
        total_steps = excluded.total_steps,
        distance_m = excluded.distance_m,
        calories = excluded.calories,
        active_minutes = excluded.active_minutes,
        hourly_json = excluded.hourly_json,
        source = excluded.source,
        is_manual = excluded.is_manual,
        is_correction = excluded.is_correction,
        content_hash = excluded.content_hash,
        sync_status = excluded.sync_status,
        validation_message = excluded.validation_message,
        attempts = excluded.attempts,
        last_attempt_at = excluded.last_attempt_at,
        next_retry_at = excluded.next_retry_at,
        last_error = excluded.last_error,
        updated_at = excluded.updated_at
      ''',
      [
        row.date,
        row.totalSteps,
        row.distanceM,
        row.calories,
        row.activeMinutes,
        row.hourlyJson,
        row.source,
        row.isManual ? 1 : 0,
        row.isCorrection ? 1 : 0,
        row.contentHash,
        row.syncStatus.name,
        row.validationMessage,
        row.attempts,
        row.lastAttemptAt?.toUtc().millisecondsSinceEpoch,
        row.nextRetryAt?.toUtc().millisecondsSinceEpoch,
        row.lastError,
        row.updatedAt.toUtc().millisecondsSinceEpoch,
      ],
    );
    _db._notifyStepDaysChanged();
  }

  /// Returns up to [limit] rows that need syncing at [nowUtc].
  ///
  /// Includes `pending` rows whose `next_retry_at` is null or due (or all
  /// `pending` rows when [ignoreBackoff] is true, e.g. on pull-to-refresh or
  /// connectivity restored). Rows marked `failed` due to 422 are NOT returned
  /// unless their data changes; rows marked `failed` after 5xx exhaustion can
  /// be re-enabled on app launch via [resetTransientFailures].
  Future<List<StepDayRow>> getDueForSync({
    required DateTime nowUtc,
    bool ignoreBackoff = false,
    int limit = 7,
  }) async {
    final ts = nowUtc.toUtc().millisecondsSinceEpoch;
    final rows = ignoreBackoff
        ? await _db.customSelect(
            "SELECT * FROM step_days WHERE sync_status = 'pending' "
            'ORDER BY date DESC LIMIT ?',
            variables: [Variable.withInt(limit)],
          ).get()
        : await _db.customSelect(
            "SELECT * FROM step_days WHERE sync_status = 'pending' "
            'AND (next_retry_at IS NULL OR next_retry_at <= ?) '
            'ORDER BY date DESC LIMIT ?',
            variables: [Variable.withInt(ts), Variable.withInt(limit)],
          ).get();
    return rows.map(_mapRow).toList(growable: false).reversed.toList();
  }

  /// Re-queues 5xx-exhausted rows on app launch (leaves 422 validation failures
  /// untouched until the health reading changes).
  Future<void> resetTransientFailures() async {
    await _db.customStatement(
      "UPDATE step_days SET sync_status = 'pending', attempts = 0, "
      "next_retry_at = NULL WHERE sync_status = 'failed' "
      "AND (last_error IS NULL OR last_error NOT LIKE '422:%')",
    );
    _db._notifyStepDaysChanged();
  }

  StepDayRow _mapRow(QueryRow row) {
    final lastAttemptMs = row.readNullable<int>('last_attempt_at');
    final nextRetryMs = row.readNullable<int>('next_retry_at');
    return StepDayRow(
      date: row.read<String>('date'),
      totalSteps: row.read<int>('total_steps'),
      distanceM: row.readNullable<int>('distance_m'),
      calories: row.readNullable<int>('calories'),
      activeMinutes: row.readNullable<int>('active_minutes'),
      hourlyJson: row.read<String>('hourly_json'),
      source: row.read<String>('source'),
      isManual: row.read<int>('is_manual') == 1,
      isCorrection: row.read<int>('is_correction') == 1,
      contentHash: row.read<String>('content_hash'),
      syncStatus: StepDaySyncStatus.parse(row.read<String>('sync_status')),
      validationMessage: row.readNullable<String>('validation_message'),
      attempts: row.read<int>('attempts'),
      lastAttemptAt: lastAttemptMs != null
          ? DateTime.fromMillisecondsSinceEpoch(lastAttemptMs, isUtc: true)
          : null,
      nextRetryAt: nextRetryMs != null
          ? DateTime.fromMillisecondsSinceEpoch(nextRetryMs, isUtc: true)
          : null,
      lastError: row.readNullable<String>('last_error'),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('updated_at'),
        isUtc: true,
      ),
    );
  }
}

/// Typed DAO for `cache_entries` (stale-while-revalidate JSON cache).
class CacheEntriesDao {
  const CacheEntriesDao(this._db);

  final UserDatabase _db;

  Future<UserCacheEntryRow?> read(String key) async {
    final rows = await _db.customSelect(
      'SELECT key, json, fetched_at FROM cache_entries WHERE key = ? LIMIT 1',
      variables: [Variable.withString(key)],
    ).get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    return UserCacheEntryRow(
      key: row.read<String>('key'),
      json: row.read<String>('json'),
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('fetched_at'),
        isUtc: true,
      ),
    );
  }

  Future<void> write({
    required String key,
    required String json,
    DateTime? fetchedAt,
  }) async {
    final ts = (fetchedAt ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await _db.customStatement(
      '''
      INSERT INTO cache_entries (key, json, fetched_at)
      VALUES (?, ?, ?)
      ON CONFLICT(key) DO UPDATE SET
        json = excluded.json,
        fetched_at = excluded.fetched_at
      ''',
      [key, json, ts],
    );
    _db._notifyCacheChanged();
  }

  Future<void> delete(String key) async {
    await _db.customStatement(
      'DELETE FROM cache_entries WHERE key = ?',
      [key],
    );
    _db._notifyCacheChanged();
  }
}

/// Typed DAO for `pending_walks` (offline walk upload retry queue).
class PendingWalksDao {
  const PendingWalksDao(this._db);

  final UserDatabase _db;

  Future<void> enqueue({
    required String id,
    required String payloadJson,
    DateTime? nowUtc,
  }) async {
    final ts = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await _db.customStatement(
      '''
      INSERT INTO pending_walks (id, payload_json, attempts, next_retry_at, last_error, created_at)
      VALUES (?, ?, 0, ?, NULL, ?)
      ON CONFLICT(id) DO UPDATE SET
        payload_json = excluded.payload_json,
        next_retry_at = excluded.next_retry_at
      ''',
      [id, payloadJson, ts, ts],
    );
  }

  Future<List<PendingWalkRow>> getDue({DateTime? nowUtc}) async {
    final ts = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final rows = await _db.customSelect(
      'SELECT * FROM pending_walks WHERE next_retry_at <= ? ORDER BY created_at ASC',
      variables: [Variable.withInt(ts)],
    ).get();
    return rows.map(_mapRow).toList(growable: false);
  }

  Future<List<PendingWalkRow>> getAll() async {
    final rows = await _db
        .customSelect('SELECT * FROM pending_walks ORDER BY created_at ASC')
        .get();
    return rows.map(_mapRow).toList(growable: false);
  }

  Future<void> markFailed({
    required String id,
    required int attempts,
    required DateTime nextRetryAt,
    required String error,
  }) async {
    await _db.customStatement(
      'UPDATE pending_walks SET attempts = ?, next_retry_at = ?, last_error = ? WHERE id = ?',
      [attempts, nextRetryAt.toUtc().millisecondsSinceEpoch, error, id],
    );
  }

  Future<void> delete(String id) async {
    await _db.customStatement('DELETE FROM pending_walks WHERE id = ?', [id]);
  }

  PendingWalkRow _mapRow(QueryRow row) {
    return PendingWalkRow(
      id: row.read<String>('id'),
      payloadJson: row.read<String>('payload_json'),
      attempts: row.read<int>('attempts'),
      nextRetryAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('next_retry_at'),
        isUtc: true,
      ),
      lastError: row.readNullable<String>('last_error'),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('created_at'),
        isUtc: true,
      ),
    );
  }
}

LazyDatabase _openUserConnection(String fileName) {
  return LazyDatabase(() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, fileName));
      return NativeDatabase.createInBackground(file);
    } catch (_) {
      return NativeDatabase.memory();
    }
  });
}
