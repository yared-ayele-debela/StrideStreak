import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_database_models.dart';

/// Local SQLite database powered by Drift (native mobile/desktop platforms) for:
///  1. Stale-while-revalidate JSON cache (`cache_entries`) for Home, Streak, and Feed
///  2. Durable offline step sync queue (`pending_step_syncs`) with exponential backoff
class AppDatabase extends GeneratedDatabase {
  AppDatabase(super.e);

  factory AppDatabase.persistent() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return AppDatabase(_openPersistentConnection());
  }

  factory AppDatabase.inMemory() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return AppDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS cache_entries (
          cache_key TEXT PRIMARY KEY NOT NULL,
          payload_json TEXT NOT NULL,
          updated_at_ms INTEGER NOT NULL,
          stale_after_seconds INTEGER NOT NULL
        )
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS pending_step_syncs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL UNIQUE,
          steps INTEGER NOT NULL,
          distance_m INTEGER,
          calories INTEGER,
          active_minutes INTEGER,
          source TEXT NOT NULL DEFAULT 'pedometer',
          attempts INTEGER NOT NULL DEFAULT 0,
          next_retry_at_ms INTEGER NOT NULL,
          created_at_ms INTEGER NOT NULL,
          last_error TEXT
        )
      ''');

      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_pending_step_syncs_retry ON pending_step_syncs (next_retry_at_ms)',
      );
    },
  );

  /// Reads a cached JSON snapshot by key, or returns `null` if absent.
  Future<CacheEntryRecord?> readCache(String key) async {
    final rows = await customSelect(
      'SELECT cache_key, payload_json, updated_at_ms, stale_after_seconds '
      'FROM cache_entries WHERE cache_key = ? LIMIT 1',
      variables: [Variable.withString(key)],
    ).get();

    if (rows.isEmpty) return null;
    final row = rows.first;
    return CacheEntryRecord(
      key: row.read<String>('cache_key'),
      payloadJson: row.read<String>('payload_json'),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('updated_at_ms'),
        isUtc: true,
      ),
      staleAfter: Duration(seconds: row.read<int>('stale_after_seconds')),
    );
  }

  /// Upserts a JSON snapshot with its freshness window.
  Future<void> writeCache({
    required String key,
    required String payloadJson,
    required Duration staleAfter,
    DateTime? now,
  }) async {
    final ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await customStatement(
      '''
      INSERT INTO cache_entries (cache_key, payload_json, updated_at_ms, stale_after_seconds)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(cache_key) DO UPDATE SET
        payload_json = excluded.payload_json,
        updated_at_ms = excluded.updated_at_ms,
        stale_after_seconds = excluded.stale_after_seconds
      ''',
      [key, payloadJson, ts, staleAfter.inSeconds],
    );
  }

  Future<void> deleteCache(String key) async {
    await customStatement(
      'DELETE FROM cache_entries WHERE cache_key = ?',
      [key],
    );
  }

  /// Clears all user-scoped cached payloads and pending step sync rows on
  /// logout or session invalidation without touching app preferences.
  Future<void> clearAllUserData() async {
    await customStatement('DELETE FROM cache_entries');
    await customStatement('DELETE FROM pending_step_syncs');
  }

  /// Enqueues or merges a day's step sync monotonically (keeps max steps for the date).
  Future<void> upsertPendingStepSync({
    required String date,
    required int steps,
    int? distanceM,
    int? calories,
    int? activeMinutes,
    String source = 'pedometer',
    DateTime? now,
  }) async {
    final ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await customStatement(
      '''
      INSERT INTO pending_step_syncs (
        date, steps, distance_m, calories, active_minutes, source,
        attempts, next_retry_at_ms, created_at_ms, last_error
      ) VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, NULL)
      ON CONFLICT(date) DO UPDATE SET
        steps = MAX(pending_step_syncs.steps, excluded.steps),
        distance_m = COALESCE(excluded.distance_m, pending_step_syncs.distance_m),
        calories = COALESCE(excluded.calories, pending_step_syncs.calories),
        active_minutes = COALESCE(excluded.active_minutes, pending_step_syncs.active_minutes),
        source = excluded.source,
        next_retry_at_ms = MIN(pending_step_syncs.next_retry_at_ms, excluded.next_retry_at_ms)
      ''',
      [date, steps, distanceM, calories, activeMinutes, source, ts, ts],
    );
  }

  /// Lists all pending step syncs eligible for retry at [now].
  Future<List<PendingStepSyncRecord>> duePendingStepSyncs({DateTime? now}) async {
    final ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final rows = await customSelect(
      'SELECT * FROM pending_step_syncs WHERE next_retry_at_ms <= ? ORDER BY date ASC',
      variables: [Variable.withInt(ts)],
    ).get();
    return rows.map(_mapPendingRow).toList();
  }

  Future<List<PendingStepSyncRecord>> allPendingStepSyncs() async {
    final rows = await customSelect(
      'SELECT * FROM pending_step_syncs ORDER BY date ASC',
    ).get();
    return rows.map(_mapPendingRow).toList();
  }

  Future<void> deletePendingStepSync(String date) async {
    await customStatement(
      'DELETE FROM pending_step_syncs WHERE date = ?',
      [date],
    );
  }

  Future<void> markPendingStepSyncFailed({
    required String date,
    required int attempts,
    required DateTime nextRetryAt,
    required String error,
  }) async {
    await customStatement(
      '''
      UPDATE pending_step_syncs
      SET attempts = ?, next_retry_at_ms = ?, last_error = ?
      WHERE date = ?
      ''',
      [attempts, nextRetryAt.toUtc().millisecondsSinceEpoch, error, date],
    );
  }

  PendingStepSyncRecord _mapPendingRow(QueryRow row) {
    return PendingStepSyncRecord(
      id: row.read<int>('id'),
      date: row.read<String>('date'),
      steps: row.read<int>('steps'),
      distanceM: row.readNullable<int>('distance_m'),
      calories: row.readNullable<int>('calories'),
      activeMinutes: row.readNullable<int>('active_minutes'),
      source: row.read<String>('source'),
      attempts: row.read<int>('attempts'),
      nextRetryAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('next_retry_at_ms'),
        isUtc: true,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('created_at_ms'),
        isUtc: true,
      ),
      lastError: row.readNullable<String>('last_error'),
    );
  }
}

LazyDatabase _openPersistentConnection() {
  return LazyDatabase(() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'stridestreak_cache.sqlite'));
      return NativeDatabase.createInBackground(file);
    } catch (_) {
      // Headless unit/widget tests without path_provider cleanly fall back to
      // an isolated in-memory Drift SQLite database.
      return NativeDatabase.memory();
    }
  });
}
