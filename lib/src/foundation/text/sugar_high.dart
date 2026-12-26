// sugar-high 2.6.0's default highlighter, the one the playground's CodeBlock
// calls (`highlight(code)` with no language, content.tsx:111): its
// JavaScript tokenizer (sugar-high@2.6.0 lib/presets/javascript-runtime.js,
// which reads JSX and guesses TypeScript) and its grouping of the tokens
// into lines (lib/shared.js:19-64, `assemble`). MIT; the package was fetched
// and checked against CopilotKit's pnpm-lock.yaml, read and never run.
//
// Ported line by line, its latched state included, so the same characters
// take the same colours as on the web. A JavaScript string index past the
// end is `undefined`; here it is "", and each comparison that would tell the
// two apart says so.

/// The kind of a token: sugar-high's `TokenTypes`, in its order
/// (shared.js:3).
enum SugarHighToken {
  /// A name.
  identifier,

  /// A keyword of JavaScript, or of TypeScript when the code looks like it.
  keyword,

  /// A string, template text or a regular expression.
  string,

  /// A class name, a number or `null`.
  classNumber,

  /// A property after a dot, or a JSX attribute.
  property,

  /// A JSX tag's name.
  entity,

  /// The text between JSX tags.
  jsxLiterals,

  /// An operator or a bracket.
  sign,

  /// A comment.
  comment,

  /// A line break.
  lineBreak,

  /// Spaces.
  space,
}

/// A token: its kind and its text.
typedef SugarHighPair = (SugarHighToken, String);

const Set<String> _jsxBrackets = {'<', '>', '{', '}', '[', ']'};

const Set<String> _keywordsJs = {
  'for', 'do', 'while', 'if', 'else', 'return', 'function', 'var', 'let', //
  'const', 'true', 'false', 'undefined', 'this', 'new', 'delete', 'typeof',
  'in', 'instanceof', 'void', 'break', 'continue', 'switch', 'case',
  'default', 'throw', 'try', 'catch', 'finally', 'debugger', 'with', 'yield',
  'async', 'await', 'class', 'extends', 'super', 'import', 'export', 'from',
  'static',
};

const Set<String> _keywordsTs = {
  ..._keywordsJs,
  'type', 'interface', 'enum', 'implements', 'readonly', 'abstract', //
  'declare', 'namespace', 'module', 'private', 'protected', 'public',
  'override', 'keyof', 'infer', 'is', 'asserts', 'satisfies', 'as',
  'unknown', 'never', 'any', 'number', 'string', 'boolean', 'bigint',
  'symbol', 'object',
};

const Set<String> _signs = {
  '+', '-', '*', '/', '%', '=', '!', '&', '|', '^', '~', '?', ':', '.', //
  ',', ';', "'", '"', '(', ')', '#', '@', r'\',
  ..._jsxBrackets,
};

final List<(RegExp, int)> _tsSignals = [
  (RegExp(r'\binterface\s+[A-Za-z_$][\w$]*'), 2),
  (RegExp(r'\btype\s+[A-Za-z_$][\w$]*\s*='), 2),
  (RegExp(r'\benum\s+[A-Za-z_$][\w$]*'), 2),
  (
    RegExp(
      r'\b(?:implements|readonly|declare|namespace|satisfies|infer|keyof|asserts)\b',
    ),
    2,
  ),
  (
    RegExp(
      r':\s*[A-Za-z_$][\w$]*(?:<[^>\n]+>)?(?:\[\])?(?=\s*[,)=;{])',
      multiLine: true,
    ),
    1,
  ),
  (RegExp(r'\b(?:const|let|var)\s+[A-Za-z_$][\w$]*\s*:\s*'), 1),
  (RegExp(r'\)\s*:\s*[A-Za-z_$][\w$]*(?:<[^>\n]+>)?(?:\[\])?\s*(?:=>|\{)'), 1),
];

/// `isLikelyTypeScript` (javascript-runtime.js:83-101).
bool _isLikelyTypeScript(String code) {
  var score = 0;
  for (final (pattern, weight) in _tsSignals) {
    if (pattern.hasMatch(code)) score += weight;
  }
  return score >= 2;
}

