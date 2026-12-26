import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/db/user_database_provider.dart';
import '../../../core/network/app_exception.dart';
import '../../../core/network/auth_event_bus.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/network/result.dart';
import '../../../core/storage/session_cleaner.dart';
import '../../../core/storage/token_store.dart';
import '../../../core/sync/background_sync_scheduler.dart';
import '../../profile_setup/presentation/profile_setup_controller.dart';
import '../../steps/data/step_sync_service.dart';
import '../data/auth_repository.dart';
import '../data/avatar_compressor.dart';
import '../data/fcm_device_service.dart';
import '../data/google_sign_in_service.dart';
import '../domain/auth_response.dart';
import '../domain/auth_session_state.dart';
import '../domain/user.dart';

enum AuthMode { signUp, signIn }

/// Top-level authentication & session state machine.
///
/// States:
/// - `AsyncLoading` / [AuthSessionLoading]: checking stored token at startup
/// - [AuthSessionUnauthenticated]: no valid session
/// - [AuthSessionOnboardingIncomplete]: signed in, profile setup still required
/// - [AuthSessionAuthenticated]: signed in and ready for Home (online or offline)
class AuthController extends AsyncNotifier<AuthSessionState> {
  StreamSubscription<AuthSessionEvent>? _authEventSub;

  @override
  Future<AuthSessionState> build() async {
    _listenToAuthEvents();
    return _restoreSession();
  }

  void _listenToAuthEvents() {
    _authEventSub?.cancel();
    final bus = ref.read(authEventBusProvider);
    _authEventSub = bus.stream.listen((event) {
      if (event == AuthSessionEvent.unauthenticated) {
        unawaited(_handleForcedUnauthenticated());
      }
    });
    ref.onDispose(() {
      unawaited(_authEventSub?.cancel());
      _authEventSub = null;
    });
  }

  Future<void> _handleForcedUnauthenticated() async {
    ref.read(stepSyncServiceProvider).cancelForLogout();
    await ref.read(sessionCleanerProvider).clearUserSession();
    ref.read(activeUserIdProvider.notifier).setUserId(null);
    ref.read(profileSetupProvider.notifier).reset();
    if (state.value != const AuthSessionState.unauthenticated()) {
      state = const AsyncData<AuthSessionState>(
        AuthSessionState.unauthenticated(),
      );
    }
  }

  Future<AuthSessionState> _restoreSession() async {
    final tokenStore = ref.read(tokenStoreProvider);
    await tokenStore.hydrate();

    final token = await tokenStore.getToken();
    if (token == null || token.isEmpty) {
      return const AuthSessionState.unauthenticated();
    }

    final cachedUser = _decodeCachedUser(await tokenStore.getLastKnownUser());
    final isConnected = await ref.read(connectivityServiceProvider).isConnected;

    if (!isConnected) {
      if (cachedUser != null) {
        _syncProfileSetup(cachedUser);
        return _stateForUser(cachedUser, isOffline: true);
      }
      return const AuthSessionState.unauthenticated();
    }

    final meResult = await ref.read(authRepositoryProvider).getMe();
    return meResult.when(
      success: (user) async {
        await tokenStore.saveUserSnapshot(
          userId: user.id,
          userJson: user.toJson(),
        );
        ref.read(activeUserIdProvider.notifier).setUserId(user.id);
        _syncProfileSetup(user);
        unawaited(ref.read(fcmDeviceServiceProvider).registerCurrentDevice());
        return _stateForUser(user);
      },
      failure: (error) async {
        if (error is NetworkException && cachedUser != null) {
          _syncProfileSetup(cachedUser);
          return _stateForUser(cachedUser, isOffline: true);
        }
        if (error is UnauthorizedException) {
          await ref.read(sessionCleanerProvider).clearUserSession();
          ref.read(profileSetupProvider.notifier).reset();
          return const AuthSessionState.unauthenticated();
        }
        if (cachedUser != null) {
          _syncProfileSetup(cachedUser);
          return _stateForUser(cachedUser, isOffline: true);
        }
        return const AuthSessionState.unauthenticated();
      },
    );
  }

