import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/mock/mock_data.dart';
import '../../../../core/network/result.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../profile_setup/presentation/profile_setup_controller.dart';
import '../providers/settings_controller.dart';

/// Account settings screen with profile summary, mock password update, and
/// entry into the Delete Account warning screen.
class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final (profileUsername, profileAvatarBytes) = ref.watch(
      profileSetupProvider.select((p) => (p.username, p.avatarBytes)),
    );
    final authUser = ref.watch(authControllerProvider).value?.user;
    final settingsEmail = ref.watch(
      settingsControllerProvider.select((s) => s.email),
    );
    final email = (authUser != null && authUser.email.isNotEmpty)
        ? authUser.email
        : settingsEmail;

    final username = profileUsername.trim().isEmpty
        ? MockData.defaultUsername
        : profileUsername.trim();
    final handle = '@${username.toLowerCase().replaceAll(' ', '_')}';

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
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
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          AvatarView(
                            size: AppSizes.avatarMd,
                            imageBytes: profileAvatarBytes,
                            imageUrl: authUser?.avatarUrl,
                            username: username,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(username, style: textTheme.headlineSmall),
                                Text(handle, style: textTheme.bodySmall),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.skyBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.edit_outlined,
                            color: colors.skyBlue,
                          ),
                          title: Text(
                            'Edit profile',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: const Text('Name, bio, and avatar photo'),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textMuted,
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            context.push(AppRoutes.editProfile);
                          },
                        ),
                        const Divider(indent: 56),
                        ListTile(
                          leading: Icon(
                            Icons.key_rounded,
                            color: colors.primary,
                          ),
                          title: Text(
                            'Change password',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: const Text('Send a password reset link'),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textMuted,
                          ),
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            final config = ref.read(appConfigProvider);
                            String message =
                                'Password reset email sent to $email';
                            if (!config.useMocks && authUser != null) {
                              final res = await ref
                                  .read(authControllerProvider.notifier)
                                  .forgotPassword(email: email);
                              message = switch (res) {
                                Success(data: final msg) => msg,
                                Failure(error: final err) => err.message,
                              };
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(content: Text(message)));
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'DANGER ZONE',
                    style: textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      color: colors.error,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.cardBorderRadius,
                      side: BorderSide(
                        color: colors.error.withValues(alpha: 0.45),
                        width: AppSizes.borderWidthThick,
                      ),
                    ),
                    child: ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.error.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.delete_forever_rounded,
                          color: colors.error,
                        ),
                      ),
                      title: Text(
                        'Delete account',
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.error,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: const Text(
                        'Permanently remove your account and walk data',
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.error,
                      ),
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        context.push(AppRoutes.settingsDeleteAccount);
                      },
                    ),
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
