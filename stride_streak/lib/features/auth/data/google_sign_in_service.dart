import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/app_exception.dart';

/// Abstraction over Google Sign-In so controllers can be tested without native
/// platform channels.
abstract interface class GoogleSignInService {
  /// Triggers interactive Google Sign-In and returns the Google `id_token`,
  /// or `null` if the user cancelled the flow.
  Future<String?> obtainIdToken();

  Future<void> signOut();
}

/// Production implementation using `google_sign_in` v7 (`GoogleSignIn.instance`).
class GoogleSignInV7Service implements GoogleSignInService {
  GoogleSignInV7Service({this.serverClientId});

  final String? serverClientId;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
    _initialized = true;
  }

  @override
  Future<String?> obtainIdToken() async {
    try {
      await _ensureInitialized();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const UnknownException(
          message: 'Google Sign-In is not supported on this platform.',
          code: 'GOOGLE_SIGN_IN_UNSUPPORTED',
        );
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const UnknownException(
          message: 'Google did not return an ID token. Please try again.',
          code: 'GOOGLE_MISSING_ID_TOKEN',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw UnknownException(
        message: e.description ?? 'Google sign-in failed. Please try again.',
        code: 'GOOGLE_SIGN_IN_ERROR',
        cause: e,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw UnknownException(
        message: 'Google sign-in failed. Please try again.',
        code: 'GOOGLE_SIGN_IN_ERROR',
        cause: e,
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      if (!_initialized) return;
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('GoogleSignIn.signOut ignored: $e');
    }
  }
}

final googleSignInServiceProvider = Provider<GoogleSignInService>((ref) {
  final config = ref.watch(appConfigProvider);
  return GoogleSignInV7Service(serverClientId: config.googleServerClientId);
});
