// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_User _$UserFromJson(Map<String, dynamic> json) => _User(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  username: json['username'] as String?,
  email: json['email'] as String,
  avatarPath: json['avatar_path'] as String?,
  avatarUrl: json['avatar_url'] as String?,
  bio: json['bio'] as String?,
  dailyGoal: (json['daily_goal'] as num?)?.toInt() ?? 8000,
  dailyStepGoal: (json['daily_step_goal'] as num?)?.toInt() ?? 8000,
  timezone: json['timezone'] as String? ?? 'UTC',
  isPrivate: json['is_private'] as bool? ?? false,
  followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
  followingCount: (json['following_count'] as num?)?.toInt() ?? 0,
  onboardingCompletedAt: const UtcDateTimeConverter().fromJson(
    json['onboarding_completed_at'] as String?,
  ),
  lastSeenAt: const UtcDateTimeConverter().fromJson(
    json['last_seen_at'] as String?,
  ),
  createdAt: const UtcDateTimeConverter().fromJson(
    json['created_at'] as String?,
  ),
);

Map<String, dynamic> _$UserToJson(_User instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'username': instance.username,
  'email': instance.email,
  'avatar_path': instance.avatarPath,
  'avatar_url': instance.avatarUrl,
  'bio': instance.bio,
  'daily_goal': instance.dailyGoal,
  'daily_step_goal': instance.dailyStepGoal,
  'timezone': instance.timezone,
  'is_private': instance.isPrivate,
  'followers_count': instance.followersCount,
  'following_count': instance.followingCount,
  'onboarding_completed_at': const UtcDateTimeConverter().toJson(
    instance.onboardingCompletedAt,
  ),
  'last_seen_at': const UtcDateTimeConverter().toJson(instance.lastSeenAt),
  'created_at': const UtcDateTimeConverter().toJson(instance.createdAt),
};