  /// Registers a new account (`POST /auth/register`).
  Future<Result<User>> register({
    required String email,
    required String password,
    String? name,
    String? timezone,
  }) async {
    final result = await ref.read(authRepositoryProvider).register(
          email: email,
          password: password,
          name: name,
          timezone: timezone,
        );
    return _handleAuthResult(result);
  }

  /// Signs in with email & password (`POST /auth/login`).
  Future<Result<User>> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    final result = await ref.read(authRepositoryProvider).login(
          email: email,
          password: password,
          deviceName: deviceName,
        );
    return _handleAuthResult(result);
  }

  /// Signs in with Google (`POST /auth/google` using the Google `id_token`).
  ///
  /// Returns `null` if the user dismissed the Google Sign-In dialog.
  Future<Result<User>?> loginWithGoogle() async {
    final String? idToken;
    try {
      idToken = await ref.read(googleSignInServiceProvider).obtainIdToken();
    } on AppException catch (e) {
      return Failure<User>(e);
    } catch (e) {
      return Failure<User>(
        UnknownException(
          message: 'Google sign-in failed. Please try again.',
          cause: e,
        ),
      );
    }

    if (idToken == null || idToken.isEmpty) {
      return null;
    }

    final result = await ref
        .read(authRepositoryProvider)
        .loginWithGoogle(idToken: idToken);
    return _handleAuthResult(result);
  }

  /// Completes onboarding (`POST /me/onboarding/complete`) and transitions to
  /// [AuthSessionAuthenticated].
  Future<Result<User>> completeOnboarding({
    required String username,
    required int dailyGoal,
    String? bio,
    String? timezone,
  }) async {
    final result = await ref.read(authRepositoryProvider).completeOnboarding(
          username: username,
          dailyGoal: dailyGoal,
          bio: bio,
          timezone: timezone,
        );
    if (result case Success<User>(data: final user)) {
      await _persistUpdatedUser(user);
    }
    return result;
  }

  /// Updates the current user profile (`PATCH /me`).
  Future<Result<User>> updateProfile({
    String? name,
    String? username,
    String? bio,
    int? dailyGoal,
    String? timezone,
    bool? isPrivate,
  }) async {
    final result = await ref.read(authRepositoryProvider).updateMe(
          name: name,
          username: username,
          bio: bio,
          dailyGoal: dailyGoal,
          timezone: timezone,
          isPrivate: isPrivate,
        );
    if (result case Success<User>(data: final user)) {
      await _persistUpdatedUser(user);
    }
    return result;
  }

  /// Compresses [rawBytes] to max 512px JPEG and uploads via `POST /me/avatar`
  /// reporting progress in `[0.0, 1.0]` to [onProgress].
  Future<Result<User>> uploadAvatar({
    required Uint8List rawBytes,
    String filename = 'avatar.jpg',
    void Function(double progress)? onProgress,
  }) async {
    final compressed = await AvatarCompressor.compress(rawBytes);
    final result = await ref.read(authRepositoryProvider).uploadAvatar(
          bytes: compressed,
          filename: filename,
          onSendProgress: (sent, total) {
            if (onProgress == null) return;
            if (total > 0) {
              onProgress((sent / total).clamp(0.0, 1.0));
            }
          },
        );
    if (result case Success<User>(data: final user)) {
      await _persistUpdatedUser(user);
    }
    return result;
  }

  Future<Result<String>> forgotPassword({required String email}) {
    return ref.read(authRepositoryProvider).forgotPassword(email: email);
  }

  Future<Result<String>> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) {
    return ref.read(authRepositoryProvider).resetPassword(
          token: token,
          email: email,
          password: password,
          passwordConfirmation: passwordConfirmation,
        );
  }

  /// Refreshes the current user from `GET /me`.
  Future<Result<User>> refreshMe() async {
    final result = await ref.read(authRepositoryProvider).getMe();
    if (result case Success<User>(data: final user)) {
      await _persistUpdatedUser(user);
    }
    return result;
  }

  /// Signs out: unregisters FCM device (`DELETE /devices/{token}`), revokes
  /// Sanctum token (`POST /auth/logout`), clears secure storage + Drift caches,
  /// preserves user settings (theme/language), and sets unauthenticated state.
  Future<void> logout() async {
    ref.read(stepSyncServiceProvider).cancelForLogout();
    final tokenStore = ref.read(tokenStoreProvider);
    final fcmService = ref.read(fcmDeviceServiceProvider);
    final authRepo = ref.read(authRepositoryProvider);
    final googleService = ref.read(googleSignInServiceProvider);
    final cleaner = ref.read(sessionCleanerProvider);

    final hasToken = (tokenStore.cachedToken?.isNotEmpty ?? false) ||
        ((await tokenStore.getToken())?.isNotEmpty ?? false);

    if (hasToken) {
      try {
        await fcmService.unregisterCurrentDevice();
      } catch (e) {
        debugPrint('AuthController.logout unregisterDevice ignored: $e');
      }

      try {
        await authRepo.logout();
      } catch (e) {
        debugPrint('AuthController.logout server call ignored: $e');
      }

      try {
        await googleService.signOut();
      } catch (e) {
        debugPrint('AuthController.logout google signOut ignored: $e');
      }

      await cleaner.clearUserSession();
    } else {
      await tokenStore.clearSession();
    }

    ref.read(activeUserIdProvider.notifier).setUserId(null);
    ref.read(profileSetupProvider.notifier).reset();
    state = const AsyncData<AuthSessionState>(
      AuthSessionState.unauthenticated(),
    );
  }

  Future<Result<User>> _handleAuthResult(Result<AuthResponse> result) async {
    switch (result) {
      case Success<AuthResponse>(data: final authResponse):
        await ref.read(tokenStoreProvider).saveSession(
              token: authResponse.token,
              userId: authResponse.user.id,
              userJson: authResponse.user.toJson(),
            );
        _syncProfileSetup(authResponse.user);
        ref.read(activeUserIdProvider.notifier).setUserId(authResponse.user.id);
        state = AsyncData<AuthSessionState>(_stateForUser(authResponse.user));
        final syncService = ref.read(stepSyncServiceProvider)..resetForLogin();
        unawaited(
          syncService.sync(
            reason: StepSyncReason.login,
            profileTimezone: authResponse.user.timezone,
          ),
        );
        unawaited(
          BackgroundSyncScheduler.scheduleForSignedInUser(
            apiBaseUrl: ref.read(appConfigProvider).baseUrl,
          ),
        );
        unawaited(ref.read(fcmDeviceServiceProvider).registerCurrentDevice());
        return Success<User>(authResponse.user);
      case Failure<AuthResponse>(error: final error):
        return Failure<User>(error);
    }
  }

  Future<void> _persistUpdatedUser(User user) async {
    await ref.read(tokenStoreProvider).saveUserSnapshot(
          userId: user.id,
          userJson: user.toJson(),
        );
    _syncProfileSetup(user);
    state = AsyncData<AuthSessionState>(_stateForUser(user));
  }

  void _syncProfileSetup(User user) {
    final notifier = ref.read(profileSetupProvider.notifier);
    if (user.username != null && user.username!.isNotEmpty) {
      notifier.setUsername(user.username!);
    }
    if (user.bio != null) {
      notifier.setBio(user.bio!);
    }
    notifier.setDailyStepGoal(user.effectiveDailyGoal);
  }

  AuthSessionState _stateForUser(User user, {bool isOffline = false}) {
    if (user.isOnboardingComplete) {
      return AuthSessionState.authenticated(user, isOffline: isOffline);
    }
    return AuthSessionState.onboardingIncomplete(user, isOffline: isOffline);
  }

  User? _decodeCachedUser(Map<String, dynamic>? json) {
    if (json == null) return null;
    try {
      return User.fromJson(json);
    } catch (e) {
      debugPrint('Failed to decode cached last-known user: $e');
      return null;
    }
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSessionState>(
      AuthController.new,
    );

/// UI form state for [AuthScreen] (mode toggle, loading indicators, server
/// banner error, and per-field server validation messages).
@immutable
class AuthFormState {
  const AuthFormState({
    this.mode = AuthMode.signUp,
    this.isEmailLoading = false,
    this.isGoogleLoading = false,
    this.errorMessage,
    this.fieldErrors = const <String, String>{},
  });

  final AuthMode mode;
  final bool isEmailLoading;
  final bool isGoogleLoading;
  final String? errorMessage;
  final Map<String, String> fieldErrors;

  bool get isBusy => isEmailLoading || isGoogleLoading;

  String? fieldError(String field) => fieldErrors[field];

  AuthFormState copyWith({
    AuthMode? mode,
    bool? isEmailLoading,
    bool? isGoogleLoading,
    String? errorMessage,
    bool clearError = false,
    Map<String, String>? fieldErrors,
  }) {
    return AuthFormState(
      mode: mode ?? this.mode,
      isEmailLoading: isEmailLoading ?? this.isEmailLoading,
      isGoogleLoading: isGoogleLoading ?? this.isGoogleLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      fieldErrors: clearError
          ? const <String, String>{}
          : (fieldErrors ?? this.fieldErrors),
    );
  }
}

class AuthFormController extends Notifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  void toggleMode() {
    final nextMode = state.mode == AuthMode.signUp
        ? AuthMode.signIn
        : AuthMode.signUp;
    state = state.copyWith(mode: nextMode, clearError: true);
  }

  void clearError() {
    if (state.errorMessage != null || state.fieldErrors.isNotEmpty) {
      state = state.copyWith(clearError: true);
    }
  }

  void clearFieldError(String field) {
    if (!state.fieldErrors.containsKey(field) && state.errorMessage == null) {
      return;
    }
    final nextFields = Map<String, String>.from(state.fieldErrors)
      ..remove(field);
    state = state.copyWith(
      errorMessage: null,
      fieldErrors: nextFields,
    );
  }

  Future<bool> submitEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    state = state.copyWith(isEmailLoading: true, clearError: true);
    final authNotifier = ref.read(authControllerProvider.notifier);

    final result = state.mode == AuthMode.signUp
        ? await authNotifier.register(
            email: email,
            password: password,
            name: name,
          )
        : await authNotifier.login(email: email, password: password);

    return _applySubmitResult(result, isGoogle: false);
  }

  Future<bool> continueWithGoogle() async {
    state = state.copyWith(isGoogleLoading: true, clearError: true);
    final result =
        await ref.read(authControllerProvider.notifier).loginWithGoogle();
    if (result == null) {
      // User cancelled Google Sign-In sheet — silently stop loading.
      state = state.copyWith(isGoogleLoading: false);
      return false;
    }
    return _applySubmitResult(result, isGoogle: true);
  }

  bool _applySubmitResult(Result<User> result, {required bool isGoogle}) {
    switch (result) {
      case Success<User>():
        state = state.copyWith(
          isEmailLoading: isGoogle ? state.isEmailLoading : false,
          isGoogleLoading: isGoogle ? false : state.isGoogleLoading,
          clearError: true,
        );
        return true;
      case Failure<User>(error: final error):
        if (error is ValidationException) {
          final fields = error.firstFieldErrors;
          final hasDisplayedFieldError = fields.containsKey('email') ||
              fields.containsKey('password') ||
              fields.containsKey('username');
          state = state.copyWith(
            isEmailLoading: isGoogle ? state.isEmailLoading : false,
            isGoogleLoading: isGoogle ? false : state.isGoogleLoading,
            fieldErrors: fields,
            errorMessage: hasDisplayedFieldError ? null : error.message,
          );
        } else {
          state = state.copyWith(
            isEmailLoading: isGoogle ? state.isEmailLoading : false,
            isGoogleLoading: isGoogle ? false : state.isGoogleLoading,
            fieldErrors: const <String, String>{},
            errorMessage: error.message,
          );
        }
        return false;
    }
  }
}

final authFormControllerProvider =
    NotifierProvider<AuthFormController, AuthFormState>(
      AuthFormController.new,
    );
