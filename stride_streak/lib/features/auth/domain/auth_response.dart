// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

import 'user.dart';

part 'auth_response.freezed.dart';
part 'auth_response.g.dart';

/// Response payload returned by `POST /auth/register`, `POST /auth/login`,
/// and `POST /auth/google`.
@freezed
abstract class AuthResponse with _$AuthResponse {
  const factory AuthResponse({
    required User user,
    required String token,
    @JsonKey(name: 'is_new_user') @Default(false) bool isNewUser,
    @JsonKey(name: 'restored_from_deletion')
    @Default(false)
    bool restoredFromDeletion,
  }) = _AuthResponse;

  factory AuthResponse.fromJson(Map<String, dynamic> json) =>
      _$AuthResponseFromJson(json);
}
