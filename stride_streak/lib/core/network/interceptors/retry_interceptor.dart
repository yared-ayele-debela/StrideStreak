import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';

/// Interceptor #3:
/// Retries `GET` requests (and requests explicitly flagged with
/// `extra[RetryInterceptor.idempotentExtraKey] == true`) on transient network
/// failures and HTTP `502`/`503`/`504` responses, using exponential backoff
/// with random jitter up to [maxAttempts] total attempts (default: 3).
///
/// Never auto-retries `POST` (or other mutating methods) unless flagged
/// idempotent.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    this.maxAttempts = 3,
    this.baseDelay = const Duration(milliseconds: 300),
    Future<void> Function(Duration duration)? delayFn,
    math.Random? random,
  })  : _dio = dio,
        _delayFn = delayFn ?? Future<void>.delayed,
        _random = random ?? math.Random();

  static const String idempotentExtraKey = 'idempotent';
  static const String _attemptExtraKey = '_retryAttempt';

  static const Set<int> _retryableStatusCodes = <int>{502, 503, 504};

  final Dio _dio;
  final int maxAttempts;
  final Duration baseDelay;
  final Future<void> Function(Duration duration) _delayFn;
  final math.Random _random;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;

    if (!_isEligibleRequest(options) || !_isRetryableError(err)) {
      handler.next(err);
      return;
    }

    final currentAttempt = (options.extra[_attemptExtraKey] as int?) ?? 1;
    if (currentAttempt >= maxAttempts) {
      handler.next(err);
      return;
    }

    final retryIndex = currentAttempt - 1;
    final delay = computeDelay(retryIndex);
    await _delayFn(delay);

    if (options.cancelToken?.isCancelled == true) {
      handler.next(err);
      return;
    }

    final nextOptions = options.copyWith(
      extra: <String, dynamic>{
        ...options.extra,
        _attemptExtraKey: currentAttempt + 1,
      },
    );

    try {
      final response = await _dio.fetch<dynamic>(nextOptions);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    } catch (_) {
      handler.next(err);
    }
  }

  /// Computes exponential backoff `baseDelay * 2^retryIndex` plus jitter in
  /// `[0, baseDelay / 2]`.
  Duration computeDelay(int retryIndex) {
    final expMs = baseDelay.inMilliseconds * (1 << retryIndex);
    final maxJitterMs = math.max(1, (baseDelay.inMilliseconds / 2).round());
    final jitterMs = _random.nextInt(maxJitterMs + 1);
    return Duration(milliseconds: expMs + jitterMs);
  }

  bool _isEligibleRequest(RequestOptions options) {
    final method = options.method.toUpperCase();
    if (method == 'GET') return true;
    return options.extra[idempotentExtraKey] == true;
  }

  bool _isRetryableError(DioException err) {
    if (err.type == DioExceptionType.cancel) return false;

    if (err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout) {
      return true;
    }

    final status = err.response?.statusCode;
    return status != null && _retryableStatusCodes.contains(status);
  }
}
