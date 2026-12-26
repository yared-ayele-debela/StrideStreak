import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/challenge_models.dart';
import '../providers/challenges_controller.dart';

/// Challenge result screen covering Winner celebration (confetti, bouncing
/// trophy, "You won!", new badge) plus kinder Loss and Tie outcome states.
class ChallengeResultScreen extends ConsumerStatefulWidget {
  const ChallengeResultScreen({
    super.key,
    required this.challengeId,
    required this.outcome,
  });

  final String challengeId;
  final ChallengeOutcome outcome;

  @override
  ConsumerState<ChallengeResultScreen> createState() =>
      _ChallengeResultScreenState();
}

class _ChallengeResultScreenState extends ConsumerState<ChallengeResultScreen> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    if (widget.outcome == ChallengeOutcome.win) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        _confetti.play();
      });
    }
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
    final challenge = ref.watch(
      challengesControllerProvider.select(
        (list) => list.where((c) => c.id == widget.challengeId).firstOrNull,
      ),
    );
    final badgeTitle = challenge?.rewardBadgeTitle ?? 'Challenge Champ';

    final IconData icon;
    final Color accent;
    final String headline;
    final String subtitle;

    switch (widget.outcome) {
      case ChallengeOutcome.win:
        icon = Icons.emoji_events_rounded;
        accent = colors.gold;
        headline = 'You won!';
        subtitle =
            'Every single walk added up—you crossed the finish line in first place!';
      case ChallengeOutcome.tie:
        icon = Icons.handshake_rounded;
        accent = colors.skyBlue;
        headline = 'It\'s a tie!';
        subtitle =
            'Neck and neck all the way to the finish. You both pushed each other to a great week!';
      case ChallengeOutcome.loss:
        icon = Icons.favorite_rounded;
        accent = colors.primary;
        headline = 'Awesome effort!';
        subtitle =
            'You still logged thousands of healthy steps and kept your streak thriving. Ready for a rematch?';
    }

    return Scaffold(
      appBar: AppBar(title: Text(challenge?.name ?? 'Challenge Result')),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: AppSpacing.screenPadding,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: accent, width: 3),
                          ),
                          child: Icon(icon, size: 68, color: accent),
                        )
                            .animate()
                            .scale(
                              begin: const Offset(0.5, 0.5),
                              end: const Offset(1, 1),
                              duration: 560.ms,
                              curve: Curves.elasticOut,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        headline,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      if (widget.outcome == ChallengeOutcome.win) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: colors.gold,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.workspace_premium_rounded,
                                    color: colors.onBrand,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'NEW BADGE UNLOCKED',
                                        style: textTheme.labelMedium?.copyWith(
                                          color: colors.goldLip,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        badgeTitle,
                                        style: textTheme.headlineSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                            .animate(delay: 220.ms)
                            .fadeIn(duration: 340.ms)
                            .slideY(begin: 0.12, end: 0),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      PrimaryButton(
                        label: 'Done',
                        onPressed: () => context.pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (widget.outcome == ChallengeOutcome.win)
            RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirection: pi / 2,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: 0.06,
                numberOfParticles: 24,
                colors: [
                  colors.primary,
                  colors.gold,
                  colors.streakOrange,
                  colors.skyBlue,
                ],
              ),
            ),
        ],
      ),
    );
  }
}
