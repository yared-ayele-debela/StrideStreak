import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';
import '../storage/token_store.dart';

enum RealtimeConnectionStatus { disconnected, connecting, connected, paused }

@immutable
class RealtimeMessage {
  const RealtimeMessage({
    required this.channelName,
    required this.eventName,
    required this.payload,
  });

  final String channelName;
  final String eventName;
  final Map<String, dynamic> payload;
}

/// Socket transport abstraction so [RealtimeService] reconnection, channel
/// scoping, and polling fallback can be unit-tested with a fake socket.
abstract interface class RealtimeTransport {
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
  });

  Future<void> disconnect();
  Future<void> subscribe(String channelName);
  Future<void> unsubscribe(String channelName);
}

/// Production transport connecting to Laravel Reverb (Pusher protocol) via
/// `pusher_channels_flutter`.
class PusherReverbTransport implements RealtimeTransport {
  PusherReverbTransport({PusherChannelsFlutter? pusher})
      : _pusher = pusher ?? PusherChannelsFlutter.getInstance();

  final PusherChannelsFlutter _pusher;
  bool _initialized = false;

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
    onStatusChanged(RealtimeConnectionStatus.connecting);
    if (!_initialized) {
      await _pusher.init(
        apiKey: apiKey,
        cluster: 'mt1',
        useTLS: useTls,
        onConnectionStateChange: (current, previous) {
          switch (current.toUpperCase()) {
            case 'CONNECTED':
              onStatusChanged(RealtimeConnectionStatus.connected);
            case 'CONNECTING':
            case 'RECONNECTING':
              onStatusChanged(RealtimeConnectionStatus.connecting);
            default:
              onStatusChanged(RealtimeConnectionStatus.disconnected);
          }
        },
        onError: (message, code, error) {
          onError(Exception('Reverb error ($code): $message'));
        },
        onEvent: (event) {
          onMessage(
            RealtimeMessage(
              channelName: event.channelName,
              eventName: event.eventName,
              payload: _decodePayload(event.data),
            ),
          );
        },
        onAuthorizer: (channelName, socketId, options) async {
          return authorizer(channelName, socketId);
        },
      );
      _initialized = true;
    }
    await _pusher.connect();
  }

  @override
  Future<void> disconnect() async {
    if (!_initialized) return;
    await _pusher.disconnect();
  }

  @override
  Future<void> subscribe(String channelName) async {
    if (!_initialized) return;
    await _pusher.subscribe(channelName: channelName);
  }

  @override
  Future<void> unsubscribe(String channelName) async {
    if (!_initialized) return;
    await _pusher.unsubscribe(channelName: channelName);
  }

  static Map<String, dynamic> _decodePayload(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }
    return const <String, dynamic>{};
  }
}

/// Singleton Laravel Reverb coordinator with:
/// - Bearer-authenticated private channel authorization (`/broadcasting/auth`)
/// - Connect after login, disconnect on logout
/// - Exponential backoff reconnect + automatic reconnect when network returns
/// - Lifecycle pause in background / resume in foreground
/// - Screen-scoped subscriptions (`private-posts.{id}`, `private-leagues.{id}`,
///   `private-challenges.{id}`, `private-users.{id}`)
/// - Automatic polling fallback whenever the socket is disconnected
class RealtimeService {
  RealtimeService({
    required AppConfig config,
    required TokenStore tokenStore,
    required ApiClient apiClient,
    required ConnectivityService connectivity,
    RealtimeTransport? transport,
    Duration baseReconnectDelay = const Duration(seconds: 2),
    Duration maxReconnectDelay = const Duration(seconds: 60),
    Duration fallbackPollInterval = const Duration(seconds: 20),
    Future<void> Function(Duration)? delayFn,
  })  : _config = config,
        _tokenStore = tokenStore,
        _apiClient = apiClient,
        _connectivity = connectivity,
        _transport = transport ?? PusherReverbTransport(),
        _baseReconnectDelay = baseReconnectDelay,
        _maxReconnectDelay = maxReconnectDelay,
        _fallbackPollInterval = fallbackPollInterval,
        _delayFn = delayFn;

  final AppConfig _config;
  final TokenStore _tokenStore;
  final ApiClient _apiClient;
  final ConnectivityService _connectivity;
  final RealtimeTransport _transport;
  final Duration _baseReconnectDelay;
  final Duration _maxReconnectDelay;
  final Duration _fallbackPollInterval;
  final Future<void> Function(Duration)? _delayFn;

  final StreamController<RealtimeConnectionStatus> _statusController =
      StreamController<RealtimeConnectionStatus>.broadcast();
  final StreamController<RealtimeMessage> _messageController =
      StreamController<RealtimeMessage>.broadcast();

  final Map<String, int> _channelRefCounts = <String, int>{};
  final Set<VoidCallback> _fallbackPollers = <VoidCallback>{};

