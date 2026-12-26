import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/walk_models.dart';
import '../providers/walk_controller.dart';
import '../widgets/location_permission_illustration.dart';

/// Location permission explainer screen with custom illustration followed by
/// the real OS location permission request via `geolocator`.
class LocationPermissionScreen extends ConsumerStatefulWidget {
  const LocationPermissionScreen({super.key});

  @override
  ConsumerState<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState
    extends ConsumerState<LocationPermissionScreen> {
  void _closeWithResult(bool result) {
    if (context.canPop()) {
      context.pop(result);
    } else {
      context.go(AppRoutes.startWalk);
    }
  }

  Future<void> _requestPermission() async {
    HapticFeedback.mediumImpact();
    final status = await ref
        .read(walkRecorderProvider.notifier)
        .requestLocationPermission();
    if (!mounted) return;

    if (status == WalkPermissionStatus.granted) {
      _closeWithResult(true);
    }
  }

  Future<void> _openSettings(WalkPermissionStatus status) async {
    HapticFeedback.selectionClick();
    final notifier = ref.read(walkRecorderProvider.notifier);
    if (status == WalkPermissionStatus.serviceDisabled) {
      await notifier.openLocationSettings();
    } else {
      await notifier.openAppSettings();
    }
  }

  void _useDeskSimulator() {
    HapticFeedback.selectionClick();
    ref.read(walkRecorderProvider.notifier).setUseSimulator(true);
    _closeWithResult(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final recorder = ref.watch(walkRecorderProvider);
    final status = recorder.permissionStatus;
    final needsSettings =
        status == WalkPermissionStatus.deniedForever ||
        status == WalkPermissionStatus.serviceDisabled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Location Access'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: AppSpacing.screenPadding,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      children: [
                        const SizedBox(height: AppSpacing.sm),
                        const LocationPermissionIllustration(size: 212)
                            .animate()
                            .scale(
                              begin: const Offset(0.9, 0.9),
                              end: const Offset(1, 1),
                              duration: 420.ms,
                              curve: Curves.easeOutBack,
                            )
                            .fadeIn(duration: 240.ms),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Map every walk accurately',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'StrideStreak uses GPS only while you actively record a walk to trace your route, distance, and live pace.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PermissionHighlightTile(
                          icon: Icons.route_rounded,
                          accent: colors.primary,
                          title: 'Crisp live route polyline',
                          subtitle:
                              'Noisy readings above 30 m accuracy are automatically filtered out.',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _PermissionHighlightTile(
                          icon: Icons.shield_outlined,
                          accent: colors.skyBlue,
                          title: 'Foreground-only privacy',
                          subtitle:
                              'Location stops the moment you end a walk — never tracked in the background.',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _PermissionHighlightTile(
                          icon: Icons.battery_charging_full_rounded,
                          accent: colors.streakOrange,
                          title: 'Battery-smart GPS updates',
                          subtitle:
                              'Distance-filtered updates balance smooth maps with all-day battery life.',
                        ),
                        if (needsSettings) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: colors.streakOrange.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: AppRadius.cardBorderRadius,
                              border: Border.all(
                                color: colors.streakOrange.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: colors.streakOrange,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    status ==
                                            WalkPermissionStatus.serviceDisabled
                                        ? 'Location services are turned off on this device. Enable GPS in Settings to record real routes.'
                                        : 'Location permission was permanently denied. Open App Settings to allow "While Using the App".',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrimaryButton(
                      label: needsSettings
                          ? 'Open Settings'
                          : 'Allow Location Access',
                      isLoading: recorder.isCheckingPermission,
                      icon: Icon(
                        needsSettings
                            ? Icons.settings_rounded
                            : Icons.my_location_rounded,
                        color: colors.onBrand,
                        size: AppSizes.iconSm,
                      ),
                      onPressed: needsSettings
                          ? () => _openSettings(status)
                          : _requestPermission,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SecondaryButton(
                      label: 'Test at desk with Simulator',
                      uppercase: false,
                      height: 48,
                      icon: Icon(
                        Icons.science_outlined,
                        color: colors.skyBlue,
                        size: AppSizes.iconSm,
                      ),
                      onPressed: _useDeskSimulator,
                    ),
                    TextButton(
                      onPressed: () => _closeWithResult(false),
                      child: Text(
                        'Not now',
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.textMuted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionHighlightTile extends StatelessWidget {
  const _PermissionHighlightTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.cardBorderRadius,
        border: Border.all(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
