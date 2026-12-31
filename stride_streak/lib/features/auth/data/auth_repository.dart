import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/app_exception.dart';
import '../../../core/network/result.dart';
import '../domain/auth_response.dart';
import '../domain/user.dart';
import '../domain/username_check_result.dart';

/// Legacy exception kept for backwards compatibility with mock callers.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contract for authentication, current-user profile, avatar, onboarding,
/// username availability, and FCM device token endpoints.
abstract interface class AuthRepository {
  Future<Result<AuthResponse>> register({
    required String email,
    required String password,
    String? name,
    String? timezone,
  });

  Future<Result<AuthResponse>> login({
    required String email,
    required String password,
    String? deviceName,
  });

  Future<Result<AuthResponse>> loginWithGoogle({required String idToken});

  Future<Result<void>> logout();

  Future<Result<String>> forgotPassword({required String email});

  Future<Result<String>> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  });

  Future<Result<User>> getMe();

  Future<Result<User>> updateMe({
    String? name,
    String? username,
    String? bio,
    int? dailyGoal,
    String? timezone,
    bool? isPrivate,
  });

  Future<Result<UsernameCheckResult>> checkUsername({
    required String username,
    CancelToken? cancelToken,
  });

  Future<Result<User>> uploadAvatar({
    required Uint8List bytes,
    String filename = 'avatar.jpg',
    ProgressCallback? onSendProgress,
  });

  Future<Result<User>> completeOnboarding({
    required String username,
    required int dailyGoal,
    String? bio,
    String? timezone,
  });

  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  });

  Future<Result<void>> unregisterDevice({required String token});
}

/// Production [AuthRepository] communicating with StrideStreak's Laravel 11
/// `/api/v1` endpoints via [ApiClient] and [guard].
class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<AuthResponse>> register({
    required String email,
    required String password,
    String? name,
    String? timezone,
  }) {
    return guard(() async {
      final normalizedEmail = email.trim().toLowerCase();
      final resolvedName = (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : _deriveNameFromEmail(normalizedEmail);

      final payload = <String, dynamic>{
        'name': resolvedName,
        'email': normalizedEmail,
        'password': password,
        if (timezone != null && timezone.trim().isNotEmpty)
          'timezone': timezone.trim(),
      };

      final response = await _api.post<Map<String, dynamic>>(
        '/auth/register',
        data: payload,
        options: ApiClient.publicOptions(),
      );
      return AuthResponse.fromJson(_requireMap(response.data));
    });
  }

  @override
  Future<Result<AuthResponse>> login({
    required String email,
    required String password,
    String? deviceName,
  }) {
    return guard(() async {
      final payload = <String, dynamic>{
        'email': email.trim().toLowerCase(),
        'password': password,
        if (deviceName != null && deviceName.isNotEmpty)
          'device_name': deviceName,
      };

      final response = await _api.post<Map<String, dynamic>>(
        '/auth/login',
        data: payload,
        options: ApiClient.publicOptions(),
      );
      return AuthResponse.fromJson(_requireMap(response.data));
    });
  }

  @override
  Future<Result<AuthResponse>> loginWithGoogle({required String idToken}) {
    return guard(() async {
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/google',
        data: <String, dynamic>{'id_token': idToken},
        options: ApiClient.publicOptions(),
      );
      return AuthResponse.fromJson(_requireMap(response.data));
    });
  }

  @override
  Future<Result<void>> logout() {
    return guard(() async {
      await _api.post<Map<String, dynamic>>('/auth/logout');
    });
  }

  @override
  Future<Result<String>> forgotPassword({required String email}) {
    return guard(() async {
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/forgot-password',
        data: <String, dynamic>{'email': email.trim().toLowerCase()},
        options: ApiClient.publicOptions(),
      );
      final map = _requireMap(response.data);
      return (map['message'] as String?) ??
          'If an account exists for that email, a password reset link has been queued.';
    });
  }

  @override
  Future<Result<String>> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) {
    return guard(() async {
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/reset-password',
        data: <String, dynamic>{
          'token': token,
          'email': email.trim().toLowerCase(),
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
        options: ApiClient.publicOptions(),
      );
      final map = _requireMap(response.data);
      return (map['message'] as String?) ?? 'Password has been reset.';
    });
  }

  @override
  Future<Result<User>> getMe() {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>('/me');
      return User.fromJson(_unwrapDataMap(response.data));
    });
  }

  @override
  Future<Result<User>> updateMe({
    String? name,
    String? username,
    String? bio,
    int? dailyGoal,
    String? timezone,
    bool? isPrivate,
  }) {
    return guard(() async {
      final payload = <String, dynamic>{
        if (name != null) 'name': name.trim(),
        if (username != null) 'username': username.trim(),
        if (bio != null) 'bio': bio.trim(),
        if (dailyGoal != null) 'daily_goal': dailyGoal,
        if (timezone != null) 'timezone': timezone.trim(),
        if (isPrivate != null) 'is_private': isPrivate,
      };
      final response = await _api.patch<Map<String, dynamic>>(
        '/me',
        data: payload,
      );
      return User.fromJson(_unwrapDataMap(response.data));
    });
  }

  @override
  Future<Result<UsernameCheckResult>> checkUsername({
    required String username,
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final response = await _api.get<Map<String, dynamic>>(
        '/usernames/check',
        queryParameters: <String, dynamic>{'username': username.trim()},
        cancelToken: cancelToken,
      );
      return UsernameCheckResult.fromJson(_unwrapDataMap(response.data));
    });
  }

  @override
  Future<Result<User>> uploadAvatar({
    required Uint8List bytes,
    String filename = 'avatar.jpg',
    ProgressCallback? onSendProgress,
  }) {
    return guard(() async {
      final lower = filename.toLowerCase();
      final mediaType = lower.endsWith('.png')
          ? DioMediaType('image', 'png')
          : lower.endsWith('.webp')
              ? DioMediaType('image', 'webp')
              : DioMediaType('image', 'jpeg');
      final formData = FormData.fromMap(<String, dynamic>{
        'avatar': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: mediaType,
        ),
      });

      final response = await _api.post<Map<String, dynamic>>(
        '/me/avatar',
        data: formData,
        onSendProgress: onSendProgress,
      );
      return User.fromJson(_unwrapDataMap(response.data));
    });
  }

  @override
  Future<Result<User>> completeOnboarding({
    required String username,
    required int dailyGoal,
    String? bio,
    String? timezone,
  }) {
    return guard(() async {
      final payload = <String, dynamic>{
        'username': username.trim(),
        'daily_goal': dailyGoal,
        if (bio != null) 'bio': bio.trim().isEmpty ? null : bio.trim(),
        if (timezone != null && timezone.trim().isNotEmpty)
          'timezone': timezone.trim(),
      };
      final response = await _api.post<Map<String, dynamic>>(
        '/me/onboarding/complete',
        data: payload,
      );
      return User.fromJson(_unwrapDataMap(response.data));
    });
  }

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) {
    return guard(() async {
      await _api.post<Map<String, dynamic>>(
        '/devices',
        data: <String, dynamic>{'token': token, 'platform': platform},
        options: ApiClient.idempotentOptions(),
      );
    });
  }

  @override
  Future<Result<void>> unregisterDevice({required String token}) {
    return guard(() async {
      final encoded = Uri.encodeComponent(token);
      await _api.delete<void>('/devices/$encoded');
    });
  }

  static Map<String, dynamic> _requireMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    throw const UnknownException(message: 'Unexpected response format.');
  }

  static Map<String, dynamic> _unwrapDataMap(Object? raw) {
    final map = _requireMap(raw);
    final inner = map['data'];
    if (inner is Map<String, dynamic>) return inner;
    if (inner is Map) {
      return inner.map((k, v) => MapEntry(k.toString(), v));
    }
    return map;
  }

  static String _deriveNameFromEmail(String email) {
    final localPart = email.split('@').first;
    final cleaned = localPart
        .replaceAll(RegExp(r'[^a-zA-Z0-9._\-\s]'), ' ')
        .replaceAll(RegExp(r'[._\-]+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Walker';
    final words = cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + (w.length > 1 ? w.substring(1) : ''))
        .join(' ');
    return words.length > 80 ? words.substring(0, 80) : words;
  }
}

