// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AuthResponse _$AuthResponseFromJson(Map<String, dynamic> json) =>
    _AuthResponse(
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      token: json['token'] as String,
      isNewUser: json['is_new_user'] as bool? ?? false,
      restoredFromDeletion: json['restored_from_deletion'] as bool? ?? false,
    );

Map<String, dynamic> _$AuthResponseToJson(_AuthResponse instance) =>
    <String, dynamic>{
      'user': instance.user,
      'token': instance.token,
      'is_new_user': instance.isNewUser,
      'restored_from_deletion': instance.restoredFromDeletion,
    };