  RealtimeConnectionStatus _status = RealtimeConnectionStatus.disconnected;
  bool _shouldBeConnected = false;
  bool _isPausedForBackground = false;
  int _reconnectAttempt = 0;
  Timer? _reconnectTimer;
  Timer? _fallbackPollTimer;
  StreamSubscription<bool>? _connectivitySub;

  RealtimeConnectionStatus get status => _status;
  bool get isConnected => _status == RealtimeConnectionStatus.connected;
  Set<String> get activeChannels => Set<String>.unmodifiable(_channelRefCounts.keys);

  Stream<RealtimeConnectionStatus> get statusStream => _statusController.stream;
  Stream<RealtimeMessage> get messageStream => _messageController.stream;

  /// Connects to Reverb after login and starts watching connectivity changes.
  Future<void> connect() async {
    if (_config.useMocks) return;
    // pusher_channels_flutter on web requires external pusher-js script; fall
    // back cleanly to periodic polling on web without throwing JS errors.
    if (kIsWeb && _transport is PusherReverbTransport) {
      _shouldBeConnected = false;
      _setStatus(RealtimeConnectionStatus.disconnected);
      _ensureFallbackPolling();
      return;
    }
    final token = _tokenStore.cachedToken ?? await _tokenStore.getToken();
    if (token == null || token.isEmpty) return;

    _shouldBeConnected = true;
    _isPausedForBackground = false;
    _listenToConnectivity();
    await _attemptConnect();
  }

  /// Cleanly disconnects and clears all channel subscriptions on logout.
  Future<void> disconnect() async {
    _shouldBeConnected = false;
    _isPausedForBackground = false;
    _reconnectAttempt = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _stopFallbackPolling();

    final channels = _channelRefCounts.keys.toList();
    _channelRefCounts.clear();
    for (final ch in channels) {
      try {
        await _transport.unsubscribe(ch);
      } catch (_) {}
    }

    try {
      await _transport.disconnect();
    } catch (_) {}
    _setStatus(RealtimeConnectionStatus.disconnected);
  }

  /// Pauses socket connection when app moves to the background to save battery.
  Future<void> pauseForBackground() async {
    if (!_shouldBeConnected || _isPausedForBackground) return;
    _isPausedForBackground = true;
    _reconnectTimer?.cancel();
    _stopFallbackPolling();
    try {
      await _transport.disconnect();
    } catch (_) {}
    _setStatus(RealtimeConnectionStatus.paused);
  }

  /// Resumes socket connection and re-subscribes active screen channels on foreground.
  Future<void> resumeFromForeground() async {
    if (!_shouldBeConnected || !_isPausedForBackground) return;
    _isPausedForBackground = false;
    _reconnectAttempt = 0;
    await _attemptConnect();
  }

  /// Subscribes to a screen-scoped channel with ref-counting and returns an
  /// unsubscribe disposer. Optionally registers a [fallbackPoller] invoked
  /// periodically whenever the socket is disconnected.
  VoidCallback subscribeScoped(
    String channelName, {
    VoidCallback? fallbackPoller,
  }) {
    final prevCount = _channelRefCounts[channelName] ?? 0;
    _channelRefCounts[channelName] = prevCount + 1;
    if (fallbackPoller != null) {
      _fallbackPollers.add(fallbackPoller);
      if (!isConnected) {
        _ensureFallbackPolling();
      }
    }

    if (prevCount == 0 && isConnected) {
      unawaited(_safeSubscribe(channelName));
    }

    var disposed = false;
    return () {
      if (disposed) return;
      disposed = true;
      if (fallbackPoller != null) {
        _fallbackPollers.remove(fallbackPoller);
      }
      final current = _channelRefCounts[channelName] ?? 0;
      if (current <= 1) {
        _channelRefCounts.remove(channelName);
        if (isConnected) {
          unawaited(_safeUnsubscribe(channelName));
        }
      } else {
        _channelRefCounts[channelName] = current - 1;
      }
      if (_fallbackPollers.isEmpty) {
        _stopFallbackPolling();
      }
    };
  }

  /// Channel name helpers matching `backend/routes/channels.php`.
  static String userChannel(int userId) => 'private-users.$userId';
  static String postChannel(int postId) => 'private-posts.$postId';
  static String leagueChannel(int leagueId) => 'private-leagues.$leagueId';
  static String challengeChannel(int challengeId) =>
      'private-challenges.$challengeId';

