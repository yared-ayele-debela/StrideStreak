import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/token_store.dart';
import 'auth_repository.dart';

/// Manages FCM device token registration (`POST /devices`), automatic token
/// refresh re-registration, and logout cleanup (`DELETE /devices/{token}`).
abstract interface class FcmDeviceService {
  Future<void> registerCurrentDevice();
  Future<void> unregisterCurrentDevice();
  Future<void> dispose();
}

class FirebaseFcmDeviceService implements FcmDeviceService {
  FirebaseFcmDeviceService({
    required AuthRepository authRepository,
    required TokenStore tokenStore,
    Future<String?> Function()? getTokenFn,
    Stream<String> Function()? onTokenRefreshStreamFn,
    TargetPlatform? platformOverride,
    bool? isFirebaseAvailableOverride,
  })  : _authRepository = authRepository,
        _tokenStore = tokenStore,
        _getTokenFn = getTokenFn,
        _onTokenRefreshStreamFn = onTokenRefreshStreamFn,
        _platformOverride = platformOverride,
        _isFirebaseAvailableOverride = isFirebaseAvailableOverride;

  final AuthRepository _authRepository;
  final TokenStore _tokenStore;
  final Future<String?> Function()? _getTokenFn;
  final Stream<String> Function()? _onTokenRefreshStreamFn;
  final TargetPlatform? _platformOverride;
  final bool? _isFirebaseAvailableOverride;

  StreamSubscription<String>? _refreshSubscription;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    final platform = _platformOverride ?? defaultTargetPlatform;
    return platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  }

  String get _apiPlatform {
    final platform = _platformOverride ?? defaultTargetPlatform;
    return platform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  bool get _isFirebaseAvailable =>
      _isFirebaseAvailableOverride ?? (!kIsWeb && Firebase.apps.isNotEmpty);

  @override
  Future<void> registerCurrentDevice() async {
    if (!_isSupportedPlatform || !_isFirebaseAvailable) return;

    try {
      final token = _getTokenFn != null
          ? await _getTokenFn()
          // ignore: deprecated_member_use
          : await FirebaseMessaging.instance.getToken();

      if (token != null && token.trim().isNotEmpty) {
        await _registerToken(token.trim());
      }
      _startRefreshListener();
    } catch (e) {
      debugPrint('FcmDeviceService.registerCurrentDevice skipped: $e');
    }
  }

  Future<void> _registerToken(String token) async {
    final res = await _authRepository.registerDevice(
      token: token,
      platform: _apiPlatform,
    );
    if (res.isSuccess) {
      await _tokenStore.saveFcmToken(token);
    }
  }

  void _startRefreshListener() {
    if (_refreshSubscription != null) return;
    try {
      final stream = _onTokenRefreshStreamFn != null
          ? _onTokenRefreshStreamFn()
          // ignore: deprecated_member_use
          : FirebaseMessaging.instance.onTokenRefresh;
      _refreshSubscription = stream.listen((newToken) {
        final trimmed = newToken.trim();
        if (trimmed.isEmpty) return;
        // Only register refreshed tokens when the user is still signed in.
        if (_tokenStore.cachedToken == null ||
            _tokenStore.cachedToken!.isEmpty) {
          return;
        }
        unawaited(_registerToken(trimmed));
      });
    } catch (e) {
      debugPrint('FcmDeviceService.onTokenRefresh listener failed: $e');
    }
  }

  @override
  Future<void> unregisterCurrentDevice() async {
    await _refreshSubscription?.cancel();
    _refreshSubscription = null;

    try {
      String? token = await _tokenStore.getFcmToken();
      if ((token == null || token.isEmpty) &&
          _isSupportedPlatform &&
          _isFirebaseAvailable) {
        token = _getTokenFn != null
            ? await _getTokenFn()
            // ignore: deprecated_member_use
            : await FirebaseMessaging.instance.getToken();
      }
      if (token != null && token.trim().isNotEmpty) {
        await _authRepository.unregisterDevice(token: token.trim());
      }
    } catch (e) {
      debugPrint('FcmDeviceService.unregisterCurrentDevice ignored: $e');
    } finally {
      await _tokenStore.clearFcmToken();
    }
  }

  @override
  Future<void> dispose() async {
    await _refreshSubscription?.cancel();
    _refreshSubscription = null;
  }
}

final fcmDeviceServiceProvider = Provider<FcmDeviceService>((ref) {
  final service = FirebaseFcmDeviceService(
    authRepository: ref.watch(authRepositoryProvider),
    tokenStore: ref.watch(tokenStoreProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