final RegExp _spaces = RegExp(r'^[^\S\r\n]+$');
final RegExp _anySpaces = RegExp(r'^\s+$');
final RegExp _space = RegExp(r'\s');
final RegExp _word = RegExp(r'^[\w$\u0080-\uffff]+$');
final RegExp _cls = RegExp(r'^[0-9A-Z\p{Lu}]', unicode: true);
final RegExp _alpha = RegExp(r'^[a-zA-Z]$');
final RegExp _lower = RegExp(r'^[a-z]$');
final RegExp _identifierChar = RegExp(r'^[$_A-Za-z\u0080-\uffff]$');
final RegExp _genericStart = RegExp(r'[$A-Za-z_]');
final RegExp _genericOther = RegExp(r'[\s,.=?:|&\[\]]');
final RegExp _genericArrow = RegExp(r'\)\s*(?::[\s\S]{0,120}?)?=>');
final RegExp _typeArgBefore = RegExp(r'[$\w\])]');
final RegExp _attributeChar = RegExp(r'[$\w-]');

bool _isSpaces(String text) => _spaces.hasMatch(text);
bool _isWord(String text) => _word.hasMatch(text);
bool _isCls(String text) => _cls.hasMatch(text) || text == 'null';
bool _isIdentifierChar(String char) => _identifierChar.hasMatch(char);
bool _isIdentifier(String text) =>
    text.isNotEmpty && _isIdentifierChar(text[0]) && _isWord(text);
bool _isSingleQuotes(String? char) => char == '"' || char == "'";

/// `isCommentStart_Js`: 2 for a block comment, 1 for a line comment.
int _commentStart(String curr, String next) => switch ('$curr$next') {
  '/*' => 2,
  '//' => 1,
  _ => 0,
};

/// `isCommentEnd_Js`.
int _commentEnd(String prev, String curr) => '$prev$curr' == '*/'
    ? 2
    : curr == '\n'
    ? 1
    : 0;

/// `isTypeParameterListStart` (javascript-runtime.js:110-150): a generic
/// arrow function's `<T, U>(`, which is no JSX tag.
bool _isTypeParameterListStart(String code, int start) {
  if (code[start] != '<') return false;
  var depth = 0;
  var sawIdentifierStart = false;
  for (var i = start; i < code.length; i++) {
    final ch = code[i];
    if (ch == '<') {
      depth++;
      continue;
    }
    if (ch == '>') {
      depth--;
      if (depth == 0) {
        var next = i + 1;
        while (next < code.length && _space.hasMatch(code[next])) {
          next++;
        }
        if (!(sawIdentifierStart && next < code.length && code[next] == '(')) {
          return false;
        }
        final end = next + 320 < code.length ? next + 320 : code.length;
        return _genericArrow.hasMatch(code.substring(next, end));
      }
      continue;
    }
    if (depth == 0) continue;
    if (_genericStart.hasMatch(ch)) {
      sawIdentifierStart = true;
      continue;
    }
    if (_genericOther.hasMatch(ch)) continue;
    return false;
  }
  return false;
}

/// The tokens of [code]: `tokenize` (javascript-runtime.js:241-701) with
/// its default options.
List<SugarHighPair> sugarHighTokens(String code) => _Tokenizer(code).run();

class _Tokenizer {
  _Tokenizer(this.code)
    : keywords = _isLikelyTypeScript(code) ? _keywordsTs : _keywordsJs;

  final String code;
  final Set<String> keywords;
  final List<SugarHighPair> tokens = [];

  String current = '';

  /// The last two tokens that are no space or break; null for the initial
  /// `[-1, ""]` and `[-2, ""]`.
  SugarHighPair? last;
  SugarHighPair? beforeLast;

  bool jsxEnter = false;

  /// 0 for none, 1 inside `<open`, 2 inside `</close`.
  int jsxTag = 0;
  int jsxExprDepth = 0;
  int jsxTagExpr = 0;
  int jsxStack = 0;

  String? strQuote;
  bool regexQuoteStart = false;
  int templateExprStack = 0;
  int templateQuoteStack = 0;

  bool get jsxChild => jsxEnter && jsxExprDepth == 0 && jsxTag == 0;

