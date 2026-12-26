import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';

/// Orange evening warning banner when the user's streak is at risk.
class StreakAtRiskBanner extends StatelessWidget {
  const StreakAtRiskBanner({
    super.key,
    required this.remainingSteps,
    required this.streakDays,
    this.onTap,
  });

  final int remainingSteps;
  final int streakDays;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formatted = NumberFormat.decimalPattern().format(remainingSteps);

    return Semantics(
      button: onTap != null,
      label: '$formatted steps to save your $streakDays-day streak',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.streakOrange,
            borderRadius: AppRadius.cardBorderRadius,
            border: Border.all(
              color: colors.streakOrangeLip,
              width: AppSizes.borderWidthThick,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.avatarSm,
                height: AppSizes.avatarSm,
                decoration: BoxDecoration(
                  color: colors.onBrand.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.onBrand,
                  size: AppSizes.iconMd,
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(0.94, 0.94),
                    end: const Offset(1.06, 1.06),
                    duration: 700.ms,
                    curve: Curves.easeInOut,
                  ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EVENING REMINDER',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.onBrand.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '$formatted steps to save your $streakDays-day streak!',
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.onBrand,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onBrand,
                size: AppSizes.iconMd,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Row of 3 animated metric tiles: Distance, Calories, and Active minutes.
class HomeStatTilesRow extends StatelessWidget {
  const HomeStatTilesRow({
    super.key,
    required this.distanceKm,
    required this.calories,
    required this.activeMinutes,
  });

  final double distanceKm;
  final int calories;
  final int activeMinutes;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            icon: Icons.route_rounded,
            accentColor: colors.skyBlue,
            value: distanceKm,
            decimals: 1,
            unit: 'km',
            label: 'Distance',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MetricTile(
            icon: Icons.local_fire_department_rounded,
            accentColor: colors.streakOrange,
            value: calories.toDouble(),
            decimals: 0,
            unit: 'kcal',
            label: 'Calories',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MetricTile(
            icon: Icons.timer_rounded,
            accentColor: colors.primary,
            value: activeMinutes.toDouble(),
            decimals: 0,
            unit: 'min',
            label: 'Active',
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.accentColor,
    required this.value,
    required this.decimals,
    required this.unit,
    required this.label,
  });

  final IconData icon;
  final Color accentColor;
  final double value;
  final int decimals;
  final String unit;
  final String label;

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
            Container(
              width: AppSizes.calendarDayCell,
              height: AppSizes.calendarDayCell,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: AppSizes.iconSm, color: accentColor),
            ),
            const SizedBox(height: AppSpacing.xs),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: value),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, animated, _) {
                final formatted = decimals > 0
                    ? animated.toStringAsFixed(decimals)
                    : NumberFormat.decimalPattern().format(animated.round());
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$formatted $unit',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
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

/// Mon-Sun weekly strip showing goal met, frozen, missed, and today indicators.
class WeeklyCalendarStripCard extends StatelessWidget {
  const WeeklyCalendarStripCard({
    super.key,
    required this.weekDays,
    required this.isAtRisk,
    required this.onViewDetails,
  });

  final List<WeekDayProgress> weekDays;
  final bool isAtRisk;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('This week', style: textTheme.headlineSmall),
                ),
                TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    onViewDetails();
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      AppSizes.minTapTarget,
                      AppSizes.minTapTarget,
                    ),
                    foregroundColor: colors.skyBlue,
                  ),
                  child: Text(
                    'History',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.skyBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: weekDays.map((day) {
                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        day.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: day.status == DayStatus.today
                              ? colors.textPrimary
                              : colors.textMuted,
                          fontWeight: day.status == DayStatus.today
                              ? FontWeight.w800
                              : FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      DayStatusBadge(
                        status: day.status,
                        dayNumber: day.dayOfMonth,
                        isAtRisk: isAtRisk,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable day circle shared by the Home weekly strip and Streak Detail calendar.
class DayStatusBadge extends StatelessWidget {
  const DayStatusBadge({
    super.key,
    required this.status,
    required this.dayNumber,
    this.isAtRisk = false,
  });

  final DayStatus status;
  final int dayNumber;
  final bool isAtRisk;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    switch (status) {
      case DayStatus.goalMet:
        return Container(
          width: AppSizes.calendarDayCell,
          height: AppSizes.calendarDayCell,
          decoration: BoxDecoration(
            color: colors.primary,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.check_rounded,
            color: colors.onBrand,
            size: AppSizes.iconSm,
          ),
        );
      case DayStatus.frozen:
        return Container(
          width: AppSizes.calendarDayCell,
          height: AppSizes.calendarDayCell,
          decoration: BoxDecoration(
            color: colors.skyBlue,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.ac_unit_rounded,
            color: colors.onBrand,
            size: AppSizes.iconSm,
          ),
        );
      case DayStatus.missed:
        return Container(
          width: AppSizes.calendarDayCell,
          height: AppSizes.calendarDayCell,
          decoration: BoxDecoration(
            color: colors.border,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.remove_rounded,
            color: colors.textMuted,
            size: AppSizes.iconXs,
          ),
        );
      case DayStatus.today:
        final ringColor = isAtRisk ? colors.streakOrange : colors.primary;
        return Container(
          width: AppSizes.calendarDayCell,
          height: AppSizes.calendarDayCell,
          decoration: BoxDecoration(
            color: ringColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(
              color: ringColor,
              width: AppSizes.borderWidthThick,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$dayNumber',
            style: textTheme.labelMedium?.copyWith(
              color: ringColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      case DayStatus.upcoming:
        return Container(
          width: AppSizes.calendarDayCell,
          height: AppSizes.calendarDayCell,
          decoration: BoxDecoration(
            color: colors.background,
            shape: BoxShape.circle,
            border: Border.all(
              color: colors.border,
              width: AppSizes.borderWidth,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$dayNumber',
            style: textTheme.labelMedium?.copyWith(
              color: colors.textMuted.withValues(alpha: 0.65),
            ),
          ),
        );
    }
  }
}

/// Card displaying available streak freezes with snowflake slots.
class StreakFreezeCard extends StatelessWidget {
  const StreakFreezeCard({
    super.key,
    required this.available,
    required this.maxFreezes,
    required this.onTap,
  });

  final int available;
  final int maxFreezes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: AppRadius.cardBorderRadius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Streak Freezes', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '$available of $maxFreezes freezes available',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.skyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(maxFreezes, (index) {
                  final active = index < available;
                  return Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? 0 : AppSpacing.xs,
                    ),
                    child: Container(
                      width: AppSizes.avatarSm,
                      height: AppSizes.avatarSm,
                      decoration: BoxDecoration(
                        color: active
                            ? colors.skyBlue.withValues(alpha: 0.16)
                            : colors.background,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: active ? colors.skyBlue : colors.border,
                          width: AppSizes.borderWidthThick,
                        ),
                      ),
                      child: Icon(
                        Icons.ac_unit_rounded,
                        size: AppSizes.iconMd,
                        color: active ? colors.skyBlue : colors.borderLip,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daily mini-challenge card with XP badge and animated [ProgressBar].
class TodayChallengeCard extends StatelessWidget {
  const TodayChallengeCard({super.key, required this.challenge});

  final DailyChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formatter = NumberFormat.decimalPattern();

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
                    Icons.bolt_rounded,
                    color: colors.goldLip,
                    size: AppSizes.iconMd,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Today\'s challenge',
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textMuted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(challenge.title, style: textTheme.titleMedium),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.gold.withValues(alpha: 0.2),
                    borderRadius: AppRadius.fullBorderRadius,
                  ),
                  child: Text(
                    '+${challenge.rewardXp} XP',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.goldLip,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(challenge.subtitle, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            ProgressBar(
              progress: challenge.progress,
              fillColor: challenge.progress >= 1
                  ? colors.primary
                  : colors.gold,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatter.format(challenge.currentValue)} / ${formatter.format(challenge.targetValue)} ${challenge.unitLabel}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${(challenge.progress * 100).round()}%',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.primary,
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

/// Horizontal scrolling avatar row showing friends currently walking.
class FriendsWalkingNowRow extends StatelessWidget {
  const FriendsWalkingNowRow({super.key, required this.friends});

  final List<WalkingFriend> friends;

  Color _resolveAccent(FriendAccent accent, AppColorsExtension colors) {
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
    final activeCount = friends.where((f) => f.isWalkingNow).length;
    final formatter = NumberFormat.compact();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Friends walking now',
                style: textTheme.headlineSmall,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.14),
                borderRadius: AppRadius.fullBorderRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: AppSizes.statusDot,
                    height: AppSizes.statusDot,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '$activeCount live',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: AppSizes.friendsRowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: friends.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final friend = friends[index];
              final accent = _resolveAccent(friend.accent, colors);

              return Semantics(
                button: true,
                label:
                    '${friend.name}, ${formatter.format(friend.stepsToday)} steps today',
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Sent a cheer to ${friend.name}!'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: AppSizes.avatarMd,
                            height: AppSizes.avatarMd,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: friend.isWalkingNow
                                    ? colors.primary
                                    : colors.border,
                                width: AppSizes.borderWidthThick,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              friend.initial,
                              style: textTheme.headlineSmall?.copyWith(
                                color: accent,
                              ),
                            ),
                          ),
                          if (friend.isWalkingNow)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: AppSpacing.md,
                                height: AppSpacing.md,
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.background,
                                    width: AppSizes.borderWidthThick,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        friend.name,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        formatter.format(friend.stepsToday),
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Shimmering skeleton cards displayed during [HomeViewState.loading].
class HomeSkeletonView extends StatelessWidget {
  const HomeSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final shimmerBase = colors.border;
    final shimmerHighlight = colors.surface;

    Widget block({
      required double height,
      double? width,
      BorderRadius borderRadius = AppRadius.cardBorderRadius,
    }) {
      return Container(
        height: height,
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          color: shimmerBase,
          borderRadius: borderRadius,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                block(
                  height: AppSizes.progressRing,
                  width: AppSizes.progressRing,
                  borderRadius: AppRadius.fullBorderRadius,
                ),
                const SizedBox(height: AppSpacing.md),
                block(
                  height: AppSpacing.md,
                  width: AppSizes.flameHero,
                  borderRadius: AppRadius.fullBorderRadius,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(child: block(height: AppSizes.friendsRowHeight)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: block(height: AppSizes.friendsRowHeight)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: block(height: AppSizes.friendsRowHeight)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        block(height: AppSizes.friendsRowHeight),
        const SizedBox(height: AppSpacing.md),
        block(height: AppSizes.bottomNavHeight + AppSpacing.md),
      ],
    )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          duration: 1200.ms,
          color: shimmerHighlight.withValues(alpha: 0.75),
        );
  }
}

/// Friendly error state with a working Retry button.
class HomeErrorCard extends StatelessWidget {
  const HomeErrorCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            Container(
              width: AppSizes.avatarLg,
              height: AppSizes.avatarLg,
              decoration: BoxDecoration(
                color: colors.error.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                size: AppSizes.iconLg,
                color: colors.error,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Steps sync paused',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Retry',
              icon: Icon(Icons.refresh_rounded, color: colors.onBrand),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