  Future<void> _attemptConnect() async {
    if (!_shouldBeConnected || _isPausedForBackground) return;
    if (kIsWeb && _transport is PusherReverbTransport) {
      _setStatus(RealtimeConnectionStatus.disconnected);
      _ensureFallbackPolling();
      return;
    }

    final online = await _connectivity.isConnected;
    if (!online) {
      _setStatus(RealtimeConnectionStatus.disconnected);
      _ensureFallbackPolling();
      return;
    }

    try {
      await _transport.connect(
        host: _config.reverbHost,
        port: _config.reverbPort,
        apiKey: _config.reverbKey,
        useTls: _config.reverbPort == 443,
        authorizer: _authorizeChannel,
        onStatusChanged: _handleTransportStatus,
        onMessage: (msg) {
          if (!_messageController.isClosed) {
            _messageController.add(msg);
          }
        },
        onError: (err) {
          debugPrint('RealtimeService error: $err');
          _handleDisconnectAndScheduleRetry();
        },
      );
    } catch (e) {
      debugPrint('RealtimeService connect failed: $e');
      _handleDisconnectAndScheduleRetry();
    }
  }

  Future<Map<String, dynamic>> _authorizeChannel(
    String channelName,
    String socketId,
  ) async {
    try {
      final authUrl = _broadcastAuthUrl(_config.baseUrl);
      final res = await _apiClient.post<Map<String, dynamic>>(
        authUrl,
        data: <String, dynamic>{
          'channel_name': channelName,
          'socket_id': socketId,
        },
      );
      return res.data ?? const <String, dynamic>{};
    } catch (e) {
      debugPrint('RealtimeService channel auth failed for $channelName: $e');
      return const <String, dynamic>{};
    }
  }

  static String _broadcastAuthUrl(String apiBaseUrl) {
    final trimmed = apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/api/v1')) {
      return '${trimmed.substring(0, trimmed.length - 7)}/broadcasting/auth';
    }
    return '$trimmed/broadcasting/auth';
  }

  void _handleTransportStatus(RealtimeConnectionStatus next) {
    _setStatus(next);
    if (next == RealtimeConnectionStatus.connected) {
      _reconnectAttempt = 0;
      _reconnectTimer?.cancel();
      _stopFallbackPolling();
      for (final ch in _channelRefCounts.keys.toList()) {
        unawaited(_safeSubscribe(ch));
      }
    } else if (next == RealtimeConnectionStatus.disconnected &&
        _shouldBeConnected &&
        !_isPausedForBackground) {
      _handleDisconnectAndScheduleRetry();
    }
  }

  void _handleDisconnectAndScheduleRetry() {
    _setStatus(RealtimeConnectionStatus.disconnected);
    _ensureFallbackPolling();

    if (!_shouldBeConnected || _isPausedForBackground) return;
    if (_reconnectTimer?.isActive == true) return;

    final backoffMs = math.min(
      _maxReconnectDelay.inMilliseconds,
      _baseReconnectDelay.inMilliseconds * (1 << _reconnectAttempt.clamp(0, 6)),
    );
    _reconnectAttempt++;
    final delay = Duration(milliseconds: backoffMs);

    if (_delayFn != null) {
      unawaited(
        _delayFn(delay).then((_) {
          if (_shouldBeConnected && !_isPausedForBackground && !isConnected) {
            unawaited(_attemptConnect());
          }
        }),
      );
    } else {
      _reconnectTimer = Timer(delay, () {
        unawaited(_attemptConnect());
      });
    }
  }

  void _ensureFallbackPolling() {
    if (_fallbackPollers.isEmpty || _fallbackPollTimer?.isActive == true) return;
    _fallbackPollTimer = Timer.periodic(_fallbackPollInterval, (_) {
      if (isConnected || _isPausedForBackground) {
        _stopFallbackPolling();
        return;
      }
      for (final poll in _fallbackPollers.toList()) {
        poll();
      }
    });
  }

  void _stopFallbackPolling() {
    _fallbackPollTimer?.cancel();
    _fallbackPollTimer = null;
  }

  void _listenToConnectivity() {
    if (_connectivitySub != null) return;
    _connectivitySub = _connectivity.onStatusChanged.listen((online) {
      if (online && _shouldBeConnected && !_isPausedForBackground && !isConnected) {
        _reconnectAttempt = 0;
        _reconnectTimer?.cancel();
        unawaited(_attemptConnect());
      } else if (!online) {
        _setStatus(RealtimeConnectionStatus.disconnected);
        _ensureFallbackPolling();
      }
    });
  }

  Future<void> _safeSubscribe(String channel) async {
    try {
      await _transport.subscribe(channel);
    } catch (e) {
      debugPrint('RealtimeService subscribe($channel) failed: $e');
    }
  }

  Future<void> _safeUnsubscribe(String channel) async {
    try {
      await _transport.unsubscribe(channel);
    } catch (_) {}
  }

  void _setStatus(RealtimeConnectionStatus next) {
    if (_status == next) return;
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    await disconnect();
    await _statusController.close();
    await _messageController.close();
  }
}

final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final service = RealtimeService(
    config: ref.watch(appConfigProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    apiClient: ref.watch(apiClientProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
