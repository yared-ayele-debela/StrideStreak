import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'app_exception.dart';
import 'interceptors/error_interceptor.dart';

/// Discriminated union representing either a [Success] value or a typed
/// [Failure] carrying an [AppException].
@immutable
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  T? get dataOrNull => switch (this) {
    Success<T>(data: final value) => value,
    Failure<T>() => null,
  };

  AppException? get errorOrNull => switch (this) {
    Success<T>() => null,
    Failure<T>(error: final err) => err,
  };

  R when<R>({
    required R Function(T data) success,
    required R Function(AppException error) failure,
  }) {
    return switch (this) {
      Success<T>(data: final value) => success(value),
      Failure<T>(error: final err) => failure(err),
    };
  }

  Result<R> map<R>(R Function(T data) transform) {
    return switch (this) {
      Success<T>(data: final value) => Success<R>(transform(value)),
      Failure<T>(error: final err) => Failure<R>(err),
    };
  }
}

final class Success<T> extends Result<T> {
  const Success(this.data);

  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Success<T> && other.data == data);

  @override
  int get hashCode => data.hashCode;
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);

  final AppException error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Failure<T> && other.error == error);

  @override
  int get hashCode => error.hashCode;
}

/// Wraps repository API calls so callers receive a [Result] and never see a raw
/// [DioException].
Future<Result<T>> guard<T>(Future<T> Function() call) async {
  try {
    final value = await call();
    return Success<T>(value);
  } on AppException catch (e) {
    return Failure<T>(e);
  } on DioException catch (e) {
    final inner = e.error;
    if (inner is AppException) {
      return Failure<T>(inner);
    }
    return Failure<T>(ErrorInterceptor.mapDioException(e));
  } catch (e) {
    return Failure<T>(
      UnknownException(
        message: 'Something went wrong. Please try again.',
        cause: e,
      ),
    );
  }
}
