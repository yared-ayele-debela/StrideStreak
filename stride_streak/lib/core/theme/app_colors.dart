import 'package:flutter/material.dart';

/// Raw color tokens for StrideStreak. Screens should consume semantic colors
/// via [AppColorsExtension] (`context.appColors`) rather than hardcoding hexes.
abstract final class AppColors {
  // Brand & accents
  static const Color primaryGreen = Color(0xFF58CC02);
  static const Color primaryGreenDark = Color(0xFF46A302);
  static const Color streakOrange = Color(0xFFFF9600);
  static const Color streakOrangeDark = Color(0xFFCC7800);
  static const Color skyBlue = Color(0xFF1CB0F6);
  static const Color skyBlueDark = Color(0xFF148CC4);
  static const Color errorRed = Color(0xFFFF4B4B);
  static const Color errorRedDark = Color(0xFFCC3B3B);
  static const Color gold = Color(0xFFFFC800);
  static const Color goldDark = Color(0xFFCCA000);
  static const Color silver = Color(0xFFC0C9D2);
  static const Color bronze = Color(0xFFD98A4E);

  // Light neutrals
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF7F7F7);
  static const Color lightText = Color(0xFF3C3C3C);
  static const Color lightMuted = Color(0xFF777777);
  static const Color lightBorder = Color(0xFFE5E5E5);
  static const Color lightBorderDark = Color(0xFFCCCCCC);
  static const Color lightDisabledBg = Color(0xFFE5E5E5);
  static const Color lightDisabledText = Color(0xFFAFAFAF);

  // Dark neutrals
  static const Color darkBackground = Color(0xFF131F24);
  static const Color darkSurface = Color(0xFF1F2C33);
  static const Color darkText = Color(0xFFF1F5F9);
  static const Color darkMuted = Color(0xFF9FB1BC);
  static const Color darkBorder = Color(0xFF2F434D);
  static const Color darkBorderDark = Color(0xFF19262D);
  static const Color darkDisabledBg = Color(0xFF2B3B44);
  static const Color darkDisabledText = Color(0xFF6B7F8A);

  static const Color white = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);
}

@immutable
class AppColorsExtension extends ThemeExtension<AppColorsExtension> {
  const AppColorsExtension({
    required this.primary,
    required this.primaryLip,
    required this.streakOrange,
    required this.streakOrangeLip,
    required this.skyBlue,
    required this.skyBlueLip,
    required this.error,
    required this.errorLip,
    required this.gold,
    required this.goldLip,
    required this.silver,
    required this.bronze,
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.border,
    required this.borderLip,
    required this.disabledBackground,
    required this.disabledForeground,
    required this.onBrand,
  });

  final Color primary;
  final Color primaryLip;
  final Color streakOrange;
  final Color streakOrangeLip;
  final Color skyBlue;
  final Color skyBlueLip;
  final Color error;
  final Color errorLip;
  final Color gold;
  final Color goldLip;
  final Color silver;
  final Color bronze;
  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final Color border;
  final Color borderLip;
  final Color disabledBackground;
  final Color disabledForeground;
  final Color onBrand;

  static const light = AppColorsExtension(
    primary: AppColors.primaryGreen,
    primaryLip: AppColors.primaryGreenDark,
    streakOrange: AppColors.streakOrange,
    streakOrangeLip: AppColors.streakOrangeDark,
    skyBlue: AppColors.skyBlue,
    skyBlueLip: AppColors.skyBlueDark,
    error: AppColors.errorRed,
    errorLip: AppColors.errorRedDark,
    gold: AppColors.gold,
    goldLip: AppColors.goldDark,
    silver: AppColors.silver,
    bronze: AppColors.bronze,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    textPrimary: AppColors.lightText,
    textMuted: AppColors.lightMuted,
    border: AppColors.lightBorder,
    borderLip: AppColors.lightBorderDark,
    disabledBackground: AppColors.lightDisabledBg,
    disabledForeground: AppColors.lightDisabledText,
    onBrand: AppColors.white,
  );

  static const dark = AppColorsExtension(
    primary: AppColors.primaryGreen,
    primaryLip: AppColors.primaryGreenDark,
    streakOrange: AppColors.streakOrange,
    streakOrangeLip: AppColors.streakOrangeDark,
    skyBlue: AppColors.skyBlue,
    skyBlueLip: AppColors.skyBlueDark,
    error: AppColors.errorRed,
    errorLip: AppColors.errorRedDark,
    gold: AppColors.gold,
    goldLip: AppColors.goldDark,
    silver: AppColors.silver,
    bronze: AppColors.bronze,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    textPrimary: AppColors.darkText,
    textMuted: AppColors.darkMuted,
    border: AppColors.darkBorder,
    borderLip: AppColors.darkBorderDark,
    disabledBackground: AppColors.darkDisabledBg,
    disabledForeground: AppColors.darkDisabledText,
    onBrand: AppColors.white,
  );

  @override
  AppColorsExtension copyWith({
    Color? primary,
    Color? primaryLip,
    Color? streakOrange,
    Color? streakOrangeLip,
    Color? skyBlue,
    Color? skyBlueLip,
    Color? error,
    Color? errorLip,
    Color? gold,
    Color? goldLip,
    Color? silver,
    Color? bronze,
    Color? background,
    Color? surface,
    Color? textPrimary,
    Color? textMuted,
    Color? border,
    Color? borderLip,
    Color? disabledBackground,
    Color? disabledForeground,
    Color? onBrand,
  }) {
    return AppColorsExtension(
      primary: primary ?? this.primary,
      primaryLip: primaryLip ?? this.primaryLip,
      streakOrange: streakOrange ?? this.streakOrange,
      streakOrangeLip: streakOrangeLip ?? this.streakOrangeLip,
      skyBlue: skyBlue ?? this.skyBlue,
      skyBlueLip: skyBlueLip ?? this.skyBlueLip,
      error: error ?? this.error,
      errorLip: errorLip ?? this.errorLip,
      gold: gold ?? this.gold,
      goldLip: goldLip ?? this.goldLip,
      silver: silver ?? this.silver,
      bronze: bronze ?? this.bronze,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      borderLip: borderLip ?? this.borderLip,
      disabledBackground: disabledBackground ?? this.disabledBackground,
      disabledForeground: disabledForeground ?? this.disabledForeground,
      onBrand: onBrand ?? this.onBrand,
    );
  }

  @override
  AppColorsExtension lerp(ThemeExtension<AppColorsExtension>? other, double t) {
    if (other is! AppColorsExtension) return this;
    return AppColorsExtension(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryLip: Color.lerp(primaryLip, other.primaryLip, t)!,
      streakOrange: Color.lerp(streakOrange, other.streakOrange, t)!,
      streakOrangeLip: Color.lerp(streakOrangeLip, other.streakOrangeLip, t)!,
      skyBlue: Color.lerp(skyBlue, other.skyBlue, t)!,
      skyBlueLip: Color.lerp(skyBlueLip, other.skyBlueLip, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorLip: Color.lerp(errorLip, other.errorLip, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldLip: Color.lerp(goldLip, other.goldLip, t)!,
      silver: Color.lerp(silver, other.silver, t)!,
      bronze: Color.lerp(bronze, other.bronze, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderLip: Color.lerp(borderLip, other.borderLip, t)!,
      disabledBackground: Color.lerp(
        disabledBackground,
        other.disabledBackground,
        t,
      )!,
      disabledForeground: Color.lerp(
        disabledForeground,
        other.disabledForeground,
        t,
      )!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColorsExtension get appColors =>
      Theme.of(this).extension<AppColorsExtension>() ??
      AppColorsExtension.light;
}
