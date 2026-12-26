import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stride_streak/core/config/app_config.dart';
import 'package:stride_streak/core/network/api_client.dart';
import 'package:stride_streak/core/network/app_exception.dart';
import 'package:stride_streak/core/network/auth_event_bus.dart';
import 'package:stride_streak/core/network/interceptors/log_interceptor.dart';
import 'package:stride_streak/core/network/paginated.dart';
import 'package:stride_streak/core/network/result.dart';
import 'package:stride_streak/core/storage/token_store.dart';

typedef AdapterHandler = Future<ResponseBody> Function(RequestOptions options);

class MockHttpClientAdapter implements HttpClientAdapter {
  MockHttpClientAdapter(this.handler);

  final AdapterHandler handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(
  Object body, {
  int statusCode = 200,
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      ...?headers,
    },
  );
}

class CountingSecureStorage extends InMemorySecureStorage {
  int readCalls = 0;

  @override
  Future<String?> read({required String key}) {
    readCalls++;
    return super.read(key: key);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      TokenStore.hasLaunchedBeforeKey: true,
    });
  });

  AppConfig devConfig({TargetPlatform platform = TargetPlatform.android}) {
    return AppConfig.forEnvironment(
      AppEnvironment.dev,
      isWeb: false,
      platform: platform,
    );
  }

  group('AppConfig', () {
    test('resolves Android emulator dev URL to http://10.0.2.2:8000/api/v1', () {
      final androidDev = devConfig(platform: TargetPlatform.android);
      expect(androidDev.baseUrl, 'http://10.0.2.2:8000/api/v1');
      expect(androidDev.reverbHost, '10.0.2.2');
      expect(androidDev.platformName, 'android');
      expect(androidDev.enableLogging, isTrue);

      final iosProd = AppConfig.forEnvironment(
        AppEnvironment.prod,
        isWeb: false,
        platform: TargetPlatform.iOS,
      );
      expect(iosProd.baseUrl, 'https://api.stridestreak.app/api/v1');
      expect(iosProd.platformName, 'ios');
      expect(iosProd.enableLogging, isFalse);
    });
  });

  group('AuthInterceptor', () {
    test('attaches Bearer token from in-memory cache without re-reading storage', () async {
      final storage = CountingSecureStorage();
      final tokenStore = TokenStore(storage: storage);
      await tokenStore.saveToken('sanctum_abc123');
      final readsBefore = storage.readCalls;

      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      final adapter = MockHttpClientAdapter((options) async {
        return jsonResponse(<String, dynamic>{'ok': true});
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      await client.get<Map<String, dynamic>>('/me');
      await client.get<Map<String, dynamic>>('/me');

      expect(adapter.requests, hasLength(2));
      for (final req in adapter.requests) {
        expect(req.headers['Authorization'], 'Bearer sanctum_abc123');
        expect(req.headers['Accept'], 'application/json');
        expect(req.headers['X-App-Version'], '1.0.0+1');
        expect(req.headers['X-Platform'], 'android');
      }
      // In-memory cache avoided hitting secure storage on every request.
      expect(storage.readCalls, readsBefore);
    });

    test('clears session and emits unauthenticated when 401 refresh fails', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      await tokenStore.saveSession(
        token: 'expired_token',
        userId: 7,
        userJson: <String, dynamic>{'id': 7, 'email': 'a@b.com'},
      );

      final bus = AuthEventBus();
      addTearDown(bus.dispose);
      final emittedEvents = <AuthSessionEvent>[];
      final sub = bus.stream.listen(emittedEvents.add);
      addTearDown(sub.cancel);

      var sessionClearedCalls = 0;
      final adapter = MockHttpClientAdapter((options) async {
        return jsonResponse(
          <String, dynamic>{
            'message': 'Unauthenticated.',
            'code': 'UNAUTHENTICATED',
            'errors': <String, dynamic>{},
          },
          statusCode: 401,
        );
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        onSessionCleared: () async {
          sessionClearedCalls++;
          await tokenStore.clearSession();
        },
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final result = await guard(() => client.get<Map<String, dynamic>>('/me'));

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, isA<UnauthorizedException>());
      expect(tokenStore.cachedToken, isNull);
      expect(await tokenStore.getToken(), isNull);
      expect(sessionClearedCalls, 1);

      await Future<void>.delayed(Duration.zero);
      expect(emittedEvents, <AuthSessionEvent>[
        AuthSessionEvent.unauthenticated,
      ]);
      // Attempted GET /me and POST /auth/refresh once.
      expect(
        adapter.requests.map((r) => '${r.method} ${r.path}'),
        <String>['GET /me', 'POST /auth/refresh'],
      );
    });

    test('does NOT clear session or emit unauthenticated on 401 from /auth/login or /auth/register', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      await tokenStore.saveToken('existing_token');

      final bus = AuthEventBus();
      addTearDown(bus.dispose);
      final emittedEvents = <AuthSessionEvent>[];
      final sub = bus.stream.listen(emittedEvents.add);
      addTearDown(sub.cancel);

      final adapter = MockHttpClientAdapter((options) async {
        return jsonResponse(
          <String, dynamic>{
            'message': 'Invalid email or password.',
            'code': 'INVALID_CREDENTIALS',
            'errors': <String, dynamic>{},
          },
          statusCode: 401,
        );
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final loginRes = await guard(
        () => client.post<Map<String, dynamic>>('/auth/login'),
      );
      final regRes = await guard(
        () => client.post<Map<String, dynamic>>('/auth/register'),
      );

      expect(loginRes.errorOrNull, isA<UnauthorizedException>());
      expect(regRes.errorOrNull, isA<UnauthorizedException>());
      expect(tokenStore.cachedToken, 'existing_token');

      await Future<void>.delayed(Duration.zero);
      expect(emittedEvents, isEmpty);
      expect(
        adapter.requests.where((r) => r.path == '/auth/refresh'),
        isEmpty,
      );
    });

    test('concurrent 401s trigger only ONE POST /auth/refresh and replay queued requests', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      await tokenStore.saveToken('old_token');

      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      var refreshCount = 0;
      final adapter = MockHttpClientAdapter((options) async {
        if (options.path == '/auth/refresh') {
          refreshCount++;
          await Future<void>.delayed(const Duration(milliseconds: 25));
          return jsonResponse(<String, dynamic>{
            'token': 'fresh_rotated_token',
            'expires_in_minutes': 43200,
          });
        }

        if (options.headers['Authorization'] == 'Bearer old_token') {
          return jsonResponse(
            <String, dynamic>{'message': 'Unauthenticated.'},
            statusCode: 401,
          );
        }

        if (options.headers['Authorization'] == 'Bearer fresh_rotated_token') {
          return jsonResponse(<String, dynamic>{
            'path': options.path,
            'ok': true,
          });
        }

        return jsonResponse(<String, dynamic>{'error': 'unexpected'}, statusCode: 500);
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final results = await Future.wait<Response<Map<String, dynamic>>>([
        client.get<Map<String, dynamic>>('/me'),
        client.get<Map<String, dynamic>>('/home'),
        client.get<Map<String, dynamic>>('/streak'),
      ]);

      expect(refreshCount, 1);
      expect(tokenStore.cachedToken, 'fresh_rotated_token');
      expect(results[0].data?['path'], '/me');
      expect(results[1].data?['path'], '/home');
      expect(results[2].data?['path'], '/streak');
    });
  });

  group('ErrorInterceptor and guard()', () {
    test('maps 422 response into ValidationException with fieldErrors map', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      final adapter = MockHttpClientAdapter((options) async {
        return jsonResponse(
          <String, dynamic>{
            'message': 'The email has already been taken.',
            'code': 'VALIDATION_ERROR',
            'errors': <String, dynamic>{
              'email': <String>['The email has already been taken.'],
              'password': <String>[
                'The password must be at least 8 characters.',
              ],
            },
          },
          statusCode: 422,
        );
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final result = await guard(
        () => client.post<Map<String, dynamic>>('/auth/register'),
      );

      expect(result.isFailure, isTrue);
      final err = result.errorOrNull;
      expect(err, isA<ValidationException>());
      final validation = err! as ValidationException;
      expect(validation.code, 'VALIDATION_ERROR');
      expect(
        validation.firstErrorFor('email'),
        'The email has already been taken.',
      );
      expect(
        validation.firstErrorFor('password'),
        'The password must be at least 8 characters.',
      );
    });

    test('maps 429 Retry-After, 403, 404, 409, 500, and connection errors accurately', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      final adapter = MockHttpClientAdapter((options) async {
        switch (options.path) {
          case '/rate':
            return jsonResponse(
              <String, dynamic>{'message': 'Slow down', 'code': 'RATE_LIMITED'},
              statusCode: 429,
              headers: <String, List<String>>{
                'retry-after': <String>['42'],
              },
            );
          case '/forbidden':
            return jsonResponse(
              <String, dynamic>{'message': 'Nope', 'code': 'FORBIDDEN'},
              statusCode: 403,
            );
          case '/missing':
            return jsonResponse(
              <String, dynamic>{'message': 'Missing', 'code': 'NOT_FOUND'},
              statusCode: 404,
            );
          case '/conflict':
            return jsonResponse(
              <String, dynamic>{'message': 'Duplicate', 'code': 'CONFLICT'},
              statusCode: 409,
            );
          case '/boom':
            return jsonResponse(
              <String, dynamic>{'message': 'Server oops', 'code': 'SERVER_ERROR'},
              statusCode: 500,
            );
          case '/offline':
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              message: 'No network',
            );
          default:
            return jsonResponse(<String, dynamic>{});
        }
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final rate = await guard(() => client.post<void>('/rate'));
      expect(rate.errorOrNull, isA<RateLimitException>());
      expect(
        (rate.errorOrNull! as RateLimitException).retryAfter,
        const Duration(seconds: 42),
      );

      expect(
        (await guard(() => client.get<void>('/forbidden'))).errorOrNull,
        isA<ForbiddenException>(),
      );
      expect(
        (await guard(() => client.get<void>('/missing'))).errorOrNull,
        isA<NotFoundException>(),
      );
      expect(
        (await guard(() => client.post<void>('/conflict'))).errorOrNull,
        isA<ConflictException>(),
      );
      expect(
        (await guard(() => client.post<void>('/boom'))).errorOrNull,
        isA<ServerException>(),
      );
      expect(
        (await guard(() => client.post<void>('/offline'))).errorOrNull,
        isA<NetworkException>(),
      );
    });
  });

  group('RetryInterceptor', () {
    test('retries GET on 503 and succeeds on 3rd attempt with exponential backoff', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      var attempts = 0;
      final recordedDelays = <Duration>[];

      final adapter = MockHttpClientAdapter((options) async {
        attempts++;
        if (attempts < 3) {
          return jsonResponse(
            <String, dynamic>{'message': 'Service Unavailable'},
            statusCode: 503,
          );
        }
        return jsonResponse(<String, dynamic>{'status': 'recovered'});
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryBaseDelay: const Duration(milliseconds: 100),
        retryDelayFn: (d) async => recordedDelays.add(d),
      );

      final result = await guard(() => client.get<Map<String, dynamic>>('/home'));

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull?.data?['status'], 'recovered');
      expect(attempts, 3);
      expect(recordedDelays, hasLength(2));
      expect(recordedDelays[0].inMilliseconds, greaterThanOrEqualTo(100));
      expect(recordedDelays[1].inMilliseconds, greaterThanOrEqualTo(200));
    });

    test('stops retrying GET after max 3 attempts on persistent 502', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      var attempts = 0;
      final adapter = MockHttpClientAdapter((options) async {
        attempts++;
        return jsonResponse(
          <String, dynamic>{'message': 'Bad Gateway'},
          statusCode: 502,
        );
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final result = await guard(() => client.get<Map<String, dynamic>>('/home'));

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, isA<ServerException>());
      expect(attempts, 3);
    });

    test('NEVER retries POST on network error or 503 unless flagged idempotent', () async {
      final tokenStore = TokenStore(storage: InMemorySecureStorage());
      final bus = AuthEventBus();
      addTearDown(bus.dispose);

      var normalPostCalls = 0;
      var idempotentPostCalls = 0;

      final adapter = MockHttpClientAdapter((options) async {
        if (options.path == '/posts') {
          normalPostCalls++;
          return jsonResponse(
            <String, dynamic>{'message': 'Gateway Timeout'},
            statusCode: 504,
          );
        }
        idempotentPostCalls++;
        if (idempotentPostCalls < 3) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return jsonResponse(<String, dynamic>{'saved': true});
      });

      final client = ApiClient(
        config: devConfig(),
        tokenStore: tokenStore,
        authEventBus: bus,
        httpClientAdapter: adapter,
        forceEnableLogging: false,
        retryDelayFn: (_) async {},
      );

      final normalResult = await guard(
        () => client.post<Map<String, dynamic>>('/posts', data: {'caption': 'hi'}),
      );
      expect(normalResult.isFailure, isTrue);
      expect(normalPostCalls, 1);

      final idempotentResult = await guard(
        () => client.post<Map<String, dynamic>>(
          '/devices',
          data: {'token': 'fcm_123', 'platform': 'android'},
          options: ApiClient.idempotentOptions(),
        ),
      );
      expect(idempotentResult.isSuccess, isTrue);
      expect(idempotentPostCalls, 3);
    });
  });

  group('RedactedLogInterceptor, Paginated, and TokenStore', () {
    test('redacts Authorization header and sensitive body keys recursively', () {
      final headers = RedactedLogInterceptor.redactHeaders(<String, dynamic>{
        'Authorization': 'Bearer super_secret_token',
        'Accept': 'application/json',
      });
      expect(headers['Authorization'], 'Bearer [REDACTED]');
      expect(headers['Accept'], 'application/json');

      final body = RedactedLogInterceptor.redactBody(<String, dynamic>{
        'email': 'walker@example.com',
        'password': 'my_secret_password',
        'nested': <String, dynamic>{
          'password_confirmation': 'my_secret_password',
          'id_token': 'google_jwt',
          'username': 'sunny_strider',
        },
      }) as Map<String, Object?>;

      expect(body['email'], 'walker@example.com');
      expect(body['password'], '[REDACTED]');
      final nested = body['nested']! as Map<String, Object?>;
      expect(nested['password_confirmation'], '[REDACTED]');
      expect(nested['id_token'], '[REDACTED]');
      expect(nested['username'], 'sunny_strider');
    });

    test('Paginated.fromJson parses cursor pagination envelope', () {
      final page = Paginated<String>.fromJson(
        <String, dynamic>{
          'data': <String>['a', 'b'],
          'meta': <String, dynamic>{
            'next_cursor': 'cursor_2',
            'has_more': true,
          },
        },
        (raw) => raw! as String,
      );

      expect(page.items, <String>['a', 'b']);
      expect(page.nextCursor, 'cursor_2');
      expect(page.hasMore, isTrue);
    });

    test('TokenStore clears stale iOS Keychain token on fresh install but preserves settings', () async {
      // Simulate reinstalled app: secure storage still has an old token,
      // while SharedPreferences has no first-launch sentinel (only a saved theme).
      SharedPreferences.setMockInitialValues(<String, Object>{
        'stridestreak_theme_mode': 'dark',
      });
      final backingStorage = InMemorySecureStorage();
      await backingStorage.write(key: TokenStore.tokenKey, value: 'stale_keychain_token');

      final store = TokenStore(
        storage: backingStorage,
        enableFreshInstallKeychainCheck: true,
      );
      final token = await store.getToken();

      expect(token, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(TokenStore.hasLaunchedBeforeKey), isTrue);
      expect(prefs.getString('stridestreak_theme_mode'), 'dark');
    });
  });
}
