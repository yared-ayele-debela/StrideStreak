import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/challenge_models.dart';
import '../providers/challenges_controller.dart';

/// Challenges hub screen with Active / Invites / Past tabs.
class ChallengesListScreen extends ConsumerStatefulWidget {
  const ChallengesListScreen({super.key});

  @override
  ConsumerState<ChallengesListScreen> createState() =>
      _ChallengesListScreenState();
}

class _ChallengesListScreenState extends ConsumerState<ChallengesListScreen> {
  ChallengeStatus _selectedTab = ChallengeStatus.active;

  Color _accent(FriendAccent accent, AppColorsExtension colors) {
    switch (accent) {
      case FriendAccent.primary:
        return colors.primary;
      case FriendAccent.skyBlue:
        return colors.skyBlue;
      case FriendAccent.streakOrange:
        return colors.streakOrange;
      case FriendAccent.gold:
        return colors.goldLip;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final allChallenges = ref.watch(challengesControllerProvider);
    final filtered =
        allChallenges.where((c) => c.status == _selectedTab).toList();
    final inviteCount = allChallenges
        .where((c) => c.status == ChallengeStatus.invite)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Challenges'),
        actions: [
          IconButton(
            tooltip: 'Create challenge',
            onPressed: () => context.push(AppRoutes.createChallenge),
            icon: Icon(Icons.add_circle_rounded, color: colors.primary),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: SegmentedButton<ChallengeStatus>(
                    segments: [
                      const ButtonSegment(
                        value: ChallengeStatus.active,
                        label: Text('Active'),
                      ),
                      ButtonSegment(
                        value: ChallengeStatus.invite,
                        label: Text(
                          inviteCount > 0 ? 'Invites ($inviteCount)' : 'Invites',
                        ),
                      ),
                      const ButtonSegment(
                        value: ChallengeStatus.past,
                        label: Text('Past'),
                      ),
                    ],
                    selected: {_selectedTab},
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedTab = sel.first);
                    },
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: AppSpacing.screenPadding,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.flag_rounded,
                                      size: 52,
                                      color: colors.skyBlue,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'No challenges here yet',
                                      style: textTheme.headlineSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    PrimaryButton(
                                      label: 'Start a Challenge',
                                      onPressed: () => context.push(
                                        AppRoutes.createChallenge,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: AppSpacing.screenPadding,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final challenge = filtered[index];
                            return Card(
                              child: InkWell(
                                borderRadius: AppRadius.cardBorderRadius,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  if (challenge.status ==
                                      ChallengeStatus.invite) {
                                    context.push(
                                      AppRoutes.challengeInvitePath(
                                        challenge.id,
                                      ),
                                    );
                                  } else if (challenge.status ==
                                          ChallengeStatus.past &&
                                      challenge.outcome != null) {
                                    context.push(
                                      AppRoutes.challengeResultPath(
                                        challenge.id,
                                        outcome: challenge.outcome!.name,
                                      ),
                                    );
                                  } else {
                                    context.push(
                                      AppRoutes.challengeDetailPath(
                                        challenge.id,
                                      ),
                                    );
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              challenge.name,
                                              style: textTheme.headlineSmall,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.sm,
                                              vertical: AppSpacing.xxs,
                                            ),
                                            decoration: BoxDecoration(
                                              color: colors.streakOrange
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  AppRadius.fullBorderRadius,
                                            ),
                                            child: Text(
                                              challenge.status ==
                                                      ChallengeStatus.past
                                                  ? (challenge.outcome?.name
                                                            .toUpperCase() ??
                                                        'DONE')
                                                  : '${challenge.daysLeft}d left',
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                    color: colors.streakOrange,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        challenge.isGroup
                                            ? 'Group challenge • ${challenge.participants.length} walkers'
                                            : 'Head-to-head • ${challenge.durationDays} days',
                                        style: textTheme.bodySmall,
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      Row(
                                        children: [
                                          ...challenge.participants.take(4).map(
                                            (p) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: CircleAvatar(
                                                radius: 16,
                                                backgroundColor: _accent(
                                                  p.accent,
                                                  colors,
                                                ).withValues(alpha: 0.2),
                                                child: Text(
                                                  p.initial,
                                                  style: textTheme.labelMedium
                                                      ?.copyWith(
                                                        color: _accent(
                                                          p.accent,
                                                          colors,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            color: colors.textMuted,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                                .animate(delay: (index * 55).ms)
                                .fadeIn(duration: 280.ms)
                                .slideY(begin: 0.05, end: 0);
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
