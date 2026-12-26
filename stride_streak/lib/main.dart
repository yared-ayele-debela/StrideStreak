import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/config/provider_overrides.dart';
import 'core/observability/observability_service.dart';
import 'core/router/app_router.dart';
import 'core/safeguards/app_lifecycle_coordinator.dart';
import 'core/safeguards/production_safeguards.dart';
import 'core/sync/background_sync_scheduler.dart';
import 'core/theme/theme.dart';
import 'core/widgets/error_boundary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrorBoundary.installGlobalErrorWidget();

  final config = AppConfig.fromEnvironment();

  await ObservabilityService.init(
    appRunner: () async {
      unawaited(BackgroundSyncScheduler.initialize(apiBaseUrl: config.baseUrl));
      runApp(
        ProviderScope(
          overrides: buildAppProviderOverrides(config),
          observers: [AppProviderObserver()],
          child: const StrideStreakApp(),
        ),
      );
    },
  );
}

class StrideStreakApp extends ConsumerWidget {
  const StrideStreakApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'StrideStreak',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => AppErrorBoundary(
        child: AppLifecycleCoordinator(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
