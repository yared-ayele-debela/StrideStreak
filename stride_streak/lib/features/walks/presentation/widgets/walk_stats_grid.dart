import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/walk_models.dart';

/// Counting-up stats grid displaying Distance, Time, Pace, Steps, and Calories
/// for a completed walk summary.
class WalkStatsGrid extends StatelessWidget {
  const WalkStatsGrid({
    super.key,
    required this.session,
  });

  final WalkSession session;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final numberFmt = NumberFormat.decimalPattern();

    return Column(
      children: [
        // Top hero stat row: Distance & Time
        Row(
          children: [
            Expanded(
              child: _AnimatedStatCard(
                icon: Icons.straighten_rounded,
                accent: colors.primary,
                label: 'Distance',
                unit: 'km',
                targetValue: session.distanceKm,
                formatter: (v) => v.toStringAsFixed(2),
                isHero: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _AnimatedStatCard(
                icon: Icons.timer_rounded,
                accent: colors.skyBlue,
                label: 'Time',
                targetValue: session.duration.inSeconds.toDouble(),
                formatter: (v) => formatWalkDuration(
                  Duration(seconds: v.round()),
                ),
                isHero: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        // Bottom 3-column stat row: Pace, Steps, Calories
        Row(
          children: [
            Expanded(
              child: _AnimatedStatCard(
                icon: Icons.speed_rounded,
                accent: colors.streakOrange,
                label: 'Pace',
                unit: '/km',
                targetValue: session.paceMinutesPerKm ?? 0,
                formatter: (v) {
                  if (session.paceMinutesPerKm == null) return "--'--\"";
                  final mins = v.floor();
                  final secs = ((v - mins) * 60).round().clamp(0, 59);
                  return "$mins'${secs.toString().padLeft(2, '0')}\"";
                },
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _AnimatedStatCard(
                icon: Icons.directions_walk_rounded,
                accent: colors.primary,
                label: 'Steps',
                targetValue: session.steps.toDouble(),
                formatter: (v) => numberFmt.format(v.round()),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _AnimatedStatCard(
                icon: Icons.local_fire_department_rounded,
                accent: colors.goldLip,
                label: 'Calories',
                unit: 'kcal',
                targetValue: session.calories.toDouble(),
                formatter: (v) => numberFmt.format(v.round()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnimatedStatCard extends StatelessWidget {
  const _AnimatedStatCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.targetValue,
    required this.formatter,
    this.unit,
    this.isHero = false,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final double targetValue;
  final String Function(double value) formatter;
  final String? unit;
  final bool isHero;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isHero ? AppSpacing.md : AppSpacing.sm,
          vertical: isHero ? AppSpacing.md : AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: isHero ? 32 : 26,
                  height: isHero ? 32 : 26,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: isHero ? 18 : 15,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: targetValue),
              duration: const Duration(milliseconds: 950),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatter(value),
                        style: (isHero
                                ? textTheme.headlineMedium
                                : textTheme.titleLarge)
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: colors.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                      if (unit != null) ...[
                        const SizedBox(width: 3),
                        Text(
                          unit!,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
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
