import 'package:flutter/foundation.dart';

/// Base typed exception hierarchy produced by [ErrorInterceptor] and [guard].
///
/// Screens and controllers should only ever encounter subclasses of
/// [AppException], never a raw `DioException`.
@immutable
sealed class AppException implements Exception {
  const AppException({
    required this.message,
    this.code,
    this.statusCode,
    this.cause,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => '$runtimeType(status: $statusCode, code: $code, message: $message)';
}

/// No internet connection, DNS failure, or request/receive timeout.
final class NetworkException extends AppException {
  const NetworkException({
    super.message = 'Unable to connect. Check your internet connection and try again.',
    super.code = 'NETWORK_ERROR',
    super.cause,
  });
}

/// HTTP 401 Unauthorized (invalid credentials or expired/revoked token).
final class UnauthorizedException extends AppException {
  const UnauthorizedException({
    super.message = 'Your session has expired. Please sign in again.',
    super.code = 'UNAUTHENTICATED',
    super.statusCode = 401,
    super.cause,
  });
}

/// HTTP 403 Forbidden.
final class ForbiddenException extends AppException {
  const ForbiddenException({
    super.message = 'You do not have permission to perform this action.',
    super.code = 'FORBIDDEN',
    super.statusCode = 403,
    super.cause,
  });
}

/// HTTP 404 Not Found.
final class NotFoundException extends AppException {
  const NotFoundException({
    super.message = 'The requested resource was not found.',
    super.code = 'NOT_FOUND',
    super.statusCode = 404,
    super.cause,
  });
}

/// HTTP 409 Conflict.
final class ConflictException extends AppException {
  const ConflictException({
    super.message = 'This action conflicts with the current state.',
    super.code = 'CONFLICT',
    super.statusCode = 409,
    super.cause,
  });
}

/// HTTP 422 Unprocessable Entity with per-field validation messages.
final class ValidationException extends AppException {
  const ValidationException({
    super.message = 'Please check the highlighted fields and try again.',
    super.code = 'VALIDATION_ERROR',
    super.statusCode = 422,
    this.fieldErrors = const <String, List<String>>{},
    super.cause,
  });

  /// Map of API field name (e.g. `email`, `password`, `username`) to server messages.
  final Map<String, List<String>> fieldErrors;

  /// Returns the first validation message for [field], or `null` if absent.
  String? firstErrorFor(String field) {
    final messages = fieldErrors[field];
    if (messages == null || messages.isEmpty) return null;
    return messages.first;
  }

  /// Returns a flat map of `field -> firstMessage` suitable for form widgets.
  Map<String, String> get firstFieldErrors {
    final result = <String, String>{};
    for (final entry in fieldErrors.entries) {
      if (entry.value.isNotEmpty) {
        result[entry.key] = entry.value.first;
      }
    }
    return result;
  }
}

/// HTTP 429 Too Many Requests with optional parsed `Retry-After` duration.
final class RateLimitException extends AppException {
  const RateLimitException({
    super.message = 'Too many requests. Please wait a moment and try again.',
    super.code = 'RATE_LIMITED',
    super.statusCode = 429,
    this.retryAfter,
    super.cause,
  });

  final Duration? retryAfter;
}

/// HTTP 5xx server-side error.
final class ServerException extends AppException {
  const ServerException({
    super.message = 'Something went wrong on our end. Please try again shortly.',
    super.code = 'SERVER_ERROR',
    super.statusCode = 500,
    super.cause,
  });
}

/// Fallback for unexpected errors not covered by the specific subtypes.
final class UnknownException extends AppException {
  const UnknownException({
    super.message = 'Something went wrong. Please try again.',
    super.code = 'UNKNOWN_ERROR',
    super.statusCode,
    super.cause,
  });
}
