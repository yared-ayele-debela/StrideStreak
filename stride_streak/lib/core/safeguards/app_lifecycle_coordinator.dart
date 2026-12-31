import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/auth_session_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/cheers/data/cheers_notifications_repository.dart';
import '../../features/steps/data/step_sync_service.dart';
import '../../features/steps/presentation/sync_status_provider.dart';
import '../../features/walks/data/walks_repository.dart';
import '../config/app_config.dart';
import '../deep_links/deep_link_service.dart';
import '../notifications/push_notification_service.dart';
import '../realtime/realtime_service.dart';
import 'production_safeguards.dart';

/// Root lifecycle coordinator wrapping the app shell:
/// - On foreground resume: refreshes `/me`, triggers step sync, flushes offline
///   walks, refreshes unread badge counts, and resumes Reverb realtime socket
/// - On background pause: pauses Reverb realtime socket
/// - Manages private user channel subscription (`private-users.{userId}`)
/// - Initializes Push Notifications & Deep Links
/// - Renders blocking [ForceUpdateScreen] when app version < `min_supported_version`
/// - Renders non-blocking [GlobalOfflineBanner] when offline
class AppLifecycleCoordinator extends ConsumerStatefulWidget {
  const AppLifecycleCoordinator({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLifecycleCoordinator> createState() =>
      _AppLifecycleCoordinatorState();
}

class _AppLifecycleCoordinatorState
    extends ConsumerState<AppLifecycleCoordinator>
    with WidgetsBindingObserver {
  VoidCallback? _userChannelUnsub;
  StreamSubscription<RealtimeMessage>? _realtimeMessageSub;
  int? _subscribedUserId;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isWidgetTest) return;
      final config = ref.read(appConfigProvider);
      if (!config.useMocks) {
        unawaited(ref.read(pushNotificationServiceProvider).initialize());
        unawaited(ref.read(deepLinkServiceProvider).start());
      }
      _syncRealtimeForAuth(ref.read(authControllerProvider).value);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _userChannelUnsub?.call();
    unawaited(_realtimeMessageSub?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final config = ref.read(appConfigProvider);
    if (config.useMocks) return;

    final user = ref.read(authControllerProvider).value?.user;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(ref.read(realtimeServiceProvider).pauseForBackground());
      return;
    }

    if (state == AppLifecycleState.resumed && user != null) {
      unawaited(ref.read(authControllerProvider.notifier).refreshMe());
      unawaited(
        ref
            .read(syncStatusProvider.notifier)
            .triggerSync(reason: StepSyncReason.appResume),
      );
      unawaited(ref.read(walksRepositoryProvider).flushPendingWalks());
      unawaited(ref.read(unreadCountsProvider.notifier).refreshFromServer());
      unawaited(ref.read(realtimeServiceProvider).resumeFromForeground());
    }
  }

  void _syncRealtimeForAuth(AuthSessionState? session) {
    final user = session?.user;
    final realtime = ref.read(realtimeServiceProvider);

    if (user == null) {
      _userChannelUnsub?.call();
      _userChannelUnsub = null;
      _subscribedUserId = null;
      unawaited(realtime.disconnect());
      return;
    }

    if (_subscribedUserId == user.id) return;
    _userChannelUnsub?.call();
    _subscribedUserId = user.id;

    unawaited(realtime.connect());
    unawaited(ref.read(unreadCountsProvider.notifier).refreshFromServer());
    _userChannelUnsub = realtime.subscribeScoped(
      RealtimeService.userChannel(user.id),
      fallbackPoller: () {
        unawaited(ref.read(unreadCountsProvider.notifier).refreshFromServer());
      },
    );

    _realtimeMessageSub ??= realtime.messageStream.listen(_handleRealtimeEvent);
  }

  void _handleRealtimeEvent(RealtimeMessage msg) {
    final subscribedId = _subscribedUserId;
    if (subscribedId != null &&
        msg.channelName.isNotEmpty &&
        msg.channelName != RealtimeService.userChannel(subscribedId)) {
      return;
    }

    final event = msg.eventName.toLowerCase();
    final counts = ref.read(unreadCountsProvider.notifier);
    if (event.contains('cheer')) {
      final serverCheers = (msg.payload['unread_cheers_count'] as num?)?.toInt();
      final serverNotifs =
          (msg.payload['unread_notifications_count'] as num?)?.toInt();
      if (serverCheers != null || serverNotifs != null) {
        counts.syncFromServerCounts(
          unreadCheers: serverCheers,
          unreadNotifications: serverNotifs,
        );
      } else {
        counts.incrementCheers();
      }
    } else if (event.contains('badge')) {
      counts.incrementUnseenBadges();
    } else if (event.contains('notification')) {
      counts.incrementNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AuthSessionState>>(
      authControllerProvider,
      (_, next) => _syncRealtimeForAuth(next.value),
    );

    final forceUpdate = ref.watch(forceUpdateRequiredProvider).value ?? false;
    if (forceUpdate) {
      return const ForceUpdateScreen();
    }

    return Column(
      children: [
        const GlobalOfflineBanner(),
        Expanded(child: widget.child),
      ],
    );
  }
}
