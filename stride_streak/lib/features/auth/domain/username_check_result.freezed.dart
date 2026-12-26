// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'username_check_result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$UsernameCheckResult {

 String get username; bool get available; String? get reason;
/// Create a copy of UsernameCheckResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UsernameCheckResultCopyWith<UsernameCheckResult> get copyWith => _$UsernameCheckResultCopyWithImpl<UsernameCheckResult>(this as UsernameCheckResult, _$identity);

  /// Serializes this UsernameCheckResult to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UsernameCheckResult&&(identical(other.username, username) || other.username == username)&&(identical(other.available, available) || other.available == available)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,username,available,reason);

@override
String toString() {
  return 'UsernameCheckResult(username: $username, available: $available, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $UsernameCheckResultCopyWith<$Res>  {
  factory $UsernameCheckResultCopyWith(UsernameCheckResult value, $Res Function(UsernameCheckResult) _then) = _$UsernameCheckResultCopyWithImpl;
@useResult
$Res call({
 String username, bool available, String? reason
});




}
/// @nodoc
class _$UsernameCheckResultCopyWithImpl<$Res>
    implements $UsernameCheckResultCopyWith<$Res> {
  _$UsernameCheckResultCopyWithImpl(this._self, this._then);

  final UsernameCheckResult _self;
  final $Res Function(UsernameCheckResult) _then;

/// Create a copy of UsernameCheckResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? username = null,Object? available = null,Object? reason = freezed,}) {
  return _then(_self.copyWith(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [UsernameCheckResult].
extension UsernameCheckResultPatterns on UsernameCheckResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UsernameCheckResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UsernameCheckResult() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UsernameCheckResult value)  $default,){
final _that = this;
switch (_that) {
case _UsernameCheckResult():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UsernameCheckResult value)?  $default,){
final _that = this;
switch (_that) {
case _UsernameCheckResult() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String username,  bool available,  String? reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UsernameCheckResult() when $default != null:
return $default(_that.username,_that.available,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String username,  bool available,  String? reason)  $default,) {final _that = this;
switch (_that) {
case _UsernameCheckResult():
return $default(_that.username,_that.available,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String username,  bool available,  String? reason)?  $default,) {final _that = this;
switch (_that) {
case _UsernameCheckResult() when $default != null:
return $default(_that.username,_that.available,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UsernameCheckResult implements UsernameCheckResult {
  const _UsernameCheckResult({required this.username, required this.available, this.reason});
  factory _UsernameCheckResult.fromJson(Map<String, dynamic> json) => _$UsernameCheckResultFromJson(json);

@override final  String username;
@override final  bool available;
@override final  String? reason;

/// Create a copy of UsernameCheckResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UsernameCheckResultCopyWith<_UsernameCheckResult> get copyWith => __$UsernameCheckResultCopyWithImpl<_UsernameCheckResult>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UsernameCheckResultToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _UsernameCheckResult&&(identical(other.username, username) || other.username == username)&&(identical(other.available, available) || other.available == available)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,username,available,reason);

@override
String toString() {
  return 'UsernameCheckResult(username: $username, available: $available, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$UsernameCheckResultCopyWith<$Res> implements $UsernameCheckResultCopyWith<$Res> {
  factory _$UsernameCheckResultCopyWith(_UsernameCheckResult value, $Res Function(_UsernameCheckResult) _then) = __$UsernameCheckResultCopyWithImpl;
@override @useResult
$Res call({
 String username, bool available, String? reason
});




}
/// @nodoc
class __$UsernameCheckResultCopyWithImpl<$Res>
    implements _$UsernameCheckResultCopyWith<$Res> {
  __$UsernameCheckResultCopyWithImpl(this._self, this._then);

  final _UsernameCheckResult _self;
  final $Res Function(_UsernameCheckResult) _then;

/// Create a copy of UsernameCheckResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? username = null,Object? available = null,Object? reason = freezed,}) {
  return _then(_UsernameCheckResult(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
