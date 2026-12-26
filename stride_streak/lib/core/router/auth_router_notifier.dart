import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/auth_session_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import 'app_routes.dart';

/// Bridges [authControllerProvider] into `GoRouter.refreshListenable` and
/// implements auth-driven route redirects with deep-link preservation.
class AuthRouterNotifier extends ChangeNotifier {
  AuthRouterNotifier(this._ref) {
    _currentState = _ref.read(authControllerProvider);
    _subscription = _ref.listen<AsyncValue<AuthSessionState>>(
      authControllerProvider,
      (previous, next) {
        _currentState = next;
        notifyListeners();
      },
    );
  }

  final Ref _ref;
  late final ProviderSubscription<AsyncValue<AuthSessionState>> _subscription;
  AsyncValue<AuthSessionState> _currentState = const AsyncLoading();

  String? _intendedLocation;

  /// The protected deep-link location saved before redirecting to sign-in.
  String? get intendedLocation => _intendedLocation;

  /// Returns and clears the saved deep-link destination, if any.
  String? consumeIntendedLocation() {
    final location = _intendedLocation;
    _intendedLocation = null;
    return location;
  }

  /// Stores [location] if it points to a protected app destination.
  void captureIntendedLocation(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    if (!_isPublicAuthPath(path) && !_isOnboardingFlowPath(path)) {
      _intendedLocation = location;
    }
  }

  String? redirect(BuildContext context, GoRouterState state) {
    final path = state.matchedLocation;
    final fullLocation = state.uri.toString();

    final isPublic = _isPublicAuthPath(path);
    final isOnboardingFlow = _isOnboardingFlowPath(path);
    final isProtected = !isPublic && !isOnboardingFlow;

    // Startup token check still in progress -> stay on splash & remember deep links.
    if (_currentState.isLoading) {
      if (isProtected) {
        captureIntendedLocation(fullLocation);
      }
      return path == AppRoutes.splash ? null : AppRoutes.splash;
    }

    final session = _currentState.value ?? const AuthSessionState.unauthenticated();

    return switch (session) {
      AuthSessionLoading() => () {
        if (isProtected) captureIntendedLocation(fullLocation);
        return path == AppRoutes.splash ? null : AppRoutes.splash;
      }(),
      AuthSessionUnauthenticated() => () {
        if (path == AppRoutes.auth || path == AppRoutes.onboarding) {
          return null;
        }
        if (path == AppRoutes.splash) {
          // If a deep link was captured during splash, go directly to sign-in.
          return _intendedLocation != null ? AppRoutes.auth : null;
        }
        if (isProtected) {
          captureIntendedLocation(fullLocation);
        }
        return AppRoutes.auth;
      }(),
      AuthSessionOnboardingIncomplete() => () {
        if (isOnboardingFlow) return null;
        if (isProtected) captureIntendedLocation(fullLocation);
        return AppRoutes.profileSetup;
      }(),
      AuthSessionAuthenticated() => () {
        if (isPublic) {
          return consumeIntendedLocation() ?? AppRoutes.home;
        }
        return null;
      }(),
    };
  }

  static bool _isPublicAuthPath(String path) {
    return path == AppRoutes.splash ||
        path == AppRoutes.onboarding ||
        path == AppRoutes.auth;
  }

  static bool _isOnboardingFlowPath(String path) {
    return path == AppRoutes.profileSetup ||
        path == AppRoutes.permissions ||
        path == AppRoutes.success;
  }

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final authRouterNotifierProvider = Provider<AuthRouterNotifier>((ref) {
  final notifier = AuthRouterNotifier(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});
