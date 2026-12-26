import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Central production crash & error reporting facade combining Firebase
/// Crashlytics and Sentry with GDPR-safe defaults (`sendDefaultPii = false`).
class ObservabilityService {
  const ObservabilityService._();

  static const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const String _environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: kReleaseMode ? 'production' : 'development',
  );

  static bool get isSentryEnabled => _sentryDsn.isNotEmpty;

  static bool get _isCrashlyticsAvailable =>
      !kIsWeb && Firebase.apps.isNotEmpty;

  /// Bootstraps global Flutter & platform error handlers, Sentry (when DSN is
  /// configured), and Firebase Crashlytics (when Firebase is initialized).
  static Future<void> init({
    required Future<void> Function() appRunner,
  }) async {
    _installFlutterErrorHandlers();

    if (isSentryEnabled) {
      await SentryFlutter.init(
        (options) {
          options.dsn = _sentryDsn;
          options.environment = _environment;
          options.tracesSampleRate = kReleaseMode ? 0.1 : 1.0;
          options.sendDefaultPii = false;
          options.attachScreenshot = false;
        },
        appRunner: appRunner,
      );
      return;
    }

    await runZonedGuarded<Future<void>>(
      appRunner,
      (error, stack) => recordError(error, stack, fatal: true),
    );
  }

  /// Reports a caught or uncaught exception to Sentry and Firebase Crashlytics.
  static Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  }) async {
    if (kDebugMode) {
      debugPrint('ObservabilityService captured error ($reason): $error');
    }

    if (isSentryEnabled) {
      await Sentry.captureException(
        error,
        stackTrace: stack,
        hint: reason != null ? Hint.withMap({'reason': reason}) : null,
      );
    }

    if (_isCrashlyticsAvailable) {
      try {
        await FirebaseCrashlytics.instance.recordError(
          error,
          stack,
          reason: reason,
          fatal: fatal,
        );
      } catch (_) {
        // Ignore Crashlytics platform errors in test environments.
      }
    }
  }

  static void _installFlutterErrorHandlers() {
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      previousOnError?.call(details);
      if (_isCrashlyticsAvailable) {
        try {
          FirebaseCrashlytics.instance.recordFlutterFatalError(details);
        } catch (_) {}
      }
      if (isSentryEnabled) {
        unawaited(
          Sentry.captureException(details.exception, stackTrace: details.stack),
        );
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      unawaited(recordError(error, stack, reason: 'platform_dispatcher', fatal: true));
      return true;
    };
  }
}