/// Offline / `--dart-define=USE_MOCKS=true` mock repository preserving the
/// existing preview behavior (`fail@test.com` returns an auth error).
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({this.delay = const Duration(milliseconds: 500)});

  static const String failingTestEmail = 'fail@test.com';
  static const Set<String> _takenUsernames = <String>{
    'admin',
    'stridestreak',
    'taken_user',
  };

  final Duration delay;
  User? _currentUser;

  @override
  Future<Result<AuthResponse>> register({
    required String email,
    required String password,
    String? name,
    String? timezone,
  }) async {
    await Future<void>.delayed(delay);
    final normalized = email.trim().toLowerCase();
    if (normalized == failingTestEmail) {
      return const Failure<AuthResponse>(
        UnauthorizedException(
          message:
              'We couldn\'t verify that account. Try a different email or password.',
          code: 'INVALID_CREDENTIALS',
        ),
      );
    }

    final user = User(
      id: 1,
      name: (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : RemoteAuthRepository._deriveNameFromEmail(normalized),
      email: normalized,
      timezone: timezone ?? 'UTC',
      createdAt: DateTime.now().toUtc(),
    );
    _currentUser = user;
    return Success<AuthResponse>(
      AuthResponse(user: user, token: 'mock_sanctum_token', isNewUser: true),
    );
  }

  @override
  Future<Result<AuthResponse>> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    await Future<void>.delayed(delay);
    final normalized = email.trim().toLowerCase();
    if (normalized == failingTestEmail) {
      return const Failure<AuthResponse>(
        UnauthorizedException(
          message:
              'We couldn\'t verify that account. Try a different email or password.',
          code: 'INVALID_CREDENTIALS',
        ),
      );
    }

    final user = _currentUser?.email == normalized
        ? _currentUser!
        : User(
            id: 1,
            name: RemoteAuthRepository._deriveNameFromEmail(normalized),
            email: normalized,
            createdAt: DateTime.now().toUtc(),
          );
    _currentUser = user;
    return Success<AuthResponse>(
      AuthResponse(user: user, token: 'mock_sanctum_token'),
    );
  }

  @override
  Future<Result<AuthResponse>> loginWithGoogle({required String idToken}) async {
    await Future<void>.delayed(delay);
    final user = User(
      id: 1,
      name: 'Google Walker',
      email: 'walker@stridestreak.app',
      createdAt: DateTime.now().toUtc(),
    );
    _currentUser = user;
    return Success<AuthResponse>(
      AuthResponse(user: user, token: 'mock_google_sanctum_token'),
    );
  }

  @override
  Future<Result<void>> logout() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    _currentUser = null;
    return const Success<void>(null);
  }

  @override
  Future<Result<String>> forgotPassword({required String email}) async {
    await Future<void>.delayed(delay);
    return const Success<String>(
      'If an account exists for that email, a password reset link has been queued.',
    );
  }

  @override
  Future<Result<String>> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    await Future<void>.delayed(delay);
    return const Success<String>('Password has been reset.');
  }

  @override
  Future<Result<User>> getMe() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final user = _currentUser ??
        User(
          id: 1,
          name: 'Mock Walker',
          username: 'sunny_strider',
          email: 'walker@stridestreak.app',
          onboardingCompletedAt: DateTime.now().toUtc(),
          createdAt: DateTime.now().toUtc(),
        );
    _currentUser = user;
    return Success<User>(user);
  }

  @override
  Future<Result<User>> updateMe({
    String? name,
    String? username,
    String? bio,
    int? dailyGoal,
    String? timezone,
    bool? isPrivate,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final base = _currentUser ??
        const User(id: 1, name: 'Mock Walker', email: 'walker@stridestreak.app');
    final updated = base.copyWith(
      name: name ?? base.name,
      username: username ?? base.username,
      bio: bio ?? base.bio,
      dailyGoal: dailyGoal ?? base.dailyGoal,
      dailyStepGoal: dailyGoal ?? base.dailyStepGoal,
      timezone: timezone ?? base.timezone,
      isPrivate: isPrivate ?? base.isPrivate,
    );
    _currentUser = updated;
    return Success<User>(updated);
  }

  @override
  Future<Result<UsernameCheckResult>> checkUsername({
    required String username,
    CancelToken? cancelToken,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (cancelToken?.isCancelled == true) {
      return const Failure<UsernameCheckResult>(
        UnknownException(message: 'Request was cancelled.', code: 'CANCELLED'),
      );
    }
    final normalized = username.trim().toLowerCase();
    if (_takenUsernames.contains(normalized)) {
      return Success<UsernameCheckResult>(
        UsernameCheckResult(
          username: normalized,
          available: false,
          reason: 'This username is already taken.',
        ),
      );
    }
    return Success<UsernameCheckResult>(
      UsernameCheckResult(username: normalized, available: true),
    );
  }

  @override
  Future<Result<User>> uploadAvatar({
    required Uint8List bytes,
    String filename = 'avatar.jpg',
    ProgressCallback? onSendProgress,
  }) async {
    final total = bytes.isNotEmpty ? bytes.length : 100;
    onSendProgress?.call((total * 0.4).round(), total);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    onSendProgress?.call(total, total);

    final base = _currentUser ??
        const User(id: 1, name: 'Mock Walker', email: 'walker@stridestreak.app');
    final updated = base.copyWith(
      avatarPath: 'avatars/mock.jpg',
      avatarUrl: 'https://cdn.stridestreak.app/avatars/mock.jpg',
    );
    _currentUser = updated;
    return Success<User>(updated);
  }

  @override
  Future<Result<User>> completeOnboarding({
    required String username,
    required int dailyGoal,
    String? bio,
    String? timezone,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final base = _currentUser ??
        const User(id: 1, name: 'Mock Walker', email: 'walker@stridestreak.app');
    final updated = base.copyWith(
      username: username.trim().toLowerCase(),
      dailyGoal: dailyGoal,
      dailyStepGoal: dailyGoal,
      bio: bio,
      timezone: timezone ?? base.timezone,
      onboardingCompletedAt: DateTime.now().toUtc(),
    );
    _currentUser = updated;
    return Success<User>(updated);
  }

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async {
    return const Success<void>(null);
  }

  @override
  Future<Result<void>> unregisterDevice({required String token}) async {
    return const Success<void>(null);
  }
}

/// Alias kept so existing tests referencing [FakeAuthRepository] keep working.
typedef FakeAuthRepository = MockAuthRepository;

/// Default [AuthRepository] uses the real Laravel API. When
/// `--dart-define=USE_MOCKS=true` is passed, `buildAppProviderOverrides`
/// overrides this provider with [MockAuthRepository].
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(ref.watch(apiClientProvider));
});
