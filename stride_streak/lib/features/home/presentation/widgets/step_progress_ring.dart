import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';

/// Animated circular progress ring built with a [CustomPainter].
/// Animates both the arc sweep (ease-out) and the center step count-up.
class StepProgressRing extends StatefulWidget {
  const StepProgressRing({
    super.key,
    required this.steps,
    required this.goal,
    required this.accentColor,
    required this.statusLabel,
    this.size = AppSizes.progressRing,
    this.strokeWidth = AppSizes.progressRingStroke,
    this.celebrateBounce = false,
  });

  final int steps;
  final int goal;
  final Color accentColor;
  final String statusLabel;
  final double size;
  final double strokeWidth;
  final bool celebrateBounce;

  @override
  State<StepProgressRing> createState() => _StepProgressRingState();
}

class _StepProgressRingState extends State<StepProgressRing> {
  static final NumberFormat _formatter = NumberFormat.decimalPattern();

  double _previousProgress = 0;
  int _previousSteps = 0;

  double get _targetProgress =>
      widget.goal <= 0 ? 0 : (widget.steps / widget.goal).clamp(0.0, 1.0);

  @override
  void didUpdateWidget(covariant StepProgressRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.steps != widget.steps || oldWidget.goal != widget.goal) {
      _previousProgress = oldWidget.goal <= 0
          ? 0
          : (oldWidget.steps / oldWidget.goal).clamp(0.0, 1.0);
      _previousSteps = oldWidget.steps;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    // Hoist the center column outside the 60fps arc TweenAnimationBuilder so
    // only the CustomPaint arc repaints each frame.
    final centerContent = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_walk_rounded,
              size: AppSizes.iconMd,
              color: widget.accentColor,
            ),
            const SizedBox(height: AppSpacing.xxs),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: _previousSteps.toDouble(),
                end: widget.steps.toDouble(),
              ),
              duration: const Duration(milliseconds: 850),
              curve: Curves.easeOutCubic,
              builder: (context, animatedSteps, _) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatter.format(animatedSteps.round()),
                    style: textTheme.headlineLarge?.copyWith(
                      fontFeatures: const [
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                );
              },
            ),
            Text(
              '/ ${_formatter.format(widget.goal)}',
              style: textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: widget.accentColor.withValues(alpha: 0.14),
                borderRadius: AppRadius.fullBorderRadius,
              ),
              child: Text(
                widget.statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: widget.accentColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return RepaintBoundary(
      child: Semantics(
        label:
            '${_formatter.format(widget.steps)} of ${_formatter.format(widget.goal)} steps. ${widget.statusLabel}',
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: widget.celebrateBounce ? 0.92 : 1.0,
            end: 1.0,
          ),
          duration: const Duration(milliseconds: 520),
          curve: Curves.elasticOut,
          builder: (context, bounceScale, child) {
            return Transform.scale(scale: bounceScale, child: child);
          },
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: _previousProgress, end: _targetProgress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              child: centerContent,
              builder: (context, animatedProgress, child) {
                return CustomPaint(
                  painter: _StepRingPainter(
                    progress: animatedProgress,
                    trackColor: colors.border,
                    activeColor: widget.accentColor,
                    highlightColor: colors.onBrand.withValues(alpha: 0.35),
                    strokeWidth: widget.strokeWidth,
                  ),
                  child: child,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StepRingPainter extends CustomPainter {
  const _StepRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
    required this.highlightColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color activeColor;
  final Color highlightColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final sweepAngle = 2 * pi * progress.clamp(0.0, 1.0);
    const startAngle = -pi / 2;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, activePaint);

    // Subtle specular highlight along the inner top edge of the active arc.
    final highlightPaint = Paint()
      ..color = highlightColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.22
      ..strokeCap = StrokeCap.round;

    final highlightRect = Rect.fromCircle(
      center: center,
      radius: radius - strokeWidth * 0.18,
    );
    canvas.drawArc(
      highlightRect,
      startAngle,
      max(0.04, sweepAngle * 0.94),
      false,
      highlightPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StepRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
