// sugar-high's tokens and lines (foundation/text/sugar_high.dart), each
// expected list traced by hand through sugar-high@2.6.0
// lib/presets/javascript-runtime.js and lib/shared.js.

import 'package:a2ui_kit/src/foundation/text/sugar_high.dart';
import 'package:flutter_test/flutter_test.dart';

const SugarHighToken _id = .identifier;
const SugarHighToken _kw = .keyword;
const SugarHighToken _str = .string;
const SugarHighToken _cls = .classNumber;
const SugarHighToken _prop = .property;
const SugarHighToken _ent = .entity;
const SugarHighToken _jsx = .jsxLiterals;
const SugarHighToken _sign = .sign;
const SugarHighToken _comment = .comment;
const SugarHighToken _br = .lineBreak;
const SugarHighToken _sp = .space;

/// The tokens of [code] that are not spaces.
List<SugarHighPair> _tokens(String code) => [
  for (final token in sugarHighTokens(code))
    if (token.$1 != _sp) token,
];

void main() {
  test('keeps every character, in order', () {
    const code =
        'export default function App<T,>({ a }: Props) {\n'
        '  // note\n'
        r"  const s = `x ${a.b + 1} y`; /* c */ return <p id='q'>hi {a}</p>;"
        '\n}\n';
    expect(sugarHighTokens(code).map((token) => token.$2).join(), code);
  });

  test('a declaration', () {
    expect(sugarHighTokens('const a = 1;'), [
      (_kw, 'const'),
      (_sp, ' '),
      (_id, 'a'),
      (_sp, ' '),
      (_sign, '='),
      (_sp, ' '),
      (_cls, '1'),
      (_sign, ';'),
    ]);
  });

  test('classes, null and a keyword after a dot', () {
    expect(_tokens('new Map(null)'), [
      (_kw, 'new'),
      (_cls, 'Map'),
      (_sign, '('),
      (_cls, 'null'),
      (_sign, ')'),
    ]);
    // `a.b` is a property; a keyword after a dot is a plain name.
    expect(_tokens('a.b'), [(_id, 'a'), (_sign, '.'), (_prop, 'b')]);
    expect(_tokens('a.delete'), [(_id, 'a'), (_sign, '.'), (_id, 'delete')]);
  });

  test('strings keep an escaped quote', () {
    expect(_tokens(r"f('a\'b')"), [
      (_id, 'f'),
      (_sign, '('),
      (_str, "'"),
      (_str, r"a\'b"),
      (_str, "'"),
      (_sign, ')'),
    ]);
  });

  test('a template literal and what it holds', () {
    expect(_tokens(r'`a ${b} c`'), [
      (_str, '`'),
      (_str, 'a '),
      (_sign, r'${'),
      (_id, 'b'),
      (_sign, '}'),
      (_str, ' c'),
      (_str, '`'),
    ]);
  });

  test('comments, to the line break and over lines', () {
    expect(_tokens('a // b\nc'), [
      (_id, 'a'),
      (_comment, '// b\n'),
      (_id, 'c'),
    ]);
    expect(_tokens('/* a\nb */ c'), [(_comment, '/* a\nb */'), (_id, 'c')]);
  });

  test('a slash is a regular expression only where one may start', () {
    expect(_tokens('x = /a[/]b/gi;'), [
      (_id, 'x'),
      (_sign, '='),
      (_str, '/a[/]b/gi'),
      (_sign, ';'),
    ]);
    expect(_tokens('a / b / c'), [
      (_id, 'a'),
      (_sign, '/'),
      (_id, 'b'),
      (_sign, '/'),
      (_id, 'c'),
    ]);
  });

  test('JSX: tags, attributes, text and expressions', () {
    expect(_tokens('<a href="x">hi {name}</a>'), [
      (_sign, '<'),
      (_ent, 'a'),
      (_prop, 'href'),
      (_sign, '='),
      (_str, '"'),
      (_str, 'x'),
      (_str, '"'),
      (_sign, '>'),
      (_jsx, 'hi '),
      (_sign, '{'),
      (_id, 'name'),
      (_sign, '}'),
      (_sign, '</'),
      (_ent, 'a'),
      (_sign, '>'),
    ]);
    expect(_tokens('<br data-id="1" />').first, (_sign, '<'));
    expect(_tokens('<br data-id="1" />'), contains((_prop, 'data-id')));
  });

  test('TypeScript words are keywords only in code that looks like it', () {
    expect(_tokens('type = 1').first, (_id, 'type'));
    expect(_tokens('type A = string'), [
      (_kw, 'type'),
      (_cls, 'A'),
      (_sign, '='),
      (_kw, 'string'),
    ]);
    // A type argument is no JSX tag.
    expect(_tokens('const m: Map<K> = x;'), contains((_sign, '<')));
    expect(
      _tokens('const m: Map<K> = x;').where((token) => token.$1 == _ent),
      isEmpty,
    );
  });

  test('an unterminated string or template does not throw', () {
    for (final code in ["'abc", '`abc', r'`a ${b', '/* a', r"'\", '<a', '<']) {
      expect(
        sugarHighTokens(code).map((token) => token.$2).join(),
        code,
        reason: code,
      );
    }
    expect(sugarHighTokens(''), isEmpty);
  });

  group('lines', () {
    List<String> lines(String code) => [
      for (final line in sugarHighLines(code))
        line.map((token) => token.$2).join(),
    ];

    test('one for each line, empty ones and the last included', () {
      expect(lines('a\nb'), ['a', 'b']);
      expect(lines('a\n\nb'), ['a', '', 'b']);
      expect(lines('a\n'), ['a', '']);
      expect(lines(''), isEmpty);
    });

    test('a comment over lines is cut at its breaks', () {
      expect(lines('/* a\nb */'), ['/* a', 'b */']);
      expect(sugarHighLines('/* a\nb */')[1], [(_comment, 'b */')]);
      expect(
        sugarHighTokens('a\nb').where((token) => token.$1 == _br),
        hasLength(1),
      );
    });
  });
}
