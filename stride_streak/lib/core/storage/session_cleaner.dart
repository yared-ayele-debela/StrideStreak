import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cache/app_database.dart';
import '../cache/swr_cache_service.dart';
import '../db/user_database.dart';
import '../db/user_database_provider.dart';
import '../sync/background_sync_scheduler.dart';
import 'token_store.dart';

/// Coordinates clearing all user-scoped local state on logout or 401:
///  1. Cancels background WorkManager tasks
///  2. Clears auth tokens & last-known user snapshot in [TokenStore]
///  3. Wipes the per-user Drift [UserDatabase] (`step_days`, `cache_entries`,
///     `pending_walks`) and deletes its SQLite file
///  4. Clears legacy [AppDatabase] cache tables
///
/// App-wide user preferences stored in `SharedPreferences` (such as theme mode
/// and language) are intentionally preserved.
class SessionCleaner {
  SessionCleaner({
    required TokenStore tokenStore,
    required AppDatabase database,
    UserDatabase? userDatabase,
    VoidCallback? onCancelActiveSyncs,
    VoidCallback? onResetUserProviders,
  })  : _tokenStore = tokenStore,
        _database = database,
        _userDatabase = userDatabase,
        _onCancelActiveSyncs = onCancelActiveSyncs,
        _onResetUserProviders = onResetUserProviders;

  final TokenStore _tokenStore;
  final AppDatabase _database;
  final UserDatabase? _userDatabase;
  final VoidCallback? _onCancelActiveSyncs;
  final VoidCallback? _onResetUserProviders;

  Future<void> clearUserSession() async {
    _onCancelActiveSyncs?.call();

    final previousUserId = _tokenStore.cachedUserId ?? _userDatabase?.userId;

    await BackgroundSyncScheduler.cancelAll();
    await _tokenStore.clearSession();

    try {
      await _userDatabase?.clearAllUserData();
    } catch (e) {
      debugPrint('SessionCleaner failed to clear UserDatabase: $e');
    }

    if (previousUserId != null && previousUserId > 0) {
      await UserDatabase.deleteUserDatabaseFile(previousUserId);
    }

    try {
      await _database.clearAllUserData();
    } catch (e) {
      debugPrint('SessionCleaner failed to clear legacy database: $e');
    }

    _onResetUserProviders?.call();
  }
}

final sessionCleanerProvider = Provider<SessionCleaner>((ref) {
  return SessionCleaner(
    tokenStore: ref.watch(tokenStoreProvider),
    database: ref.watch(appDatabaseProvider),
    userDatabase: ref.read(userDatabaseProvider),
  );
});
