// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'auth_session_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AuthSessionState {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthSessionState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'AuthSessionState()';
}


}

/// @nodoc
class $AuthSessionStateCopyWith<$Res>  {
$AuthSessionStateCopyWith(AuthSessionState _, $Res Function(AuthSessionState) __);
}


/// Adds pattern-matching-related methods to [AuthSessionState].
extension AuthSessionStatePatterns on AuthSessionState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( AuthSessionLoading value)?  loading,TResult Function( AuthSessionUnauthenticated value)?  unauthenticated,TResult Function( AuthSessionAuthenticated value)?  authenticated,TResult Function( AuthSessionOnboardingIncomplete value)?  onboardingIncomplete,required TResult orElse(),}){
final _that = this;
switch (_that) {
case AuthSessionLoading() when loading != null:
return loading(_that);case AuthSessionUnauthenticated() when unauthenticated != null:
return unauthenticated(_that);case AuthSessionAuthenticated() when authenticated != null:
return authenticated(_that);case AuthSessionOnboardingIncomplete() when onboardingIncomplete != null:
return onboardingIncomplete(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( AuthSessionLoading value)  loading,required TResult Function( AuthSessionUnauthenticated value)  unauthenticated,required TResult Function( AuthSessionAuthenticated value)  authenticated,required TResult Function( AuthSessionOnboardingIncomplete value)  onboardingIncomplete,}){
final _that = this;
switch (_that) {
case AuthSessionLoading():
return loading(_that);case AuthSessionUnauthenticated():
return unauthenticated(_that);case AuthSessionAuthenticated():
return authenticated(_that);case AuthSessionOnboardingIncomplete():
return onboardingIncomplete(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( AuthSessionLoading value)?  loading,TResult? Function( AuthSessionUnauthenticated value)?  unauthenticated,TResult? Function( AuthSessionAuthenticated value)?  authenticated,TResult? Function( AuthSessionOnboardingIncomplete value)?  onboardingIncomplete,}){
final _that = this;
switch (_that) {
case AuthSessionLoading() when loading != null:
return loading(_that);case AuthSessionUnauthenticated() when unauthenticated != null:
return unauthenticated(_that);case AuthSessionAuthenticated() when authenticated != null:
return authenticated(_that);case AuthSessionOnboardingIncomplete() when onboardingIncomplete != null:
return onboardingIncomplete(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  loading,TResult Function()?  unauthenticated,TResult Function( User user,  bool isOffline)?  authenticated,TResult Function( User user,  bool isOffline)?  onboardingIncomplete,required TResult orElse(),}) {final _that = this;
switch (_that) {
case AuthSessionLoading() when loading != null:
return loading();case AuthSessionUnauthenticated() when unauthenticated != null:
return unauthenticated();case AuthSessionAuthenticated() when authenticated != null:
return authenticated(_that.user,_that.isOffline);case AuthSessionOnboardingIncomplete() when onboardingIncomplete != null:
return onboardingIncomplete(_that.user,_that.isOffline);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  loading,required TResult Function()  unauthenticated,required TResult Function( User user,  bool isOffline)  authenticated,required TResult Function( User user,  bool isOffline)  onboardingIncomplete,}) {final _that = this;
switch (_that) {
case AuthSessionLoading():
return loading();case AuthSessionUnauthenticated():
return unauthenticated();case AuthSessionAuthenticated():
return authenticated(_that.user,_that.isOffline);case AuthSessionOnboardingIncomplete():
return onboardingIncomplete(_that.user,_that.isOffline);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  loading,TResult? Function()?  unauthenticated,TResult? Function( User user,  bool isOffline)?  authenticated,TResult? Function( User user,  bool isOffline)?  onboardingIncomplete,}) {final _that = this;
switch (_that) {
case AuthSessionLoading() when loading != null:
return loading();case AuthSessionUnauthenticated() when unauthenticated != null:
return unauthenticated();case AuthSessionAuthenticated() when authenticated != null:
return authenticated(_that.user,_that.isOffline);case AuthSessionOnboardingIncomplete() when onboardingIncomplete != null:
return onboardingIncomplete(_that.user,_that.isOffline);case _:
  return null;

}
}

}

/// @nodoc


class AuthSessionLoading extends AuthSessionState {
  const AuthSessionLoading(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthSessionLoading);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'AuthSessionState.loading()';
}


}




/// @nodoc


class AuthSessionUnauthenticated extends AuthSessionState {
  const AuthSessionUnauthenticated(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthSessionUnauthenticated);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'AuthSessionState.unauthenticated()';
}


}




