import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import 'home_controller.dart';
import 'widgets/home_cards.dart';

class StreakDetailScreen extends ConsumerStatefulWidget {
  const StreakDetailScreen({super.key});

  @override
  ConsumerState<StreakDetailScreen> createState() => _StreakDetailScreenState();
}

class _StreakDetailScreenState extends ConsumerState<StreakDetailScreen> {
  static final DateTime _latestMonth = DateTime(2026, 12);
  static final DateTime _earliestMonth = DateTime(2026, 7);

  DateTime _visibleMonth = _latestMonth;

  bool get _canGoPrev => _visibleMonth.isAfter(_earliestMonth);
  bool get _canGoNext => _visibleMonth.isBefore(_latestMonth);

  void _shiftMonth(int delta) {
    final next = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    if (next.isBefore(_earliestMonth) || next.isAfter(_latestMonth)) return;
    HapticFeedback.selectionClick();
    setState(() => _visibleMonth = next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final data = ref.watch(homeControllerProvider);
    final milestone = data.nextMilestone;
    final milestoneProgress = (data.currentStreak / milestone.targetDays).clamp(
      0.0,
      1.0,
    );
    final daysRemaining = (milestone.targetDays - data.currentStreak).clamp(
      0,
      milestone.targetDays,
    );
    final monthStatuses = MockData.monthlyStatuses(
      _visibleMonth.year,
      _visibleMonth.month,
      todayGoalReached: data.isGoalReached,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Streak Details')),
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
                  _FlameHeroSection(currentStreak: data.currentStreak)
                      .animate()
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: AppSpacing.lg),
                  _StreakStatsRow(
                        currentStreak: data.currentStreak,
                        longestStreak: data.longestStreak,
                        totalSteps: data.totalSteps,
                      )
                      .animate(delay: 80.ms)
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: AppSpacing.md),
                  _NextMilestoneCard(
                        title: milestone.title,
                        rewardLabel: milestone.rewardLabel,
                        currentStreak: data.currentStreak,
                        targetDays: milestone.targetDays,
                        daysRemaining: daysRemaining,
                        progress: milestoneProgress,
                      )
                      .animate(delay: 140.ms)
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: AppSpacing.md),
                  _MonthlyCalendarCard(
                        visibleMonth: _visibleMonth,
                        statuses: monthStatuses,
                        canGoPrev: _canGoPrev,
                        canGoNext: _canGoNext,
                        isAtRisk: data.viewState == HomeViewState.streakAtRisk,
                        onPrevMonth: () => _shiftMonth(-1),
                        onNextMonth: () => _shiftMonth(1),
                      )
                      .animate(delay: 200.ms)
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: AppSpacing.md),
                  _FreezeHistoryCard(entries: data.freezeHistory)
                      .animate(delay: 260.ms)
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Keep walking daily or save a freeze to protect your flame.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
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

class _FlameHeroSection extends StatelessWidget {
  const _FlameHeroSection({required this.currentStreak});

