import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'user_database.dart';

bool _isTestBinding() {
  try {
    return WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
  } catch (_) {
    return false;
  }
}

/// Decouples the active signed-in user ID from [userDatabaseProvider] so there
/// is never a circular dependency between `authControllerProvider`,
/// `userDatabaseProvider`, `sessionCleanerProvider`, and `stepSyncServiceProvider`.
class ActiveUserIdNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void setUserId(int? userId) {
    if (state != userId) state = userId;
  }
}

final activeUserIdProvider = NotifierProvider<ActiveUserIdNotifier, int?>(
  ActiveUserIdNotifier.new,
);

/// Provides a dedicated Drift [UserDatabase] scoped to the currently signed-in
/// user ID (`stridestreak_user_<userId>.sqlite`).
final userDatabaseProvider = Provider<UserDatabase>((ref) {
  final userId = ref.watch(activeUserIdProvider);

  final db = (userId == null || _isTestBinding())
      ? UserDatabase.inMemory(userId: userId ?? 0)
      : UserDatabase.forUser(userId);

  ref.onDispose(() {
    unawaited(db.close());
  });
  return db;
});
