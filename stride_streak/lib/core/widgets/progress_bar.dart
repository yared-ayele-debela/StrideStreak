import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Chunky Duolingo-style animated progress bar with a top glossy highlight.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.progress,
    this.height = 16,
    this.fillColor,
  });

  /// Value in [0.0, 1.0].
  final double progress;
  final double height;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final clamped = progress.clamp(0.0, 1.0);
    final activeColor = fillColor ?? colors.primary;

    return Semantics(
      label: 'Progress ${(clamped * 100).round()} percent',
      child: ClipRRect(
        borderRadius: AppRadius.fullBorderRadius,
        child: Container(
          height: height,
          width: double.infinity,
          color: colors.border,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clamped),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: value <= 0 ? 0.001 : value,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: AppRadius.fullBorderRadius,
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(
                        AppSpacing.sm,
                        3,
                        AppSpacing.sm,
                        0,
                      ),
                      height: height * 0.24,
                      decoration: BoxDecoration(
                        color: colors.onBrand.withValues(alpha: 0.28),
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
