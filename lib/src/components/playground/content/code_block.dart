import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/focusable_scroll_box.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/sugar_high.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The playground `CodeBlock`: `code` with its syntax in colour, in a card
/// under a line that names it and copies it.
///
/// The name is the `filename`, else the `language`, else "code", after
/// three dots. Copy puts the code on the clipboard and says "Copied" for
/// 1.2 seconds. The code keeps its spaces and line breaks, with tab stops
/// every 4 columns (Tailwind's), and scrolls sideways when a line is wider
/// than the card.
///
/// Every language is coloured by the same rules, sugar-high's for
/// JavaScript, JSX and TypeScript: the playground never tells it the
/// language (`highlight(code)`, content.tsx:111).
Widget buildCodeBlock(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = CodeBlockProps(props);
  return _CodeBlock(
    code: view.code ?? '',
    name: view.filename ?? view.language ?? 'code',
  );
}

class _CodeBlock extends StatefulWidget {
  const _CodeBlock({required this.code, required this.name});

  final String code;
  final String name;

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  late List<SugarHighPair> _tokens = _highlight(widget.code);

  @override
  void didUpdateWidget(_CodeBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) _tokens = _highlight(widget.code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final type = theme.typography;
    TextStyle mono(TextStyle style) => style.copyWith(
      fontFamily: type.monoFontFamily,
      fontFamilyFallback: type.monoFontFamilyFallback,
    );
    final dot = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: blackOrWhite(theme.brightness, .15),
      ),
      child: const SizedBox.square(dimension: 8),
    );
    return playgroundOverflowCard(
      tokens: tokens,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: tokens.line)),
            ),
            child: Row(
              children: [
                Row(spacing: 4, children: [dot, dot, dot]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.name,
                    style: mono(
                      playgroundText(11, color: tokens.mutedForeground),
                    ),
                  ),
                ),
                _CopyButton(text: widget.code),
              ],
            ),
          ),
          FocusableScrollBox(
            keyboardScroller: true,
            child: FocusableScrollBox.scrollView(
              axis: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                // An empty `<pre>` holds no line: it is its padding tall.
                child: _tokens.isEmpty
                    ? const SizedBox.shrink()
                    : Text.rich(
                        TextSpan(
                          children: [
                            for (final (kind, text) in _tokens)
                              TextSpan(
                                text: text,
                                style: TextStyle(
                                  color: codeTokenColor(kind, theme.brightness),
                                ),
                              ),
                          ],
                        ),
                        softWrap: false,
                        style: mono(
                          playgroundText(
                            12.5,
                            height: 1.65,
                            color: tokens.foreground,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `tab-size: 4`, Tailwind's preflight (tailwindcss@4.3.3 preflight.css:32).
const int _tabSize = 4;

/// The coloured pieces of [code], laid out as `white-space: pre` lays them
/// out: a tab reaches the next tab stop, and the empty line after a last
/// line break does not show (CSS 2.1 section 9.4.2).
List<SugarHighPair> _highlight(String code) {
  // The HTML parser reads `\r\n` and `\r` as a line break; the highlighter
  // has seen them by then.
  final pieces = <SugarHighPair>[];
  var column = 0;
  void add(SugarHighToken kind, String text) {
    final shown = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x09) {
        final next = (column ~/ _tabSize + 1) * _tabSize;
        shown.write(' ' * (next - column));
        column = next;
      } else {
        shown.writeCharCode(rune);
        column = rune == 0x0a ? 0 : column + 1;
      }
    }
    if (shown.isNotEmpty) pieces.add((kind, shown.toString()));
  }

  final lines = sugarHighLines(code);
  for (final (index, line) in lines.indexed) {
    if (index > 0) add(SugarHighToken.lineBreak, '\n');
    for (final (kind, text) in line) {
      add(kind, text.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));
    }
  }
  if (pieces.length > 1 && pieces.last.$2 == '\n') pieces.removeLast();
  return pieces;
}

/// The Copy button of the card's first line: 11px with a 12px icon, on a 5%
/// fill while hovered.
class _CopyButton extends StatefulWidget {
  const _CopyButton({required this.text});

  final String text;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  bool _copied = false;

  /// One for each press, as each sets its own `setTimeout`: the first to
  /// end takes "Copied" away.
  final Set<Timer> _timers = {};

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  void _copy() {
    // `void navigator.clipboard?.writeText()`: a refusal is not shown.
    unawaited(
      Clipboard.setData(
        ClipboardData(text: widget.text),
      ).then((_) {}, onError: (Object _) {}),
    );
    setState(() => _copied = true);
    late final Timer timer;
    timer = Timer(const Duration(milliseconds: 1200), () {
      _timers.remove(timer);
      setState(() => _copied = false);
    });
    _timers.add(timer);
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final radius = BorderRadius.circular(8);
    return Semantics(
      container: true,
      button: true,
      child: ShadcnPressable(
        onPressed: _copy,
        borderRadius: radius,
        // A plain `<button>`: the browser's own outline, not shadcn's halo.
        ring: false,
        builder: (context, state) {
          final ink = state.hovered
              ? tokens.foreground
              : tokens.mutedForeground;
          return FocusRing(
            visible: state.focusVisible,
            borderRadius: radius,
            offset: 0,
            color: A2uiColorToken.outlineRing,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: state.hovered
                    ? blackOrWhite(theme.brightness, .05)
                    : null,
                borderRadius: radius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  LucideGlyph(
                    lucideImport(
                      _copied ? 'Check' : 'Copy',
                      LucideRelease.playground,
                    ),
                    size: 12,
                    color: ink,
                  ),
                  Text(
                    _copied ? 'Copied' : 'Copy',
                    style: playgroundText(11, color: ink),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/content.tsx, examples/showcases/a2ui-playground/src/app/globals.css
