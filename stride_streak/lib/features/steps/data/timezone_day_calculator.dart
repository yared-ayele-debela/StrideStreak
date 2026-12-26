import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Pure date & timezone calculator that anchors step-day boundaries to the
/// user's profile IANA timezone from `GET /me` rather than the device's raw UTC
/// offset.
class TimezoneDayCalculator {
  TimezoneDayCalculator._();

  static bool _initialized = false;

  /// Ensures the IANA timezone database is loaded (idempotent & safe in
  /// isolates and tests).
  static void ensureInitialized() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  /// Resolves an IANA timezone name (e.g. `Africa/Addis_Ababa`,
  /// `America/New_York`, `UTC`) or fixed offset (`UTC+3`, `UTC-05:00`) to a
  /// [tz.Location]. Falls back cleanly to `UTC` if unknown.
  static tz.Location resolveLocation(String? timezoneName) {
    ensureInitialized();
    final raw = (timezoneName ?? 'UTC').trim();
    if (raw.isEmpty || raw.toUpperCase() == 'UTC' || raw.toUpperCase() == 'GMT') {
      return tz.UTC;
    }

    try {
      return tz.getLocation(raw);
    } catch (_) {
      // Support fixed offset aliases such as "UTC+3" or "UTC-5" -> Etc/GMT-3.
      final match = RegExp(
        r'^(?:UTC|GMT)([+-])(\d{1,2})(?::?00)?$',
        caseSensitive: false,
      ).firstMatch(raw);
      if (match != null) {
        final sign = match.group(1)!;
        final hours = int.tryParse(match.group(2)!) ?? 0;
        if (hours == 0) return tz.UTC;
        // POSIX Etc/GMT signs are inverted: UTC+3 == Etc/GMT-3.
        final etcSign = sign == '+' ? '-' : '+';
        try {
          return tz.getLocation('Etc/GMT$etcSign$hours');
        } catch (_) {}
      }
      return tz.UTC;
    }
  }

  /// Formats [utcInstant] as the user's local `yyyy-MM-dd` date in
  /// [profileTimezone].
  static String localDateString(DateTime utcInstant, String profileTimezone) {
    final loc = resolveLocation(profileTimezone);
    final local = tz.TZDateTime.from(utcInstant.toUtc(), loc);
    return _formatYmd(local.year, local.month, local.day);
  }

  /// Returns the exact `[startUtc, endUtc)` boundaries of [localDateYyyyMmDd]
  /// in [profileTimezone] (accurately handling DST 23h/25h days and arbitrary
  /// UTC offsets like UTC+3).
  static ({DateTime startUtc, DateTime endUtc}) dayBoundsUtc(
    String localDateYyyyMmDd,
    String profileTimezone,
  ) {
    final parts = localDateYyyyMmDd.split('-');
    if (parts.length != 3) {
      throw ArgumentError.value(
        localDateYyyyMmDd,
        'localDateYyyyMmDd',
        'Expected yyyy-MM-dd format',
      );
    }
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);

    final loc = resolveLocation(profileTimezone);
    final startLocal = tz.TZDateTime(loc, year, month, day, 0, 0, 0);
    final nextDayLocal = tz.TZDateTime(loc, year, month, day + 1, 0, 0, 0);
    return (startUtc: startLocal.toUtc(), endUtc: nextDayLocal.toUtc());
  }

  /// Returns the 0..23 hour bucket of [utcInstant] inside [profileTimezone].
  static int hourInTimezone(DateTime utcInstant, String profileTimezone) {
    final loc = resolveLocation(profileTimezone);
    return tz.TZDateTime.from(utcInstant.toUtc(), loc).hour;
  }

  /// Returns up to [days] (clamped 1..7) chronological local dates ending on
  /// the user's profile today at [nowUtc].
  static List<String> lastNDays(
    DateTime nowUtc,
    String profileTimezone, {
    int days = 7,
  }) {
    final clamped = days.clamp(1, 7);
    final loc = resolveLocation(profileTimezone);
    final localNow = tz.TZDateTime.from(nowUtc.toUtc(), loc);

    final result = <String>[];
    for (int offset = clamped - 1; offset >= 0; offset--) {
      final d = tz.TZDateTime(
        loc,
        localNow.year,
        localNow.month,
        localNow.day - offset,
      );
      result.add(_formatYmd(d.year, d.month, d.day));
    }
    return result;
  }

  /// Returns the inclusive `(startDate, endDate)` for a `yyyy-MM` calendar month.
  static ({String startDate, String endDate}) monthDateRange(String yearMonth) {
    final parts = yearMonth.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final lastDay = DateTime.utc(year, month + 1, 0).day;
    return (
      startDate: _formatYmd(year, month, 1),
      endDate: _formatYmd(year, month, lastDay),
    );
  }

  /// Compares the user's profile timezone against the device's current timezone
  /// at [nowUtc] to determine whether they differ in effective UTC offset.
  static TimezoneComparison compareTimezones({
    required String profileTimezone,
    required String deviceTimezone,
    DateTime? nowUtc,
  }) {
    final instant = (nowUtc ?? DateTime.now()).toUtc();
    final profileLoc = resolveLocation(profileTimezone);
    final deviceLoc = resolveLocation(deviceTimezone);

    final profileTime = tz.TZDateTime.from(instant, profileLoc);
    final deviceTime = tz.TZDateTime.from(instant, deviceLoc);

    final offsetDiffers =
        profileTime.timeZoneOffset != deviceTime.timeZoneOffset;
    final profileDate = _formatYmd(
      profileTime.year,
      profileTime.month,
      profileTime.day,
    );
    final deviceDate = _formatYmd(
      deviceTime.year,
      deviceTime.month,
      deviceTime.day,
    );

    return TimezoneComparison(
      profileTimezone: profileTimezone,
      deviceTimezone: deviceTimezone,
      hasMismatch: offsetDiffers,
      profileDate: profileDate,
      deviceDate: deviceDate,
    );
  }

  static String _formatYmd(int year, int month, int day) {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

@immutable
class TimezoneComparison {
  const TimezoneComparison({
    required this.profileTimezone,
    required this.deviceTimezone,
    required this.hasMismatch,
    required this.profileDate,
    required this.deviceDate,
  });

  final String profileTimezone;
  final String deviceTimezone;
  final bool hasMismatch;
  final String profileDate;
  final String deviceDate;

  String? get bannerMessage {
    if (!hasMismatch) return null;
    return 'Syncing steps using your profile timezone ($profileTimezone, $profileDate) while your device is in $deviceTimezone.';
  }
}
