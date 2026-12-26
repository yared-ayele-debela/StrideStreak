import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';

String _hex(Color color) {
  final rgb = color.toARGB32() & 0x00FFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

/// Reusable vector flame emblem built from design system colors.
class FlameVector extends StatelessWidget {
  const FlameVector({
    super.key,
    this.size = 120,
    this.outerColor,
    this.innerColor,
  });

  final double size;
  final Color? outerColor;
  final Color? innerColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final outer = _hex(outerColor ?? colors.streakOrange);
    final inner = _hex(innerColor ?? colors.gold);
    final highlight = _hex(colors.onBrand);

    final svg =
        '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
  <path d="M62 10C62 10 89 34 89 65C89 87 75 104 59 104C41 104 28 89 28 69C28 53 38 41 44 35C44 45 48 50 52 50C51 35 55 20 62 10Z" fill="$outer"/>
  <path d="M61 44C61 44 76 58 76 74C76 87 68 96 59 96C49 96 42 88 42 76C42 66 49 58 53 54C53 60 55 63 58 63C57 55 58 49 61 44Z" fill="$inner"/>
  <ellipse cx="56" cy="80" rx="6" ry="8" fill="$highlight" fill-opacity="0.45"/>
</svg>
''';

    return SvgPicture.string(svg, width: size, height: size);
  }
}

/// Onboarding Page 1 illustration: large animated streak flame with spark dots.
class StreakFlameIllustration extends StatelessWidget {
  const StreakFlameIllustration({super.key, this.size = 220});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.86,
            height: size * 0.86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.streakOrange.withValues(alpha: 0.14),
            ),
          ),
          Container(
            width: size * 0.66,
            height: size * 0.66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.gold.withValues(alpha: 0.18),
            ),
          ),
          LottieOrPlaceholder(
            // Drop your Lottie JSON at assets/lottie/streak_flame.json to replace this placeholder.
            assetPath: null,
            width: size * 0.72,
            height: size * 0.72,
            placeholder: FlameVector(size: size * 0.64)
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.95, 0.95),
                  end: const Offset(1.04, 1.06),
                  duration: 950.ms,
                  curve: Curves.easeInOut,
                ),
          ),
          Positioned(
            top: size * 0.12,
            right: size * 0.14,
            child: _BadgePill(
              icon: Icons.bolt_rounded,
              label: '7 DAYS',
              background: colors.primary,
              foreground: colors.onBrand,
            ),
          ),
          Positioned(
            bottom: size * 0.1,
            left: size * 0.1,
            child: _BadgePill(
              icon: Icons.directions_walk_rounded,
              label: '8,500',
              background: colors.skyBlue,
              foreground: colors.onBrand,
            ),
          ),
        ],
      ),
    );
  }
}

/// Onboarding Page 2 illustration: 3-step league podium and tier badges.
class LeaguesPodiumIllustration extends StatelessWidget {
  const LeaguesPodiumIllustration({super.key, this.size = 220});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.86,
            height: size * 0.86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.gold.withValues(alpha: 0.14),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TierShield(color: colors.bronze, icon: Icons.shield_rounded),
                  const SizedBox(width: AppSpacing.xs),
                  _TierShield(
                    color: colors.gold,
                    icon: Icons.emoji_events_rounded,
                    isLarge: true,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _TierShield(
                    color: colors.skyBlue,
                    icon: Icons.diamond_rounded,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _PodiumBlock(
                    rank: '2',
                    height: size * 0.24,
                    width: size * 0.22,
                    color: colors.silver,
                    textColor: colors.onBrand,
                    textTheme: textTheme,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _PodiumBlock(
                    rank: '1',
                    height: size * 0.34,
                    width: size * 0.25,
                    color: colors.gold,
                    textColor: colors.onBrand,
                    textTheme: textTheme,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _PodiumBlock(
                    rank: '3',
                    height: size * 0.19,
                    width: size * 0.22,
                    color: colors.bronze,
                    textColor: colors.onBrand,
                    textTheme: textTheme,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Onboarding Page 3 illustration: friends walking together with reaction bubbles.
class FriendsCheerIllustration extends StatelessWidget {
  const FriendsCheerIllustration({super.key, this.size = 220});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.86,
            height: size * 0.86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.skyBlue.withValues(alpha: 0.14),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _FriendAvatar(
                size: size * 0.27,
                background: colors.skyBlue,
                initial: 'M',
                borderColor: colors.background,
              ),
              Transform.translate(
                offset: const Offset(0, -14),
                child: _FriendAvatar(
                  size: size * 0.33,
                  background: colors.primary,
                  initial: 'Y',
                  borderColor: colors.background,
                ),
              ),
              _FriendAvatar(
                size: size * 0.27,
                background: colors.streakOrange,
                initial: 'L',
                borderColor: colors.background,
              ),
            ],
          ),
          Positioned(
            top: size * 0.12,
            left: size * 0.12,
            child: _ReactionBubble(
              emoji: '🔥',
              background: colors.surface,
              borderColor: colors.border,
            ),
          ),
          Positioned(
            top: size * 0.14,
            right: size * 0.1,
            child: _ReactionBubble(
              emoji: '👏',
              background: colors.surface,
              borderColor: colors.border,
            ),
          ),
          Positioned(
            bottom: size * 0.12,
            child: _BadgePill(
              icon: Icons.favorite_rounded,
              label: 'Way to go!',
              background: colors.error,
              foreground: colors.onBrand,
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.fullBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierShield extends StatelessWidget {
  const _TierShield({
    required this.color,
    required this.icon,
    this.isLarge = false,
  });

  final Color color;
  final IconData icon;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final dim = isLarge ? 52.0 : 40.0;
    return Container(
      width: dim,
      height: dim,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: context.appColors.background,
          width: 3,
        ),
      ),
      child: Icon(
        icon,
        color: context.appColors.onBrand,
        size: isLarge ? 28 : 20,
      ),
    );
  }
}

class _PodiumBlock extends StatelessWidget {
  const _PodiumBlock({
    required this.rank,
    required this.height,
    required this.width,
    required this.color,
    required this.textColor,
    required this.textTheme,
  });

  final String rank;
  final double height;
  final double width;
  final Color color;
  final Color textColor;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.input),
          bottom: Radius.circular(AppSpacing.xs),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        rank,
        style: textTheme.headlineSmall?.copyWith(color: textColor),
      ),
    );
  }
}

class _FriendAvatar extends StatelessWidget {
  const _FriendAvatar({
    required this.size,
    required this.background,
    required this.initial,
    required this.borderColor,
  });

  final double size;
  final Color background;
  final String initial;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 4),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: context.appColors.onBrand,
        ),
      ),
    );
  }
}

class _ReactionBubble extends StatelessWidget {
  const _ReactionBubble({
    required this.emoji,
    required this.background,
    required this.borderColor,
  });

  final String emoji;
  final Color background;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: const TextStyle(fontSize: 20)),
    );
  }
}
