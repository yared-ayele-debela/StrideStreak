import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal key-value interface over secure storage for testability.
abstract interface class SecureKeyValueStorage {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
}

/// Production [SecureKeyValueStorage] backed by [FlutterSecureStorage]:
/// - Android: `encryptedSharedPreferences: true`
/// - iOS: `KeychainAccessibility.first_unlock_this_device`
class FlutterSecureStorageAdapter implements SecureKeyValueStorage {
  FlutterSecureStorageAdapter({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              // ignore: deprecated_member_use
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      // Recover cleanly from corrupted Android Keystore / Tink keys on reinstall.
      debugPrint('FlutterSecureStorageAdapter.read recovery for $key: $e');
      try {
        await _storage.delete(key: key);
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// In-memory [SecureKeyValueStorage] useful for tests and mock mode.
class InMemorySecureStorage implements SecureKeyValueStorage {
  final Map<String, String> _store = <String, String>{};

  @override
  Future<String?> read({required String key}) async => _store[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _store[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _store.remove(key);
  }
}

/// Manages the Sanctum Bearer token, current user ID, and last-known user JSON
/// with an in-memory cache so HTTP interceptors do not hit platform secure
/// storage on every request.
///
/// Also handles iOS Keychain persistence across uninstall/reinstall by checking
/// a [SharedPreferences] first-launch sentinel and clearing stale tokens on
/// fresh installs while preserving settings like theme and language.
class TokenStore {
  TokenStore({
    SecureKeyValueStorage? storage,
    Future<SharedPreferences> Function()? sharedPreferencesLoader,
    bool? enableFreshInstallKeychainCheck,
  })  : _storage = storage ?? FlutterSecureStorageAdapter(),
        _sharedPreferencesLoader =
            sharedPreferencesLoader ?? SharedPreferences.getInstance,
        _enableFreshInstallKeychainCheck = enableFreshInstallKeychainCheck ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.iOS ||
                    defaultTargetPlatform == TargetPlatform.macOS));

  static const String tokenKey = 'stridestreak_auth_token';
  static const String userIdKey = 'stridestreak_auth_user_id';
  static const String lastKnownUserKey = 'stridestreak_last_known_user';
  static const String fcmTokenKey = 'stridestreak_registered_fcm_token';
  static const String hasLaunchedBeforeKey = 'stridestreak_has_launched_before';

  final SecureKeyValueStorage _storage;
  final Future<SharedPreferences> Function() _sharedPreferencesLoader;
  final bool _enableFreshInstallKeychainCheck;

  bool _hydrated = false;
  bool _freshInstallChecked = false;
  String? _cachedToken;
  int? _cachedUserId;
  Map<String, dynamic>? _cachedLastKnownUser;
  String? _cachedFcmToken;

  /// Synchronous in-memory token for hot-path request interception.
  String? get cachedToken => _cachedToken;

  /// Synchronous in-memory user ID if hydrated.
  int? get cachedUserId => _cachedUserId;

  /// Synchronous in-memory last known user map if hydrated.
  Map<String, dynamic>? get cachedLastKnownUser => _cachedLastKnownUser;

  /// Whether the in-memory cache has been populated from secure storage.
  bool get isHydrated => _hydrated;

  /// Clears stale iOS Keychain entries on the first launch after an install.
  ///
  /// On iOS, Keychain items survive app uninstall while `UserDefaults`
  /// (`SharedPreferences`) is wiped. Detecting the missing sentinel guarantees
  /// a freshly installed app never inherits an old session token.
  Future<void> ensureFreshInstallClean() async {
    if (_freshInstallChecked) return;
    _freshInstallChecked = true;
    if (!_enableFreshInstallKeychainCheck) return;

    try {
      final prefs = await _sharedPreferencesLoader();
      final hasLaunchedBefore = prefs.getBool(hasLaunchedBeforeKey) ?? false;
      if (!hasLaunchedBefore) {
        await clearSession();
        await clearFcmToken();
        await prefs.setBool(hasLaunchedBeforeKey, true);
      }
    } catch (e) {
      debugPrint('TokenStore.ensureFreshInstallClean skipped: $e');
    }
  }

  /// Hydrates the in-memory cache from secure storage once.
  Future<void> hydrate() async {
    if (_hydrated) return;
    await ensureFreshInstallClean();
    try {
      _cachedToken = await _storage.read(key: tokenKey);
      final rawId = await _storage.read(key: userIdKey);
      _cachedUserId = rawId != null ? int.tryParse(rawId) : null;
      final rawUser = await _storage.read(key: lastKnownUserKey);
      if (rawUser != null && rawUser.isNotEmpty) {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map<String, dynamic>) {
          _cachedLastKnownUser = decoded;
        }
      }
      _cachedFcmToken = await _storage.read(key: fcmTokenKey);
    } catch (e) {
      debugPrint('TokenStore.hydrate failed: $e');
    } finally {
      _hydrated = true;
    }
  }

  /// Returns the cached Bearer token, hydrating from secure storage on first call.
  Future<String?> getToken() async {
    if (!_hydrated) {
      await hydrate();
    }
    return _cachedToken;
  }

  /// Persists the Bearer token and updates the in-memory cache immediately.
  Future<void> saveToken(String token) async {
    _cachedToken = token;
    _hydrated = true;
    try {
      await _storage.write(key: tokenKey, value: token);
    } catch (e) {
      debugPrint('TokenStore.saveToken failed: $e');
    }
  }

  /// Returns the cached user ID.
  Future<int?> getUserId() async {
    if (!_hydrated) {
      await hydrate();
    }
    return _cachedUserId;
  }

  /// Persists the authenticated user ID and last-known user JSON snapshot.
  Future<void> saveUserSnapshot({
    required int userId,
    required Map<String, dynamic> userJson,
  }) async {
    _cachedUserId = userId;
    _cachedLastKnownUser = Map<String, dynamic>.from(userJson);
    _hydrated = true;
    try {
      await _storage.write(key: userIdKey, value: userId.toString());
      await _storage.write(
        key: lastKnownUserKey,
        value: jsonEncode(userJson),
      );
    } catch (e) {
      debugPrint('TokenStore.saveUserSnapshot failed: $e');
    }
  }

  /// Returns the last-known user JSON snapshot for fast/offline startup.
  Future<Map<String, dynamic>?> getLastKnownUser() async {
    if (!_hydrated) {
      await hydrate();
    }
    return _cachedLastKnownUser;
  }

  /// Saves the full authenticated session atomically in memory & storage.
  Future<void> saveSession({
    required String token,
    required int userId,
    required Map<String, dynamic> userJson,
  }) async {
    await saveToken(token);
    await saveUserSnapshot(userId: userId, userJson: userJson);
  }

  /// Returns the last registered FCM device token, if any.
  Future<String?> getFcmToken() async {
    if (!_hydrated) {
      await hydrate();
    }
    return _cachedFcmToken;
  }

  Future<void> saveFcmToken(String fcmToken) async {
    _cachedFcmToken = fcmToken;
    try {
      await _storage.write(key: fcmTokenKey, value: fcmToken);
    } catch (e) {
      debugPrint('TokenStore.saveFcmToken failed: $e');
    }
  }

  Future<void> clearFcmToken() async {
    _cachedFcmToken = null;
    try {
      await _storage.delete(key: fcmTokenKey);
    } catch (e) {
      debugPrint('TokenStore.clearFcmToken failed: $e');
    }
  }

  /// Clears the Bearer token, user ID, and last-known user snapshot.
  ///
  /// Intentionally leaves app settings (theme, language, first-launch flag)
  /// untouched.
  Future<void> clearSession() async {
    _cachedToken = null;
    _cachedUserId = null;
    _cachedLastKnownUser = null;
    _hydrated = true;
    try {
      await _storage.delete(key: tokenKey);
      await _storage.delete(key: userIdKey);
      await _storage.delete(key: lastKnownUserKey);
    } catch (e) {
      debugPrint('TokenStore.clearSession failed: $e');
    }
  }
}

bool _isWidgetTestBinding() {
  try {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('TestWidgetsFlutterBinding');
  } catch (_) {
    return false;
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) {
  if (_isWidgetTestBinding()) {
    return TokenStore(
      storage: InMemorySecureStorage(),
      enableFreshInstallKeychainCheck: false,
    );
  }
  return TokenStore();
});
