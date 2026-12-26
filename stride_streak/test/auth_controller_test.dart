import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stride_streak/core/cache/app_database.dart';
import 'package:stride_streak/core/cache/swr_cache_service.dart';
import 'package:stride_streak/core/network/app_exception.dart';
import 'package:stride_streak/core/network/auth_event_bus.dart';
import 'package:stride_streak/core/network/connectivity_service.dart';
import 'package:stride_streak/core/network/result.dart';
import 'package:stride_streak/core/router/app_routes.dart';
import 'package:stride_streak/core/router/auth_router_notifier.dart';
import 'package:stride_streak/core/storage/token_store.dart';
import 'package:stride_streak/core/theme/theme.dart';
import 'package:stride_streak/features/auth/data/auth_repository.dart';
import 'package:stride_streak/features/auth/data/fcm_device_service.dart';
import 'package:stride_streak/features/auth/data/google_sign_in_service.dart';
import 'package:stride_streak/features/auth/domain/auth_response.dart';
import 'package:stride_streak/features/auth/domain/auth_session_state.dart';
import 'package:stride_streak/features/auth/domain/user.dart';
import 'package:stride_streak/features/auth/domain/username_check_result.dart';
import 'package:stride_streak/features/auth/presentation/auth_controller.dart';
import 'package:stride_streak/features/auth/presentation/username_check_controller.dart';

class _StubConnectivity implements ConnectivityService {
  _StubConnectivity(this.online);

  bool online;

  @override
  Future<bool> get isConnected async => online;

  @override
  Stream<bool> get onStatusChanged => const Stream<bool>.empty();
}

class _StubGoogleSignIn implements GoogleSignInService {
  String? idToken = 'google_id_token_xyz';
  int signOutCalls = 0;

  @override
  Future<String?> obtainIdToken() async => idToken;

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _SpyFcmService implements FcmDeviceService {
  int registerCalls = 0;
  int unregisterCalls = 0;
  final List<String> callOrder = <String>[];

  @override
  Future<void> registerCurrentDevice() async {
    registerCalls++;
    callOrder.add('register');
  }

  @override
  Future<void> unregisterCurrentDevice() async {
    unregisterCalls++;
    callOrder.add('unregister');
  }

  @override
  Future<void> dispose() async {}
}

class _StubAuthRepository implements AuthRepository {
  Result<User>? getMeResult;
  Result<AuthResponse>? loginResult;
  Result<AuthResponse>? registerResult;
  Result<AuthResponse>? googleResult;
  Result<User>? completeOnboardingResult;
  Result<User>? updateMeResult;
  Result<User>? uploadAvatarResult;
  Future<Result<UsernameCheckResult>> Function(
    String username,
    CancelToken? cancelToken,
  )? onCheckUsername;

  int logoutCalls = 0;
  final List<String> registeredDevices = <String>[];
  final List<String> unregisteredDevices = <String>[];

  @override
  Future<Result<User>> getMe() async =>
      getMeResult ??
      const Failure<User>(UnauthorizedException(message: 'Unauthenticated'));

  @override
  Future<Result<AuthResponse>> login({
    required String email,
    required String password,
    String? deviceName,
  }) async =>
      loginResult!;

  @override
  Future<Result<AuthResponse>> register({
    required String email,
    required String password,
    String? name,
    String? timezone,
  }) async =>
      registerResult!;

  @override
  Future<Result<AuthResponse>> loginWithGoogle({required String idToken}) async =>
      googleResult!;

  @override
  Future<Result<void>> logout() async {
    logoutCalls++;
    return const Success<void>(null);
  }

  @override
  Future<Result<String>> forgotPassword({required String email}) async =>
      const Success<String>('Sent');

  @override
  Future<Result<String>> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async =>
      const Success<String>('Reset');

  @override
  Future<Result<User>> updateMe({
    String? name,
    String? username,
    String? bio,
    int? dailyGoal,
    String? timezone,
    bool? isPrivate,
  }) async =>
      updateMeResult!;

  @override
  Future<Result<UsernameCheckResult>> checkUsername({
    required String username,
    CancelToken? cancelToken,
  }) async {
    if (onCheckUsername != null) {
      return onCheckUsername!(username, cancelToken);
    }
    return Success<UsernameCheckResult>(
      UsernameCheckResult(username: username, available: true),
    );
  }

  @override
  Future<Result<User>> uploadAvatar({
    required Uint8List bytes,
    String filename = 'avatar.jpg',
    ProgressCallback? onSendProgress,
  }) async =>
      uploadAvatarResult!;

  @override
  Future<Result<User>> completeOnboarding({
    required String username,
    required int dailyGoal,
    String? bio,
    String? timezone,
  }) async =>
      completeOnboardingResult!;

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async {
    registeredDevices.add('$platform:$token');
    return const Success<void>(null);
  }

