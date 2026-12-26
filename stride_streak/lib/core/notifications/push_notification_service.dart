import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import 'notification_router.dart';

/// Top-level background FCM message handler.
@pragma('vm:entry-point')
Future<void> strideStreakFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Foreground banner payload emitted when a push arrives while the app is open.
@immutable
class InAppPushBanner {
  const InAppPushBanner({
    required this.title,
    required this.body,
    required this.payload,
  });

  final String title;
  final String body;
  final Map<String, dynamic> payload;
}

/// Coordinates FCM + `flutter_local_notifications`:
/// - Android 13+ & iOS permission requests
/// - 3 Android notification channels (`streak_reminders`, `social_activity`,
///   `challenges_leagues`)
/// - Foreground in-app banner stream + local notification display
/// - Background & terminated tap routing via [NotificationRouter] + [GoRouter]
class PushNotificationService {
  PushNotificationService({
    required GoRouter router,
    FlutterLocalNotificationsPlugin? localNotifications,
  })  : _router = router,
        _localNotifications =
            localNotifications ?? FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel streakChannel =
      AndroidNotificationChannel(
    'streak_reminders',
    'Streak Reminders',
    description: 'Evening nudges when your daily walking streak is at risk.',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel socialChannel =
      AndroidNotificationChannel(
    'social_activity',
    'Social & Cheers',
    description: 'Cheers, followers, likes, and comments from friends.',
    importance: Importance.defaultImportance,
  );

  static const AndroidNotificationChannel challengesLeaguesChannel =
      AndroidNotificationChannel(
    'challenges_leagues',
    'Challenges & Leagues',
    description: 'Challenge invites, weekly league results, and badge unlocks.',
    importance: Importance.high,
  );

  final GoRouter _router;
  final FlutterLocalNotificationsPlugin _localNotifications;

  final StreamController<InAppPushBanner> _foregroundBannerController =
      StreamController<InAppPushBanner>.broadcast();

  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;
  bool _initialized = false;

  Stream<InAppPushBanner> get foregroundBanners =>
      _foregroundBannerController.stream;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          final raw = response.payload;
          if (raw == null || raw.isEmpty) return;
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            handleNotificationTap(map);
          } catch (_) {}
        },
      );

      // Register the 3 Android notification channels.
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(streakChannel);
      await androidPlugin?.createNotificationChannel(socialChannel);
      await androidPlugin?.createNotificationChannel(challengesLeaguesChannel);

      if (Firebase.apps.isEmpty) return;

      FirebaseMessaging.onBackgroundMessage(
        strideStreakFirebaseMessagingBackgroundHandler,
      );

      // Foreground messages -> emit in-app banner & show local notification.
      _onMessageSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // Background tap -> route immediately.
      _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        handleNotificationTap(msg.data);
      });

      // Terminated app launch via notification tap.
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        handleNotificationTap(initialMessage.data);
      }
    } catch (e) {
      debugPrint('PushNotificationService.initialize skipped: $e');
    }
  }

  /// Requests Android 13+ / iOS push notification permission.
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted =
            await androidPlugin?.requestNotificationsPermission() ?? true;
        return granted;
      }
      if (Firebase.apps.isNotEmpty) {
        final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        return settings.authorizationStatus ==
                AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
      }
    } catch (e) {
      debugPrint('PushNotificationService.requestPermission skipped: $e');
    }
    return false;
  }

  /// Routes a tapped notification payload through [NotificationRouter] + [GoRouter].
  void handleNotificationTap(Map<String, dynamic> data) {
    final target = NotificationRouter.resolveRoute(data);
    _router.go(target);
  }

  void _onForegroundMessage(RemoteMessage message) {
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'StrideStreak';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        '';

    if (!_foregroundBannerController.isClosed) {
      _foregroundBannerController.add(
        InAppPushBanner(title: title, body: body, payload: message.data),
      );
    }

    final channel = _channelForType(message.data['type']?.toString() ?? '');
    unawaited(
      _localNotifications.show(
        message.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            importance: channel.importance,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      ),
    );
  }

  static AndroidNotificationChannel _channelForType(String type) {
    switch (type.toLowerCase()) {
      case 'streak_at_risk':
        return streakChannel;
      case 'challenge_invite':
      case 'challenge_result':
      case 'league_result':
      case 'badge_earned':
        return challengesLeaguesChannel;
      default:
        return socialChannel;
    }
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    await _foregroundBannerController.close();
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final service = PushNotificationService(
    router: ref.watch(appRouterProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
