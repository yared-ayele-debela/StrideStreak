import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';

/// Displays a user-picked post photo, a cached remote post image with bounded
/// `memCacheWidth`, or a scenic mock walk visual isolated inside a
/// [RepaintBoundary], optionally wrapped in a [Hero] for [PostDetailScreen].
class PostPhotoView extends StatelessWidget {
  const PostPhotoView({
    super.key,
    required this.photoTheme,
    this.photoBytes,
    this.imageUrl,
    this.locationLabel,
    this.heroTag,
    this.aspectRatio = 16 / 10,
    this.borderRadius = AppRadius.inputBorderRadius,
  });

  final PostPhotoTheme photoTheme;
  final Uint8List? photoBytes;
  final String? imageUrl;
  final String? locationLabel;
  final String? heroTag;
  final double aspectRatio;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    final Widget media = AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final decodeWidth = constraints.maxWidth.isFinite
                ? (constraints.maxWidth * dpr).round().clamp(320, 1080)
                : 1080;

            return Stack(
              fit: StackFit.expand,
              children: [
                if (photoBytes != null)
                  Image.memory(
                    photoBytes!,
                    cacheWidth: decodeWidth,
                    fit: BoxFit.cover,
                  )
                else if (imageUrl != null && imageUrl!.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: imageUrl!,
                    memCacheWidth: decodeWidth,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => RepaintBoundary(
                      child: CustomPaint(
                        painter: _ScenicWalkPainter(
                          theme: photoTheme,
                          colors: colors,
                        ),
                      ),
                    ),
                    errorWidget: (_, _, _) => RepaintBoundary(
                      child: CustomPaint(
                        painter: _ScenicWalkPainter(
                          theme: photoTheme,
                          colors: colors,
                        ),
                      ),
                    ),
                  )
                else
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _ScenicWalkPainter(
                        theme: photoTheme,
                        colors: colors,
                      ),
                    ),
                  ),
                if (locationLabel != null && locationLabel!.isNotEmpty)
                  Positioned(
                    left: AppSpacing.sm,
                    bottom: AppSpacing.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.darkBackground.withValues(alpha: 0.68),
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.place_rounded,
                            size: 14,
                            color: colors.onBrand,
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Text(
                            locationLabel!,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.onBrand,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );

    if (heroTag == null) return media;

    return Hero(
      tag: heroTag!,
      child: Material(type: MaterialType.transparency, child: media),
    );
  }
}

class _ScenicWalkPainter extends CustomPainter {
  const _ScenicWalkPainter({
    required this.theme,
    required this.colors,
  });

  final PostPhotoTheme theme;
  final AppColorsExtension colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final (top, bottom, sunColor, hillBack, hillFront) = _palette();

    // Sky gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [top, bottom],
      ).createShader(rect);
    canvas.drawRect(rect, skyPaint);

    // Sun / moon glow
    final sunCenter = Offset(size.width * 0.76, size.height * 0.28);
    canvas.drawCircle(
      sunCenter,
      size.height * 0.22,
      Paint()..color = sunColor.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      sunCenter,
      size.height * 0.12,
      Paint()..color = sunColor,
    );

    // Distant ridge
    final backPath = Path()
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.44,
        size.width * 0.56,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.8,
        size.height * 0.76,
        size.width,
        size.height * 0.54,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(backPath, Paint()..color = hillBack);

    // Foreground meadow / path
    final frontPath = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.36,
        size.height * 0.62,
        size.width * 0.72,
        size.height * 0.76,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.82,
        size.width,
        size.height * 0.72,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(frontPath, Paint()..color = hillFront);

    // Winding trail highlight
    final trail = Path()
      ..moveTo(size.width * 0.46, size.height)
      ..quadraticBezierTo(
        size.width * 0.56,
        size.height * 0.83,
        size.width * 0.42,
        size.height * 0.74,
      )
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.69,
        size.width * 0.44,
        size.height * 0.63,
      );
    canvas.drawPath(
      trail,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
  }

  (Color, Color, Color, Color, Color) _palette() {
    switch (theme) {
      case PostPhotoTheme.sunrisePark:
        return (
          const Color(0xFFFFB74D),
          const Color(0xFFFFE082),
          const Color(0xFFFFF8E1),
          const Color(0xFF66BB6A),
          colors.primary,
        );
      case PostPhotoTheme.coastalTrail:
        return (
          const Color(0xFF1CB0F6),
          const Color(0xFF81D4FA),
          const Color(0xFFFFF59D),
          const Color(0xFF29B6F6),
          const Color(0xFF26A69A),
        );
      case PostPhotoTheme.cityBridge:
        return (
          const Color(0xFF3949AB),
          const Color(0xFF5C6BC0),
          const Color(0xFFFFCA28),
          const Color(0xFF283593),
          const Color(0xFF1A237E),
        );
      case PostPhotoTheme.forestPath:
        return (
          const Color(0xFF4DB6AC),
          const Color(0xFFB2DFDB),
          const Color(0xFFE0F2F1),
          const Color(0xFF2E7D32),
          const Color(0xFF1B5E20),
        );
      case PostPhotoTheme.goldenHour:
        return (
          colors.streakOrange,
          const Color(0xFFFFCC80),
          const Color(0xFFFFF3E0),
          const Color(0xFF8D6E63),
          const Color(0xFF5D4037),
        );
      case PostPhotoTheme.mountainRidge:
        return (
          const Color(0xFF29B6F6),
          const Color(0xFFB3E5FC),
          const Color(0xFFFFFFFF),
          const Color(0xFF546E7A),
          const Color(0xFF37474F),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ScenicWalkPainter oldDelegate) {
    return oldDelegate.theme != theme;
  }
}
