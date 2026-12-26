import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stride_streak/core/config/app_config.dart';
import 'package:stride_streak/core/deep_links/deep_link_service.dart';
import 'package:stride_streak/core/network/api_client.dart';
import 'package:stride_streak/core/network/auth_event_bus.dart';
import 'package:stride_streak/core/network/connectivity_service.dart';
import 'package:stride_streak/core/notifications/notification_router.dart';
import 'package:stride_streak/core/realtime/realtime_service.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/core/safeguards/production_safeguards.dart';
import 'package:stride_streak/core/storage/token_store.dart';

class _FakeConnectivity implements ConnectivityService {
  bool online = true;
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();

  void emitOnline(bool value) {
    online = value;
    _ctrl.add(value);
  }

  @override
  Future<bool> get isConnected async => online;

  @override
  Stream<bool> get onStatusChanged => _ctrl.stream;

  Future<void> dispose() => _ctrl.close();
}

class _FakeRealtimeTransport implements RealtimeTransport {
  int connectCalls = 0;
  int disconnectCalls = 0;
  final List<String> subscribed = <String>[];
  final List<String> unsubscribed = <String>[];

  void Function(RealtimeConnectionStatus)? _onStatus;
  void Function(RealtimeMessage)? _onMessage;
  bool failNextConnect = false;

  @override
  Future<void> connect({
    required String host,
    required int port,
    required String apiKey,
    required bool useTls,
    required Future<Map<String, dynamic>> Function(
      String channelName,
      String socketId,
    ) authorizer,
    required void Function(RealtimeConnectionStatus status) onStatusChanged,
    required void Function(RealtimeMessage message) onMessage,
    required void Function(Object error) onError,
  }) async {
    connectCalls++;
    _onStatus = onStatusChanged;
    _onMessage = onMessage;
    if (failNextConnect) {
      failNextConnect = false;
      throw Exception('Simulated socket failure');
    }
    onStatusChanged(RealtimeConnectionStatus.connected);
  }

  void simulateDrop() => _onStatus?.call(RealtimeConnectionStatus.disconnected);

  void emitEvent(RealtimeMessage msg) => _onMessage?.call(msg);

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _onStatus?.call(RealtimeConnectionStatus.disconnected);
  }

  @override
  Future<void> subscribe(String channelName) async {
    subscribed.add(channelName);
  }

  @override
  Future<void> unsubscribe(String channelName) async {
    unsubscribed.add(channelName);
  }
}

