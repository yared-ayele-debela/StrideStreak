import 'dart:io';

import 'package:dio/dio.dart';

import '../app_exception.dart';

/// Interceptor #2:
/// Translates every [DioException] into the typed [AppException] hierarchy based
/// on StrideStreak's Laravel error envelope `{ message, code, errors }`.
class ErrorInterceptor extends Interceptor {
  const ErrorInterceptor();

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.error is AppException) {
      handler.next(err);
      return;
    }

    final mapped = mapDioException(err);
    handler.next(err.copyWith(error: mapped));
  }

  /// Pure static mapper also used by [guard] as a safety net.
  static AppException mapDioException(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return NetworkException(
          message: 'The request timed out. Please check your connection and try again.',
          code: 'TIMEOUT',
          cause: err,
        );
      case DioExceptionType.connectionError:
        return NetworkException(
          message: 'No internet connection. Please try again when you are back online.',
          code: 'NO_CONNECTION',
          cause: err,
        );
      case DioExceptionType.cancel:
        return UnknownException(
          message: 'Request was cancelled.',
          code: 'CANCELLED',
          cause: err,
        );
      case DioExceptionType.badCertificate:
        return NetworkException(
          message: 'Secure connection could not be verified.',
          code: 'BAD_CERTIFICATE',
          cause: err,
        );
      case DioExceptionType.badResponse:
        return _mapStatusCode(err);
      case DioExceptionType.unknown:
        if (err.error is SocketException) {
          return NetworkException(
            message: 'No internet connection. Please try again when you are back online.',
            code: 'NO_CONNECTION',
            cause: err,
          );
        }
        if (err.response != null) {
          return _mapStatusCode(err);
        }
        return UnknownException(
          message: err.message ?? 'Something went wrong. Please try again.',
          cause: err,
        );
    }
  }

  static AppException _mapStatusCode(DioException err) {
    final response = err.response;
    final statusCode = response?.statusCode;
    final body = _asMap(response?.data);
    final serverMessage = _extractMessage(body);
    final serverCode = body?['code'] as String?;

    if (statusCode == null) {
      return UnknownException(
        message: serverMessage ?? 'Something went wrong. Please try again.',
        code: serverCode ?? 'UNKNOWN_ERROR',
        cause: err,
      );
    }

    switch (statusCode) {
      case 401:
        return UnauthorizedException(
          message: serverMessage ?? 'Your session has expired. Please sign in again.',
          code: serverCode ?? 'UNAUTHENTICATED',
          statusCode: 401,
          cause: err,
        );
      case 403:
        return ForbiddenException(
          message: serverMessage ?? 'You do not have permission to perform this action.',
          code: serverCode ?? 'FORBIDDEN',
          statusCode: 403,
          cause: err,
        );
      case 404:
        return NotFoundException(
          message: serverMessage ?? 'The requested resource was not found.',
          code: serverCode ?? 'NOT_FOUND',
          statusCode: 404,
          cause: err,
        );
      case 409:
        return ConflictException(
          message: serverMessage ?? 'This action conflicts with the current state.',
          code: serverCode ?? 'CONFLICT',
          statusCode: 409,
          cause: err,
        );
      case 422:
        final fieldErrors = _extractFieldErrors(body?['errors']);
        return ValidationException(
          message: serverMessage ?? 'Please check the highlighted fields and try again.',
          code: serverCode ?? 'VALIDATION_ERROR',
          statusCode: 422,
          fieldErrors: fieldErrors,
          cause: err,
        );
      case 429:
        return RateLimitException(
          message: serverMessage ?? 'Too many requests. Please wait a moment and try again.',
          code: serverCode ?? 'RATE_LIMITED',
          statusCode: 429,
          retryAfter: _parseRetryAfter(response?.headers),
          cause: err,
        );
      default:
        if (statusCode >= 500 && statusCode <= 599) {
          return ServerException(
            message: serverMessage ?? 'Something went wrong on our end. Please try again shortly.',
            code: serverCode ?? 'SERVER_ERROR',
            statusCode: statusCode,
            cause: err,
          );
        }
        return UnknownException(
          message: serverMessage ?? 'Request failed ($statusCode).',
          code: serverCode ?? 'HTTP_$statusCode',
          statusCode: statusCode,
          cause: err,
        );
    }
  }

  static Map<String, dynamic>? _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map((k, v) => MapEntry(k.toString(), v));
    }
    return null;
  }

  static String? _extractMessage(Map<String, dynamic>? body) {
    final msg = body?['message'];
    if (msg is String && msg.trim().isNotEmpty) {
      return msg.trim();
    }
    return null;
  }

  static Map<String, List<String>> _extractFieldErrors(Object? rawErrors) {
    if (rawErrors is! Map) return const <String, List<String>>{};
    final result = <String, List<String>>{};

    rawErrors.forEach((key, value) {
      final field = key.toString();
      if (value is List) {
        final messages = value
            .map((e) => e?.toString().trim() ?? '')
            .where((s) => s.isNotEmpty)
            .toList(growable: false);
        if (messages.isNotEmpty) {
          result[field] = messages;
        }
      } else if (value is String && value.trim().isNotEmpty) {
        result[field] = <String>[value.trim()];
      }
    });

    return result;
  }

  static Duration? _parseRetryAfter(Headers? headers) {
    final raw = headers?.value('retry-after')?.trim();
    if (raw == null || raw.isEmpty) return null;

    final seconds = int.tryParse(raw);
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds);
    }

    try {
      final target = HttpDate.parse(raw);
      final diff = target.difference(DateTime.now().toUtc());
      return diff.isNegative ? Duration.zero : diff;
    } catch (_) {
      return null;
    }
  }
}
