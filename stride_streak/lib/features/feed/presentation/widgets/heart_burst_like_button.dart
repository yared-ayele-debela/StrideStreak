import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';

/// Animated like button with a particle heart burst ([AnimationController])
/// and haptic feedback when liking a post.
class HeartBurstLikeButton extends StatefulWidget {
  const HeartBurstLikeButton({
    super.key,
    required this.isLiked,
    required this.count,
    required this.onTap,
    this.onGradient = false,
  });

  final bool isLiked;
  final int count;
  final VoidCallback onTap;
  final bool onGradient;

  @override
  State<HeartBurstLikeButton> createState() => _HeartBurstLikeButtonState();
}

class _HeartBurstLikeButtonState extends State<HeartBurstLikeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.38)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.38, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.92, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant HeartBurstLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isLiked && widget.isLiked) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.isLiked) {
      HapticFeedback.mediumImpact();
      _controller.forward(from: 0);
    } else {
      HapticFeedback.selectionClick();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final activeColor = widget.onGradient ? colors.onBrand : colors.error;
    final inactiveColor = widget.onGradient
        ? colors.onBrand.withValues(alpha: 0.88)
        : colors.textMuted;
    final tint = widget.isLiked ? activeColor : inactiveColor;

    return Semantics(
      button: true,
      toggled: widget.isLiked,
      label: widget.isLiked
          ? 'Unlike post, ${widget.count} likes'
          : 'Like post, ${widget.count} likes',
      child: InkWell(
        onTap: _handleTap,
        borderRadius: AppRadius.fullBorderRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _HeartBurstPainter(
                        progress: _controller.value,
                        primaryColor: widget.onGradient
                            ? colors.onBrand
                            : colors.error,
                        secondaryColor: widget.onGradient
                            ? colors.gold
                            : colors.streakOrange,
                        sparkleColor: widget.onGradient
                            ? colors.onBrand
                            : colors.gold,
                      ),
                      child: Transform.scale(
                        scale: _controller.isAnimating
                            ? _scaleAnimation.value
                            : 1.0,
                        child: child,
                      ),
                    );
                  },
                  child: Icon(
                    widget.isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 22,
                    color: tint,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '${widget.count}',
                style: textTheme.labelMedium?.copyWith(
                  color: tint,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeartBurstPainter extends CustomPainter {
  const _HeartBurstPainter({
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
    required this.sparkleColor,
  });

  final double progress;
  final Color primaryColor;
  final Color secondaryColor;
  final Color sparkleColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);
    final opacity = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);

    // Expanding ring wave
    if (progress < 0.65) {
      final ringProgress = (progress / 0.65).clamp(0.0, 1.0);
      final ringPaint = Paint()
        ..color = primaryColor.withValues(alpha: (1 - ringProgress) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * (1 - ringProgress);
      canvas.drawCircle(center, 10 + ringProgress * 16, ringPaint);
    }

    // Radiating burst particles
    const particleCount = 10;
    final palette = [primaryColor, secondaryColor, sparkleColor];

    for (var i = 0; i < particleCount; i++) {
      final angle = (2 * math.pi / particleCount) * i - math.pi / 2;
      final isLarge = i.isEven;
      final maxRadius = isLarge ? 26.0 : 20.0;
      final radius = 8.0 + eased * maxRadius;
      final offset = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      final dotRadius = (isLarge ? 3.2 : 2.1) * (1.0 - progress * 0.65);
      final paint = Paint()
        ..color = palette[i % palette.length].withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      if (isLarge) {
        _drawMiniHeart(canvas, offset, dotRadius * 1.4, paint);
      } else {
        canvas.drawCircle(offset, dotRadius, paint);
      }
    }
  }

  void _drawMiniHeart(Canvas canvas, Offset center, double size, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy + size * 0.65)
      ..cubicTo(
        center.dx - size * 1.1,
        center.dy + size * 0.05,
        center.dx - size * 0.9,
        center.dy - size * 0.9,
        center.dx,
        center.dy - size * 0.3,
      )
      ..cubicTo(
        center.dx + size * 0.9,
        center.dy - size * 0.9,
        center.dx + size * 1.1,
        center.dy + size * 0.05,
        center.dx,
        center.dy + size * 0.65,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _HeartBurstPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primaryColor != primaryColor;
  }
}
