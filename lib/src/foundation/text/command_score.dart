// cmdk 1.1.1's `commandScore` (cmdk@1.1.1 dist/chunk-NZJY6EH4.mjs, its
// published build): how well a search matches a command's text, which orders
// and filters the playground Combobox's options (`Command`'s default
// `filter`, dist/index.mjs). MIT; fetched and checked against CopilotKit's
// pnpm-lock.yaml, read and never run.

import 'dart:math' as math;

/// The next character continues the match.
const double _continueMatch = 1;

/// The match jumps to the start of a word after a space or a hyphen.
const double _spaceWordJump = .9;

/// The match jumps to the start of a word after another separator.
const double _nonSpaceWordJump = .8;

/// The match jumps to any other character.
const double _characterJump = .17;

/// Two letters of the search are swapped.
const double _transposition = .1;

/// Each character skipped.
const double _penaltySkipped = .999;

/// A letter in the other case.
const double _penaltyCaseMismatch = .9999;

/// The text goes on after the match.
const double _penaltyNotComplete = .99;

final RegExp _gap = RegExp(r'[\\/_+.#"@\[({&]');
final RegExp _space = RegExp(r'[\s-]');

/// The score of the search [abbreviation] in [text], from 0 (no match) to
/// 1.
double commandScore(String text, String abbreviation) =>
    _score(text, abbreviation, _format(text), _format(abbreviation), 0, 0, {});

String _format(String text) => text.toLowerCase().replaceAll(_space, ' ');

/// JavaScript's `charAt`: "" outside the string.
String _charAt(String text, int index) =>
    index >= 0 && index < text.length ? text[index] : '';

/// JavaScript's `indexOf`: -1 when [from] is past the end.
int _indexOf(String text, String char, int from) =>
    from > text.length ? -1 : text.indexOf(char, from);

double _score(
  String text,
  String abbreviation,
  String lowerText,
  String lowerAbbreviation,
  int textIndex,
  int abbreviationIndex,
  Map<(int, int), double> memo,
) {
  if (abbreviationIndex == abbreviation.length) {
    return textIndex == text.length ? _continueMatch : _penaltyNotComplete;
  }
  final key = (textIndex, abbreviationIndex);
  final known = memo[key];
  if (known != null) return known;

  final char = _charAt(lowerAbbreviation, abbreviationIndex);
  final nextChar = _charAt(lowerAbbreviation, abbreviationIndex + 1);
  var high = 0.0;
  var index = _indexOf(lowerText, char, textIndex);
  while (index >= 0) {
    var score = _score(
      text,
      abbreviation,
      lowerText,
      lowerAbbreviation,
      index + 1,
      abbreviationIndex + 1,
      memo,
    );
    if (score > high) {
      final before = _charAt(text, index - 1);
      if (index == textIndex) {
        score *= _continueMatch;
      } else if (_gap.hasMatch(before)) {
        score *= _nonSpaceWordJump;
        score *= _skipped(_gap, text, textIndex, index - 1);
      } else if (_space.hasMatch(before)) {
        score *= _spaceWordJump;
        score *= _skipped(_space, text, textIndex, index - 1);
      } else {
        score *= _characterJump;
        if (textIndex > 0) {
          score *= math.pow(_penaltySkipped, index - textIndex);
        }
      }
      if (_charAt(text, index) != _charAt(abbreviation, abbreviationIndex)) {
        score *= _penaltyCaseMismatch;
      }
    }
    final beforeLower = _charAt(lowerText, index - 1);
    if ((score < _transposition && beforeLower == nextChar) ||
        (nextChar == char && beforeLower != char)) {
      final transposed = _score(
        text,
        abbreviation,
        lowerText,
        lowerAbbreviation,
        index + 1,
        abbreviationIndex + 2,
        memo,
      );
      if (transposed * _transposition > score) {
        score = transposed * _transposition;
      }
    }
    if (score > high) high = score;
    index = _indexOf(lowerText, char, index + 1);
  }
  memo[key] = high;
  return high;
}

/// The penalty for each separator of [kind] skipped from [start] to [end];
/// none for a match that starts the text.
double _skipped(RegExp kind, String text, int start, int end) {
  if (start <= 0 || end <= start) return 1;
  final count = kind.allMatches(text.substring(start, end)).length;
  return math.pow(_penaltySkipped, count).toDouble();
}

// PORT STATUS: confidence=high todos=0 upstream=cmdk@1.1.1 dist/chunk-NZJY6EH4.mjs
