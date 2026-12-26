// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$User {

 int get id; String get name; String? get username; String get email;@JsonKey(name: 'avatar_path') String? get avatarPath;@JsonKey(name: 'avatar_url') String? get avatarUrl; String? get bio;@JsonKey(name: 'daily_goal') int get dailyGoal;@JsonKey(name: 'daily_step_goal') int get dailyStepGoal; String get timezone;@JsonKey(name: 'is_private') bool get isPrivate;@JsonKey(name: 'followers_count') int get followersCount;@JsonKey(name: 'following_count') int get followingCount;@JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter() DateTime? get onboardingCompletedAt;@JsonKey(name: 'last_seen_at')@UtcDateTimeConverter() DateTime? get lastSeenAt;@JsonKey(name: 'created_at')@UtcDateTimeConverter() DateTime? get createdAt;
/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserCopyWith<User> get copyWith => _$UserCopyWithImpl<User>(this as User, _$identity);

  /// Serializes this User to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is User&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.username, username) || other.username == username)&&(identical(other.email, email) || other.email == email)&&(identical(other.avatarPath, avatarPath) || other.avatarPath == avatarPath)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.dailyGoal, dailyGoal) || other.dailyGoal == dailyGoal)&&(identical(other.dailyStepGoal, dailyStepGoal) || other.dailyStepGoal == dailyStepGoal)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.isPrivate, isPrivate) || other.isPrivate == isPrivate)&&(identical(other.followersCount, followersCount) || other.followersCount == followersCount)&&(identical(other.followingCount, followingCount) || other.followingCount == followingCount)&&(identical(other.onboardingCompletedAt, onboardingCompletedAt) || other.onboardingCompletedAt == onboardingCompletedAt)&&(identical(other.lastSeenAt, lastSeenAt) || other.lastSeenAt == lastSeenAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,username,email,avatarPath,avatarUrl,bio,dailyGoal,dailyStepGoal,timezone,isPrivate,followersCount,followingCount,onboardingCompletedAt,lastSeenAt,createdAt);

