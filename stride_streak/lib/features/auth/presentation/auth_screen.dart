import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/router/auth_router_notifier.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../onboarding/presentation/widgets/onboarding_illustrations.dart';
import '../domain/auth_session_state.dart';
import 'auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  String? _emailError;
  String? _passwordError;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _validate() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    String? emailError;
    String? passwordError;

    if (email.isEmpty) {
      emailError = 'Enter your email address';
    } else if (!_emailPattern.hasMatch(email)) {
      emailError = 'Enter a valid email address';
    }

    final isSignUp = ref.read(authFormControllerProvider).mode == AuthMode.signUp;
    final minPasswordLen = isSignUp ? 8 : 6;
    if (password.isEmpty) {
      passwordError = 'Enter your password';
    } else if (password.length < minPasswordLen) {
      passwordError = 'Password must be at least $minPasswordLen characters';
    }

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });

    return emailError == null && passwordError == null;
  }

  Future<void> _submitEmail() async {
    FocusScope.of(context).unfocus();
    if (!_validate()) {
      HapticFeedback.heavyImpact();
      return;
    }

    final ok = await ref
        .read(authFormControllerProvider.notifier)
        .submitEmail(
          email: _emailController.text,
          password: _passwordController.text,
        );

    if (!mounted) return;
    if (ok) {
      _navigateAfterAuth();
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _submitGoogle() async {
    FocusScope.of(context).unfocus();
    final ok = await ref
        .read(authFormControllerProvider.notifier)
        .continueWithGoogle();

    if (ok && mounted) {
      _navigateAfterAuth();
    }
  }

  void _navigateAfterAuth() {
    final session = ref.read(authControllerProvider).value;
    if (session is AuthSessionAuthenticated) {
      final intended =
          ref.read(authRouterNotifierProvider).consumeIntendedLocation();
      context.go(intended ?? AppRoutes.home);
    } else {
      context.go(AppRoutes.profileSetup);
    }
  }

  void _toggleMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _emailError = null;
      _passwordError = null;
    });
    ref.read(authFormControllerProvider.notifier).toggleMode();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final authState = ref.watch(authFormControllerProvider);
    final isSignUp = authState.mode == AuthMode.signUp;
    final emailError = _emailError ?? authState.fieldError('email');
    final passwordError = _passwordError ?? authState.fieldError('password');

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: AppSpacing.screenPadding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - (AppSpacing.md * 2),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const FlameVector(size: 40),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Column(
                            key: ValueKey(authState.mode),
                            children: [
                              Text(
                                isSignUp
                                    ? 'Create your profile'
                                    : 'Welcome back!',
                                textAlign: TextAlign.center,
                                style: textTheme.headlineLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                isSignUp
                                    ? 'Save your streaks and walk with friends.'
                                    : 'Sign in to keep your walking streak alive.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (authState.errorMessage != null) ...[
                          _ErrorBanner(message: authState.errorMessage!)
                              .animate()
                              .fadeIn(duration: 200.ms)
                              .shakeX(hz: 4, amount: 5, duration: 320.ms),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        AppTextField(
                          controller: _emailController,
                          label: 'Email',
                          hint: 'you@example.com',
                          prefixIcon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          enabled: !authState.isBusy,
                          errorText: emailError,
                          onChanged: (_) {
                            if (_emailError != null) {
                              setState(() => _emailError = null);
                            }
                            ref
                                .read(authFormControllerProvider.notifier)
                                .clearFieldError('email');
                          },
                          onSubmitted: (_) => _passwordFocus.requestFocus(),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          controller: _passwordController,
                          focusNode: _passwordFocus,
                          label: 'Password',
                          hint: isSignUp
                              ? 'At least 8 characters'
                              : 'Enter your password',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: true,
                          enableObscureToggle: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: isSignUp
                              ? const [AutofillHints.newPassword]
                              : const [AutofillHints.password],
                          enabled: !authState.isBusy,
                          errorText: passwordError,
                          onChanged: (_) {
                            if (_passwordError != null) {
                              setState(() => _passwordError = null);
                            }
                            ref
                                .read(authFormControllerProvider.notifier)
                                .clearFieldError('password');
                          },
                          onSubmitted: (_) => _submitEmail(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: isSignUp ? 'Create Account' : 'Sign In',
                          isLoading: authState.isEmailLoading,
                          onPressed: authState.isBusy ? null : _submitEmail,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              child: Text(
                                'OR',
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SecondaryButton(
                          label: 'Continue with Google',
                          uppercase: false,
                          isLoading: authState.isGoogleLoading,
                          icon: const _GoogleBadgeIcon(),
                          onPressed: authState.isBusy ? null : _submitGoogle,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                isSignUp
                                    ? 'Already have an account?'
                                    : 'New to StrideStreak?',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: authState.isBusy ? null : _toggleMode,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: colors.skyBlue,
                              ),
                              child: Text(
                                isSignUp ? 'Sign In' : 'Sign Up',
                                style: textTheme.titleMedium?.copyWith(
                                  color: colors.skyBlue,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'By continuing, you agree to StrideStreak\'s Terms of Service and Privacy Policy.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.1),
        borderRadius: AppRadius.inputBorderRadius,
        border: Border.all(color: colors.error, width: 1.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_rounded, color: colors.error, size: 22),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleBadgeIcon extends StatelessWidget {
  const _GoogleBadgeIcon();

  static const String _svg = '''
<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
  <path fill="#4285F4" d="M23.49 12.27c0-.79-.07-1.54-.19-2.27H12v4.51h6.47c-.29 1.48-1.14 2.73-2.4 3.58v3h3.86c2.26-2.09 3.56-5.17 3.56-8.82z"/>
  <path fill="#34A853" d="M12 24c3.24 0 5.95-1.08 7.93-2.91l-3.86-3c-1.08.72-2.45 1.16-4.07 1.16-3.13 0-5.78-2.11-6.73-4.96H1.29v3.09C3.26 21.3 7.31 24 12 24z"/>
  <path fill="#FBBC05" d="M5.27 14.29c-.25-.72-.38-1.49-.38-2.29s.14-1.57.38-2.29V6.62H1.29C.47 8.24 0 10.06 0 12s.47 3.76 1.29 5.38l3.98-3.09z"/>
  <path fill="#EA4335" d="M12 4.75c1.77 0 3.35.61 4.6 1.8l3.42-3.42C17.95 1.19 15.24 0 12 0 7.31 0 3.26 2.7 1.29 6.62l3.98 3.09c.95-2.85 3.6-4.96 6.73-4.96z"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_svg, width: 20, height: 20);
  }
}
