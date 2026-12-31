import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/result.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/settings_repository.dart';

/// Warning screen for permanently deleting the user's account, requiring
/// password confirmation and a red confirmation button.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final TextEditingController _passwordController = TextEditingController();
  String? _errorText;
  bool _isDeleting = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final password = _passwordController.text.trim();
    if (password.length < 6) {
      HapticFeedback.heavyImpact();
      setState(() {
        _errorText = 'Enter your password (at least 6 characters) to confirm.';
      });
      return;
    }

    setState(() {
      _errorText = null;
      _isDeleting = true;
    });

    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;

    if (!config.useMocks && user != null) {
      final res = await ref
          .read(settingsRepositoryProvider)
          .deleteAccount(password: password);
      if (!mounted) return;
      switch (res) {
        case Success(data: final message):
          await ref.read(authControllerProvider.notifier).logout();
          if (!mounted) return;
          HapticFeedback.heavyImpact();
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(message),
                duration: const Duration(seconds: 3),
              ),
            );
          context.go(AppRoutes.auth);
          return;
        case Failure(error: final err):
          HapticFeedback.heavyImpact();
          setState(() {
            _isDeleting = false;
            _errorText = err.message;
          });
          return;
      }
    }

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Your account has been permanently deleted.'),
          duration: Duration(seconds: 3),
        ),
      );
    context.go(AppRoutes.auth);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPassword = _passwordController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Delete Account')),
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
                  // Red warning header card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: colors.error.withValues(alpha: 0.1),
                      borderRadius: AppRadius.cardBorderRadius,
                      border: Border.all(
                        color: colors.error.withValues(alpha: 0.5),
                        width: AppSizes.borderWidthThick,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: colors.error.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            color: colors.error,
                            size: AppSizes.iconLg,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'This action cannot be undone',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall?.copyWith(
                            color: colors.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Deleting your StrideStreak account will permanently erase your data and remove you from all active leagues and challenges.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What will be permanently deleted:',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const _WarningBullet(
                            text: 'Your active streak, freezes, and step history',
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          const _WarningBullet(
                            text: 'All recorded walk routes, badges, and feed posts',
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          const _WarningBullet(
                            text: 'Followers, cheers, and league rankings',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _passwordController,
                    label: 'Confirm your password',
                    hint: 'Enter your current password',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: true,
                    enableObscureToggle: true,
                    errorText: _errorText,
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      } else {
                        setState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Permanently delete account',
                    isLoading: _isDeleting,
                    backgroundColor: colors.error,
                    lipColor: colors.errorLip,
                    icon: Icon(
                      Icons.delete_forever_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: hasPassword && !_isDeleting
                        ? _confirmDelete
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SecondaryButton(
                    label: 'Keep my account',
                    uppercase: false,
                    onPressed: _isDeleting ? null : () => context.pop(),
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

class _WarningBullet extends StatelessWidget {
  const _WarningBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Icon(
            Icons.remove_circle_outline_rounded,
            size: 16,
            color: colors.error,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
