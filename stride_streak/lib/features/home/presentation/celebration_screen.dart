import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import 'home_controller.dart';

/// Full-screen goal-reached celebration with dual confetti bursts, a pulsing
/// flame hero, "Day 13!" headline, haptics, and Continue / Share CTAs.
class CelebrationScreen extends ConsumerStatefulWidget {
  const CelebrationScreen({super.key});

  @override
  ConsumerState<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends ConsumerState<CelebrationScreen> {
  late final ConfettiController _centerConfetti;
  late final ConfettiController _sideConfetti;

  @override
  void initState() {
    super.initState();
    _centerConfetti = ConfettiController(duration: const Duration(seconds: 3));
    _sideConfetti = ConfettiController(duration: const Duration(seconds: 3));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _centerConfetti.play();
      _sideConfetti.play();
    });
  }

  @override
  void dispose() {
    _centerConfetti.dispose();
    _sideConfetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final data = ref.watch(homeControllerProvider);
    final streakDay = data.currentStreak < 13 ? 13 : data.currentStreak;
    final formatter = NumberFormat.decimalPattern();
    final confettiColors = [
      colors.primary,
      colors.streakOrange,
      colors.skyBlue,
      colors.gold,
      colors.error,
    ];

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
                        constraints: const BoxConstraints(
                          maxWidth: AppSizes.maxContentWidth,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(height: AppSpacing.md),
                            Column(
                              children: [
                                Container(
                                  width:
                                      AppSizes.flameCelebration + AppSpacing.xl,
                                  height:
                                      AppSizes.flameCelebration + AppSpacing.xl,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: colors.streakOrange.withValues(
                                      alpha: 0.16,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: LottieOrPlaceholder(
                                    // Drop your Lottie JSON at assets/lottie/celebration_flame.json to replace this placeholder.
                                    assetPath: null,
                                    width: AppSizes.flameCelebration,
                                    height: AppSizes.flameCelebration,
                                    placeholder: const FlameVector(
                                      size: AppSizes.flameCelebration,
                                    )
                                        .animate(
                                          onPlay: (c) =>
                                              c.repeat(reverse: true),
                                        )
                                        .scale(
                                          begin: const Offset(0.94, 0.94),
                                          end: const Offset(1.06, 1.08),
                                          duration: 800.ms,
                                          curve: Curves.easeInOut,
                                        ),
                                  ),
                                )
                                    .animate()
                                    .scale(
                                      begin: const Offset(0.55, 0.55),
                                      end: const Offset(1, 1),
                                      duration: 550.ms,
                                      curve: Curves.easeOutBack,
                                    )
                                    .fadeIn(duration: 300.ms),
                                const SizedBox(height: AppSpacing.lg),
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: (streakDay - 1).toDouble(),
                                    end: streakDay.toDouble(),
                                  ),
                                  duration: const Duration(milliseconds: 550),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, value, _) {
                                    return Text(
                                      'Day ${value.round()}!',
                                      textAlign: TextAlign.center,
                                      style: textTheme.headlineLarge?.copyWith(
                                        color: colors.streakOrange,
                                      ),
                                    );
                                  },
                                )
                                    .animate(delay: 100.ms)
                                    .scale(
                                      begin: const Offset(0.84, 0.84),
                                      end: const Offset(1, 1),
                                      duration: 460.ms,
                                      curve: Curves.easeOutBack,
                                    ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Daily goal crushed! You hit ${formatter.format(data.steps)} steps and kept your flame roaring.',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium,
                                )
                                    .animate(delay: 140.ms)
                                    .fadeIn(duration: 320.ms)
                                    .slideY(begin: 0.12, end: 0),
                                const SizedBox(height: AppSpacing.lg),
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.md,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _CelebrationStat(
                                          icon: Icons.directions_walk_rounded,
                                          iconColor: colors.primary,
                                          value: formatter.format(data.steps),
                                          label: 'Steps today',
                                        ),
                                        Container(
                                          width: AppSizes.borderWidth,
                                          height: AppSizes.avatarSm,
                                          color: colors.border,
                                        ),
                                        _CelebrationStat(
                                          icon: Icons.bolt_rounded,
                                          iconColor: colors.goldLip,
                                          value: '+${data.todayChallenge.rewardXp} XP',
                                          label: 'Bonus earned',
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                    .animate(delay: 220.ms)
                                    .fadeIn(duration: 320.ms)
                                    .slideY(begin: 0.1, end: 0),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PrimaryButton(
                                  label: 'Continue',
                                  onPressed: () {
                                    if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go(AppRoutes.home);
                                    }
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                SecondaryButton(
                                  label: 'Share Streak',
                                  icon: Icon(
                                    Icons.ios_share_rounded,
                                    color: colors.skyBlue,
                                    size: AppSizes.iconSm,
                                  ),
                                  foregroundColor: colors.skyBlue,
                                  onPressed: () {
                                    context.push(AppRoutes.shareStreak);
                                  },
                                ),
                              ],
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
            child: RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _centerConfetti,
                blastDirection: pi / 2,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: 0.06,
                numberOfParticles: 26,
                maxBlastForce: 30,
                minBlastForce: 12,
                gravity: 0.18,
                colors: confettiColors,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _sideConfetti,
                blastDirection: pi / 4,
                emissionFrequency: 0.05,
                numberOfParticles: 14,
                maxBlastForce: 26,
                minBlastForce: 10,
                gravity: 0.22,
                colors: confettiColors,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _sideConfetti,
                blastDirection: 3 * pi / 4,
                emissionFrequency: 0.05,
                numberOfParticles: 14,
                maxBlastForce: 26,
                minBlastForce: 10,
                gravity: 0.22,
                colors: confettiColors,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CelebrationStat extends StatelessWidget {
  const _CelebrationStat({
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
            Icon(icon, color: iconColor, size: AppSizes.iconSm),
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
