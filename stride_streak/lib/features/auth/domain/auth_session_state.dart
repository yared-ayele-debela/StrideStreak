import 'package:freezed_annotation/freezed_annotation.dart';

import 'user.dart';

part 'auth_session_state.freezed.dart';

/// Top-level authentication session state managed by `AuthController`.
@freezed
sealed class AuthSessionState with _$AuthSessionState {
  const AuthSessionState._();

  /// Checking stored token / calling `GET /me` during app startup.
  const factory AuthSessionState.loading() = AuthSessionLoading;

  /// No valid session; protected routes redirect to sign-in.
  const factory AuthSessionState.unauthenticated() = AuthSessionUnauthenticated;

  /// Signed in and onboarding is complete.
  const factory AuthSessionState.authenticated(
    User user, {
    @Default(false) bool isOffline,
  }) = AuthSessionAuthenticated;

  /// Signed in, but the user still needs to finish profile setup / onboarding.
  const factory AuthSessionState.onboardingIncomplete(
    User user, {
    @Default(false) bool isOffline,
  }) = AuthSessionOnboardingIncomplete;

  User? get user => switch (this) {
    AuthSessionAuthenticated(user: final u) => u,
    AuthSessionOnboardingIncomplete(user: final u) => u,
    _ => null,
  };

  bool get isLoading => this is AuthSessionLoading;
  bool get isUnauthenticated => this is AuthSessionUnauthenticated;
  bool get isAuthenticated => this is AuthSessionAuthenticated;
  bool get isOnboardingIncomplete => this is AuthSessionOnboardingIncomplete;

  bool get isOffline => switch (this) {
    AuthSessionAuthenticated(isOffline: final offline) => offline,
    AuthSessionOnboardingIncomplete(isOffline: final offline) => offline,
    _ => false,
  };
}
