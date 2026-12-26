import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/router/auth_router_notifier.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/domain/auth_session_state.dart';
import '../../auth/presentation/auth_controller.dart';

/// Branded green splash screen with animated StrideStreak logo that resolves
/// startup authentication and routes to Onboarding, Profile Setup, or Home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.autoNavigateDelay = const Duration(milliseconds: 1800),
  });

  final Duration autoNavigateDelay;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _navigationTimer;
  bool _delayElapsed = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(widget.autoNavigateDelay, () {
      _delayElapsed = true;
      _tryNavigate(ref.read(authControllerProvider));
    });
  }

  void _tryNavigate(AsyncValue<AuthSessionState> authAsync) {
    if (!mounted || !_delayElapsed || _navigated || authAsync.isLoading) return;
    final session = authAsync.value;
    if (session == null || session is AuthSessionLoading) return;

    _navigated = true;
    final routerNotifier = ref.read(authRouterNotifierProvider);
    switch (session) {
      case AuthSessionAuthenticated():
        context.go(routerNotifier.consumeIntendedLocation() ?? AppRoutes.home);
      case AuthSessionOnboardingIncomplete():
        context.go(AppRoutes.profileSetup);
      case AuthSessionUnauthenticated():
        final hasDeepLink = routerNotifier.intendedLocation != null;
        context.go(hasDeepLink ? AppRoutes.auth : AppRoutes.onboarding);
      case AuthSessionLoading():
        _navigated = false;
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AuthSessionState>>(
      authControllerProvider,
      (_, next) => _tryNavigate(next),
    );
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.primary,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RepaintBoundary(
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      color: colors.onBrand,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: LottieOrPlaceholder(
                      assetPath: null,
                      width: 100,
                      height: 100,
                      placeholder: Image.asset(
                        'assets/images/logo.png',
                        width: 96,
                        height: 96,
                        cacheWidth: 256,
                        fit: BoxFit.contain,
                      )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scale(
                            begin: const Offset(0.95, 0.95),
                            end: const Offset(1.05, 1.06),
                            duration: 750.ms,
                            curve: Curves.easeInOut,
                          )
                          .moveY(
                            begin: 2,
                            end: -4,
                            duration: 750.ms,
                            curve: Curves.easeInOut,
                          ),
                    ),
                  )
                      .animate()
                      .scale(
                        begin: const Offset(0.6, 0.6),
                        end: const Offset(1, 1),
                        duration: 550.ms,
                        curve: Curves.easeOutBack,
                      )
                      .fadeIn(duration: 350.ms),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'StrideStreak',
                  style: textTheme.headlineLarge?.copyWith(
                    fontSize: 34,
                    color: colors.onBrand,
                    letterSpacing: -0.5,
                  ),
                )
                    .animate(delay: 180.ms)
                    .fadeIn(duration: 400.ms)
                    .slideY(begin: 0.25, end: 0, curve: Curves.easeOutCubic),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Every step keeps the flame alive',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.onBrand.withValues(alpha: 0.9),
                  ),
                ).animate(delay: 320.ms).fadeIn(duration: 400.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
