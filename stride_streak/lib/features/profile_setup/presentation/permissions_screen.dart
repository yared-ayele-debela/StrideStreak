import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../steps/data/health_reader.dart';
import 'profile_setup_controller.dart';

/// Stepped permission prompts for step/activity tracking and notifications
/// using UI-only mock responses.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  int _step = 0; // 0 = activity/steps, 1 = notifications
  bool _requesting = false;
  bool _justGranted = false;

  Future<void> _allowCurrent() async {
    setState(() => _requesting = true);
    final isRealSignedIn = ref.read(authControllerProvider).value?.user != null;

    if (isRealSignedIn && _step == 0) {
      final reader = ref.read(healthReaderProvider);
      final outcome = await reader.requestPermissions();
      if (!mounted) return;

      if (outcome == HealthPermissionOutcome.healthConnectNotInstalled ||
          outcome == HealthPermissionOutcome.healthConnectUpdateRequired) {
        setState(() => _requesting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              outcome == HealthPermissionOutcome.healthConnectNotInstalled
                  ? 'Install Health Connect to sync your daily steps.'
                  : 'Update Health Connect to continue syncing steps.',
            ),
            action: SnackBarAction(
              label: outcome == HealthPermissionOutcome.healthConnectNotInstalled
                  ? 'Install'
                  : 'Update',
              onPressed: () => reader.installOrUpdateHealthConnect(),
            ),
          ),
        );
        return;
      }

      if (outcome == HealthPermissionOutcome.denied ||
          outcome == HealthPermissionOutcome.permanentlyDenied) {
        setState(() => _requesting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Step permission was denied. Enable it anytime in Settings.',
            ),
            action: SnackBarAction(
              label: 'Open settings',
              onPressed: () => reader.openDeviceSettings(),
            ),
          ),
        );
        return;
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
    }

    HapticFeedback.mediumImpact();
    final notifier = ref.read(profileSetupProvider.notifier);
    if (_step == 0) {
      notifier.setActivityPermission(true);
    } else {
      notifier.setNotificationsPermission(true);
    }

    setState(() {
      _requesting = false;
      _justGranted = true;
    });

    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    _advance();
  }

  void _skipCurrent() {
    HapticFeedback.selectionClick();
    final notifier = ref.read(profileSetupProvider.notifier);
    if (_step == 0) {
      notifier.setActivityPermission(false);
    } else {
      notifier.setNotificationsPermission(false);
    }
    _advance();
  }

  void _advance() {
    if (_step == 0) {
      setState(() {
        _step = 1;
        _justGranted = false;
      });
    } else {
      context.go(AppRoutes.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isActivityStep = _step == 0;

    final title = isActivityStep
        ? 'Count your steps automatically'
        : 'Never lose your streak';
    final description = isActivityStep
        ? 'Allow step & activity access so StrideStreak can track your daily goal in the background.'
        : 'Get a friendly evening nudge before midnight if you still need a few steps.';
    final accentColor = isActivityStep ? colors.skyBlue : colors.streakOrange;
    final accentLip = isActivityStep
        ? colors.skyBlueLip
        : colors.streakOrangeLip;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: _requesting
                        ? null
                        : () {
                            if (_step == 1) {
                              setState(() {
                                _step = 0;
                                _justGranted = false;
                              });
                            } else {
                              context.go(AppRoutes.profileSetup);
                            }
                          },
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colors.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: ProgressBar(
                      progress: isActivityStep ? 0.5 : 1.0,
                      fillColor: accentColor,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: AppSpacing.screenPadding,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - (AppSpacing.md * 2),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Column(
                              key: ValueKey('permission-step-$_step'),
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _PermissionIllustration(
                                  isActivity: isActivityStep,
                                  granted: _justGranted,
                                )
                                    .animate()
                                    .scale(
                                      begin: const Offset(0.88, 0.88),
                                      end: const Offset(1, 1),
                                      duration: 420.ms,
                                      curve: Curves.easeOutBack,
                                    )
                                    .fadeIn(duration: 240.ms),
                                const SizedBox(height: AppSpacing.xl),
                                Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: textTheme.headlineLarge,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  description,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium,
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                _PermissionBenefitRow(
                                  icon: isActivityStep
                                      ? Icons.lock_outline_rounded
                                      : Icons.bedtime_outlined,
                                  text: isActivityStep
                                      ? 'Your step data stays private and is never sold.'
                                      : 'Smart reminders only — zero spam, ever.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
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
                  children: [
                    PrimaryButton(
                      label: _justGranted ? 'Allowed!' : 'Allow',
                      isLoading: _requesting,
                      backgroundColor: _justGranted
                          ? colors.primary
                          : accentColor,
                      lipColor: _justGranted ? colors.primaryLip : accentLip,
                      icon: _justGranted
                          ? Icon(Icons.check_rounded, color: colors.onBrand)
                          : null,
                      onPressed: (_requesting || _justGranted)
                          ? null
                          : _allowCurrent,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      onPressed: (_requesting || _justGranted)
                          ? null
                          : _skipCurrent,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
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

class _PermissionIllustration extends StatelessWidget {
  const _PermissionIllustration({
    required this.isActivity,
    required this.granted,
  });

  final bool isActivity;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final accent = isActivity ? colors.skyBlue : colors.streakOrange;

    return SizedBox(
      width: 210,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 184,
            height: 184,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.14),
            ),
          ),
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.22),
            ),
            child: Icon(
              isActivity
                  ? Icons.directions_walk_rounded
                  : Icons.notifications_active_rounded,
              size: 72,
              color: accent,
            ),
          ),
          Positioned(
            right: 22,
            top: 22,
            child: AnimatedScale(
              scale: granted ? 1.0 : 0.9,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: granted ? colors.primary : colors.gold,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.background, width: 3.5),
                ),
                child: Icon(
                  granted
                      ? Icons.check_rounded
                      : (isActivity
                            ? Icons.favorite_rounded
                            : Icons.local_fire_department_rounded),
                  color: colors.onBrand,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionBenefitRow extends StatelessWidget {
  const _PermissionBenefitRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.cardBorderRadius,
        border: Border.all(color: colors.border, width: 1.8),
      ),
      child: Row(
        children: [
          Icon(icon, color: colors.textMuted, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
