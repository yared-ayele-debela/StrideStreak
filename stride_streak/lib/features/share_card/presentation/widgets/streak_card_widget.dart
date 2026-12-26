import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme.dart';
import '../../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../../domain/share_card_models.dart';

/// High-resolution shareable Streak Card rendered in Story (1080x1920 at 3x)
/// or Square (1080x1080 at 3x) formats across three themes with playful shapes
/// and a subtle geometric dot/wave background pattern.
class StreakCardWidget extends StatelessWidget {
  const StreakCardWidget({
    super.key,
    required this.format,
    required this.theme,
    required this.username,
    required this.streakDays,
    required this.weeklySteps,
    this.avatarBytes,
  });

  final ShareCardFormat format;
  final ShareCardTheme theme;
  final String username;
  final int streakDays;
  final int weeklySteps;
  final Uint8List? avatarBytes;

  @override
  Widget build(BuildContext context) {
    final isStory = format == ShareCardFormat.story;
    final palette = _paletteFor(theme);
    final formattedSteps = NumberFormat.decimalPattern().format(weeklySteps);
    final displayHandle = username.trim().isEmpty ? 'strider' : username.trim();
    final initial = displayHandle[0].toUpperCase();

    return SizedBox(
      width: format.logicalWidth,
      height: format.logicalHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.gradientTop, palette.gradientBottom],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _PlayfulCardPatternPainter(
                  accentColor: palette.shapeAccent,
                  dotColor: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: isStory ? 36 : 22,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // User row
                    Row(
                      children: [
                        Container(
                          width: isStory ? 52 : 42,
                          height: isStory ? 52 : 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.6),
                              width: 3,
                            ),
                          ),
                          child: ClipOval(
                            child: avatarBytes != null
                                ? Image.memory(avatarBytes!, fit: BoxFit.cover)
                                : Center(
                                    child: Text(
                                      initial,
                                      style: TextStyle(
                                        color: palette.badgeText,
                                        fontSize: isStory ? 24 : 19,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@$displayHandle',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isStory ? 19 : 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'On a roll',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  fontSize: isStory ? 13 : 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: AppRadius.fullBorderRadius,
                          ),
                          child: Text(
                            format.label.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Big flame emblem
                    Container(
                      width: isStory ? 148 : 94,
                      height: isStory ? 148 : 94,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 2.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: FlameVector(size: isStory ? 110 : 68),
                    ),
                    SizedBox(height: isStory ? 22 : 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$streakDays DAY STREAK',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isStory ? 34 : 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                          height: 1.05,
                        ),
                      ),
                    ),
                    SizedBox(height: isStory ? 18 : 10),
                    // Weekly steps pill
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: isStory ? 14 : 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: AppRadius.cardBorderRadius,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_walk_rounded,
                            color: Colors.white,
                            size: isStory ? 24 : 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '$formattedSteps steps this week',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isStory ? 16 : 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Logo & tagline footer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: isStory ? 36 : 30,
                          height: isStory ? 36 : 30,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.directions_walk_rounded,
                            color: palette.badgeText,
                            size: isStory ? 22 : 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'StrideStreak',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isStory ? 16 : 14,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                            Text(
                              'Every step counts',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: isStory ? 12 : 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _CardPalette _paletteFor(ShareCardTheme theme) {
    switch (theme) {
      case ShareCardTheme.green:
        return const _CardPalette(
          gradientTop: AppColors.primaryGreen,
          gradientBottom: Color(0xFF1F7A1F),
          shapeAccent: Color(0xFF9BFF4B),
          badgeText: AppColors.primaryGreenDark,
        );
      case ShareCardTheme.orange:
        return const _CardPalette(
          gradientTop: AppColors.streakOrange,
          gradientBottom: Color(0xFFD9531E),
          shapeAccent: AppColors.gold,
          badgeText: AppColors.streakOrangeDark,
        );
      case ShareCardTheme.dark:
        return const _CardPalette(
          gradientTop: Color(0xFF1F323B),
          gradientBottom: Color(0xFF0D171C),
          shapeAccent: AppColors.skyBlue,
          badgeText: AppColors.darkBackground,
        );
    }
  }
}

class _CardPalette {
  const _CardPalette({
    required this.gradientTop,
    required this.gradientBottom,
    required this.shapeAccent,
    required this.badgeText,
  });

  final Color gradientTop;
  final Color gradientBottom;
  final Color shapeAccent;
  final Color badgeText;
}

class _PlayfulCardPatternPainter extends CustomPainter {
  const _PlayfulCardPatternPainter({
    required this.accentColor,
    required this.dotColor,
  });

  final Color accentColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Playful soft geometric blobs
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.14),
      size.width * 0.34,
      Paint()..color = accentColor.withValues(alpha: 0.16),
    );
    canvas.drawCircle(
      Offset(size.width * 0.08, size.height * 0.82),
      size.width * 0.28,
      Paint()..color = Colors.white.withValues(alpha: 0.1),
    );

    // Subtle polka dot matrix pattern
    final dotPaint = Paint()..color = dotColor;
    const spacing = 26.0;
    for (double y = 18; y < size.height; y += spacing) {
      for (double x = 18; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.6, dotPaint);
      }
    }

    // Playful diagonal ribbon pill
    canvas.save();
    canvas.translate(size.width * 0.84, size.height * 0.72);
    canvas.rotate(-0.42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-46, -16, 92, 32),
        const Radius.circular(16),
      ),
      Paint()..color = accentColor.withValues(alpha: 0.2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlayfulCardPatternPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor;
  }
}
