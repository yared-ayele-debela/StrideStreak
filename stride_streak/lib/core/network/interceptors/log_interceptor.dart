import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

/// Interceptor #4 (debug only):
/// Logs HTTP traffic via [Logger] with `Authorization` headers and password /
/// token fields recursively redacted.
class RedactedLogInterceptor extends Interceptor {
  RedactedLogInterceptor({Logger? logger})
      : _logger = logger ??
            Logger(
              printer: PrettyPrinter(
                methodCount: 0,
                errorMethodCount: 4,
                lineLength: 96,
                colors: true,
                printEmojis: false,
              ),
            );

  static const Set<String> _sensitiveBodyKeys = <String>{
    'password',
    'password_confirmation',
    'current_password',
    'new_password',
    'token',
    'id_token',
    'access_token',
    'refresh_token',
  };

  final Logger _logger;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final headers = redactHeaders(options.headers);
    final body = redactBody(options.data);
    _logger.d(
      'HTTP --> ${options.method} ${options.uri}\n'
      'Headers: $headers'
      '${body != null ? '\nBody: $body' : ''}',
    );
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final body = redactBody(response.data);
    _logger.d(
      'HTTP <-- ${response.statusCode} '
      '${response.requestOptions.method} ${response.requestOptions.uri}\n'
      'Body: $body',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final body = redactBody(err.response?.data);
    _logger.w(
      'HTTP ERR ${err.response?.statusCode ?? err.type.name} '
      '${err.requestOptions.method} ${err.requestOptions.uri}\n'
      'Error: ${err.error ?? err.message}'
      '${body != null ? '\nBody: $body' : ''}',
    );
    handler.next(err);
  }

  /// Returns a copy of [headers] with `Authorization` redacted.
  static Map<String, dynamic> redactHeaders(Map<String, dynamic> headers) {
    final sanitized = <String, dynamic>{};
    headers.forEach((key, value) {
      if (key.toLowerCase() == 'authorization') {
        sanitized[key] = 'Bearer [REDACTED]';
      } else {
        sanitized[key] = value;
      }
    });
    return sanitized;
  }

  /// Recursively redacts sensitive fields from Maps, Lists, and FormData.
  static Object? redactBody(Object? data) {
    if (data == null) return null;
    if (data is FormData) {
      final fields = <String, String>{};
      for (final entry in data.fields) {
        fields[entry.key] = _isSensitiveKey(entry.key)
            ? '[REDACTED]'
            : entry.value;
      }
      final files = data.files
          .map((f) => '${f.key}: ${f.value.filename ?? 'file'}')
          .toList(growable: false);
      return <String, Object>{'fields': fields, 'files': files};
    }
    if (data is Map) {
      final sanitized = <String, Object?>{};
      data.forEach((key, value) {
        final keyStr = key.toString();
        if (_isSensitiveKey(keyStr)) {
          sanitized[keyStr] = '[REDACTED]';
        } else {
          sanitized[keyStr] = redactBody(value);
        }
      });
      return sanitized;
    }
    if (data is List) {
      return data.map(redactBody).toList(growable: false);
    }
    return data;
  }

  static bool _isSensitiveKey(String key) {
    final normalized = key.toLowerCase();
    return _sensitiveBodyKeys.contains(normalized) ||
        normalized.contains('password');
  }
}
