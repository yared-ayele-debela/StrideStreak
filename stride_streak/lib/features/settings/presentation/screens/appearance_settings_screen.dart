import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme.dart';

/// Appearance settings with Light / Dark / System choices that update the live
/// app theme and persist via [SharedPreferences] inside [ThemeModeNotifier].
class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final currentMode = ref.watch(themeModeProvider);

    void selectMode(ThemeMode mode) {
      HapticFeedback.selectionClick();
      ref.read(themeModeProvider.notifier).setThemeMode(mode);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Choose how StrideStreak looks on this device. Your preference is saved automatically.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ThemeOptionCard(
                    title: 'Light',
                    subtitle: 'Crisp white canvas with vibrant Stride Green',
                    icon: Icons.light_mode_rounded,
                    accent: colors.streakOrange,
                    previewBg: AppColors.lightBackground,
                    previewSurface: AppColors.lightSurface,
                    previewBorder: AppColors.lightBorder,
                    selected: currentMode == ThemeMode.light,
                    onTap: () => selectMode(ThemeMode.light),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ThemeOptionCard(
                    title: 'Dark',
                    subtitle: 'Deep slate night theme that is easy on the eyes',
                    icon: Icons.dark_mode_rounded,
                    accent: colors.skyBlue,
                    previewBg: AppColors.darkBackground,
                    previewSurface: AppColors.darkSurface,
                    previewBorder: AppColors.darkBorder,
                    selected: currentMode == ThemeMode.dark,
                    onTap: () => selectMode(ThemeMode.dark),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ThemeOptionCard(
                    title: 'System',
                    subtitle: 'Automatically matches your device appearance',
                    icon: Icons.brightness_auto_rounded,
                    accent: colors.primary,
                    previewBg: AppColors.lightBackground,
                    previewSurface: AppColors.darkSurface,
                    previewBorder: colors.border,
                    splitPreview: true,
                    selected: currentMode == ThemeMode.system,
                    onTap: () => selectMode(ThemeMode.system),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.previewBg,
    required this.previewSurface,
    required this.previewBorder,
    required this.selected,
    required this.onTap,
    this.splitPreview = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color previewBg;
  final Color previewSurface;
  final Color previewBorder;
  final bool selected;
  final bool splitPreview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardBorderRadius,
        side: BorderSide(
          color: selected ? colors.primary : colors.border,
          width: selected ? 2.5 : AppSizes.borderWidthThick,
        ),
      ),
      child: InkWell(
        borderRadius: AppRadius.cardBorderRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              // Mini theme swatch preview
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: previewBg,
                  borderRadius: AppRadius.inputBorderRadius,
                  border: Border.all(color: previewBorder, width: 1.8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.input - 2),
                  child: splitPreview
                      ? Row(
                          children: [
                            Expanded(
                              child: Container(
                                color: AppColors.lightBackground,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.light_mode_rounded,
                                  size: 16,
                                  color: colors.streakOrange,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                color: AppColors.darkBackground,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.dark_mode_rounded,
                                  size: 16,
                                  color: colors.skyBlue,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Container(
                          color: previewSurface,
                          alignment: Alignment.center,
                          child: Icon(icon, size: 22, color: accent),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? colors.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? colors.primary : colors.borderLip,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: colors.onBrand,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
