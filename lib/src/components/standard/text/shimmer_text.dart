import 'dart:ui' as ui;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/inline_markdown.dart';
import 'package:a2ui_kit/src/foundation/text/inline_text.dart';
import 'package:a2ui_kit/src/foundation/text/text_styles.dart';
import 'package:a2ui_kit/src/theme/a2ui_kit_theme.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// The standard `ShimmerText`: text with a highlight that moves across it
/// from left to right every 1.5 seconds, for something that is loading
/// (text.tsx:421-444).
///
/// `color` (secondary unless set) paints the text, `size` its type (the
/// text's around it unless set), `lineThrough` strikes it through, and the
/// shared typography props apply. With reduced motion the highlight stands
/// still at the right edge, as in a browser.
Widget buildShimmerText(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ShimmerTextProps(props);
  final theme = A2uiKitScope.themeOf(context);
  final base = baseFontSize(context);
  final size = A2uiTextSize.fromWire(props.value('size'));
  final (em, lineHeight) = size == null ? (1.0, null) : textScale(size);
  final fontSize = base * em;
  final weight = view.fontWeight;
  final align = view.textAlign;
  final truncate = view.truncate ?? false;
  // BUG(port): `maxLines` cuts nothing: the `display: inline-block`
  // (text.tsx:430) that follows `typographyStyle` takes the place of the
  // `-webkit-box` its line clamp needs. Give a long text `maxLines: 1`.
  final text = InlineText(
    segments: collapseCssWhitespace([InlinePlain(view.text ?? '')]),
    style: TextStyle(
      fontSize: fontSize,
      height: lineHeight,
      fontWeight: weight == null ? null : fontWeightOf(weight),
      fontStyle: (view.italic ?? false) ? FontStyle.italic : null,
      fontFeatures: (view.tabularNums ?? false)
          ? const [FontFeature.tabularFigures()]
          : null,
      // The mask gives the glyphs their colour: `color: transparent` over
      // `background-clip: text`. The line is struck in it too (Blink paints
      // decorations into the text clip, text_decoration_painter.cc:137-146).
      color: theme.color(A2uiColorToken.textDefault).withValues(alpha: 1),
      decoration: (view.lineThrough ?? false)
          ? TextDecoration.lineThrough
          : null,
    ),
    textAlign: align == null ? null : textAlignOf(align),
    maxLines: truncate ? 1 : null,
    softWrap: !truncate,
    overflow: truncate ? TextOverflow.ellipsis : null,
  );
  final width = A2uiLength.steps(view.width, step: theme.spacingStep);
  final shimmer = _Shimmer(
    base:
        theme.textColor(view.color ?? 'secondary') ??
        theme.color(A2uiColorToken.textSecondary),
    highlight: _highlight(theme),
    child: text,
  );
  // A percentage is the container's to resolve (`flexItemStyleOf`).
  return width == null || width is A2uiPercent
      ? shimmer
      : SizedBox(
          width: width.resolve(fontSize: fontSize),
          child: shimmer,
        );
}

/// `var(--a2ui-color-shimmer, #d9d9d9)` (text.tsx:433): the theme's shimmer
/// where it sets one. CopilotKit's light theme sets none, and the token
/// then holds another component's fallback (tokens.ts:273).
Color _highlight(A2uiKitTheme theme) {
  final shimmer = theme.color(A2uiColorToken.shimmer);
  return shimmer == standardLightColors[A2uiColorToken.shimmer]
      ? theme.color(A2uiColorToken.shimmerText)
      : shimmer;
}

class _Shimmer extends StatefulWidget {
  const _Shimmer({
    required this.base,
    required this.highlight,
    required this.child,
  });

  final Color base;
  final Color highlight;
  final Widget child;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  // `a2ui-shimmer 1.5s linear infinite`.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _controller.isAnimating) {
      _controller.stop();
    } else if (!still && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// `linear-gradient(90deg, base 0% 40%, highlight 50%, base 60% 100%)`,
  /// twice as wide as the text and repeated, its left edge at [offset].
  Shader _shader(Rect bounds, double offset) => ui.Gradient.linear(
    Offset(offset, 0),
    Offset(offset + 2 * bounds.width, 0),
    [for (final (_, color) in _stops) color],
    [for (final (stop, _) in _stops) stop],
    TileMode.repeated,
  );

  /// The gradient's stops. CSS mixes premultiplied colours (CSS Images 3,
  /// section 3.4.2), Flutter's gradient straight ones: the ramps are cut
  /// into short pieces of the CSS mix.
  List<(double, Color)> get _stops {
    const pieces = 8;
    final Color(a: a0, r: r0, g: g0, b: b0) = widget.base;
    final Color(a: a1, r: r1, g: g1, b: b1) = widget.highlight;
    Color mix(double t) {
      final alpha = a0 + (a1 - a0) * t;
      if (alpha <= 0) return widget.highlight.withValues(alpha: 0);
      double channel(double c0, double c1) =>
          ((c0 * a0 * (1 - t) + c1 * a1 * t) / alpha).clamp(0, 1).toDouble();
      return Color.from(
        alpha: alpha,
        red: channel(r0, r1),
        green: channel(g0, g1),
        blue: channel(b0, b1),
      );
    }

    return [
      (0, widget.base),
      for (var i = 0; i <= pieces; i++) (.4 + .1 * i / pieces, mix(i / pieces)),
      for (var i = pieces - 1; i >= 0; i--)
        (.6 - .1 * i / pieces, mix(i / pieces)),
      (1, widget.base),
    ];
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // `background-position` from 100% to -100% of a picture twice the
        // width: from one width to the left to one to the right. `none`
        // leaves it at 0.
        final still = MediaQuery.disableAnimationsOf(context);
        final position = still ? 0.0 : _controller.value * 2 - 1;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => _shader(bounds, position * bounds.width),
          child: child,
        );
      },
      child: widget.child,
    ),
  );
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/text.tsx
