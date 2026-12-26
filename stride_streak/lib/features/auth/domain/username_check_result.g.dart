// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'username_check_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UsernameCheckResult _$UsernameCheckResultFromJson(Map<String, dynamic> json) =>
    _UsernameCheckResult(
      username: json['username'] as String,
      available: json['available'] as bool,
      reason: json['reason'] as String?,
    );

Map<String, dynamic> _$UsernameCheckResultToJson(
  _UsernameCheckResult instance,
) => <String, dynamic>{
  'username': instance.username,
  'available': instance.available,
  'reason': instance.reason,
};
