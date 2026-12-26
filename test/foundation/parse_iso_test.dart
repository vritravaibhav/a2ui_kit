// date-fns's parseISO (foundation/format/parse_iso.dart), after
// date-fns@4.4.0 parseISO.js.

import 'package:a2ui_kit/src/foundation/format/parse_iso.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a date is local midnight', () {
    expect(parseIsoDate('2026-12-26'), DateTime(2026, 12, 26));
    expect(parseIsoDate('20261226'), DateTime(2026, 12, 26));
    expect(parseIsoDate('2028-02-29'), DateTime(2028, 2, 29));
  });

  test('a year, a month, a century, an ordinal and a week', () {
    expect(parseIsoDate('2026'), DateTime(2026));
    expect(parseIsoDate('2026-05'), DateTime(2026, 5));
    expect(parseIsoDate('20'), DateTime(2000));
    expect(parseIsoDate('2026-360'), DateTime(2026, 12, 26));
    // 2026-01-01 is a Thursday, so week 1 starts on 29 December 2025.
    expect(parseIsoDate('2026-W01-1'), DateTime(2025, 12, 29));
    expect(parseIsoDate('2026-W52-6'), DateTime(2026, 12, 26));
  });

  test('a time with no zone is local, one with a zone that instant', () {
    expect(parseIsoDate('2026-12-26T09:30'), DateTime(2026, 12, 26, 9, 30));
    expect(
      parseIsoDate('2026-12-26 09:30:15.5'),
      DateTime(2026, 12, 26, 9, 30, 15, 500),
    );
    expect(parseIsoDate('2026-12-26T24:00'), DateTime(2026, 12, 27));
    expect(
      parseIsoDate('2026-12-26T09:30:00Z'),
      DateTime.utc(2026, 12, 26, 9, 30).toLocal(),
    );
    expect(
      parseIsoDate('2026-12-26T09:30+05:30'),
      DateTime.utc(2026, 12, 26, 4).toLocal(),
    );
  });

  test('null for a date that does not exist and for other text', () {
    for (final text in [
      '2026-02-30',
      '2026-13-01',
      '2026-00-10',
      '2026-366',
      '2026-W54',
      '2026-12-26T25:00',
      '2026-12-26T10:60',
      '2026-12-26T10:00+05:75',
      'tomorrow',
      '26/12/2026',
      '12:30',
      'a b c',
      ' ',
    ]) {
      expect(parseIsoDate(text), isNull, reason: text);
    }
  });
}
