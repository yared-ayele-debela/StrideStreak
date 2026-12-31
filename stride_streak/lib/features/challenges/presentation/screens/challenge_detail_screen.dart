import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/challenge_models.dart';
import '../providers/challenges_controller.dart';
import '../widgets/challenge_daily_bar_chart.dart';
import '../widgets/invite_share_sheet.dart';

/// Challenge Detail screen supporting both Head-to-Head (sliding leader crown,
/// two big avatars, animated progress bars) and Group Challenge (mini leaderboard)
/// variants, plus fl_chart daily bars, "+500 steps" debug trigger, and invite sheet.
class ChallengeDetailScreen extends ConsumerStatefulWidget {
  const ChallengeDetailScreen({
    super.key,
    required this.challengeId,
  });

  final String challengeId;

  @override
  ConsumerState<ChallengeDetailScreen> createState() =>
      _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends ConsumerState<ChallengeDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (mounted) {
        ref
            .read(challengesControllerProvider.notifier)
            .loadChallengeDetail(widget.challengeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final challengeId = widget.challengeId;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final challenge = ref
        .watch(challengesControllerProvider)
        .where((c) => c.id == challengeId)
        .firstOrNull;

    if (challenge == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Challenge')),
        body: const Center(child: Text('Challenge not found.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(challenge.name),
        actions: [
          IconButton(
            tooltip: 'Share invite link',
            onPressed: () => showChallengeInviteShareSheet(
              context,
              challengeId: challenge.id,
              challengeName: challenge.name,
            ),
            icon: Icon(Icons.ios_share_rounded, color: colors.skyBlue),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Countdown pill
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.streakOrange.withValues(alpha: 0.14),
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.timer_rounded,
                            size: 16,
                            color: colors.streakOrange,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${challenge.daysLeft} days left • ${challenge.durationDays}-day challenge',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.streakOrange,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (challenge.isHeadToHead)
                    _HeadToHeadCard(challenge: challenge)
                  else
                    _GroupMiniLeaderboardCard(challenge: challenge),
                  const SizedBox(height: AppSpacing.md),
                  ChallengeDailyBarChart(
                    participants: challenge.participants,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: '+500 steps (Debug)',
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      ref
                          .read(challengesControllerProvider.notifier)
                          .addStepsToMe(challenge.id, delta: 500);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        label: const Text('Preview Win'),
                        onPressed: () => context.push(
                          AppRoutes.challengeResultPath(
                            challenge.id,
                            outcome: ChallengeOutcome.win.name,
                          ),
                        ),
                      ),
                      ActionChip(
                        label: const Text('Preview Tie'),
                        onPressed: () => context.push(
                          AppRoutes.challengeResultPath(
                            challenge.id,
                            outcome: ChallengeOutcome.tie.name,
                          ),
                        ),
                      ),
                      ActionChip(
                        label: const Text('Preview Loss'),
                        onPressed: () => context.push(
                          AppRoutes.challengeResultPath(
                            challenge.id,
                            outcome: ChallengeOutcome.loss.name,
                          ),
                        ),
                      ),
                    ],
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

class _HeadToHeadCard extends StatelessWidget {
  const _HeadToHeadCard({required this.challenge});

  final WalkChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final left = challenge.participants[0];
    final right = challenge.participants[1];
    final maxSteps = math.max(
      challenge.targetSteps,
      math.max(left.steps, right.steps),
    );
    final formatter = NumberFormat.decimalPattern();

    final Alignment crownAlignment;
    if (left.steps > right.steps) {
      crownAlignment = const Alignment(-0.55, 0);
    } else if (right.steps > left.steps) {
      crownAlignment = const Alignment(0.55, 0);
    } else {
      crownAlignment = Alignment.center;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            SizedBox(
              height: 36,
              width: double.infinity,
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                alignment: crownAlignment,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.gold.withValues(alpha: 0.24),
                    borderRadius: AppRadius.fullBorderRadius,
                    border: Border.all(color: colors.gold, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.workspace_premium_rounded,
                        size: 16,
                        color: colors.goldLip,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        left.steps == right.steps ? 'TIED' : 'LEADER',
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 11,
                          color: colors.goldLip,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      AvatarView(
                        size: 72,
                        username: left.name,
                        heroTag: null,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(left.name, style: textTheme.titleMedium),
                      Text(
                        formatter.format(left.steps),
                        style: textTheme.headlineSmall?.copyWith(
                          color: colors.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'VS',
                  style: textTheme.headlineSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      AvatarView(
                        size: 72,
                        username: right.name,
                        heroTag: null,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(right.name, style: textTheme.titleMedium),
                      Text(
                        formatter.format(right.steps),
                        style: textTheme.headlineSmall?.copyWith(
                          color: colors.streakOrange,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ProgressBar(
              progress: left.steps / maxSteps,
              fillColor: colors.primary,
            ),
            const SizedBox(height: AppSpacing.xs),
            ProgressBar(
              progress: right.steps / maxSteps,
              fillColor: colors.streakOrange,
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupMiniLeaderboardCard extends StatelessWidget {
  const _GroupMiniLeaderboardCard({required this.challenge});

  final WalkChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final sorted = challenge.sortedParticipants;
    final maxSteps = math.max(challenge.targetSteps, sorted.first.steps);
    final formatter = NumberFormat.decimalPattern();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Group Standings', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            ...sorted.asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final p = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: rank == 1
                              ? Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 20,
                                  color: colors.goldLip,
                                )
                              : Text(
                                  '#$rank',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                        Expanded(
                          child: Text(
                            p.name,
                            style: textTheme.titleMedium?.copyWith(
                              color: p.isMe
                                  ? colors.primary
                                  : colors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${formatter.format(p.steps)} steps',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ProgressBar(
                      progress: p.steps / maxSteps,
                      height: 12,
                      fillColor: p.isMe ? colors.primary : colors.skyBlue,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
