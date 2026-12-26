import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../providers/settings_controller.dart';

/// Main Settings screen listing Account, Notifications, Privacy, Appearance,
/// Blocked users, Help, About, and Log out with confirmation dialog.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  Future<void> _showLogoutDialog(BuildContext context, WidgetRef ref) async {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.background,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.cardBorderRadius,
            side: BorderSide(
              color: colors.border,
              width: AppSizes.borderWidthThick,
            ),
          ),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.error.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout_rounded,
                  color: colors.error,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Log out?', style: textTheme.headlineSmall),
              ),
            ],
          ),
          content: Text(
            'Your streak and walk history will stay safely synced to your account. You can sign back in anytime.',
            style: textTheme.bodyMedium,
          ),
          actionsPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Cancel',
                    uppercase: false,
                    height: 46,
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: PrimaryButton(
                    label: 'Log out',
                    height: 46,
                    backgroundColor: colors.error,
                    lipColor: colors.errorLip,
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    await ref.read(authControllerProvider.notifier).logout();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Signed out of StrideStreak.'),
          duration: Duration(seconds: 2),
        ),
      );
    context.go(AppRoutes.auth);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsControllerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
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
                  _SectionLabel(label: 'PREFERENCES', textTheme: textTheme),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: Column(
                      children: [
                        _SettingsRow(
                          icon: Icons.person_outline_rounded,
                          accent: colors.primary,
                          title: 'Account',
                          subtitle: settings.email,
                          onTap: () => context.push(AppRoutes.settingsAccount),
                        ),
                        const Divider(indent: 64),
                        _SettingsRow(
                          icon: Icons.notifications_outlined,
                          accent: colors.streakOrange,
                          title: 'Notifications',
                          subtitle: settings.notifications.streakReminders
                              ? 'Daily reminder at ${settings.notifications.formattedReminderTime}'
                              : 'Reminders paused',
                          onTap: () =>
                              context.push(AppRoutes.settingsNotifications),
                        ),
                        const Divider(indent: 64),
                        _SettingsRow(
                          icon: Icons.lock_outline_rounded,
                          accent: colors.skyBlue,
                          title: 'Privacy',
                          subtitle: settings.isPrivateAccount
                              ? 'Private account'
                              : 'Public account',
                          onTap: () => context.push(AppRoutes.settingsPrivacy),
                        ),
                        const Divider(indent: 64),
                        _SettingsRow(
                          icon: Icons.palette_outlined,
                          accent: colors.goldLip,
                          title: 'Appearance',
                          subtitle: _themeLabel(themeMode),
                          onTap: () =>
                              context.push(AppRoutes.settingsAppearance),
                        ),
                        const Divider(indent: 64),
                        _SettingsRow(
                          icon: Icons.block_rounded,
                          accent: colors.error,
                          title: 'Blocked users',
                          subtitle: settings.blockedUsers.isEmpty
                              ? 'None'
                              : '${settings.blockedUsers.length} blocked',
                          onTap: () => context.push(AppRoutes.settingsBlocked),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 260.ms).slideY(
                    begin: 0.05,
                    end: 0,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _SectionLabel(label: 'SUPPORT', textTheme: textTheme),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: Column(
                      children: [
                        _SettingsRow(
                          icon: Icons.help_outline_rounded,
                          accent: colors.skyBlue,
                          title: 'Help',
                          subtitle: 'FAQs and support',
                          onTap: () => context.push(AppRoutes.settingsHelp),
                        ),
                        const Divider(indent: 64),
                        _SettingsRow(
                          icon: Icons.info_outline_rounded,
                          accent: colors.primary,
                          title: 'About',
                          subtitle: 'Version ${settings.appVersion}',
                          onTap: () => context.push(AppRoutes.settingsAbout),
                        ),
                      ],
                    ),
                  ).animate(delay: 70.ms).fadeIn(duration: 260.ms).slideY(
                    begin: 0.05,
                    end: 0,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: _SettingsRow(
                      icon: Icons.logout_rounded,
                      accent: colors.error,
                      title: 'Log out',
                      titleColor: colors.error,
                      showChevron: false,
                      onTap: () => _showLogoutDialog(context, ref),
                    ),
                  ).animate(delay: 130.ms).fadeIn(duration: 260.ms).slideY(
                    begin: 0.05,
                    end: 0,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.textTheme});

  final String label;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xxs),
      child: Text(
        label,
        style: textTheme.labelMedium?.copyWith(
          fontSize: 12,
          color: context.appColors.textMuted,
          letterSpacing: 0.9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.accent,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.titleColor,
    this.showChevron = true,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: AppRadius.cardBorderRadius,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: titleColor ?? colors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                color: colors.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}