/// @nodoc


class AuthSessionAuthenticated extends AuthSessionState {
  const AuthSessionAuthenticated(this.user, {this.isOffline = false}): super._();
  

 final  User user;
@JsonKey() final  bool isOffline;

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuthSessionAuthenticatedCopyWith<AuthSessionAuthenticated> get copyWith => _$AuthSessionAuthenticatedCopyWithImpl<AuthSessionAuthenticated>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthSessionAuthenticated&&(identical(other.user, user) || other.user == user)&&(identical(other.isOffline, isOffline) || other.isOffline == isOffline));
}


@override
int get hashCode => Object.hash(runtimeType,user,isOffline);

@override
String toString() {
  return 'AuthSessionState.authenticated(user: $user, isOffline: $isOffline)';
}


}

/// @nodoc
abstract mixin class $AuthSessionAuthenticatedCopyWith<$Res> implements $AuthSessionStateCopyWith<$Res> {
  factory $AuthSessionAuthenticatedCopyWith(AuthSessionAuthenticated value, $Res Function(AuthSessionAuthenticated) _then) = _$AuthSessionAuthenticatedCopyWithImpl;
@useResult
$Res call({
 User user, bool isOffline
});


$UserCopyWith<$Res> get user;

}
/// @nodoc
class _$AuthSessionAuthenticatedCopyWithImpl<$Res>
    implements $AuthSessionAuthenticatedCopyWith<$Res> {
  _$AuthSessionAuthenticatedCopyWithImpl(this._self, this._then);

  final AuthSessionAuthenticated _self;
  final $Res Function(AuthSessionAuthenticated) _then;

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? user = null,Object? isOffline = null,}) {
  return _then(AuthSessionAuthenticated(
null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,isOffline: null == isOffline ? _self.isOffline : isOffline // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

/// @nodoc


class AuthSessionOnboardingIncomplete extends AuthSessionState {
  const AuthSessionOnboardingIncomplete(this.user, {this.isOffline = false}): super._();
  

 final  User user;
@JsonKey() final  bool isOffline;

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuthSessionOnboardingIncompleteCopyWith<AuthSessionOnboardingIncomplete> get copyWith => _$AuthSessionOnboardingIncompleteCopyWithImpl<AuthSessionOnboardingIncomplete>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthSessionOnboardingIncomplete&&(identical(other.user, user) || other.user == user)&&(identical(other.isOffline, isOffline) || other.isOffline == isOffline));
}


@override
int get hashCode => Object.hash(runtimeType,user,isOffline);

@override
String toString() {
  return 'AuthSessionState.onboardingIncomplete(user: $user, isOffline: $isOffline)';
}


}

/// @nodoc
abstract mixin class $AuthSessionOnboardingIncompleteCopyWith<$Res> implements $AuthSessionStateCopyWith<$Res> {
  factory $AuthSessionOnboardingIncompleteCopyWith(AuthSessionOnboardingIncomplete value, $Res Function(AuthSessionOnboardingIncomplete) _then) = _$AuthSessionOnboardingIncompleteCopyWithImpl;
@useResult
$Res call({
 User user, bool isOffline
});


$UserCopyWith<$Res> get user;

}
/// @nodoc
class _$AuthSessionOnboardingIncompleteCopyWithImpl<$Res>
    implements $AuthSessionOnboardingIncompleteCopyWith<$Res> {
  _$AuthSessionOnboardingIncompleteCopyWithImpl(this._self, this._then);

  final AuthSessionOnboardingIncomplete _self;
  final $Res Function(AuthSessionOnboardingIncomplete) _then;

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? user = null,Object? isOffline = null,}) {
  return _then(AuthSessionOnboardingIncomplete(
null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,isOffline: null == isOffline ? _self.isOffline : isOffline // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of AuthSessionState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

// dart format on
