import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';

/// Full-screen Badge Unlock celebration featuring a radiant glow backdrop,
/// pop-and-glow badge scale animation, confetti, and haptic feedback.
class BadgeUnlockScreen extends StatefulWidget {
  const BadgeUnlockScreen({
    super.key,
    this.badgeTitle = '30-Day Legend',
    this.badgeDescription =
        'You kept your walking streak burning for 30 consecutive days!',
  });

  final String badgeTitle;
  final String badgeDescription;

  @override
  State<BadgeUnlockScreen> createState() => _BadgeUnlockScreenState();
}

class _BadgeUnlockScreenState extends State<BadgeUnlockScreen> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _confetti.play();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 0.95,
                colors: [
                  colors.gold.withValues(alpha: 0.34),
                  colors.streakOrange.withValues(alpha: 0.14),
                  colors.background,
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: AppSpacing.screenPadding,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.maxContentWidth,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Spacer(),
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 184,
                                height: 184,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colors.gold.withValues(alpha: 0.22),
                                ),
                              )
                                  .animate(
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .scale(
                                    begin: const Offset(0.92, 0.92),
                                    end: const Offset(1.14, 1.14),
                                    duration: 1100.ms,
                                    curve: Curves.easeInOut,
                                  ),
                              Container(
                                width: 136,
                                height: 136,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [colors.gold, colors.streakOrange],
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.onBrand,
                                    width: 4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.gold.withValues(alpha: 0.5),
                                      blurRadius: 28,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 72,
                                  color: colors.onBrand,
                                ),
                              )
                                  .animate()
                                  .scale(
                                    begin: const Offset(0.3, 0.3),
                                    end: const Offset(1, 1),
                                    duration: 620.ms,
                                    curve: Curves.elasticOut,
                                  )
                                  .fadeIn(duration: 260.ms),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'BADGE UNLOCKED!',
                          textAlign: TextAlign.center,
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.streakOrange,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          widget.badgeTitle,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          widget.badgeDescription,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                        const Spacer(),
                        PrimaryButton(
                          label: 'Awesome!',
                          backgroundColor: colors.streakOrange,
                          lipColor: colors.streakOrangeLip,
                          onPressed: () => context.pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirection: pi / 2,
            blastDirectionality: BlastDirectionality.explosive,
            emissionFrequency: 0.06,
            numberOfParticles: 26,
            colors: [
              colors.gold,
              colors.streakOrange,
              colors.primary,
              colors.skyBlue,
            ],
          ),
        ],
      ),
    );
  }
}
