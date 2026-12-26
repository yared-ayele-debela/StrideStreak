import 'package:flutter/widgets.dart';

/// Spacing scale: 4, 8, 12, 16, 24, 32.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: md,
  );
}

/// Corner radii: 16 cards, 12 inputs, fully rounded buttons and avatars.
abstract final class AppRadius {
  static const double input = 12;
  static const double card = 16;
  static const double full = 999;

  static const BorderRadius inputBorderRadius = BorderRadius.all(
    Radius.circular(input),
  );
  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius fullBorderRadius = BorderRadius.all(
    Radius.circular(full),
  );
}

/// Reusable semantic component dimensions so screens never hardcode raw sizes.
abstract final class AppSizes {
  static const double borderWidth = 1.5;
  static const double borderWidthThick = 2.0;

  static const double minTapTarget = 48;
  static const double maxContentWidth = 520;

  static const double iconXs = 16;
  static const double iconSm = 20;
  static const double iconMd = 24;
  static const double iconLg = 32;
  static const double iconXl = 44;

  static const double avatarSm = 44;
  static const double avatarMd = 56;
  static const double avatarLg = 64;

  static const double calendarDayCell = 38;
  static const double statusDot = 10;
  static const double progressRing = 216;
  static const double progressRingStroke = 18;
  static const double flameHeader = 26;
  static const double flameHero = 128;
  static const double flameCelebration = 148;
  static const double friendsRowHeight = 108;
  static const double bottomNavHeight = 72;
}
