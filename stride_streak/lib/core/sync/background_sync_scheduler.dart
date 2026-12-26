import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/auth/domain/user.dart';
import '../../features/steps/data/health_reader.dart';
import '../../features/steps/data/step_sync_service.dart';
import '../../features/steps/data/steps_repository.dart';
import '../../features/steps/data/timezone_day_calculator.dart';
import '../config/app_config.dart';
import '../db/user_database.dart';
import '../network/api_client.dart';
import '../network/auth_event_bus.dart';
import '../network/connectivity_service.dart';
import '../storage/token_store.dart';

const String kPeriodicStepSyncTaskName = 'stride_streak_periodic_step_sync';
const String kPeriodicStepSyncUniqueName = 'stride_streak_step_sync_90m';
const String kIosBgRefreshTaskIdentifier = 'com.stridestreak.stepsync';
const Duration kBackgroundSyncFrequency = Duration(minutes: 90);
const Duration kBackgroundExecutionBudget = Duration(seconds: 25);

/// Top-level WorkManager entry point executed headlessly on Android (every
/// ~90 min) and iOS (`BGAppRefreshTask`).
///
/// Initializes Flutter/Dart plugins, loads the signed-in user's Sanctum token
/// from [TokenStore], opens that user's per-user Drift [UserDatabase], runs the
/// exact same [StepSyncService] engine within the platform execution budget,
/// and closes all resources cleanly.
@pragma('vm:entry-point')
void strideStreakWorkmanagerDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != kPeriodicStepSyncTaskName &&
        taskName != kIosBgRefreshTaskIdentifier &&
        taskName != Workmanager.iOSBackgroundTask) {
      return true;
    }

    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    TimezoneDayCalculator.ensureInitialized();

    UserDatabase? db;
    AuthEventBus? eventBus;
    try {
      final tokenStore = TokenStore();
      await tokenStore.hydrate();

      final token = await tokenStore.getToken();
      final userId = await tokenStore.getUserId();
      if (token == null || token.isEmpty || userId == null) {
        return true;
      }

      final cachedUserJson = await tokenStore.getLastKnownUser();
      String profileTimezone = 'UTC';
      if (cachedUserJson != null) {
        try {
          profileTimezone = User.fromJson(cachedUserJson).timezone;
        } catch (_) {}
      }

      final config = AppConfig.fromEnvironment();
      final effectiveConfig = (inputData?['api_base_url'] is String &&
              (inputData!['api_base_url'] as String).isNotEmpty)
          ? AppConfig.forEnvironment(
              config.environment,
              baseUrlOverride: inputData['api_base_url'] as String,
              useMocks: config.useMocks,
            )
          : config;

      db = UserDatabase.forUser(userId);
      eventBus = AuthEventBus();
      final apiClient = ApiClient(
        config: effectiveConfig,
        tokenStore: tokenStore,
        authEventBus: eventBus,
        forceEnableLogging: false,
      );

      final syncService = StepSyncService(
        database: db,
        healthReader: PlatformHealthReader(),
        remote: DioStepsRemoteDataSource(apiClient),
        connectivity: ConnectivityPlusService(),
      );

      final outcome = await syncService
          .sync(
            reason: StepSyncReason.backgroundWorkManager,
            profileTimezone: profileTimezone,
          )
          .timeout(
            kBackgroundExecutionBudget,
            onTimeout: () => const StepSyncOutcome(
              status: StepSyncOutcomeStatus.deferredOffline,
              errorMessage: 'Background sync time budget reached',
            ),
          );

      return outcome.status != StepSyncOutcomeStatus.serverError;
    } catch (error) {
      debugPrint('Background step sync failed: $error');
      return false;
    } finally {
      await db?.close();
      await eventBus?.dispose();
    }
  });
}

/// Registers and cancels periodic background step synchronization:
/// - Android: ~90-minute periodic WorkManager task (`connected` + battery not low)
/// - iOS: `BGAppRefreshTask` (`com.stridestreak.stepsync`, best-effort)
class BackgroundSyncScheduler {
  const BackgroundSyncScheduler._();

  static Future<void> initialize({String? apiBaseUrl}) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      await Workmanager().initialize(strideStreakWorkmanagerDispatcher);
      await scheduleForSignedInUser(apiBaseUrl: apiBaseUrl);
    } catch (error) {
      debugPrint('Workmanager initialization skipped: $error');
    }
  }

  /// Registers the platform-appropriate background refresh task after login.
  static Future<void> scheduleForSignedInUser({String? apiBaseUrl}) async {
    if (kIsWeb) return;
    try {
      final input = <String, dynamic>{
        if (apiBaseUrl != null && apiBaseUrl.isNotEmpty)
          'api_base_url': apiBaseUrl,
      };

      if (defaultTargetPlatform == TargetPlatform.android) {
        await Workmanager().registerPeriodicTask(
          kPeriodicStepSyncUniqueName,
          kPeriodicStepSyncTaskName,
          frequency: kBackgroundSyncFrequency,
          existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
          backoffPolicy: BackoffPolicy.exponential,
          backoffPolicyDelay: const Duration(minutes: 5),
          constraints: Constraints(
            networkType: NetworkType.connected,
            requiresBatteryNotLow: true,
          ),
          inputData: input,
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await Workmanager().registerPeriodicTask(
          kIosBgRefreshTaskIdentifier,
          kIosBgRefreshTaskIdentifier,
          frequency: kBackgroundSyncFrequency,
          existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
          constraints: Constraints(networkType: NetworkType.connected),
          inputData: input,
        );
      }
    } catch (error) {
      debugPrint('Workmanager schedule skipped: $error');
    }
  }

  /// Cancels all scheduled background sync tasks on logout.
  static Future<void> cancelAll() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      await Workmanager().cancelAll();
    } catch (error) {
      debugPrint('Workmanager cancelAll skipped: $error');
    }
  }
}
