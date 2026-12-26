import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/app_exception.dart';
import '../../../core/network/result.dart';
import '../data/auth_repository.dart';
import '../domain/username_check_result.dart';

enum UsernameCheckStatus { idle, checking, available, unavailable, error }

@immutable
class UsernameCheckState {
  const UsernameCheckState({
    this.status = UsernameCheckStatus.idle,
    this.username = '',
    this.errorMessage,
  });

  final UsernameCheckStatus status;
  final String username;
  final String? errorMessage;

  bool get isChecking => status == UsernameCheckStatus.checking;
  bool get isAvailable => status == UsernameCheckStatus.available;
  bool get isUnavailable => status == UsernameCheckStatus.unavailable;
}

/// Debounces username availability checks (400 ms) and cancels any in-flight
/// request via [CancelToken] whenever the input changes or the provider disposes.
class UsernameCheckController extends Notifier<UsernameCheckState> {
  static const Duration debounceDuration = Duration(milliseconds: 400);
  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9_]+$');

  Timer? _debounceTimer;
  CancelToken? _activeCancelToken;

  @override
  UsernameCheckState build() {
    ref.onDispose(_cancelPending);
    return const UsernameCheckState();
  }

  void onUsernameChanged(String raw, {String? ignoreCurrentUsername}) {
    _cancelPending();
    final trimmed = raw.trim().toLowerCase();

    if (trimmed.isEmpty ||
        trimmed.length < 3 ||
        trimmed.length > 20 ||
        !_usernamePattern.hasMatch(trimmed)) {
      state = UsernameCheckState(
        status: UsernameCheckStatus.idle,
        username: trimmed,
      );
      return;
    }

    if (ignoreCurrentUsername != null &&
        ignoreCurrentUsername.trim().toLowerCase() == trimmed) {
      state = UsernameCheckState(
        status: UsernameCheckStatus.available,
        username: trimmed,
      );
      return;
    }

    state = UsernameCheckState(
      status: UsernameCheckStatus.checking,
      username: trimmed,
    );

    _debounceTimer = Timer(debounceDuration, () {
      unawaited(_executeCheck(trimmed));
    });
  }

  void reset() {
    _cancelPending();
    state = const UsernameCheckState();
  }

  Future<void> _executeCheck(String username) async {
    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final result = await ref.read(authRepositoryProvider).checkUsername(
          username: username,
          cancelToken: cancelToken,
        );

    // Ignore stale responses if the user already typed something else.
    if (cancelToken.isCancelled || state.username != username) {
      return;
    }

    switch (result) {
      case Success<UsernameCheckResult>(data: final check):
        state = UsernameCheckState(
          status: check.available
              ? UsernameCheckStatus.available
              : UsernameCheckStatus.unavailable,
          username: username,
          errorMessage: check.available
              ? null
              : (check.reason ?? 'This username is already taken.'),
        );
      case Failure<UsernameCheckResult>(error: final error):
        if (error.code == 'CANCELLED') return;
        final msg = error is ValidationException
            ? (error.firstErrorFor('username') ?? error.message)
            : error.message;
        state = UsernameCheckState(
          status: UsernameCheckStatus.error,
          username: username,
          errorMessage: msg,
        );
    }
  }

  void _cancelPending() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    final token = _activeCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('Superseded by newer username input');
    }
    _activeCancelToken = null;
  }
}

final usernameCheckControllerProvider =
    NotifierProvider<UsernameCheckController, UsernameCheckState>(
      UsernameCheckController.new,
    );