  // A count below zero is true in JavaScript, as any other but zero.
  bool get inJsxLiterals => jsxChild && jsxStack != 0;
  bool get inStringQuotes => strQuote != null;
  bool get inTemplateLiterals => templateQuoteStack > templateExprStack;
  bool get inTemplateExpr =>
      templateQuoteStack > 0 && templateQuoteStack == templateExprStack;
  bool get inStringContent => inStringQuotes || inTemplateLiterals;

  String at(int index) => index >= 0 && index < code.length ? code[index] : '';

  /// `classify` (javascript-runtime.js:336-389).
  SugarHighToken classify(String token) {
    final lastText = last?.$2 ?? '';
    if (jsxTag != 0) {
      if (inStringQuotes) return SugarHighToken.string;
      if (_isIdentifier(token)) {
        if (lastText == '<' || lastText == '</') return SugarHighToken.entity;
        if (jsxTagExpr == 0 &&
            tokens.isNotEmpty &&
            _anySpaces.hasMatch(tokens.last.$2)) {
          return SugarHighToken.property;
        }
      }
    }
    if (inJsxLiterals) return SugarHighToken.jsxLiterals;
    if (inStringQuotes || inTemplateLiterals) return SugarHighToken.string;
    if (keywords.contains(token)) {
      return lastText == '.'
          ? SugarHighToken.identifier
          : SugarHighToken.keyword;
    }
    if (token == '\n') return SugarHighToken.lineBreak;
    if (_isSpaces(token)) return SugarHighToken.space;
    if (token.split('').every(_signs.contains)) return SugarHighToken.sign;
    if (_isCls(token)) {
      return jsxTag != 0 && jsxTagExpr == 0
          ? SugarHighToken.identifier
          : SugarHighToken.classNumber;
    }
    if (_isIdentifier(token)) {
      final isLastPropDot =
          lastText == '.' && _isIdentifier(beforeLast?.$2 ?? '');
      if (!inStringContent && !isLastPropDot) return SugarHighToken.identifier;
      if (isLastPropDot) return SugarHighToken.property;
    }
    return SugarHighToken.string;
  }

  void append([SugarHighToken? type, String? token]) {
    if (token != null && token.isNotEmpty) current = token;
    if (current.isNotEmpty) {
      final kind = type ?? classify(current);
      final pair = (kind, current);
      if (kind != SugarHighToken.space && kind != SugarHighToken.lineBreak) {
        beforeLast = last;
        last = pair;
      }
      if (jsxTag != 0 && kind == SugarHighToken.sign) {
        if (current == '{') jsxTagExpr++;
        if (current == '}') jsxTagExpr--;
      }
      tokens.add(pair);
    }
    current = '';
  }

  List<SugarHighPair> run() {
    for (var i = 0; i < code.length; i++) {
      i = _step(i);
    }
    append();
    return tokens;
  }

