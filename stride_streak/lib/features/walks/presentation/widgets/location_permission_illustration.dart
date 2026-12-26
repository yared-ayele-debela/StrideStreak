import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/theme.dart';

/// Friendly custom vector illustration for the Location Permission explainer
/// screen showing a glowing map card, winding Stride Green path, and GPS pin.
class LocationPermissionIllustration extends StatelessWidget {
  const LocationPermissionIllustration({super.key, this.size = 216});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft outer radar pulse
          Container(
            width: size * 0.9,
            height: size * 0.9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.1),
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(0.95, 0.95),
                end: const Offset(1.04, 1.04),
                duration: 1400.ms,
                curve: Curves.easeInOut,
              ),
          // Inner map card
          Container(
            width: size * 0.68,
            height: size * 0.68,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: colors.border,
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: CustomPaint(
                painter: _ExplainerMapPainter(
                  routeColor: colors.primary,
                  parkColor: colors.primary.withValues(alpha: 0.14),
                  roadColor: colors.background,
                  waterColor: colors.skyBlue.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
          // Floating GPS pin
          Positioned(
            top: size * 0.14,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: colors.background, width: 4),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                Icons.location_on_rounded,
                color: colors.onBrand,
                size: 30,
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: 0,
                  end: -6,
                  duration: 900.ms,
                  curve: Curves.easeInOut,
                ),
          ),
          // Streak flame mini badge
          Positioned(
            right: size * 0.11,
            bottom: size * 0.14,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.streakOrange,
                shape: BoxShape.circle,
                border: Border.all(color: colors.background, width: 3.5),
              ),
              child: Icon(
                Icons.directions_walk_rounded,
                color: colors.onBrand,
                size: 22,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _ExplainerMapPainter extends CustomPainter {
  _ExplainerMapPainter({
    required this.routeColor,
    required this.parkColor,
    required this.roadColor,
    required this.waterColor,
  });

  final Color routeColor;
  final Color parkColor;
  final Color roadColor;
  final Color waterColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Park patch & river strip
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.08, size.height * 0.1, size.width * 0.44, size.height * 0.42),
        const Radius.circular(14),
      ),
      Paint()..color = parkColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.6, size.height * 0.56, size.width * 0.34, size.height * 0.36),
        const Radius.circular(12),
      ),
      Paint()..color = waterColor,
    );

    // Subtle roads
    final roadPaint = Paint()
      ..color = roadColor
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, size.height * 0.54),
      Offset(size.width, size.height * 0.48),
      roadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.52, 0),
      Offset(size.width * 0.48, size.height),
      roadPaint,
    );

    // Winding green route trail
    final routePath = Path()
      ..moveTo(size.width * 0.2, size.height * 0.78)
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.52,
        size.width * 0.46,
        size.height * 0.62,
        size.width * 0.52,
        size.height * 0.46,
      )
      ..cubicTo(
        size.width * 0.58,
        size.height * 0.3,
        size.width * 0.78,
        size.height * 0.38,
        size.width * 0.74,
        size.height * 0.22,
      );

    canvas.drawPath(
      routePath,
      Paint()
        ..color = routeColor.withValues(alpha: 0.24)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      routePath,
      Paint()
        ..color = routeColor
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    canvas.drawCircle(
      Offset(size.width * 0.2, size.height * 0.78),
      5.5,
      Paint()..color = routeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ExplainerMapPainter oldDelegate) => false;
}
