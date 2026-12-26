import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/settings/data/settings_repository.dart';
import '../config/app_config.dart';
import '../network/connectivity_service.dart';
import '../network/result.dart';
import '../observability/observability_service.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';

// ---------------------------------------------------------------------------
// 1. Force-Update SemVer check & blocking screen
// ---------------------------------------------------------------------------

abstract final class VersionComparator {
  /// Returns `true` when [current] is strictly older than [minSupported].
  /// Strips build metadata (`+1`) before comparing major.minor.patch.
  static bool isUpdateRequired({
    required String current,
    required String? minSupported,
  }) {
    if (minSupported == null || minSupported.trim().isEmpty) return false;
    final cur = _parseSemVer(current);
    final min = _parseSemVer(minSupported);
    for (int i = 0; i < 3; i++) {
      if (cur[i] < min[i]) return true;
      if (cur[i] > min[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemVer(String raw) {
    final core = raw.trim().split('+').first.split('-').first;
    final parts = core.split('.');
    return <int>[
      parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) : 0,
    ];
  }
}

bool _isWidgetTestEnv() {
  try {
    return WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
  } catch (_) {
    return false;
  }
}

final forceUpdateRequiredProvider = FutureProvider<bool>((ref) async {
  if (_isWidgetTestEnv()) return false;
  final config = ref.watch(appConfigProvider);
  if (config.useMocks) return false;
  final res = await ref.watch(settingsRepositoryProvider).getLegalVersions();
  if (res case Success(data: final versions)) {
    return VersionComparator.isUpdateRequired(
      current: config.appVersion,
      minSupported: versions.minSupportedVersion,
    );
  }
  return false;
});

class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key, this.onUpdatePressed});

  final VoidCallback? onUpdatePressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      color: colors.primary,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Update required',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'A newer version of StrideStreak is available with important security and streak sync improvements. Please update to continue.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: 'Update Now',
                    onPressed: onUpdatePressed ?? () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Privacy-safe Firebase Analytics facade (zero PII parameters)
// ---------------------------------------------------------------------------

class AnalyticsService {
  const AnalyticsService();

  bool get _enabled => !kIsWeb && Firebase.apps.isNotEmpty;

  Future<void> _log(String name, [Map<String, Object>? params]) async {
    if (!_enabled) return;
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: params,
      );
    } catch (_) {}
  }

  Future<void> logOnboardingCompleted({required int dailyGoal}) =>
      _log('onboarding_completed', {'daily_goal': dailyGoal});

  Future<void> logGoalReached({required int streakDays}) =>
      _log('goal_reached', {'streak_days': streakDays});

  Future<void> logStreakMilestone({required int milestoneDays}) =>
      _log('streak_milestone', {'milestone_days': milestoneDays});

  Future<void> logPostCreated({required String postType, required String visibility}) =>
      _log('post_created', {'post_type': postType, 'visibility': visibility});

  Future<void> logFollow({required bool isPrivateTarget}) =>
      _log('follow', {'is_private_target': isPrivateTarget ? 1 : 0});

  Future<void> logChallengeCreated({required int durationDays, required int inviteeCount}) =>
      _log('challenge_created', {
        'duration_days': durationDays,
        'invitee_count': inviteeCount,
      });

  Future<void> logShareCardShared({required String format}) =>
      _log('share_card_shared', {'format': format});
}

final analyticsServiceProvider = Provider<AnalyticsService>(
  (ref) => const AnalyticsService(),
);

// ---------------------------------------------------------------------------
// 3. Global Riverpod ProviderObserver (reports errors with userId, zero PII)
// ---------------------------------------------------------------------------

final class AppProviderObserver extends ProviderObserver {
  AppProviderObserver({this.userIdProvider});

  final int? Function()? userIdProvider;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final userId = userIdProvider?.call();
    final providerName = context.provider.name ?? context.provider.runtimeType.toString();
    ObservabilityService.recordError(
      error,
      stackTrace,
      reason: 'provider:$providerName:user=${userId ?? 'anon'}',
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Online connectivity provider & global non-blocking offline banner
// ---------------------------------------------------------------------------

final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final service = ref.watch(connectivityServiceProvider);
  yield await service.isConnected;
  yield* service.onStatusChanged;
});

/// Subtle top banner displayed whenever connectivity is lost.
class GlobalOfflineBanner extends ConsumerWidget {
  const GlobalOfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider).value ?? true;
    final authState = ref.watch(authControllerProvider).value;
    final showOffline = !isOnline || (authState?.isOffline ?? false);
    if (!showOffline) return const SizedBox.shrink();

    final colors = context.appColors;
    return Material(
      color: colors.textPrimary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off_rounded, size: 15, color: colors.onBrand),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'Offline mode — steps will sync automatically when reconnected',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onBrand,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
