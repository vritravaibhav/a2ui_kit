// cmdk's search score (foundation/text/command_score.dart), each expected
// value worked out by hand from cmdk@1.1.1 dist/chunk-NZJY6EH4.mjs.

import 'dart:math' as math;

import 'package:a2ui_kit/src/foundation/text/command_score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an exact match is 1, its start .99', () {
    expect(commandScore('paris', 'paris'), 1);
    expect(commandScore('paris', 'par'), closeTo(.99, 1e-12));
  });

  test('each letter in the other case costs .9999', () {
    expect(commandScore('Paris', 'paris'), closeTo(.9999, 1e-12));
    expect(commandScore('PARIS', 'paris'), closeTo(math.pow(.9999, 5), 1e-12));
  });

  test('a jump to a word after a space is .9, after a dash too', () {
    // From the start, so nothing is taken for what is skipped.
    expect(commandScore('new york', 'york'), closeTo(.9, 1e-12));
    expect(commandScore('new-york', 'york'), closeTo(.9, 1e-12));
    expect(commandScore('new/york', 'york'), closeTo(.8, 1e-12));
  });

  test('a jump inside a word is .17', () {
    expect(commandScore('paris', 'aris'), closeTo(.17, 1e-12));
    // p, then one letter skipped: .17 and .999, and the text goes on.
    expect(commandScore('paris', 'pr'), closeTo(.17 * .999 * .99, 1e-12));
  });

  test('swapped letters are found at .1', () {
    expect(commandScore('ab', 'ba'), greaterThan(0));
    expect(commandScore('ab', 'ba'), lessThan(.17));
  });

  test('0 without a match; a space in the search counts', () {
    expect(commandScore('paris', 'x'), 0);
    expect(commandScore('paris', 'paris '), 0);
    expect(commandScore('', 'a'), 0);
  });

  test('a long search in a long text ends', () {
    final text = 'ab' * 200;
    expect(commandScore(text, 'ab' * 20), greaterThan(0));
  });
}
