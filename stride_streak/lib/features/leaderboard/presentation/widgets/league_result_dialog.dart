import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/leaderboard_models.dart';
import 'league_tier_badge.dart';

/// Displays the end-of-week league outcome dialog (Promoted / Stayed / Demoted).
/// Promoted features a sliding-up tier badge and confetti celebration.
Future<void> showLeagueResultDialog(
  BuildContext context, {
  required LeagueOutcome outcome,
  required LeagueTier currentTier,
}) {
  if (outcome == LeagueOutcome.promoted) {
    HapticFeedback.heavyImpact();
  } else {
    HapticFeedback.lightImpact();
  }
  return showDialog<void>(
    context: context,
    builder: (_) => LeagueResultDialog(
      outcome: outcome,
      currentTier: currentTier,
    ),
  );
}

class LeagueResultDialog extends StatefulWidget {
  const LeagueResultDialog({
    super.key,
    required this.outcome,
    required this.currentTier,
  });

  final LeagueOutcome outcome;
  final LeagueTier currentTier;

  @override
  State<LeagueResultDialog> createState() => _LeagueResultDialogState();
}

class _LeagueResultDialogState extends State<LeagueResultDialog> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    if (widget.outcome == LeagueOutcome.promoted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _confetti.play();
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

    final LeagueTier targetTier;
    final Color accent;
    final Color lip;
    final String headline;
    final String message;

    switch (widget.outcome) {
      case LeagueOutcome.promoted:
        targetTier = widget.currentTier.nextTier;
        accent = colors.primary;
        lip = colors.primaryLip;
        headline = 'Promoted!';
        message =
            'Amazing week! You finished in the Top 5 and moved up to ${targetTier.label}.';
      case LeagueOutcome.stayed:
        targetTier = widget.currentTier;
        accent = colors.skyBlue;
        lip = colors.skyBlueLip;
        headline = 'Held your spot!';
        message =
            'Solid consistency! You stayed in ${targetTier.label} for next week.';
      case LeagueOutcome.demoted:
        targetTier = widget.currentTier.previousTier;
        accent = colors.error;
        lip = colors.errorLip;
        headline = 'Fresh start ahead';
        message =
            'You slipped to ${targetTier.label} this week—no worries, a strong comeback starts today!';
    }

    return Dialog(
      backgroundColor: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardBorderRadius,
        side: BorderSide(color: accent, width: AppSizes.borderWidthThick),
      ),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: LeagueTierBadge(tier: targetTier, size: 84),
                  )
                      .animate()
                      .fadeIn(duration: 300.ms)
                      .slideY(
                        begin: widget.outcome == LeagueOutcome.promoted
                            ? 0.45
                            : -0.15,
                        end: 0,
                        duration: 460.ms,
                        curve: Curves.easeOutBack,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(color: accent),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Continue',
                  backgroundColor: accent,
                  lipColor: lip,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          if (widget.outcome == LeagueOutcome.promoted)
            RepaintBoundary(
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirection: pi / 2,
                blastDirectionality: BlastDirectionality.explosive,
                emissionFrequency: 0.08,
                numberOfParticles: 24,
                colors: [
                  colors.primary,
                  colors.gold,
                  colors.skyBlue,
                  colors.streakOrange,
                ],
              ),
            ),
        ],
      ),
    );
  }
}
