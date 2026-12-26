import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/leaderboard_models.dart';

/// CustomPainter shield/crest emblem supporting all five StrideStreak league
/// tiers: Bronze, Silver, Gold, Platinum, and Diamond.
class LeagueTierBadge extends StatelessWidget {
  const LeagueTierBadge({
    super.key,
    required this.tier,
    this.size = 84,
  });

  final LeagueTier tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Semantics(
        label: tier.label,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _LeagueTierBadgePainter(tier: tier),
          ),
        ),
      ),
    );
  }
}

class _LeagueTierBadgePainter extends CustomPainter {
  const _LeagueTierBadgePainter({required this.tier});

  final LeagueTier tier;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final (primary, highlight, border, gemColor) = _colors();

    // Shield silhouette
    final shield = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..lineTo(w * 0.88, h * 0.22)
      ..lineTo(w * 0.82, h * 0.64)
      ..quadraticBezierTo(w * 0.68, h * 0.84, w * 0.5, h * 0.94)
      ..quadraticBezierTo(w * 0.32, h * 0.84, w * 0.18, h * 0.64)
      ..lineTo(w * 0.12, h * 0.22)
      ..close();

    // Soft drop shadow
    canvas.drawPath(
      shield.shift(Offset(0, h * 0.04)),
      Paint()..color = border.withValues(alpha: 0.35),
    );

    // Gradient fill
    canvas.drawPath(
      shield,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [highlight, primary],
        ).createShader(Offset.zero & size),
    );

    // Left facet sheen
    final leftFacet = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..lineTo(w * 0.12, h * 0.22)
      ..lineTo(w * 0.18, h * 0.64)
      ..quadraticBezierTo(w * 0.32, h * 0.84, w * 0.5, h * 0.94)
      ..close();
    canvas.drawPath(
      leftFacet,
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );

    // Outer shield stroke
    canvas.drawPath(
      shield,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.048
        ..strokeJoin = StrokeJoin.round,
    );

    // Center emblem per tier
    final center = Offset(w * 0.5, h * 0.48);
    if (tier == LeagueTier.diamond) {
      final diamond = Path()
        ..moveTo(center.dx, center.dy - h * 0.2)
        ..lineTo(center.dx + w * 0.18, center.dy)
        ..lineTo(center.dx, center.dy + h * 0.2)
        ..lineTo(center.dx - w * 0.18, center.dy)
        ..close();
      canvas.drawPath(diamond, Paint()..color = gemColor);
      canvas.drawPath(
        diamond,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.025,
      );
    } else if (tier == LeagueTier.platinum) {
      // Crown / 3-peak crest
      final crown = Path()
        ..moveTo(center.dx - w * 0.18, center.dy + h * 0.12)
        ..lineTo(center.dx - w * 0.2, center.dy - h * 0.08)
        ..lineTo(center.dx - w * 0.07, center.dy + h * 0.01)
        ..lineTo(center.dx, center.dy - h * 0.15)
        ..lineTo(center.dx + w * 0.07, center.dy + h * 0.01)
        ..lineTo(center.dx + w * 0.2, center.dy - h * 0.08)
        ..lineTo(center.dx + w * 0.18, center.dy + h * 0.12)
        ..close();
      canvas.drawPath(crown, Paint()..color = gemColor);
    } else {
      // 5-point star for Bronze / Silver / Gold
      final star = _starPath(center, w * 0.18, w * 0.085);
      canvas.drawPath(star, Paint()..color = gemColor);
    }
  }

  Path _starPath(Offset center, double outerR, double innerR) {
    final path = Path();
    const points = 5;
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = (i * 3.14159265 / points) - 3.14159265 / 2;
      final pt = Offset(
        center.dx + r * _cos(angle),
        center.dy + r * _sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  double _cos(double radians) {
    // Taylor-free standard dart:math avoided only to keep painter self-contained;
    // use exact trig via Offset.fromDirection!
    return Offset.fromDirection(radians).dx;
  }

  double _sin(double radians) => Offset.fromDirection(radians).dy;

  (Color, Color, Color, Color) _colors() {
    switch (tier) {
      case LeagueTier.bronze:
        return (
          AppColors.bronze,
          const Color(0xFFF0AD74),
          const Color(0xFF9C5B2C),
          const Color(0xFFFFF3E0),
        );
      case LeagueTier.silver:
        return (
          AppColors.silver,
          const Color(0xFFE7EEF4),
          const Color(0xFF7D8C99),
          const Color(0xFFFFFFFF),
        );
      case LeagueTier.gold:
        return (
          AppColors.gold,
          const Color(0xFFFFE566),
          AppColors.goldDark,
          const Color(0xFFFFFFFF),
        );
      case LeagueTier.platinum:
        return (
          const Color(0xFF6DD5FA),
          const Color(0xFFC4F0FF),
          const Color(0xFF2980B9),
          const Color(0xFFFFFFFF),
        );
      case LeagueTier.diamond:
        return (
          const Color(0xFF1CB0F6),
          const Color(0xFF9BE7FF),
          const Color(0xFF0E6BA8),
          const Color(0xFFE1F5FE),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _LeagueTierBadgePainter oldDelegate) {
    return oldDelegate.tier != tier;
  }
}