  /// One turn of the loop at [index]; the index it leaves `i` at.
  int _step(int index) {
    var i = index;
    final curr = code[i];
    final prev = at(i - 1);
    final next = at(i + 1);
    final prevCurr = '$prev$curr';
    final currNext = '$curr$next';

    // A quote outside JSX text and template text.
    if (_isSingleQuotes(curr) && !inJsxLiterals && !inTemplateLiterals) {
      append();
      if (strQuote != null && curr == strQuote) {
        strQuote = null;
      } else {
        strQuote ??= curr;
      }
      append(SugarHighToken.string, curr);
      return i;
    }

    if (curr == '`') {
      append();
      templateQuoteStack += inTemplateLiterals ? -1 : 1;
      append(SugarHighToken.string, curr);
      return i;
    }

    if (inTemplateLiterals && currNext == r'${') {
      templateExprStack++;
      append(SugarHighToken.string);
      append(SugarHighToken.sign, currNext);
      return i + 1;
    }

    if (inTemplateExpr && curr == '}') {
      append();
      templateExprStack--;
      append(SugarHighToken.sign, curr);
      return i;
    }

    if (jsxChild && curr == '{') {
      append();
      append(SugarHighToken.sign, curr);
      jsxExprDepth = 1;
      return i;
    }

    if (jsxEnter) {
      if (jsxTag == 0 && curr == '<') {
        append();
        if (next == '/') {
          jsxTag = 2;
          current = currNext;
          i++;
        } else {
          jsxTag = 1;
          current = curr;
        }
        append(SugarHighToken.sign);
        return i;
      }
      if (jsxTag != 0) {
        // Not the end of `=>` or `/>` (no character before is neither).
        if (curr == '>' && prev != '/' && prev != '=') {
          append();
          if (jsxTag == 1) {
            jsxTag = 0;
            jsxStack++;
          } else {
            jsxTag = 0;
            jsxEnter = false;
          }
          append(SugarHighToken.sign, curr);
          return i;
        }
        if (currNext == '/>' || currNext == '</') {
          if (current != '<' && current != '/') append();
          if (currNext == '/>') {
            jsxTag = 0;
          } else {
            jsxStack--;
          }
          if (jsxStack == 0) jsxEnter = false;
          current = currNext;
          i++;
          append(SugarHighToken.sign);
          return i;
        }
        if (curr == '<') {
          append();
          current = curr;
          append(SugarHighToken.sign);
          return i;
        }
        // `data-prop`, `aria-label`: the whole attribute is one property.
        if (curr == '-' &&
            current.isNotEmpty &&
            !inStringContent &&
            !inJsxLiterals) {
          var end = i + 1;
          while (end < code.length && _attributeChar.hasMatch(code[end])) {
            end++;
          }
          append(SugarHighToken.property, '$current${code.substring(i, end)}');
          return end - 1;
        }
        if (next == '=' && !inStringContent && !_isSpaces(curr)) {
          if (_isSpaces(current)) append();
          final prop = '$current$curr';
          if (_isIdentifier(prop)) {
            append(SugarHighToken.property, prop);
            return i;
          }
        }
      }
    }

    if (jsxTag == 0 &&
        (curr == '<' && _isIdentifierChar(next) || currNext == '</')) {
      _maybeEnterJsx(i, curr, next);
    }

    final isQuotationChar = _isSingleQuotes(curr) || curr == '`';
    final isRegexChar =
        !jsxEnter && curr == '/' && _commentStart(curr, next) == 0;
    final isJsxLiterals = inJsxLiterals;

    if (isQuotationChar || inTemplateLiterals || _isSingleQuotes(strQuote)) {
      current += curr;
      // The character after a backslash is taken with it.
      if (curr == r'\') current += at(++i);
      return i;
    }
    if (isRegexChar) return _regex(i, curr);
    final comment = _commentStart(curr, next);
    if (comment != 0) {
      append();
      final start = i;
      for (; i < code.length; i++) {
        if (_commentEnd(at(i - 1), code[i]) == comment) break;
      }
      current = code.substring(start, i < code.length ? i + 1 : i);
      append(SugarHighToken.comment);
      return i;
    }
    if (curr == ' ' || curr == '\n') {
      if (curr == ' ' &&
          (_isSpaces(current) || current.isEmpty || isJsxLiterals)) {
        var end = i + 1;
        while (at(end) == ' ') {
          end++;
        }
        current += code.substring(i, end);
        i = end - 1;
        if (at(end) == '<') append();
      } else {
        append();
        current = curr;
        append();
      }
      return i;
    }

    if (jsxExprDepth != 0 && curr == '}') {
      append();
      current = curr;
      append();
      jsxExprDepth--;
    } else if ((isJsxLiterals && !_jsxBrackets.contains(curr)) ||
        inTemplateLiterals ||
        ((_isWord(curr) ==
                    _isWord(
                      current.isEmpty ? '' : current[current.length - 1],
                    ) ||
                jsxChild) &&
            !_signs.contains(curr))) {
      current += curr;
    } else {
      if (prevCurr == '</') current = prevCurr;
      append();
      if (prevCurr != '</') current = curr;
      if (currNext == '</' || currNext == '/>') {
        current = currNext;
        append();
        i++;
      } else if (_jsxBrackets.contains(curr)) {
        append();
      }
    }
    if (jsxExprDepth != 0 && curr == '{') jsxExprDepth++;
    return i;
  }

  /// Whether the `<` or `</` at [i] opens a JSX tag rather than a type
  /// argument or a generic's parameters (javascript-runtime.js:568-620).
  void _maybeEnterJsx(int i, String curr, String next) {
    var before = i - 1;
    while (before >= 0 && _space.hasMatch(code[before])) {
      before--;
    }
    final prevChar = at(before);
    var typeArgFromPending = false;
    var jsxFromPending = false;
    if (current.isNotEmpty && !_isSpaces(current)) {
      final word = current;
      if (_isCls(word) || word == 'true' || word == 'false') {
        typeArgFromPending = true;
      } else if (keywords.contains(word) && _isIdentifier(word)) {
        jsxFromPending = true;
      } else if (_isIdentifier(word)) {
        typeArgFromPending = true;
      }
    }
    final lastType = last?.$1;
    final lastText = last?.$2 ?? '';
    final isTypeArgStart =
        curr == '<' &&
        _typeArgBefore.hasMatch(prevChar) &&
        (typeArgFromPending ||
            (!jsxFromPending &&
                (lastType == SugarHighToken.identifier ||
                    lastType == SugarHighToken.classNumber ||
                    (lastType == SugarHighToken.sign &&
                        (lastText == ')' || lastText == ']')))));
    final isGenericStart = curr == '<' && _isTypeParameterListStart(code, i);
    if (isTypeArgStart || isGenericStart) return;
    jsxTag = next == '/' ? 2 : 1;
    if (curr == '<' &&
        (next == '/' || _alpha.hasMatch(next)) &&
        !inStringContent &&
        !inJsxLiterals &&
        !regexQuoteStart) {
      jsxEnter = true;
    }
  }

  /// A `/` that starts no comment (javascript-runtime.js:636-696): a
  /// regular expression where one may start and it closes on its line, else
  /// an operator.
  int _regex(int index, String curr) {
    var i = index;
    append();
    final last = this.last;
    if (last != null &&
        !((last.$1 == SugarHighToken.sign && last.$2 != ')') ||
            last.$1 == SugarHighToken.comment)) {
      current = curr;
      append();
      return i;
    }
    regexQuoteStart = true;
    final start = i++;
    var foundClose = false;
    var inCharClass = false;
    for (; i < code.length && code[i] != '\n'; i++) {
      final ch = code[i];
      if (ch == r'\') {
        if (at(i + 1) == '\n') break;
        i++;
        continue;
      }
      if (ch == '[') inCharClass = true;
      if (ch == ']') inCharClass = false;
      if (ch == '/' && !inCharClass) {
        foundClose = true;
        while (_lower.hasMatch(at(i + 1))) {
          i++;
        }
        break;
      }
    }
    regexQuoteStart = false;
    if (start != i && foundClose) {
      current = code.substring(start, i + 1);
      append(SugarHighToken.string);
      return i;
    }
    current = curr;
    append();
    return start;
  }
}

/// The lines of [code], each its tokens: `assemble` (shared.js:19-64). The
/// highlighter joins them with a line break each.
List<List<SugarHighPair>> sugarHighLines(String code) {
  final tokens = sugarHighTokens(code);
  final lines = <List<SugarHighPair>>[];
  var line = <SugarHighPair>[];
  void flush() {
    lines.add(line);
    line = [];
  }

  var lastWasBreak = false;
  for (var index = 0; index < tokens.length; index++) {
    final (type, value) = tokens[index];
    if (type != SugarHighToken.lineBreak) {
      final parts = value.split('\n');
      for (var part = 0; part < parts.length; part++) {
        line.add((type, parts[part]));
        if (part < parts.length - 1) flush();
      }
      lastWasBreak = false;
    } else {
      if (lastWasBreak) {
        lines.add([]);
      } else {
        flush();
      }
      if (index == tokens.length - 1) lines.add([]);
      lastWasBreak = true;
    }
  }
  if (line.isNotEmpty) flush();
  return lines;
}

// PORT STATUS: confidence=high todos=0 upstream=sugar-high@2.6.0 lib/presets/javascript-runtime.js, lib/shared.js
