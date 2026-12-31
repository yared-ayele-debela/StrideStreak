import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/result.dart';

@immutable
class ApiSessionToken {
  const ApiSessionToken({
    required this.id,
    required this.name,
    this.lastUsedAt,
    this.createdAt,
    this.expiresAt,
    this.isCurrent = false,
  });

  final int id;
  final String name;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool isCurrent;

  factory ApiSessionToken.fromJson(Map<String, dynamic> json) {
    final lastUsedRaw = json['last_used_at'] as String?;
    final createdRaw = json['created_at'] as String?;
    final expiresRaw = json['expires_at'] as String?;
    return ApiSessionToken(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['device_name'] ?? json['name'] as String?) ?? 'mobile-api',
      lastUsedAt: lastUsedRaw != null
          ? DateTime.tryParse(lastUsedRaw)?.toUtc()
          : null,
      createdAt: createdRaw != null
          ? DateTime.tryParse(createdRaw)?.toUtc()
          : null,
      expiresAt: expiresRaw != null
          ? DateTime.tryParse(expiresRaw)?.toUtc()
          : null,
      isCurrent: json['is_current'] as bool? ?? false,
    );
  }
}

@immutable
class ApiLegalVersions {
  const ApiLegalVersions({
    required this.termsVersion,
    required this.privacyVersion,
    this.minSupportedVersion,
    this.effectiveDate,
    this.termsUrl,
    this.privacyUrl,
  });

  final String termsVersion;
  final String privacyVersion;
  final String? minSupportedVersion;
  final String? effectiveDate;
  final String? termsUrl;
  final String? privacyUrl;

  factory ApiLegalVersions.fromJson(Map<String, dynamic> json) {
    final data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    return ApiLegalVersions(
      termsVersion: (data['terms_version'] as String?) ?? '1.0',
      privacyVersion: (data['privacy_version'] as String?) ?? '1.0',
      minSupportedVersion: data['min_supported_version'] as String?,
      effectiveDate: data['effective_date'] as String?,
      termsUrl: data['terms_url'] as String?,
      privacyUrl: data['privacy_url'] as String?,
    );
  }
}

abstract interface class SettingsRepository {
  Future<Result<String>> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  });

  Future<Result<String>> requestEmailChange({
    required String newEmail,
    String? password,
  });

  Future<Result<String>> confirmEmailChange({required String token});

  Future<Result<List<ApiSessionToken>>> getSessions({CancelToken? cancelToken});
  Future<Result<void>> revokeSession(int tokenId);

  Future<Result<String>> deleteAccount({String? password, String? idToken});
  Future<Result<String>> requestDataExport();

  Future<Result<ApiLegalVersions>> getLegalVersions({CancelToken? cancelToken});
  Future<Result<void>> recordConsent({
    required String termsVersion,
    required String privacyVersion,
  });

  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  });
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> payload,
  );
}

