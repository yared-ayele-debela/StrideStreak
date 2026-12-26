import 'package:json_annotation/json_annotation.dart';

/// Parses ISO-8601 date-time strings from the Laravel API strictly as UTC
/// [DateTime] instances. UI widgets should call `.toLocal()` only when
/// rendering timestamps to the user.
class UtcDateTimeConverter implements JsonConverter<DateTime?, String?> {
  const UtcDateTimeConverter();

  @override
  DateTime? fromJson(String? json) {
    if (json == null || json.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(json.trim());
    return parsed?.toUtc();
  }

  @override
  String? toJson(DateTime? object) => object?.toUtc().toIso8601String();
}