void main() {
  group('NotificationRouter routing table (widget integration)', () {
    testWidgets('routes every notification type/id payload to the exact GoRouter destination', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: AppRoutes.home,
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (_, _) => const Scaffold(body: Text('DEST:home')),
          ),
          GoRoute(
            path: AppRoutes.cheersInbox,
            builder: (_, _) => const Scaffold(body: Text('DEST:cheers')),
          ),
          GoRoute(
            path: AppRoutes.userProfile,
            builder: (_, s) => Scaffold(
              body: Text('DEST:user:${s.pathParameters['userId']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.followRequests,
            builder: (_, _) => const Scaffold(body: Text('DEST:requests')),
          ),
          GoRoute(
            path: AppRoutes.postDetail,
            builder: (_, s) => Scaffold(
              body: Text('DEST:post:${s.pathParameters['postId']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.challengeInvite,
            builder: (_, s) => Scaffold(
              body: Text('DEST:challenge_invite:${s.pathParameters['challengeId']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.challengeResult,
            builder: (_, s) => Scaffold(
              body: Text(
                'DEST:challenge_result:${s.pathParameters['challengeId']}:${s.uri.queryParameters['outcome']}',
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.leaderboard,
            builder: (_, s) => Scaffold(
              body: Text('DEST:leaderboard:${s.uri.queryParameters['showResult']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.badgeUnlock,
            builder: (_, _) => const Scaffold(body: Text('DEST:badge_unlock')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      final cases = <({Map<String, dynamic> payload, String expectedText})>[
        (payload: {'type': 'streak_at_risk'}, expectedText: 'DEST:home'),
        (payload: {'type': 'cheer'}, expectedText: 'DEST:cheers'),
        (payload: {'type': 'follower', 'user_id': '42'}, expectedText: 'DEST:user:42'),
        (payload: {'type': 'follow_request'}, expectedText: 'DEST:requests'),
        (payload: {'type': 'like', 'post_id': '77'}, expectedText: 'DEST:post:77'),
        (payload: {'type': 'comment', 'id': '88'}, expectedText: 'DEST:post:88'),
        (
          payload: {'type': 'challenge_invite', 'challenge_id': '12'},
          expectedText: 'DEST:challenge_invite:12',
        ),
        (
          payload: {'type': 'challenge_result', 'challenge_id': '12', 'outcome': 'win'},
          expectedText: 'DEST:challenge_result:12:win',
        ),
        (payload: {'type': 'league_result'}, expectedText: 'DEST:leaderboard:1'),
        (payload: {'type': 'badge_earned'}, expectedText: 'DEST:badge_unlock'),
      ];

      for (final c in cases) {
        final route = NotificationRouter.resolveRoute(c.payload);
        router.go(route);
        await tester.pumpAndSettle();
        expect(find.text(c.expectedText), findsOneWidget);
      }
    });
  });

  group('RealtimeService reconnection, scoping, and polling fallback', () {
    test('falls back to polling when socket drops, reconnects with backoff, and re-subscribes scoped channels', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      await tokenStore.saveToken('sanctum_token');
      final bus = AuthEventBus();
      addTearDown(bus.dispose);
      final connectivity = _FakeConnectivity();
      addTearDown(connectivity.dispose);
      final transport = _FakeRealtimeTransport();
      final reconnectDelays = <Duration>[];

      final apiClient = ApiClient(
        config: AppConfig.forEnvironment(AppEnvironment.dev),
        tokenStore: tokenStore,
        authEventBus: bus,
        forceEnableLogging: false,
      );

      final service = RealtimeService(
        config: AppConfig.forEnvironment(AppEnvironment.dev),
        tokenStore: tokenStore,
        apiClient: apiClient,
        connectivity: connectivity,
        transport: transport,
        baseReconnectDelay: const Duration(milliseconds: 50),
        fallbackPollInterval: const Duration(milliseconds: 40),
        delayFn: (d) async {
          reconnectDelays.add(d);
          await Future<void>.delayed(const Duration(milliseconds: 15));
        },
      );
      addTearDown(service.dispose);

      await service.connect();
      expect(service.isConnected, isTrue);

      var pollCount = 0;
      final unsubPost = service.subscribeScoped(
        RealtimeService.postChannel(42),
        fallbackPoller: () => pollCount++,
      );
      expect(transport.subscribed, contains('private-posts.42'));

      // Simulate network drop -> offline -> polling fallback kicks in.
      connectivity.emitOnline(false);
      transport.simulateDrop();
      await Future<void>.delayed(const Duration(milliseconds: 110));
      expect(service.isConnected, isFalse);
      expect(pollCount, greaterThanOrEqualTo(1));

      // Network returns -> reconnects & re-subscribes active channel.
      connectivity.emitOnline(true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(service.isConnected, isTrue);
      expect(
        transport.subscribed.where((c) => c == 'private-posts.42').length,
        greaterThanOrEqualTo(2),
      );

      // Disposing screen unsubscribes scoped channel.
      unsubPost();
      expect(transport.unsubscribed, contains('private-posts.42'));

      // Pause on background -> resume on foreground.
      await service.pauseForBackground();
      expect(service.status, RealtimeConnectionStatus.paused);
      await service.resumeFromForeground();
      expect(service.isConnected, isTrue);
    });
  });

  group('DeepLinkParser & ForceUpdate VersionComparator', () {
    test('parses custom scheme and HTTPS /c/{code} deep links', () {
      expect(
        DeepLinkParser.resolveInternalRoute(
          Uri.parse('stridestreak://challenge/55'),
        ),
        '/challenges/detail/55',
      );
      expect(
        DeepLinkParser.resolveInternalRoute(
          Uri.parse('stridestreak://challenge/55?invite=1'),
        ),
        '/challenges/invite/55',
      );
      expect(
        DeepLinkParser.resolveInternalRoute(
          Uri.parse('https://stridestreak.app/c/WALK99'),
        ),
        '/c/WALK99',
      );
    });

    test('VersionComparator triggers force update only when current < minSupported', () {
      expect(
        VersionComparator.isUpdateRequired(
          current: '1.0.0+1',
          minSupported: '1.1.0',
        ),
        isTrue,
      );
      expect(
        VersionComparator.isUpdateRequired(
          current: '1.2.0+5',
          minSupported: '1.2.0',
        ),
        isFalse,
      );
      expect(
        VersionComparator.isUpdateRequired(
          current: '2.0.0',
          minSupported: '1.9.9',
        ),
        isFalse,
      );
    });
  });
}