@override
String toString() {
  return 'User(id: $id, name: $name, username: $username, email: $email, avatarPath: $avatarPath, avatarUrl: $avatarUrl, bio: $bio, dailyGoal: $dailyGoal, dailyStepGoal: $dailyStepGoal, timezone: $timezone, isPrivate: $isPrivate, followersCount: $followersCount, followingCount: $followingCount, onboardingCompletedAt: $onboardingCompletedAt, lastSeenAt: $lastSeenAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $UserCopyWith<$Res>  {
  factory $UserCopyWith(User value, $Res Function(User) _then) = _$UserCopyWithImpl;
@useResult
$Res call({
 int id, String name, String? username, String email,@JsonKey(name: 'avatar_path') String? avatarPath,@JsonKey(name: 'avatar_url') String? avatarUrl, String? bio,@JsonKey(name: 'daily_goal') int dailyGoal,@JsonKey(name: 'daily_step_goal') int dailyStepGoal, String timezone,@JsonKey(name: 'is_private') bool isPrivate,@JsonKey(name: 'followers_count') int followersCount,@JsonKey(name: 'following_count') int followingCount,@JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter() DateTime? onboardingCompletedAt,@JsonKey(name: 'last_seen_at')@UtcDateTimeConverter() DateTime? lastSeenAt,@JsonKey(name: 'created_at')@UtcDateTimeConverter() DateTime? createdAt
});




}
/// @nodoc
class _$UserCopyWithImpl<$Res>
    implements $UserCopyWith<$Res> {
  _$UserCopyWithImpl(this._self, this._then);

  final User _self;
  final $Res Function(User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? username = freezed,Object? email = null,Object? avatarPath = freezed,Object? avatarUrl = freezed,Object? bio = freezed,Object? dailyGoal = null,Object? dailyStepGoal = null,Object? timezone = null,Object? isPrivate = null,Object? followersCount = null,Object? followingCount = null,Object? onboardingCompletedAt = freezed,Object? lastSeenAt = freezed,Object? createdAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,avatarPath: freezed == avatarPath ? _self.avatarPath : avatarPath // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,dailyGoal: null == dailyGoal ? _self.dailyGoal : dailyGoal // ignore: cast_nullable_to_non_nullable
as int,dailyStepGoal: null == dailyStepGoal ? _self.dailyStepGoal : dailyStepGoal // ignore: cast_nullable_to_non_nullable
as int,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,followersCount: null == followersCount ? _self.followersCount : followersCount // ignore: cast_nullable_to_non_nullable
as int,followingCount: null == followingCount ? _self.followingCount : followingCount // ignore: cast_nullable_to_non_nullable
as int,onboardingCompletedAt: freezed == onboardingCompletedAt ? _self.onboardingCompletedAt : onboardingCompletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [User].
extension UserPatterns on User {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _User value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _User value)  $default,){
final _that = this;
switch (_that) {
case _User():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _User value)?  $default,){
final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String name,  String? username,  String email, @JsonKey(name: 'avatar_path')  String? avatarPath, @JsonKey(name: 'avatar_url')  String? avatarUrl,  String? bio, @JsonKey(name: 'daily_goal')  int dailyGoal, @JsonKey(name: 'daily_step_goal')  int dailyStepGoal,  String timezone, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'followers_count')  int followersCount, @JsonKey(name: 'following_count')  int followingCount, @JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter()  DateTime? onboardingCompletedAt, @JsonKey(name: 'last_seen_at')@UtcDateTimeConverter()  DateTime? lastSeenAt, @JsonKey(name: 'created_at')@UtcDateTimeConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.name,_that.username,_that.email,_that.avatarPath,_that.avatarUrl,_that.bio,_that.dailyGoal,_that.dailyStepGoal,_that.timezone,_that.isPrivate,_that.followersCount,_that.followingCount,_that.onboardingCompletedAt,_that.lastSeenAt,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String name,  String? username,  String email, @JsonKey(name: 'avatar_path')  String? avatarPath, @JsonKey(name: 'avatar_url')  String? avatarUrl,  String? bio, @JsonKey(name: 'daily_goal')  int dailyGoal, @JsonKey(name: 'daily_step_goal')  int dailyStepGoal,  String timezone, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'followers_count')  int followersCount, @JsonKey(name: 'following_count')  int followingCount, @JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter()  DateTime? onboardingCompletedAt, @JsonKey(name: 'last_seen_at')@UtcDateTimeConverter()  DateTime? lastSeenAt, @JsonKey(name: 'created_at')@UtcDateTimeConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _User():
return $default(_that.id,_that.name,_that.username,_that.email,_that.avatarPath,_that.avatarUrl,_that.bio,_that.dailyGoal,_that.dailyStepGoal,_that.timezone,_that.isPrivate,_that.followersCount,_that.followingCount,_that.onboardingCompletedAt,_that.lastSeenAt,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String name,  String? username,  String email, @JsonKey(name: 'avatar_path')  String? avatarPath, @JsonKey(name: 'avatar_url')  String? avatarUrl,  String? bio, @JsonKey(name: 'daily_goal')  int dailyGoal, @JsonKey(name: 'daily_step_goal')  int dailyStepGoal,  String timezone, @JsonKey(name: 'is_private')  bool isPrivate, @JsonKey(name: 'followers_count')  int followersCount, @JsonKey(name: 'following_count')  int followingCount, @JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter()  DateTime? onboardingCompletedAt, @JsonKey(name: 'last_seen_at')@UtcDateTimeConverter()  DateTime? lastSeenAt, @JsonKey(name: 'created_at')@UtcDateTimeConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.name,_that.username,_that.email,_that.avatarPath,_that.avatarUrl,_that.bio,_that.dailyGoal,_that.dailyStepGoal,_that.timezone,_that.isPrivate,_that.followersCount,_that.followingCount,_that.onboardingCompletedAt,_that.lastSeenAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _User extends User {
  const _User({required this.id, required this.name, this.username, required this.email, @JsonKey(name: 'avatar_path') this.avatarPath, @JsonKey(name: 'avatar_url') this.avatarUrl, this.bio, @JsonKey(name: 'daily_goal') this.dailyGoal = 8000, @JsonKey(name: 'daily_step_goal') this.dailyStepGoal = 8000, this.timezone = 'UTC', @JsonKey(name: 'is_private') this.isPrivate = false, @JsonKey(name: 'followers_count') this.followersCount = 0, @JsonKey(name: 'following_count') this.followingCount = 0, @JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter() this.onboardingCompletedAt, @JsonKey(name: 'last_seen_at')@UtcDateTimeConverter() this.lastSeenAt, @JsonKey(name: 'created_at')@UtcDateTimeConverter() this.createdAt}): super._();
  factory _User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

@override final  int id;
@override final  String name;
@override final  String? username;
@override final  String email;
@override@JsonKey(name: 'avatar_path') final  String? avatarPath;
@override@JsonKey(name: 'avatar_url') final  String? avatarUrl;
@override final  String? bio;
@override@JsonKey(name: 'daily_goal') final  int dailyGoal;
@override@JsonKey(name: 'daily_step_goal') final  int dailyStepGoal;
@override@JsonKey() final  String timezone;
@override@JsonKey(name: 'is_private') final  bool isPrivate;
@override@JsonKey(name: 'followers_count') final  int followersCount;
@override@JsonKey(name: 'following_count') final  int followingCount;
@override@JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter() final  DateTime? onboardingCompletedAt;
@override@JsonKey(name: 'last_seen_at')@UtcDateTimeConverter() final  DateTime? lastSeenAt;
@override@JsonKey(name: 'created_at')@UtcDateTimeConverter() final  DateTime? createdAt;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserCopyWith<_User> get copyWith => __$UserCopyWithImpl<_User>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UserToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _User&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.username, username) || other.username == username)&&(identical(other.email, email) || other.email == email)&&(identical(other.avatarPath, avatarPath) || other.avatarPath == avatarPath)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.dailyGoal, dailyGoal) || other.dailyGoal == dailyGoal)&&(identical(other.dailyStepGoal, dailyStepGoal) || other.dailyStepGoal == dailyStepGoal)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.isPrivate, isPrivate) || other.isPrivate == isPrivate)&&(identical(other.followersCount, followersCount) || other.followersCount == followersCount)&&(identical(other.followingCount, followingCount) || other.followingCount == followingCount)&&(identical(other.onboardingCompletedAt, onboardingCompletedAt) || other.onboardingCompletedAt == onboardingCompletedAt)&&(identical(other.lastSeenAt, lastSeenAt) || other.lastSeenAt == lastSeenAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,username,email,avatarPath,avatarUrl,bio,dailyGoal,dailyStepGoal,timezone,isPrivate,followersCount,followingCount,onboardingCompletedAt,lastSeenAt,createdAt);

