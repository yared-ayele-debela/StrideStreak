import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/router/auth_router_notifier.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'profile_setup_controller.dart';

class SuccessScreen extends ConsumerStatefulWidget {
  const SuccessScreen({super.key});

  @override
  ConsumerState<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends ConsumerState<SuccessScreen> {
  late final ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _confettiController.play();
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(profileSetupProvider);
    final displayName = profile.username.isEmpty ? 'Strider' : profile.username;
    final formattedGoal = NumberFormat.decimalPattern().format(
      profile.dailyStepGoal,
    );

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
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
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(height: AppSpacing.lg),
                            Column(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.center,
                                  children: [
                                    AvatarView(
                                      size: 124,
                                      imageBytes: profile.avatarBytes,
                                      username: displayName,
                                    ),
                                    Positioned(
                                      right: -4,
                                      bottom: -4,
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: colors.gold,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: colors.background,
                                            width: 3.5,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.check_rounded,
                                          color: colors.onBrand,
                                          size: 26,
                                        ),
                                      ),
                                    )
                                        .animate(delay: 180.ms)
                                        .scale(
                                          begin: const Offset(0, 0),
                                          end: const Offset(1, 1),
                                          duration: 420.ms,
                                          curve: Curves.easeOutBack,
                                        ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                Text(
                                  'You\'re ready!',
                                  textAlign: TextAlign.center,
                                  style: textTheme.headlineLarge?.copyWith(
                                    fontSize: 32,
                                  ),
                                )
                                    .animate(delay: 120.ms)
                                    .fadeIn(duration: 300.ms)
                                    .slideY(begin: 0.2, end: 0),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Welcome to StrideStreak, @$displayName. Time to ignite Day 1 of your walking streak!',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium,
                                ).animate(delay: 220.ms).fadeIn(duration: 300.ms),
                                const SizedBox(height: AppSpacing.lg),
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: AppRadius.cardBorderRadius,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _StatSummary(
                                        icon: Icons.directions_walk_rounded,
                                        iconColor: colors.primary,
                                        value: formattedGoal,
                                        label: 'Daily goal',
                                      ),
                                      Container(
                                        width: 1.5,
                                        height: 40,
                                        color: colors.border,
                                      ),
                                      _StatSummary(
                                        icon:
                                            Icons.local_fire_department_rounded,
                                        iconColor: colors.streakOrange,
                                        value: 'Day 1',
                                        label: 'Streak ready',
                                      ),
                                    ],
                                  ),
                                ).animate(delay: 300.ms).fadeIn(duration: 320.ms),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            PrimaryButton(
                              label: 'Let\'s Walk!',
                              onPressed: () {
                                final target = ref
                                        .read(authRouterNotifierProvider)
                                        .consumeIntendedLocation() ??
                                    AppRoutes.home;
                                context.go(target);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirection: pi / 2,
              blastDirectionality: BlastDirectionality.explosive,
              emissionFrequency: 0.06,
              numberOfParticles: 24,
              maxBlastForce: 28,
              minBlastForce: 10,
              gravity: 0.18,
              colors: [
                colors.primary,
                colors.streakOrange,
                colors.skyBlue,
                colors.gold,
                colors.error,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatSummary extends StatelessWidget {
  const _StatSummary({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: AppSpacing.xxs),
            Text(value, style: textTheme.headlineSmall),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
