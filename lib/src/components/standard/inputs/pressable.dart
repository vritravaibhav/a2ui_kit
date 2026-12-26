import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/focus_target.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/interaction/visible_once.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/material.dart';

/// The standard `Pressable`: a clickable flex column that can hold other
/// controls, with no gap unless one is set.
///
/// A click, Enter or Space opens `href`, else sends `onClick`; a control
/// inside it keeps its own clicks and keys. `disabled` greys it out and
/// stops both. `hoverBackground` shows under a pointer, `insetBorder` draws
/// a hairline inside the box that takes no space, `tooltip` shows on hover,
/// `ariaPressed` makes it a toggle button for screen readers, and
/// `onVisible` is sent once, when it first shows. `role` is ignored, as in
/// CopilotKit.
///
/// Deliberate difference (in a browser a click on a TextField, CheckBox,
/// Select, Slider or other native control inside a Pressable bubbles, so it
/// presses the Pressable too): a tap goes to the innermost control alone,
/// because Flutter's gesture arena gives a tap to one recognizer.
Widget buildPressable(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => _PressableView(props: props, buildChild: buildChild);

/// `layoutStyle(props)` with what a Pressable puts over it (inputs.tsx:
/// 431-443): the column direction, the hover background and the inset
/// hairline.
class _PressableCss extends ContainerCss {
  _PressableCss(super.props, {required super.theme, required super.fontSize})
    : super.layout() {
    direction = Axis.vertical;
    // BUG(port): Pressable with `shadow: true` draws no shadow: its
    // `boxShadow: undefined` without `insetBorder` replaces layoutStyle's
    // (inputs.tsx:438-440).
    shadow = null;
  }

  /// The colour of `inset 0 0 0 1px`, or null for none.
  Color? insetRing;

  @override
  A2uiBoxStyle toBox() {
    final box = super.toBox();
    final ring = insetRing;
    if (ring == null) return box;
    final border = borderColor;
    return A2uiBoxStyle(
      padding: box.padding,
      borderWidth: box.borderWidth,
      decoration: BoxDecoration(
        color: background,
        border: _InsetRing(
          ring,
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        borderRadius: radius,
      ),
      width: box.width,
      height: box.height,
      minWidth: box.minWidth,
      minHeight: box.minHeight,
      maxWidth: box.maxWidth,
      maxHeight: box.maxHeight,
      aspectRatio: box.aspectRatio,
      fill: box.fill,
      clip: box.clip,
    );
  }
}

/// A box's border and, inside it, CSS's `inset 0 0 0 1px` shadow: a hairline
/// along the padding box, which layout does not see (RULEBOOK section 2, the
/// inset shadow row).
class _InsetRing extends Border {
  const _InsetRing(this.ring, {required BorderSide side})
    : super(top: side, right: side, bottom: side, left: side);

  final Color ring;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    super.paint(
      canvas,
      rect,
      textDirection: textDirection,
      shape: shape,
      borderRadius: borderRadius,
    );
    final inner = (borderRadius ?? BorderRadius.zero)
        .toRRect(rect)
        .deflate(top.style == BorderStyle.none ? 0 : top.width);
    canvas.drawDRRect(inner, inner.deflate(1), Paint()..color = ring);
  }

  @override
  bool operator ==(Object other) =>
      other is _InsetRing && other.ring == ring && other.top == top;

  @override
  int get hashCode => Object.hash(ring, top);
}

class _PressableView extends StatefulWidget {
  const _PressableView({required this.props, required this.buildChild});

  final ComponentProps props;
  final ChildWidgetBuilder buildChild;

  @override
  State<_PressableView> createState() => _PressableViewState();
}

class _PressableViewState extends State<_PressableView> {
  bool _hovered = false;

  Future<void> _press() async {
    final view = PressableProps(widget.props);
    final href = view.href;
    if (href != null && href.isNotEmpty) {
      await openSafeUrl(context, href);
    } else {
      await view.onClick?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final props = widget.props;
    final view = PressableProps(props);
    final theme = A2uiKitScope.themeOf(context);
    final disabled = view.disabled ?? false;
    final css = _PressableCss(
      props,
      theme: theme,
      fontSize: baseFontSize(context),
    );
    if (view.insetBorder ?? false) {
      css.insetRing = theme.color(A2uiColorToken.borderDefault);
    }
    final hoverBackground = view.hoverBackground;
    if (_hovered && hoverBackground != null && !disabled) {
      css.background = theme.backgroundColor(hoverBackground);
    }
    final envelope = KitEnvelope.of(props);
    var box = flexContainer(
      context,
      props: props,
      css: css,
      children: view.children,
      buildChild: widget.buildChild,
      childPosition: CardScope.of(context),
      wired: false,
    );
    // Always present (one tree shape, RULEBOOK section 2): the children keep
    // their state when `disabled` flips.
    box = Opacity(opacity: disabled ? .5 : 1, child: box);
    final radius = (css.radius ?? BorderRadius.zero).resolve(
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    Widget pressable = FocusTarget(
      enabled: !disabled,
      holdsFocusables: true,
      onHover: (hovered) => setState(() => _hovered = hovered),
      onPressed: () => unawaited(_press()),
      builder: (context, {required focusVisible}) =>
          FocusRing(visible: focusVisible, borderRadius: radius, child: box),
    );
    // In NodeView's node while it puts one there ([KitEnvelope.wrapped]).
    // The envelope's label replaces the name the content would give; the
    // content then stays readable as nodes of its own.
    pressable = Semantics(
      container: !envelope.wrapped,
      explicitChildNodes: envelope.label != null,
      button: true,
      enabled: !disabled,
      toggled: view.ariaPressed,
      child: pressable,
    );
    final tooltip = view.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      pressable = Tooltip(message: tooltip, child: pressable);
    }
    final onVisible = view.onVisible;
    if (onVisible != null) {
      pressable = VisibleOnce(
        onVisible: () => unawaited(onVisible()),
        child: pressable,
      );
    }
    return pressable;
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
