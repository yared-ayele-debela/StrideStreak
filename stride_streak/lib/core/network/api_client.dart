import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../storage/session_cleaner.dart';
import '../storage/token_store.dart';
import 'auth_event_bus.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/error_interceptor.dart';
import 'interceptors/log_interceptor.dart';
import 'interceptors/retry_interceptor.dart';

/// Shared HTTP client wrapping a single configured [Dio] instance.
///
/// Interceptors are attached in strict order:
/// 1. [AuthInterceptor] (Bearer token injection + single-flight 401 refresh)
/// 2. [ErrorInterceptor] (DioException -> typed [AppException])
/// 3. [RetryInterceptor] (GET / idempotent retries with exponential backoff + jitter)
/// 4. [RedactedLogInterceptor] (debug builds with `config.enableLogging` only)
class ApiClient {
  ApiClient({
    required AppConfig config,
    required TokenStore tokenStore,
    required AuthEventBus authEventBus,
    Future<void> Function()? onSessionCleared,
    HttpClientAdapter? httpClientAdapter,
    bool? forceEnableLogging,
    Duration? retryBaseDelay,
    Future<void> Function(Duration)? retryDelayFn,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: config.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        headers: <String, dynamic>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'X-App-Version': config.appVersion,
          'X-Platform': config.platformName,
        },
      ),
    );

    if (httpClientAdapter != null) {
      dio.httpClientAdapter = httpClientAdapter;
    }

    dio.interceptors.addAll(<Interceptor>[
      AuthInterceptor(
        dio: dio,
        tokenStore: tokenStore,
        authEventBus: authEventBus,
        onSessionCleared: onSessionCleared,
      ),
      const ErrorInterceptor(),
      RetryInterceptor(
        dio: dio,
        baseDelay: retryBaseDelay ?? const Duration(milliseconds: 300),
        delayFn: retryDelayFn,
      ),
      if (forceEnableLogging ?? (kDebugMode && config.enableLogging))
        RedactedLogInterceptor(),
    ]);

    _dio = dio;
  }

  late final Dio _dio;

  Dio get dio => _dio;

  /// Marks a non-GET request as safe for automatic retries.
  static Options idempotentOptions({Options? base}) {
    final mergedExtra = <String, dynamic>{
      ...?base?.extra,
      RetryInterceptor.idempotentExtraKey: true,
    };
    return (base ?? Options()).copyWith(extra: mergedExtra);
  }

  /// Marks a request to omit the `Authorization` header and skip 401 refresh.
  static Options publicOptions({Options? base}) {
    final mergedExtra = <String, dynamic>{
      ...?base?.extra,
      AuthInterceptor.skipAuthExtraKey: true,
    };
    return (base ?? Options()).copyWith(extra: mergedExtra);
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _dio.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) {
    return _dio.post<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
    );
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _dio.patch<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _dio.delete<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokenStore = ref.watch(tokenStoreProvider);
  final authEventBus = ref.watch(authEventBusProvider);
  final sessionCleaner = ref.watch(sessionCleanerProvider);

  return ApiClient(
    config: config,
    tokenStore: tokenStore,
    authEventBus: authEventBus,
    onSessionCleared: sessionCleaner.clearUserSession,
  );
});
