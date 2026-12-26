// date-fns 4.4.0's `parseISO` (date-fns@4.4.0 parseISO.js), which the
// playground's DatePicker reads its value with (inputs.tsx:213-217). MIT;
// fetched and checked against CopilotKit's pnpm-lock.yaml, read and never
// run. Its two extra year digits are the default.

final RegExp _dateTimeDelimiter = RegExp('[T ]');
final RegExp _timeZoneDelimiter = RegExp('[Z ]', caseSensitive: false);
final RegExp _timezone = RegExp(r'([Z+-].*)$');
final RegExp _year = RegExp(r'^(?:(\d{4}|[+-]\d{6})|(\d{2}|[+-]\d{4})$)');
final RegExp _date = RegExp(
  r'^-?(?:(\d{3})|(\d{2})(?:-?(\d{2}))?|W(\d{2})(?:-?(\d{1}))?|)$',
);
final RegExp _time = RegExp(
  r'^(\d{2}(?:[.,]\d*)?)(?::?(\d{2}(?:[.,]\d*)?))?(?::?(\d{2}(?:[.,]\d*)?))?$',
);
final RegExp _offset = RegExp(r'^([+-])(\d{2})(?::?(\d{2}))?$');

/// The date of an ISO 8601 string in local time, or null where date-fns
/// gives an invalid date: a date that does not exist (`2026-02-30`), a time
/// out of range, or text that is no ISO date.
///
/// A date alone is local midnight; a week (`2026-W01-1`), an ordinal
/// (`2026-360`) and a year or month alone are dates too. A time with no zone
/// is local; one with a zone is that instant.
DateTime? parseIsoDate(String text) {
  final (:date, :time, :timezone) = _split(text);
  if (date == null || date.isEmpty) return null;
  final day = _parseDate(date);
  if (day == null) return null;

  var milliseconds = 0.0;
  if (time != null && time.isNotEmpty) {
    final parsed = _parseTime(time);
    if (parsed == null) return null;
    milliseconds = parsed;
  }
  final instant = day.add(Duration(milliseconds: milliseconds.truncate()));

  if (timezone == null || timezone.isEmpty) {
    return DateTime(
      instant.year,
      instant.month,
      instant.day,
      instant.hour,
      instant.minute,
      instant.second,
      instant.millisecond,
    );
  }
  final offset = _parseTimezone(timezone);
  return offset == null ? null : instant.add(offset).toLocal();
}

({String? date, String? time, String? timezone}) _split(String text) {
  final parts = text.split(_dateTimeDelimiter);
  if (parts.length > 2) return (date: null, time: null, timezone: null);

  String? date;
  String? time;
  if (parts.first.contains(':')) {
    time = parts.first;
  } else {
    date = parts.first;
    time = parts.length > 1 ? parts[1] : null;
    if (_timeZoneDelimiter.hasMatch(date)) {
      date = text.split(_timeZoneDelimiter).first;
      time = text.substring(date.length);
    }
  }
  if (time == null || time.isEmpty) {
    return (date: date, time: null, timezone: null);
  }
  final zone = _timezone.firstMatch(time)?.group(1);
  return (
    date: date,
    time: zone == null ? time : time.replaceFirst(zone, ''),
    timezone: zone,
  );
}

/// `parseYear` and `parseDate`: the date at midnight UTC.
DateTime? _parseDate(String text) {
  final match = _year.firstMatch(text);
  if (match == null) return null;
  final full = match[1];
  final century = match[2];
  final year = full != null ? int.parse(full) : int.parse(century!) * 100;
  final rest = text.substring((full ?? century!).length);

  final captures = _date.firstMatch(rest);
  if (captures == null) return null;
  int unit(int group) => int.parse(captures[group] ?? '1');

  if (captures[4] != null) {
    final week = unit(4);
    final weekday = unit(5) - 1;
    if (week < 1 || week > 53 || weekday < 0 || weekday > 6) return null;
    final fourth = DateTime.utc(year, 1, 4);
    return DateTime.utc(
      year,
      1,
      4 + (week - 1) * 7 + weekday + 1 - fourth.weekday,
    );
  }
  final dayOfYear = unit(1);
  final month = unit(2);
  final day = unit(3);
  if (month < 1 || month > 12) return null;
  if (day < 1 || day > DateTime.utc(year, month + 1, 0).day) return null;
  final leap = DateTime.utc(year, 3, 0).day == 29;
  if (dayOfYear < 1 || dayOfYear > (leap ? 366 : 365)) return null;
  return DateTime.utc(year, month, dayOfYear > day ? dayOfYear : day);
}

/// `parseTime`: the milliseconds since midnight.
double? _parseTime(String text) {
  final captures = _time.firstMatch(text);
  if (captures == null) return null;
  double unit(int group) {
    final value = captures[group]?.replaceFirst(',', '.');
    if (value == null) return 0;
    // JavaScript's parseFloat reads "12." as 12.
    return double.parse(value.endsWith('.') ? '${value}0' : value);
  }

  final hours = unit(1);
  final minutes = unit(2);
  final seconds = unit(3);
  final valid = hours == 24
      ? minutes == 0 && seconds == 0
      : seconds < 60 && minutes < 60 && hours < 25;
  if (!valid) return null;
  return hours * 3600000 + minutes * 60000 + seconds * 1000;
}

/// `parseTimezone`: what to add to the time to reach UTC. Text that is no
/// zone is read as UTC; null is an invalid one.
Duration? _parseTimezone(String text) {
  if (text == 'Z') return Duration.zero;
  final captures = _offset.firstMatch(text);
  if (captures == null) return Duration.zero;
  final minutes = int.parse(captures[3] ?? '0');
  if (minutes > 59) return null;
  final offset = Duration(hours: int.parse(captures[2]!), minutes: minutes);
  return captures[1] == '+' ? -offset : offset;
}

// PORT STATUS: confidence=high todos=0 upstream=date-fns@4.4.0 parseISO.js
