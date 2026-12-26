import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/text_styles.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// The standard `FlashcardFlip`: a card that shows its `front`, and its
/// `back` once clicked (feedback.tsx:154-194).
///
/// A toggle button the width of its container and at least 140px high: a
/// click, a tap, Enter and Space flip it, and a screen reader hears which
/// side shows. The `hint` shows under the front only.
Widget buildFlashcardFlip(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = FlashcardFlipProps(props);
  return _Flashcard(
    front: view.front ?? '',
    back: view.back ?? '',
    hint: view.hint,
  );
}

class _Flashcard extends StatefulWidget {
  const _Flashcard({
    required this.front,
    required this.back,
    required this.hint,
  });

  final String front;
  final String back;
  final String? hint;

  @override
  State<_Flashcard> createState() => _FlashcardState();
}

class _FlashcardState extends State<_Flashcard> {
  bool _flipped = false;

  void _flip() => setState(() => _flipped = !_flipped);

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final base = baseFontSize(context);
    final radius = BorderRadius.circular(theme.radius('xl') ?? 16);
    final hint = widget.hint;
    Widget line(
      String text,
      A2uiTextSize size, {
      required Color color,
      FontWeight? weight,
    }) {
      final (em, lineHeight) = textScale(size);
      // An empty `<span>` has no line box: no height, but its gap.
      if (text.isEmpty) return const SizedBox.shrink();
      return Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: base * em,
          height: lineHeight,
          fontWeight: weight,
          color: color,
        ),
      );
    }

    // `aria-pressed` (feedback.tsx:161).
    return Semantics(
      container: true,
      button: true,
      toggled: _flipped,
      child: Activatable(
        onActivate: _flip,
        shortcuts: buttonShortcuts,
        borderRadius: radius,
        ringOffset: 2,
        child: CssFlex(
          flex: A2uiFlexStyle(
            align: A2uiAlign.center,
            justify: A2uiJustify.center,
            rowGap: theme.space(2),
          ),
          box: A2uiBoxStyle(
            width: const A2uiLength.percent(1),
            minHeight: const A2uiLength.px(140),
            padding: EdgeInsets.all(theme.space(5)),
            borderWidth: 1,
            decoration: BoxDecoration(
              color: theme.color(
                _flipped
                    ? A2uiColorToken.surfaceSecondary
                    : A2uiColorToken.surface,
              ),
              border: Border.all(
                color: theme.color(A2uiColorToken.borderDefault),
              ),
              borderRadius: radius,
            ),
          ),
          children: [
            line(
              _flipped ? widget.back : widget.front,
              A2uiTextSize.lg,
              weight: FontWeight.w600,
              color: theme.color(A2uiColorToken.textDefault),
            ),
            if (hint != null && !_flipped)
              line(
                hint,
                A2uiTextSize.sm,
                color: theme.color(A2uiColorToken.textTertiary),
              ),
          ],
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/feedback.tsx
