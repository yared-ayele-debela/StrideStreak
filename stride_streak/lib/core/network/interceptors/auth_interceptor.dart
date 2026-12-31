import 'dart:async';

import 'package:dio/dio.dart';

import '../../storage/token_store.dart';
import '../auth_event_bus.dart';

/// Interceptor #1:
/// - Attaches `Authorization: Bearer <token>` from [TokenStore]'s in-memory cache.
/// - Handles HTTP 401 responses for protected endpoints:
///   1. Skips public auth endpoints (`/auth/login`, `/auth/register`, etc.).
///   2. Attempts `POST /auth/refresh` once behind a single-flight lock so
///      concurrent 401s trigger only one refresh request.
///   3. Replays all queued requests with the new token if refresh succeeds.
///   4. Otherwise clears the session and emits [AuthSessionEvent.unauthenticated].
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required TokenStore tokenStore,
    required AuthEventBus authEventBus,
    Future<void> Function()? onSessionCleared,
    Future<String?> Function(String currentToken)? refreshTokenCall,
    bool enableRefresh = true,
  })  : _dio = dio,
        _tokenStore = tokenStore,
        _authEventBus = authEventBus,
        _onSessionCleared = onSessionCleared,
        _refreshTokenCall = refreshTokenCall,
        _enableRefresh = enableRefresh;

  static const String skipAuthExtraKey = 'skipAuth';
  static const String _authRetryAttemptedKey = '_authRetryAttempted';
  static const String _isRefreshRequestKey = '_isRefreshRequest';

  static const List<String> _excluded401Paths = <String>[
    '/auth/login',
    '/auth/register',
    '/auth/google',
    '/auth/forgot-password',
    '/auth/reset-password',
    '/usernames/check',
    '/legal/versions',
  ];

  final Dio _dio;
  final TokenStore _tokenStore;
  final AuthEventBus _authEventBus;
  final Future<void> Function()? _onSessionCleared;
  final Future<String?> Function(String currentToken)? _refreshTokenCall;
  final bool _enableRefresh;

  Completer<String?>? _refreshCompleter;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuthExtraKey] == true) {
      handler.next(options);
      return;
    }

    // Use in-memory cache on the hot path; only hydrate once if needed.
    final token = _tokenStore.isHydrated
        ? _tokenStore.cachedToken
        : await _tokenStore.getToken();

    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final options = err.requestOptions;

    if (statusCode != 401 ||
        options.extra[skipAuthExtraKey] == true ||
        options.extra[_isRefreshRequestKey] == true ||
        _isExcludedPath(options.path)) {
      handler.next(err);
      return;
    }

    // Already retried once after a token refresh — session is invalid.
    if (options.extra[_authRetryAttemptedKey] == true) {
      await _invalidateSession();
      handler.next(err);
      return;
    }

    final failedToken = _extractBearerToken(options.headers['Authorization']) ??
        _tokenStore.cachedToken;

    if (!_enableRefresh || failedToken == null || failedToken.isEmpty) {
      await _invalidateSession();
      handler.next(err);
      return;
    }

    final refreshedToken = await _refreshTokenSingleFlight(failedToken);
    if (refreshedToken == null || refreshedToken.isEmpty) {
      await _invalidateSession();
      handler.next(err);
      return;
    }

    // Replay the original request once with the rotated token.
    final retryOptions = options.copyWith(
      headers: <String, dynamic>{
        ...options.headers,
        'Authorization': 'Bearer $refreshedToken',
      },
      extra: <String, dynamic>{
        ...options.extra,
        _authRetryAttemptedKey: true,
      },
    );

    try {
      final response = await _dio.fetch<dynamic>(retryOptions);
      handler.resolve(response);
    } on DioException catch (replayError) {
      handler.next(replayError);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<String?> _refreshTokenSingleFlight(String failedToken) async {
    // If another request already rotated the token before we acquired the lock,
    // reuse that fresh token immediately without calling /auth/refresh again.
    final latestToken = _tokenStore.cachedToken;
    if (latestToken != null &&
        latestToken.isNotEmpty &&
        latestToken != failedToken) {
      return latestToken;
    }

    final existing = _refreshCompleter;
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final newToken = _refreshTokenCall != null
          ? await _refreshTokenCall(failedToken)
          : await _defaultRefreshToken(failedToken);

      if (newToken != null && newToken.isNotEmpty) {
        await _tokenStore.saveToken(newToken);
      }

      completer.complete(newToken);
      return newToken;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<String?> _defaultRefreshToken(String currentToken) async {
    // Use a lightweight Dio sharing the same baseOptions and HttpClientAdapter
    // so mock adapters in tests intercept `/auth/refresh` without recursing
    // through AuthInterceptor or RetryInterceptor.
    final refreshDio = Dio(
      BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: _dio.options.connectTimeout,
        receiveTimeout: _dio.options.receiveTimeout,
        headers: <String, dynamic>{
          ..._dio.options.headers,
          'Authorization': 'Bearer $currentToken',
        },
      ),
    )..httpClientAdapter = _dio.httpClientAdapter;

    final response = await refreshDio.post<Map<String, dynamic>>(
      '/auth/refresh',
      options: Options(extra: const <String, dynamic>{_isRefreshRequestKey: true}),
    );

    final data = response.data;
    if (data == null) return null;
    final token = data['token'] ??
        (data['data'] is Map<String, dynamic>
            ? (data['data'] as Map<String, dynamic>)['token']
            : null);
    return token is String && token.isNotEmpty ? token : null;
  }

  Future<void> _invalidateSession() async {
    if (_onSessionCleared != null) {
      await _onSessionCleared();
    } else {
      await _tokenStore.clearSession();
    }
    _authEventBus.emitUnauthenticated();
  }

  bool _isExcludedPath(String path) {
    final normalized = path.toLowerCase();
    for (final excluded in _excluded401Paths) {
      if (normalized == excluded || normalized.endsWith(excluded)) {
        return true;
      }
    }
    return false;
  }

  String? _extractBearerToken(Object? headerValue) {
    if (headerValue is! String) return null;
    final trimmed = headerValue.trim();
    if (trimmed.toLowerCase().startsWith('bearer ')) {
      return trimmed.substring(7).trim();
    }
    return null;
  }
}