  @override
  Future<Result<void>> unregisterDevice({required String token}) async {
    unregisteredDevices.add(token);
    return const Success<void>(null);
  }
}

User _completeUser() => User(
      id: 42,
      name: 'Maya Runner',
      username: 'maya_walks',
      email: 'maya@example.com',
      dailyGoal: 10000,
      dailyStepGoal: 10000,
      onboardingCompletedAt: DateTime.utc(2026, 12, 1, 10, 0),
      createdAt: DateTime.utc(2026, 12, 1, 9, 0),
    );

User _incompleteUser() => User(
      id: 42,
      name: 'Maya Runner',
      username: null,
      email: 'maya@example.com',
      dailyGoal: 8000,
      dailyStepGoal: 8000,
      onboardingCompletedAt: null,
      createdAt: DateTime.utc(2026, 12, 1, 9, 0),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      TokenStore.hasLaunchedBeforeKey: true,
      ThemeModeNotifier.storageKey: 'dark',
    });
  });

  group('AuthController state transitions', () {
    test('startup without token resolves to unauthenticated', () async {
      final db = AppDatabase.inMemory();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(
            TokenStore(storage: InMemorySecureStorage()),
          ),
          authRepositoryProvider.overrideWithValue(_StubAuthRepository()),
          connectivityServiceProvider.overrideWithValue(_StubConnectivity(true)),
          fcmDeviceServiceProvider.overrideWithValue(_SpyFcmService()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final state = await container.read(authControllerProvider.future);
      expect(state, const AuthSessionState.unauthenticated());
    });

    test('startup with token + GET /me (complete) -> authenticated and registers FCM', () async {
      final db = AppDatabase.inMemory();
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      await tokenStore.saveToken('valid_token');

      final repo = _StubAuthRepository()
        ..getMeResult = Success<User>(_completeUser());
      final fcm = _SpyFcmService();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(_StubConnectivity(true)),
          fcmDeviceServiceProvider.overrideWithValue(fcm),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final state = await container.read(authControllerProvider.future);
      expect(state, AuthSessionState.authenticated(_completeUser()));
      expect(state.isOffline, isFalse);
      expect(fcm.registerCalls, 1);
      // Verify UTC normalization on User date fields.
      expect(state.user!.onboardingCompletedAt!.isUtc, isTrue);
    });

    test('startup offline with token + cached user enters app in offline mode', () async {
      final db = AppDatabase.inMemory();
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final cached = _completeUser();
      await tokenStore.saveSession(
        token: 'valid_token',
        userId: cached.id,
        userJson: cached.toJson(),
      );

      final repo = _StubAuthRepository()
        ..getMeResult = const Failure<User>(NetworkException());

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(
            _StubConnectivity(false),
          ),
          fcmDeviceServiceProvider.overrideWithValue(_SpyFcmService()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final state = await container.read(authControllerProvider.future);
      expect(
        state,
        AuthSessionState.authenticated(cached, isOffline: true),
      );
      expect(state.isOffline, isTrue);
    });

    test('register -> onboardingIncomplete -> completeOnboarding -> authenticated -> logout clears caches but keeps settings', () async {
      final db = AppDatabase.inMemory();
      await db.writeCache(
        key: CacheKeys.homeDashboard,
        payloadJson: '{"steps":5000}',
        staleAfter: const Duration(minutes: 5),
      );

      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final repo = _StubAuthRepository()
        ..registerResult = Success<AuthResponse>(
          AuthResponse(
            user: _incompleteUser(),
            token: 'new_token',
            isNewUser: true,
          ),
        )
        ..completeOnboardingResult = Success<User>(_completeUser());
      final fcm = _SpyFcmService();
      final google = _StubGoogleSignIn();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(_StubConnectivity(true)),
          fcmDeviceServiceProvider.overrideWithValue(fcm),
          googleSignInServiceProvider.overrideWithValue(google),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      expect(
        await container.read(authControllerProvider.future),
        const AuthSessionState.unauthenticated(),
      );

      final regResult = await container
          .read(authControllerProvider.notifier)
          .register(email: 'maya@example.com', password: 'password123');
      expect(regResult.isSuccess, isTrue);
      expect(
        container.read(authControllerProvider).value,
        AuthSessionState.onboardingIncomplete(_incompleteUser()),
      );
      expect(tokenStore.cachedToken, 'new_token');
      expect(fcm.registerCalls, 1);

      final onboardResult = await container
          .read(authControllerProvider.notifier)
          .completeOnboarding(username: 'maya_walks', dailyGoal: 10000);
      expect(onboardResult.isSuccess, isTrue);
      expect(
        container.read(authControllerProvider).value,
        AuthSessionState.authenticated(_completeUser()),
      );

      await container.read(authControllerProvider.notifier).logout();
      expect(
        container.read(authControllerProvider).value,
        const AuthSessionState.unauthenticated(),
      );
      expect(fcm.unregisterCalls, 1);
      expect(repo.logoutCalls, 1);
      expect(google.signOutCalls, 1);
      expect(tokenStore.cachedToken, isNull);
      expect(await db.readCache(CacheKeys.homeDashboard), isNull);

      // Theme setting is preserved across logout.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ThemeModeNotifier.storageKey), 'dark');
    });

    test('unauthenticated event on AuthEventBus clears session immediately', () async {
      final db = AppDatabase.inMemory();
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      final repo = _StubAuthRepository()
        ..loginResult = Success<AuthResponse>(
          AuthResponse(user: _completeUser(), token: 'active_token'),
        );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          authEventBusProvider.overrideWithValue(bus),
          authRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(_StubConnectivity(true)),
          fcmDeviceServiceProvider.overrideWithValue(_SpyFcmService()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await bus.dispose();
        await db.close();
      });

      await container.read(authControllerProvider.future);
      await container
          .read(authControllerProvider.notifier)
          .login(email: 'maya@example.com', password: 'password123');
      expect(
        container.read(authControllerProvider).value?.isAuthenticated,
        isTrue,
      );

      bus.emitUnauthenticated();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(
        container.read(authControllerProvider).value,
        const AuthSessionState.unauthenticated(),
      );
      expect(tokenStore.cachedToken, isNull);
    });
  });

  group('UsernameCheckController debounce & cancellation', () {
    test('debounces by 400ms and cancels in-flight CancelToken on subsequent input', () async {
      final cancelTokens = <CancelToken>[];
      final checkedNames = <String>[];
      final firstCompleter = Completer<Result<UsernameCheckResult>>();

      final repo = _StubAuthRepository()
        ..onCheckUsername = (username, cancelToken) async {
          checkedNames.add(username);
          if (cancelToken != null) cancelTokens.add(cancelToken);
          if (username == 'maya_one') {
            return firstCompleter.future;
          }
          return Success<UsernameCheckResult>(
            UsernameCheckResult(username: username, available: true),
          );
        };

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(usernameCheckControllerProvider.notifier);

      // Rapid typing before 400ms should only fire once.
      notifier.onUsernameChanged('maya');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      notifier.onUsernameChanged('maya_one');
      await Future<void>.delayed(const Duration(milliseconds: 450));

      expect(checkedNames, <String>['maya_one']);
      expect(cancelTokens, hasLength(1));
      expect(cancelTokens.first.isCancelled, isFalse);

      // Typing a new username cancels the in-flight request's CancelToken.
      notifier.onUsernameChanged('maya_two');
      expect(cancelTokens.first.isCancelled, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(checkedNames, <String>['maya_one', 'maya_two']);
      expect(
        container.read(usernameCheckControllerProvider).isAvailable,
        isTrue,
      );
    });
  });

  group('AuthRouterNotifier deep-link redirect preservation', () {
    testWidgets('stores intended deep link when unauthenticated and resumes after login', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final repo = _StubAuthRepository()
        ..loginResult = Success<AuthResponse>(
          AuthResponse(user: _completeUser(), token: 'token_dl'),
        );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(_StubConnectivity(true)),
          fcmDeviceServiceProvider.overrideWithValue(_SpyFcmService()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      await container.read(authControllerProvider.future);
      final routerNotifier = container.read(authRouterNotifierProvider);

      final router = GoRouter(
        initialLocation: '/challenges/detail/99',
        refreshListenable: routerNotifier,
        redirect: routerNotifier.redirect,
        routes: [
          GoRoute(
            path: AppRoutes.splash,
            builder: (_, _) => const Scaffold(body: Text('SPLASH')),
          ),
          GoRoute(
            path: AppRoutes.auth,
            builder: (_, _) => const Scaffold(body: Text('AUTH')),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (_, _) => const Scaffold(body: Text('HOME')),
          ),
          GoRoute(
            path: AppRoutes.challengeDetail,
            builder: (_, state) => Scaffold(
              body: Text('CHALLENGE ${state.pathParameters['challengeId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Redirected to Auth, preserving deep link.
      expect(find.text('AUTH'), findsOneWidget);
      expect(routerNotifier.intendedLocation, '/challenges/detail/99');

      // Log in -> GoRouter refreshes via refreshListenable and lands on deep link!
      await container
          .read(authControllerProvider.notifier)
          .login(email: 'maya@example.com', password: 'password123');
      await tester.pumpAndSettle();

      expect(find.text('CHALLENGE 99'), findsOneWidget);
      expect(routerNotifier.intendedLocation, isNull);
    });
  });
}
