import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/connectivity_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/step_sync_service.dart';
import '../data/steps_repository.dart';

enum SyncVisualState { idle, syncing, offline }

/// Lightweight UI sync-status model rendered as a subtle caption on Home
/// (e.g. "Last synced 5 min ago" or "Offline, will sync later").
@immutable
class SyncStatusState {
  const SyncStatusState({
    this.status = SyncVisualState.idle,
    this.lastSyncedAt,
    this.pendingCount = 0,
    this.heldBannerMessage,
    this.timezoneMismatchMessage,
  });

  final SyncVisualState status;
  final DateTime? lastSyncedAt;
  final int pendingCount;
  final String? heldBannerMessage;
  final String? timezoneMismatchMessage;

  String labelAt(DateTime nowUtc) {
    if (status == SyncVisualState.syncing) return 'Syncing steps...';
    if (status == SyncVisualState.offline) {
      return pendingCount > 0
          ? 'Offline, $pendingCount day${pendingCount == 1 ? '' : 's'} will sync later'
          : 'Offline, will sync later';
    }
    if (lastSyncedAt == null) return 'Ready to sync';
    final diff = nowUtc.difference(lastSyncedAt!);
    if (diff.inSeconds < 60) return 'Synced just now';
    if (diff.inMinutes < 60) return 'Last synced ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Last synced ${diff.inHours}h ago';
    return 'Last synced ${diff.inDays}d ago';
  }

  SyncStatusState copyWith({
    SyncVisualState? status,
    DateTime? lastSyncedAt,
    int? pendingCount,
    String? heldBannerMessage,
    bool clearHeldBanner = false,
    String? timezoneMismatchMessage,
    bool clearTimezoneBanner = false,
  }) {
    return SyncStatusState(
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      pendingCount: pendingCount ?? this.pendingCount,
      heldBannerMessage: clearHeldBanner
          ? null
          : (heldBannerMessage ?? this.heldBannerMessage),
      timezoneMismatchMessage: clearTimezoneBanner
          ? null
          : (timezoneMismatchMessage ?? this.timezoneMismatchMessage),
    );
  }
}

class SyncStatusController extends Notifier<SyncStatusState> {
  StreamSubscription<int>? _pendingSub;
  StreamSubscription<bool>? _connSub;

  @override
  SyncStatusState build() {
    _pendingSub?.cancel();
    _connSub?.cancel();

    final repo = ref.watch(stepsRepositoryProvider);
    _pendingSub = repo.watchPendingCount().listen((count) {
      if (state.pendingCount != count) {
        state = state.copyWith(pendingCount: count);
      }
    });

    _connSub = ref.watch(connectivityServiceProvider).onStatusChanged.listen(
      (online) {
        if (!online) {
          state = state.copyWith(status: SyncVisualState.offline);
        } else if (state.status == SyncVisualState.offline) {
          state = state.copyWith(status: SyncVisualState.idle);
        }
      },
    );

    ref.onDispose(() {
      unawaited(_pendingSub?.cancel());
      unawaited(_connSub?.cancel());
    });

    return const SyncStatusState();
  }

  Future<StepSyncOutcome> triggerSync({
    required StepSyncReason reason,
    bool reconcile = false,
  }) async {
    final user = ref.read(authControllerProvider).value?.user;
    if (user == null) {
      return const StepSyncOutcome(
        status: StepSyncOutcomeStatus.unauthorized,
      );
    }

    state = state.copyWith(status: SyncVisualState.syncing);
    final outcome = await ref.read(stepSyncServiceProvider).sync(
          reason: reason,
          profileTimezone: user.timezone,
        );

    if (reconcile &&
        (outcome.status == StepSyncOutcomeStatus.synced ||
            outcome.status == StepSyncOutcomeStatus.skippedNoChanges)) {
      await ref.read(stepsRepositoryProvider).reconcileWithServer();
    }

    final isOffline = outcome.status == StepSyncOutcomeStatus.deferredOffline;
    state = state.copyWith(
      status: isOffline ? SyncVisualState.offline : SyncVisualState.idle,
      lastSyncedAt: outcome.status == StepSyncOutcomeStatus.synced ||
              outcome.status == StepSyncOutcomeStatus.skippedNoChanges
          ? DateTime.now().toUtc()
          : state.lastSyncedAt,
      heldBannerMessage: outcome.heldMessage,
      clearHeldBanner: outcome.heldMessage == null &&
          outcome.status == StepSyncOutcomeStatus.synced,
      timezoneMismatchMessage: outcome.timezoneBanner,
      clearTimezoneBanner: outcome.timezoneBanner == null,
    );

    return outcome;
  }
}

final syncStatusProvider =
    NotifierProvider<SyncStatusController, SyncStatusState>(
      SyncStatusController.new,
    );
