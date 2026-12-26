import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Supported deployment environments selected via `--dart-define=ENV=<env>`.
enum AppEnvironment {
  dev,
  staging,
  prod;

  static AppEnvironment parse(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'staging':
      case 'stage':
        return AppEnvironment.staging;
      case 'prod':
      case 'production':
        return AppEnvironment.prod;
      case 'dev':
      case 'development':
      default:
        return AppEnvironment.dev;
    }
  }
}

/// Runtime application configuration populated from `--dart-define` values.
///
/// Examples:
/// ```bash
/// flutter run --dart-define=ENV=dev
/// flutter run --dart-define=ENV=dev --dart-define=USE_MOCKS=true
/// flutter run --dart-define=ENV=staging --dart-define=API_BASE_URL=https://staging.example.com/api/v1
/// flutter run --dart-define=ENV=prod
/// ```
@immutable
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.baseUrl,
    required this.reverbHost,
    required this.reverbPort,
    required this.reverbKey,
    required this.enableLogging,
    required this.useMocks,
    required this.appVersion,
    required this.platformName,
    this.googleServerClientId,
  });

  final AppEnvironment environment;
  final String baseUrl;
  final String reverbHost;
  final int reverbPort;
  final String reverbKey;
  final bool enableLogging;
  final bool useMocks;
  final String appVersion;
  final String platformName;
  final String? googleServerClientId;

  bool get isDev => environment == AppEnvironment.dev;
  bool get isStaging => environment == AppEnvironment.staging;
  bool get isProd => environment == AppEnvironment.prod;

  /// Builds an [AppConfig] from compile-time `--dart-define` flags.
  factory AppConfig.fromEnvironment({
    TargetPlatform? platformOverride,
    bool? isWebOverride,
  }) {
    const envRaw = String.fromEnvironment('ENV', defaultValue: 'dev');
    const useMocks = bool.fromEnvironment('USE_MOCKS', defaultValue: false);
    const baseUrlOverride = String.fromEnvironment('API_BASE_URL');
    const reverbHostOverride = String.fromEnvironment('REVERB_HOST');
    const reverbPortOverride = int.fromEnvironment('REVERB_PORT');
    const reverbKeyOverride = String.fromEnvironment('REVERB_KEY');
    const appVersion = String.fromEnvironment(
      'APP_VERSION',
      defaultValue: '1.0.0+1',
    );
    const googleServerClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
    );

    final env = AppEnvironment.parse(envRaw);
    final isWeb = isWebOverride ?? kIsWeb;
    final platform = platformOverride ?? defaultTargetPlatform;

    return AppConfig.forEnvironment(
      env,
      useMocks: useMocks,
      baseUrlOverride: baseUrlOverride.isEmpty ? null : baseUrlOverride,
      reverbHostOverride: reverbHostOverride.isEmpty
          ? null
          : reverbHostOverride,
      reverbPortOverride: reverbPortOverride == 0 ? null : reverbPortOverride,
      reverbKeyOverride: reverbKeyOverride.isEmpty ? null : reverbKeyOverride,
      appVersion: appVersion,
      googleServerClientId: googleServerClientId.isEmpty
          ? null
          : googleServerClientId,
      isWeb: isWeb,
      platform: platform,
    );
  }

  /// Creates the preset configuration for [environment], with optional overrides.
  factory AppConfig.forEnvironment(
    AppEnvironment environment, {
    bool useMocks = false,
    String? baseUrlOverride,
    String? reverbHostOverride,
    int? reverbPortOverride,
    String? reverbKeyOverride,
    String appVersion = '1.0.0+1',
    String? googleServerClientId,
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
  }) {
    final effectivePlatform = platform ?? defaultTargetPlatform;
    final isAndroid = !isWeb && effectivePlatform == TargetPlatform.android;
    final platformName = _resolvePlatformName(
      isWeb: isWeb,
      platform: effectivePlatform,
    );

    switch (environment) {
      case AppEnvironment.dev:
        final devHost = isAndroid ? '10.0.2.2' : 'localhost';
        return AppConfig(
          environment: AppEnvironment.dev,
          baseUrl: baseUrlOverride ?? 'http://$devHost:8000/api/v1',
          reverbHost: reverbHostOverride ?? devHost,
          reverbPort: reverbPortOverride ?? 8080,
          reverbKey: reverbKeyOverride ?? 'stridestreak-dev-key',
          enableLogging: true,
          useMocks: useMocks,
          appVersion: appVersion,
          platformName: platformName,
          googleServerClientId: googleServerClientId,
        );
      case AppEnvironment.staging:
        return AppConfig(
          environment: AppEnvironment.staging,
          baseUrl:
              baseUrlOverride ?? 'https://staging-api.stridestreak.app/api/v1',
          reverbHost: reverbHostOverride ?? 'staging-ws.stridestreak.app',
          reverbPort: reverbPortOverride ?? 443,
          reverbKey: reverbKeyOverride ?? 'stridestreak-staging-key',
          enableLogging: true,
          useMocks: useMocks,
          appVersion: appVersion,
          platformName: platformName,
          googleServerClientId: googleServerClientId,
        );
      case AppEnvironment.prod:
        return AppConfig(
          environment: AppEnvironment.prod,
          baseUrl: baseUrlOverride ?? 'https://api.stridestreak.app/api/v1',
          reverbHost: reverbHostOverride ?? 'ws.stridestreak.app',
          reverbPort: reverbPortOverride ?? 443,
          reverbKey: reverbKeyOverride ?? 'stridestreak-prod-key',
          enableLogging: false,
          useMocks: useMocks,
          appVersion: appVersion,
          platformName: platformName,
          googleServerClientId: googleServerClientId,
        );
    }
  }

  static String _resolvePlatformName({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isWeb) return 'web';
    switch (platform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.fuchsia:
        return 'fuchsia';
    }
  }
}

/// Active application environment configuration.
final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