@override
String toString() {
  return 'User(id: $id, name: $name, username: $username, email: $email, avatarPath: $avatarPath, avatarUrl: $avatarUrl, bio: $bio, dailyGoal: $dailyGoal, dailyStepGoal: $dailyStepGoal, timezone: $timezone, isPrivate: $isPrivate, followersCount: $followersCount, followingCount: $followingCount, onboardingCompletedAt: $onboardingCompletedAt, lastSeenAt: $lastSeenAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$UserCopyWith<$Res> implements $UserCopyWith<$Res> {
  factory _$UserCopyWith(_User value, $Res Function(_User) _then) = __$UserCopyWithImpl;
@override @useResult
$Res call({
 int id, String name, String? username, String email,@JsonKey(name: 'avatar_path') String? avatarPath,@JsonKey(name: 'avatar_url') String? avatarUrl, String? bio,@JsonKey(name: 'daily_goal') int dailyGoal,@JsonKey(name: 'daily_step_goal') int dailyStepGoal, String timezone,@JsonKey(name: 'is_private') bool isPrivate,@JsonKey(name: 'followers_count') int followersCount,@JsonKey(name: 'following_count') int followingCount,@JsonKey(name: 'onboarding_completed_at')@UtcDateTimeConverter() DateTime? onboardingCompletedAt,@JsonKey(name: 'last_seen_at')@UtcDateTimeConverter() DateTime? lastSeenAt,@JsonKey(name: 'created_at')@UtcDateTimeConverter() DateTime? createdAt
});




}
/// @nodoc
class __$UserCopyWithImpl<$Res>
    implements _$UserCopyWith<$Res> {
  __$UserCopyWithImpl(this._self, this._then);

  final _User _self;
  final $Res Function(_User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? username = freezed,Object? email = null,Object? avatarPath = freezed,Object? avatarUrl = freezed,Object? bio = freezed,Object? dailyGoal = null,Object? dailyStepGoal = null,Object? timezone = null,Object? isPrivate = null,Object? followersCount = null,Object? followingCount = null,Object? onboardingCompletedAt = freezed,Object? lastSeenAt = freezed,Object? createdAt = freezed,}) {
  return _then(_User(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,avatarPath: freezed == avatarPath ? _self.avatarPath : avatarPath // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,dailyGoal: null == dailyGoal ? _self.dailyGoal : dailyGoal // ignore: cast_nullable_to_non_nullable
as int,dailyStepGoal: null == dailyStepGoal ? _self.dailyStepGoal : dailyStepGoal // ignore: cast_nullable_to_non_nullable
as int,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,isPrivate: null == isPrivate ? _self.isPrivate : isPrivate // ignore: cast_nullable_to_non_nullable
as bool,followersCount: null == followersCount ? _self.followersCount : followersCount // ignore: cast_nullable_to_non_nullable
as int,followingCount: null == followingCount ? _self.followingCount : followingCount // ignore: cast_nullable_to_non_nullable
as int,onboardingCompletedAt: freezed == onboardingCompletedAt ? _self.onboardingCompletedAt : onboardingCompletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
