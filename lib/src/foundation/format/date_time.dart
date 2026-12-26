// `Intl.DateTimeFormat` for the one shape CopilotKit's DateTimeInput asks of
// it (react-core standard/inputs.tsx:693-699): a weekday, a day, a month and
// a year, short, and an hour and minute, in UTC. `package:intl` holds the
// same CLDR patterns; the locale's names, order, separators and 12 or 24
// hours are its own.

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

bool _loaded = false;

/// The `package:intl` locale of the BCP 47 [locale] with its date patterns
/// loaded, `en_US` when it has none for it.
String _dateLocaleOf(String locale) {
  if (!_loaded) {
    // Loads every locale's patterns at once, before it returns; it changes
    // nothing when the app has loaded its own.
    // ignore: discarded_futures (the returned future is already complete)
    initializeDateFormatting();
    _loaded = true;
  }
  try {
    return Intl.verifiedLocale(
          Intl.canonicalizedLocale(locale),
          DateFormat.localeExists,
          onFailure: (_) => 'en_US',
        ) ??
        'en_US';
  } on Object {
    return 'en_US';
  }
}

/// [at] in words, as `new Intl.DateTimeFormat(locale, { weekday: "short",
/// year: "numeric", month: "short", day: "numeric", hour: "numeric", minute:
/// "2-digit" })` writes it: `Fri, Oct 23, 2026, 2:30 PM`. Without [date] the
/// time alone, without [time] the date alone. [at] is written as it reads,
/// whatever its zone.
///
/// Deliberate difference (Chrome formats with its own copy of ICU's data):
/// `package:intl`'s data writes 63 of 101 locales compared as Chromium 159
/// does; most others differ in a comma or in the text of AM and PM, and `th`
/// and `fa` count Gregorian years, because `package:intl` has no Buddhist or
/// Persian calendar.
String formatShortDateTime(
  DateTime at, {
  required bool date,
  required bool time,
  required String locale,
}) {
  final tag = _dateLocaleOf(locale);
  final day = date ? DateFormat.yMMMEd(tag).format(at) : '';
  final hour = time ? DateFormat.jm(tag).format(at) : '';
  final text = date && time
      // CLDR's medium pattern joins a date with a short month and a time.
      ? DateFormat.yMMMEd(tag).dateSymbols.DATETIMEFORMATS[2]
            .replaceFirst('{1}', day)
            .replaceFirst('{0}', hour)
      : '$day$hour';
  // CLDR puts a narrow no-break space before AM and PM; V8 writes a space.
  return text.replaceAll('\u202f', ' ');
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx (describeDateTime)