class RemoteSettingsRepository implements SettingsRepository {
  const RemoteSettingsRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<String>> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/me/change-password',
        data: <String, dynamic>{
          'current_password': currentPassword,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );
      return (res.data?['message'] as String?) ?? 'Password updated.';
    });
  }

  @override
  Future<Result<String>> requestEmailChange({
    required String newEmail,
    String? password,
  }) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/me/change-email',
        data: <String, dynamic>{
          'email': newEmail.trim().toLowerCase(),
          if (password != null && password.isNotEmpty)
            'current_password': password,
        },
      );
      return (res.data?['message'] as String?) ??
          'Confirmation link sent to your new email.';
    });
  }

  @override
  Future<Result<String>> confirmEmailChange({required String token}) {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>(
        '/me/change-email/confirm',
        data: <String, dynamic>{'token': token},
        options: ApiClient.publicOptions(),
      );
      return (res.data?['message'] as String?) ?? 'Email updated.';
    });
  }

  @override
  Future<Result<List<ApiSessionToken>>> getSessions({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/me/sessions',
        cancelToken: cancelToken,
      );
      final list = res.data?['data'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map(
              (m) => ApiSessionToken.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false);
      }
      return const <ApiSessionToken>[];
    });
  }

  @override
  Future<Result<void>> revokeSession(int tokenId) =>
      guard(() => _api.delete<void>('/me/sessions/$tokenId'));

  @override
  Future<Result<String>> deleteAccount({String? password, String? idToken}) {
    return guard(() async {
      final res = await _api.delete<Map<String, dynamic>>(
        '/me',
        data: <String, dynamic>{
          if (password != null && password.isNotEmpty) 'password': password,
          if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
        },
      );
      return (res.data?['message'] as String?) ??
          'Account deletion scheduled (7-day grace period).';
    });
  }

  @override
  Future<Result<String>> requestDataExport() {
    return guard(() async {
      final res = await _api.post<Map<String, dynamic>>('/me/export');
      return (res.data?['message'] as String?) ??
          'Your data export has been queued.';
    });
  }

  @override
  Future<Result<ApiLegalVersions>> getLegalVersions({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/legal/versions',
        options: ApiClient.publicOptions(),
        cancelToken: cancelToken,
      );
      return ApiLegalVersions.fromJson(res.data ?? const <String, dynamic>{});
    });
  }

  @override
  Future<Result<void>> recordConsent({
    required String termsVersion,
    required String privacyVersion,
  }) {
    return guard(() async {
      await _api.post<void>(
        '/me/consent',
        data: <String, dynamic>{
          'terms_version': termsVersion,
          'privacy_version': privacyVersion,
        },
      );
    });
  }

  @override
  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  }) {
    return guard(() async {
      final res = await _api.get<Map<String, dynamic>>(
        '/me/notification-settings',
        cancelToken: cancelToken,
      );
      final data = res.data?['data'] ?? res.data;
      return data is Map
          ? data.map((k, v) => MapEntry(k.toString(), v))
          : const <String, dynamic>{};
    });
  }

  @override
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> payload,
  ) {
    return guard(() async {
      final res = await _api.patch<Map<String, dynamic>>(
        '/me/notification-settings',
        data: payload,
      );
      final data = res.data?['data'] ?? res.data;
      return data is Map
          ? data.map((k, v) => MapEntry(k.toString(), v))
          : const <String, dynamic>{};
    });
  }
}

class MockSettingsRepository implements SettingsRepository {
  const MockSettingsRepository();

  @override
  Future<Result<String>> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async => const Success('Password updated.');

  @override
  Future<Result<String>> requestEmailChange({
    required String newEmail,
    String? password,
  }) async => const Success('Confirmation email sent.');

  @override
  Future<Result<String>> confirmEmailChange({required String token}) async =>
      const Success('Email updated.');

  @override
  Future<Result<List<ApiSessionToken>>> getSessions({
    CancelToken? cancelToken,
  }) async => const Success(<ApiSessionToken>[]);

  @override
  Future<Result<void>> revokeSession(int tokenId) async => const Success(null);

  @override
  Future<Result<String>> deleteAccount({
    String? password,
    String? idToken,
  }) async => const Success('Account scheduled for deletion.');

  @override
  Future<Result<String>> requestDataExport() async =>
      const Success('Export queued.');

  @override
  Future<Result<ApiLegalVersions>> getLegalVersions({
    CancelToken? cancelToken,
  }) async => const Success(
    ApiLegalVersions(termsVersion: '1.0', privacyVersion: '1.0'),
  );

  @override
  Future<Result<void>> recordConsent({
    required String termsVersion,
    required String privacyVersion,
  }) async => const Success(null);

  @override
  Future<Result<Map<String, dynamic>>> getNotificationSettings({
    CancelToken? cancelToken,
  }) async => const Success(<String, dynamic>{});

  @override
  Future<Result<Map<String, dynamic>>> updateNotificationSettings(
    Map<String, dynamic> payload,
  ) async => Success(payload);
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return RemoteSettingsRepository(ref.watch(apiClientProvider));
});
