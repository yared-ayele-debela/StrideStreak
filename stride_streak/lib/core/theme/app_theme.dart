import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Supports Light, Dark, and System theme modes and persists the selection
/// with [SharedPreferences].
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String storageKey = 'stridestreak_theme_mode';

  bool _userChanged = false;
  bool _disposed = false;

  @override
  ThemeMode build() {
    _userChanged = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    loadSavedThemeMode();
    return ThemeMode.system;
  }

  /// Reads the persisted [ThemeMode] from [SharedPreferences] if present.
  Future<void> loadSavedThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || _userChanged || _disposed) return;
      final restored = _decodeThemeMode(raw);
      if (restored != null && state != restored) {
        state = restored;
      }
    } catch (_) {
      // Fall back safely when SharedPreferences is unavailable (e.g. unmocked tests).
    }
  }

  /// Updates the active [ThemeMode] immediately and persists it to disk.
  Future<void> setThemeMode(ThemeMode mode) async {
    _userChanged = true;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, mode.name);
    } catch (_) {
      // Keep the in-memory selection even if storage is unavailable.
    }
  }

  static ThemeMode? _decodeThemeMode(String raw) {
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return null;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colors = isDark ? AppColorsExtension.dark : AppColorsExtension.light;
    final textTheme = AppTypography.textTheme(colors);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onBrand,
      secondary: colors.skyBlue,
      onSecondary: colors.onBrand,
      tertiary: colors.streakOrange,
      onTertiary: colors.onBrand,
      error: colors.error,
      onError: colors.onBrand,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.border,
      outline: colors.border,
      outlineVariant: colors.borderLip,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      textTheme: textTheme,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBorderRadius,
          side: BorderSide(color: colors.border, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1.5,
        space: 1,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.border,
        thumbColor: colors.primary,
        overlayColor: colors.primary.withValues(alpha: 0.16),
        trackHeight: 10,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? colors.surface : colors.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: colors.onBrand),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.cardBorderRadius,
        ),
      ),
    );
  }
}
