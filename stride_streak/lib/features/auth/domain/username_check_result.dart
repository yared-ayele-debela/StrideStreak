import 'package:freezed_annotation/freezed_annotation.dart';

part 'username_check_result.freezed.dart';
part 'username_check_result.g.dart';

/// Response payload for `GET /usernames/check?username=<value>`.
@freezed
abstract class UsernameCheckResult with _$UsernameCheckResult {
  const factory UsernameCheckResult({
    required String username,
    required bool available,
    String? reason,
  }) = _UsernameCheckResult;

  factory UsernameCheckResult.fromJson(Map<String, dynamic> json) =>
      _$UsernameCheckResultFromJson(json);
}
