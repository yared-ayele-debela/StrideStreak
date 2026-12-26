// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

import 'utc_date_time_converter.dart';

part 'user.freezed.dart';
part 'user.g.dart';

/// Authenticated user resource matching `UserResource` in `/openapi.json`.
///
/// All [DateTime] fields are normalized to UTC on deserialization. Convert to
/// local time via `.toLocal()` only in UI widgets.
@freezed
abstract class User with _$User {
  const User._();

  const factory User({
    required int id,
    required String name,
    String? username,
    required String email,
    @JsonKey(name: 'avatar_path') String? avatarPath,
    @JsonKey(name: 'avatar_url') String? avatarUrl,
    String? bio,
    @JsonKey(name: 'daily_goal') @Default(8000) int dailyGoal,
    @JsonKey(name: 'daily_step_goal') @Default(8000) int dailyStepGoal,
    @Default('UTC') String timezone,
    @JsonKey(name: 'is_private') @Default(false) bool isPrivate,
    @JsonKey(name: 'followers_count') @Default(0) int followersCount,
    @JsonKey(name: 'following_count') @Default(0) int followingCount,
    @JsonKey(name: 'onboarding_completed_at')
    @UtcDateTimeConverter()
    DateTime? onboardingCompletedAt,
    @JsonKey(name: 'last_seen_at')
    @UtcDateTimeConverter()
    DateTime? lastSeenAt,
    @JsonKey(name: 'created_at')
    @UtcDateTimeConverter()
    DateTime? createdAt,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  /// Whether the user has completed initial profile setup / onboarding.
  bool get isOnboardingComplete =>
      onboardingCompletedAt != null &&
      (username != null && username!.trim().isNotEmpty);

  /// Effective daily step goal preferring `dailyGoal` (fallback `dailyStepGoal`).
  int get effectiveDailyGoal => dailyGoal > 0 ? dailyGoal : dailyStepGoal;
}
