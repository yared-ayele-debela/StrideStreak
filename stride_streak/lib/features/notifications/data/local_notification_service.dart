import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wrapper around [FlutterLocalNotificationsPlugin] to initialize channels,
/// request Android/iOS notification permissions, and display local test alerts.
class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'stridestreak_alerts';
  static const String _channelName = 'StrideStreak Alerts';
  static const String _channelDescription =
      'Streak reminders, cheers from friends, and challenge invites.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _nextId = 100;

  Future<bool> ensureInitializedAndAuthorized() async {
    try {
      if (!_initialized) {
        const androidInit = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const darwinInit = DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );
        const linuxInit = LinuxInitializationSettings(
          defaultActionName: 'Open StrideStreak',
        );
        const settings = InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
          linux: linuxInit,
        );
        await _plugin.initialize(settings);
        _initialized = true;
      }

      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.requestNotificationsPermission();

      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await iosImpl?.requestPermissions(alert: true, badge: true, sound: true);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> showTestNotification({
    required String title,
    required String body,
    required String payload,
  }) async {
    final ready = await ensureInitializedAndAuthorized();
    if (!ready) return false;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.show(_nextId++, title, body, details, payload: payload);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> showStreakAtRisk() => showTestNotification(
        title: 'Streak at risk!',
        body: 'Walk 2,300 more steps before midnight to keep your 12-day flame alive.',
        payload: 'streak_at_risk',
      );

  Future<bool> showCheerReceived() => showTestNotification(
        title: 'Cheer received!',
        body: 'Sara sent a 🔥 cheer for your 15-day streak!',
        payload: 'cheer_received',
      );

  Future<bool> showChallengeInvite() => showTestNotification(
        title: 'Challenge invite!',
        body: 'Liam invited you to "Weekend 25K Sprint" (3 days).',
        payload: 'challenge_invite',
      );
}

final localNotificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => LocalNotificationService(),
);
