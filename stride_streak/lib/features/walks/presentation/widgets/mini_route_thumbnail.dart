import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../../../core/theme/theme.dart';

/// Lightweight small route thumbnail for Walk History cards that renders a
/// walk's actual GPS polyline on a stylized map tile backdrop.
class MiniRouteThumbnail extends StatelessWidget {
  const MiniRouteThumbnail({
    super.key,
    required this.points,
    this.size = 76,
  });

  final List<LatLng> points;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkBackground : const Color(0xFFEAF6E4),
          borderRadius: AppRadius.inputBorderRadius,
          border: Border.all(
            color: colors.border,
            width: AppSizes.borderWidth,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.input - 1),
          child: CustomPaint(
            painter: _MiniRoutePainter(
              points: points,
              routeColor: colors.primary,
              endColor: colors.streakOrange,
              gridColor: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFF46A302).withValues(alpha: 0.12),
              roadColor: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.white.withValues(alpha: 0.8),
              dotStroke: colors.background,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniRoutePainter extends CustomPainter {
  _MiniRoutePainter({
    required this.points,
    required this.routeColor,
    required this.endColor,
    required this.gridColor,
    required this.roadColor,
    required this.dotStroke,
  });

  final List<LatLng> points;
  final Color routeColor;
  final Color endColor;
  final Color gridColor;
  final Color roadColor;
  final Color dotStroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle stylized park blocks & roads backdrop
    final blockPaint = Paint()..color = gridColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.08, size.height * 0.1, size.width * 0.36, size.height * 0.32),
        const Radius.circular(6),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.56, size.height * 0.52, size.width * 0.36, size.height * 0.36),
        const Radius.circular(6),
      ),
      blockPaint,
    );

    final roadPaint = Paint()
      ..color = roadColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, size.height * 0.48),
      Offset(size.width, size.height * 0.44),
      roadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, 0),
      Offset(size.width * 0.46, size.height),
      roadPaint,
    );

    if (points.isEmpty) return;

    var minLat = points.first.latitude;
    var maxLat = points.first.latitude;
    var minLng = points.first.longitude;
    var maxLng = points.first.longitude;

    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    final pad = size.width * 0.18;
    final drawW = size.width - pad * 2;
    final drawH = size.height - pad * 2;
    final latSpan = math.max(maxLat - minLat, 0.0005);
    final lngSpan = math.max(maxLng - minLng, 0.0005);

    Offset toCanvas(LatLng p) {
      final nx = (p.longitude - minLng) / lngSpan;
      final ny = 1.0 - ((p.latitude - minLat) / latSpan);
      return Offset(pad + nx * drawW, pad + ny * drawH);
    }

    final mapped = points.map(toCanvas).toList();

    if (mapped.length >= 2) {
      final path = Path()..moveTo(mapped.first.dx, mapped.first.dy);
      for (var i = 1; i < mapped.length; i++) {
        path.lineTo(mapped[i].dx, mapped[i].dy);
      }

      // White casing + Stride Green route line
      canvas.drawPath(
        path,
        Paint()
          ..color = dotStroke.withValues(alpha: 0.9)
          ..strokeWidth = 5.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = routeColor
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    // Start & end pins
    _drawPin(canvas, mapped.first, routeColor);
    if (mapped.length >= 2) {
      _drawPin(canvas, mapped.last, endColor);
    }
  }

  void _drawPin(Canvas canvas, Offset center, Color fill) {
    canvas.drawCircle(center, 4.6, Paint()..color = dotStroke);
    canvas.drawCircle(center, 3.2, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(covariant _MiniRoutePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.routeColor != routeColor ||
        oldDelegate.endColor != endColor;
  }
}
