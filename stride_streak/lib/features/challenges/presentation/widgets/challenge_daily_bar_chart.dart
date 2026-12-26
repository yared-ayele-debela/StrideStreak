import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/challenge_models.dart';

/// Day-by-day step comparison bar chart powered by `fl_chart`.
class ChallengeDailyBarChart extends StatelessWidget {
  const ChallengeDailyBarChart({
    super.key,
    required this.participants,
  });

  final List<ChallengeParticipant> participants;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    if (participants.isEmpty) return const SizedBox.shrink();

    final primary = participants.firstWhere(
      (p) => p.isMe,
      orElse: () => participants.first,
    );
    final rival = participants.firstWhere(
      (p) => p.id != primary.id,
      orElse: () => primary,
    );

    final dayCount = math.max(primary.dailySteps.length, rival.dailySteps.length);
    if (dayCount == 0) return const SizedBox.shrink();

    var maxVal = 4000.0;
    for (var i = 0; i < dayCount; i++) {
      final a = i < primary.dailySteps.length ? primary.dailySteps[i] : 0;
      final b = i < rival.dailySteps.length ? rival.dailySteps[i] : 0;
      maxVal = math.max(maxVal, math.max(a, b).toDouble());
    }
    final chartMaxY = (maxVal * 1.25).ceilToDouble();

    final groups = List<BarChartGroupData>.generate(dayCount, (i) {
      final mySteps = i < primary.dailySteps.length
          ? primary.dailySteps[i].toDouble()
          : 0.0;
      final rivalSteps = i < rival.dailySteps.length
          ? rival.dailySteps[i].toDouble()
          : 0.0;

      return BarChartGroupData(
        x: i,
        barsSpace: 4,
        barRods: [
          BarChartRodData(
            toY: mySteps,
            color: colors.primary,
            width: 11,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
          if (rival.id != primary.id)
            BarChartRodData(
              toY: rivalSteps,
              color: colors.streakOrange,
              width: 11,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(6),
              ),
            ),
        ],
      );
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Day-by-day steps',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _LegendDot(color: colors.primary, label: primary.name),
                if (rival.id != primary.id) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _LegendDot(
                    color: colors.streakOrange,
                    label: rival.name.split(' ').first,
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  maxY: chartMaxY,
                  barGroups: groups,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: chartMaxY / 3,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: colors.border,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        interval: chartMaxY / 3,
                        getTitlesWidget: (value, _) => Text(
                          '${(value / 1000).toStringAsFixed(0)}k',
                          style: textTheme.bodySmall?.copyWith(fontSize: 11),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'D${value.toInt() + 1}',
                            style: textTheme.labelMedium?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