  final int currentStreak;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          children: [
            Container(
              width: AppSizes.flameHero + AppSpacing.xl,
              height: AppSizes.flameHero + AppSpacing.xl,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.streakOrange.withValues(alpha: 0.14),
              ),
              alignment: Alignment.center,
              child: Hero(
                tag: kStreakFlameHeroTag,
                child: Material(
                  type: MaterialType.transparency,
                  child: LottieOrPlaceholder(
                    // Drop your Lottie JSON at assets/lottie/streak_flame.json to replace this placeholder.
                    assetPath: null,
                    width: AppSizes.flameHero,
                    height: AppSizes.flameHero,
                    placeholder: const FlameVector(size: AppSizes.flameHero)
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scale(
                          begin: const Offset(0.95, 0.95),
                          end: const Offset(1.05, 1.07),
                          duration: 900.ms,
                          curve: Curves.easeInOut,
                        ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: currentStreak.toDouble()),
              duration: const Duration(milliseconds: 750),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return Text(
                  '${value.round()} days',
                  style: textTheme.headlineLarge?.copyWith(
                    color: colors.streakOrange,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text('Current walking streak', style: textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _StreakStatsRow extends StatelessWidget {
  const _StreakStatsRow({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalSteps,
  });

  final int currentStreak;
  final int longestStreak;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      children: [
        Expanded(
          child: _SummaryStatCard(
            icon: Icons.local_fire_department_rounded,
            accentColor: colors.streakOrange,
            targetValue: currentStreak,
            label: 'Current',
            compact: false,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryStatCard(
            icon: Icons.emoji_events_rounded,
            accentColor: colors.goldLip,
            targetValue: longestStreak,
            label: 'Longest',
            compact: false,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryStatCard(
            icon: Icons.directions_walk_rounded,
            accentColor: colors.primary,
            targetValue: totalSteps,
            label: 'Total steps',
            compact: true,
          ),
        ),
      ],
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({
    required this.icon,
    required this.accentColor,
    required this.targetValue,
    required this.label,
    required this.compact,
  });

  final IconData icon;
  final Color accentColor;
  final int targetValue;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        child: Column(
          children: [
            Icon(icon, color: accentColor, size: AppSizes.iconMd),
            const SizedBox(height: AppSpacing.xs),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: targetValue.toDouble()),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                final formatted = compact
                    ? NumberFormat.compact().format(value.round())
                    : NumberFormat.decimalPattern().format(value.round());
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatted,
                    style: textTheme.headlineSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _NextMilestoneCard extends StatelessWidget {
  const _NextMilestoneCard({
    required this.title,
    required this.rewardLabel,
    required this.currentStreak,
    required this.targetDays,
    required this.daysRemaining,
    required this.progress,
  });

  final String title;
  final String rewardLabel;
  final int currentStreak;
  final int targetDays;
  final int daysRemaining;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: AppSizes.avatarSm,
                  height: AppSizes.avatarSm,
                  decoration: BoxDecoration(
                    color: colors.gold.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color: colors.goldLip,
                    size: AppSizes.iconMd,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Next milestone', style: textTheme.labelMedium),
                      Text(title, style: textTheme.titleMedium),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.skyBlue.withValues(alpha: 0.14),
                    borderRadius: AppRadius.fullBorderRadius,
                  ),
                  child: Text(
                    rewardLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.skyBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ProgressBar(progress: progress, fillColor: colors.streakOrange),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    daysRemaining == 0
                        ? 'Milestone unlocked!'
                        : '$daysRemaining ${daysRemaining == 1 ? 'day' : 'days'} to go',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$currentStreak / $targetDays days',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.streakOrange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyCalendarCard extends StatelessWidget {
  const _MonthlyCalendarCard({
    required this.visibleMonth,
    required this.statuses,
    required this.canGoPrev,
    required this.canGoNext,
    required this.isAtRisk,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  final DateTime visibleMonth;
  final Map<int, DayStatus> statuses;
  final bool canGoPrev;
  final bool canGoNext;
  final bool isAtRisk;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  static const List<String> _weekdayLabels = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final monthTitle = DateFormat.yMMMM().format(visibleMonth);
    final daysInMonth = DateTime(
      visibleMonth.year,
      visibleMonth.month + 1,
      0,
    ).day;
    // Monday = 1 -> 0 leading empty cells.
    final leadingBlanks =
        DateTime(visibleMonth.year, visibleMonth.month, 1).weekday - 1;
    final totalCells = leadingBlanks + daysInMonth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: canGoPrev ? onPrevMonth : null,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: canGoPrev
                        ? colors.textPrimary
                        : colors.disabledForeground,
                  ),
                ),
                Expanded(
                  child: Text(
                    monthTitle,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: canGoNext ? onNextMonth : null,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: canGoNext
                        ? colors.textPrimary
                        : colors.disabledForeground,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: _weekdayLabels.map((label) {
                return Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: GridView.builder(
                key: ValueKey('${visibleMonth.year}-${visibleMonth.month}'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xxs,
                ),
                itemBuilder: (context, index) {
                  if (index < leadingBlanks) {
                    return const SizedBox.shrink();
                  }
                  final day = index - leadingBlanks + 1;
                  final status = statuses[day] ?? DayStatus.upcoming;
                  return Center(
                    child: DayStatusBadge(
                      status: status,
                      dayNumber: day,
                      isAtRisk: isAtRisk,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.center,
              children: [
                _LegendDot(color: colors.primary, label: 'Goal met'),
                _LegendDot(color: colors.skyBlue, label: 'Frozen'),
                _LegendDot(color: colors.border, label: 'Missed'),
                _LegendDot(
                  color: colors.primary,
                  label: 'Today',
                  outlined: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.outlined = false,
  });

  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: AppSizes.statusDot,
          height: AppSizes.statusDot,
          decoration: BoxDecoration(
            color: outlined ? color.withValues(alpha: 0.12) : color,
            shape: BoxShape.circle,
            border: outlined
                ? Border.all(color: color, width: AppSizes.borderWidthThick)
                : null,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _FreezeHistoryCard extends StatelessWidget {
  const _FreezeHistoryCard({required this.entries});

  final List<FreezeHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.ac_unit_rounded,
                  color: colors.skyBlue,
                  size: AppSizes.iconMd,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text('Freeze history', style: textTheme.headlineSmall),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (entries.isEmpty)
              Text(
                'No freezes used yet — your streak is unstoppable!',
                style: textTheme.bodyMedium,
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Divider(),
                ),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xxs,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: AppSizes.calendarDayCell,
                          height: AppSizes.calendarDayCell,
                          decoration: BoxDecoration(
                            color: colors.skyBlue.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.ac_unit_rounded,
                            size: AppSizes.iconSm,
                            color: colors.skyBlue,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dateFormat.format(entry.date),
                                style: textTheme.titleMedium,
                              ),
                              Text(entry.note, style: textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.streakOrange.withValues(alpha: 0.14),
                            borderRadius: AppRadius.fullBorderRadius,
                          ),
                          child: Text(
                            'Day ${entry.streakPreserved}',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.streakOrange,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
