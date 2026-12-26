import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Nunito typography scale: headings ExtraBold 28 / 24 / 20, body 16, caption 13.
abstract final class AppTypography {
  static TextTheme textTheme(AppColorsExtension colors) {
    final base = GoogleFonts.nunitoTextTheme();
    return base.copyWith(
      headlineLarge: GoogleFonts.nunito(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.3,
        color: colors.textPrimary,
      ),
      headlineMedium: GoogleFonts.nunito(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.25,
        letterSpacing: -0.2,
        color: colors.textPrimary,
      ),
      headlineSmall: GoogleFonts.nunito(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        height: 1.3,
        color: colors.textPrimary,
      ),
      titleMedium: GoogleFonts.nunito(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: colors.textPrimary,
      ),
      bodyLarge: GoogleFonts.nunito(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.45,
        color: colors.textPrimary,
      ),
      bodyMedium: GoogleFonts.nunito(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: colors.textMuted,
      ),
      bodySmall: GoogleFonts.nunito(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: colors.textMuted,
      ),
      labelLarge: GoogleFonts.nunito(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
        color: colors.onBrand,
      ),
      labelMedium: GoogleFonts.nunito(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: colors.textMuted,
      ),
    );
  }
}
