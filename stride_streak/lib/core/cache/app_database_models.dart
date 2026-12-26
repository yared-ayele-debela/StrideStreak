import 'package:flutter/foundation.dart';

/// Immutable row returned from the Drift `cache_entries` table.
@immutable
class CacheEntryRecord {
  const CacheEntryRecord({
    required this.key,
    required this.payloadJson,
    required this.updatedAt,
    required this.staleAfter,
  });

  final String key;
  final String payloadJson;
  final DateTime updatedAt;
  final Duration staleAfter;

  bool isStaleAt(DateTime now) => now.difference(updatedAt) >= staleAfter;

  Map<String, dynamic> toJson() => {
    'key': key,
    'payload_json': payloadJson,
    'updated_at_ms': updatedAt.toUtc().millisecondsSinceEpoch,
    'stale_after_seconds': staleAfter.inSeconds,
  };

  factory CacheEntryRecord.fromJson(Map<String, dynamic> json) {
    return CacheEntryRecord(
      key: json['key'] as String,
      payloadJson: json['payload_json'] as String,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['updated_at_ms'] as num).toInt(),
        isUtc: true,
      ),
      staleAfter: Duration(
        seconds: (json['stale_after_seconds'] as num).toInt(),
      ),
    );
  }
}

/// Immutable row returned from the Drift `pending_step_syncs` table.
@immutable
class PendingStepSyncRecord {
  const PendingStepSyncRecord({
    required this.id,
    required this.date,
    required this.steps,
    this.distanceM,
    this.calories,
    this.activeMinutes,
    required this.source,
    required this.attempts,
    required this.nextRetryAt,
    required this.createdAt,
    this.lastError,
  });

  final int id;
  final String date;
  final int steps;
  final int? distanceM;
  final int? calories;
  final int? activeMinutes;
  final String source;
  final int attempts;
  final DateTime nextRetryAt;
  final DateTime createdAt;
  final String? lastError;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'steps': steps,
    'distance_m': distanceM,
    'calories': calories,
    'active_minutes': activeMinutes,
    'source': source,
    'attempts': attempts,
    'next_retry_at_ms': nextRetryAt.toUtc().millisecondsSinceEpoch,
    'created_at_ms': createdAt.toUtc().millisecondsSinceEpoch,
    'last_error': lastError,
  };

  factory PendingStepSyncRecord.fromJson(Map<String, dynamic> json) {
    return PendingStepSyncRecord(
      id: (json['id'] as num).toInt(),
      date: json['date'] as String,
      steps: (json['steps'] as num).toInt(),
      distanceM: (json['distance_m'] as num?)?.toInt(),
      calories: (json['calories'] as num?)?.toInt(),
      activeMinutes: (json['active_minutes'] as num?)?.toInt(),
      source: (json['source'] as String?) ?? 'pedometer',
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      nextRetryAt: DateTime.fromMillisecondsSinceEpoch(
        (json['next_retry_at_ms'] as num).toInt(),
        isUtc: true,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['created_at_ms'] as num).toInt(),
        isUtc: true,
      ),
      lastError: json['last_error'] as String?,
    );
  }
}
