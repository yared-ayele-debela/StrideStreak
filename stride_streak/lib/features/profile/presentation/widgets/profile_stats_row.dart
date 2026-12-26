import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';

/// Animated counting-up profile stats row for Followers, Following, and Total Steps.
class ProfileStatsRow extends StatelessWidget {
  const ProfileStatsRow({
    super.key,
    required this.followers,
    required this.following,
    required this.totalSteps,
    this.onTapFollowers,
    this.onTapFollowing,
  });

  final int followers;
  final int following;
  final int totalSteps;
  final VoidCallback? onTapFollowers;
  final VoidCallback? onTapFollowing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: _AnimatedStatCell(
                value: followers,
                label: 'Followers',
                onTap: onTapFollowers,
              ),
            ),
            Expanded(
              child: _AnimatedStatCell(
                value: following,
                label: 'Following',
                onTap: onTapFollowing,
              ),
            ),
            Expanded(
              child: _AnimatedStatCell(
                value: totalSteps,
                label: 'Total steps',
                compactFormat: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedStatCell extends StatelessWidget {
  const _AnimatedStatCell({
    required this.value,
    required this.label,
    this.onTap,
    this.compactFormat = false,
  });

  final int value;
  final String label;
  final VoidCallback? onTap;
  final bool compactFormat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final formatter = compactFormat
        ? NumberFormat.compact()
        : NumberFormat.decimalPattern();

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.inputBorderRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, animated, _) {
                return Text(
                  formatter.format(animated.round()),
                  style: textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
              },
            ),
            const SizedBox(height: 2),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
