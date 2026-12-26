import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/focus_target.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/checks.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `SegmentedControl`: a radio group drawn as buttons on one
/// track. Choosing a segment writes its option's value.
///
/// The chosen segment is raised on the surface colour, or filled with the
/// accent for `variant: "solid"`; `outline` borders the track. The default
/// size is `lg` and the corners are a pill's unless `pill` is false. `block`
/// shares the width out equally. The group is one tab stop, the chosen
/// segment or the first; the arrow keys (which wrap), Home and End move the
/// focus and choose. `checks` show under it once it was left or has a value.
Widget buildSegmentedControl(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = SegmentedControlProps(props);
  return _SegmentedControlView(
    label: view.label,
    options: InputOption.listOf(view.options),
    value: asInputText(props.value('value')),
    rawValue: props.value('value'),
    block: view.block ?? false,
    variant: view.variant,
    disabled: view.disabled ?? false,
    size: view.size,
    pill: view.pill,
    check: firstFailedCheck(node),
    write: valueWriter(node, props, 'value'),
  );
}

class _SegmentedControlView extends StatefulWidget {
  const _SegmentedControlView({
    required this.label,
    required this.options,
    required this.value,
    required this.rawValue,
    required this.block,
    required this.variant,
    required this.disabled,
    required this.size,
    required this.pill,
    required this.check,
    required this.write,
  });

  final String? label;
  final List<InputOption> options;
  final String value;
  final Object? rawValue;
  final bool block;
  final A2uiActionVariant variant;
  final bool disabled;
  final A2uiControlSize size;
  final bool pill;
  final FailedCheck? check;
  final bool Function(Object? value)? write;

  @override
  State<_SegmentedControlView> createState() => _SegmentedControlViewState();
}

class _SegmentedControlViewState extends State<_SegmentedControlView> {
  final List<FocusNode> _nodes = [];
  late String _value = widget.value;
  bool _touched = false;

  /// Whether the user chose in a control with a literal value: the choice
  /// then wins over the literal, as CopilotKit's local overrides do.
  bool _edited = false;

  @override
  void didUpdateWidget(_SegmentedControlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.write != null || (!_edited && widget.value != oldWidget.value)) {
      _value = widget.value;
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      _nodes.add(FocusNode(debugLabel: 'a2ui segment ${_nodes.length}'));
    }
    return _nodes[index];
  }

  /// `setValue`: a segment is a button, so choosing the chosen one writes
  /// too, and the value becomes the user's.
  void _choose(String value) {
    final write = widget.write;
    if (write == null) {
      _edited = true;
    } else if (!write(value)) {
      return;
    }
    setState(() => _value = value);
  }

  /// CopilotKit's `nextOptionIndex` (inputs.tsx:1376-1392), then the move.
  bool _key(LogicalKeyboardKey key, int index) {
    final count = widget.options.length;
    final next = switch (key) {
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown => (index + 1) % count,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp => (index - 1 + count) % count,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => count - 1,
      _ => null,
    };
    if (next == null) return false;
    _choose(widget.options[next].value);
    focusAndShow(_node(next));
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final size = widget.size;
    final options = widget.options;
    final selected = options.indexWhere((option) => option.value == _value);
    final tabStop = selected < 0 ? 0 : selected;
    final solid = widget.variant == A2uiActionVariant.solid;
    final radius = BorderRadius.circular(
      widget.pill ? 9999 : (theme.radius('sm') ?? 6),
    );
    final base = baseFontSize(context);

    Widget segment(int index) {
      final option = options[index];
      final isSelected = index == selected;
      final Color? background;
      final Color ink;
      if (!isSelected) {
        background = null;
        ink = theme.color(A2uiColorToken.textSecondary);
      } else if (solid) {
        background = theme.color(A2uiColorToken.accent);
        ink = theme.color(A2uiColorToken.onAccent);
      } else {
        background = theme.color(A2uiColorToken.surface);
        ink = theme.color(A2uiColorToken.textDefault);
      }
      return Semantics(
        container: true,
        inMutuallyExclusiveGroup: true,
        checked: isSelected,
        enabled: !widget.disabled,
        label: option.label,
        child: FocusTarget(
          node: _node(index),
          enabled: !widget.disabled,
          tabStop: index == tabStop,
          onPressed: () => _choose(option.value),
          onKey: (key) => _key(key, index),
          onBlur: () => setState(() => _touched = true),
          builder: (context, {required focusVisible}) => FocusRing(
            visible: focusVisible,
            borderRadius: radius,
            child: Container(
              constraints: BoxConstraints(minHeight: controlHeight(size) - 4),
              padding: EdgeInsets.symmetric(horizontal: controlPadX(size)),
              decoration: BoxDecoration(
                color: background,
                borderRadius: radius,
                boxShadow: isSelected && !solid
                    ? theme.shadow(A2uiShadowToken.xs)
                    : null,
              ),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                child: ExcludeSemantics(
                  child: Text(
                    option.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: base * controlFontEm(size),
                      fontWeight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final outline = widget.variant == A2uiActionVariant.outline;
    final trackRadius = BorderRadius.circular(
      widget.pill ? 9999 : (theme.radius('md') ?? 8),
    );
    // The track is a child of the Field's column, which stretches it: it
    // spans the field with `block` or without (inputs.tsx:1449-1451).
    Widget track = CssFlex(
      flex: const A2uiFlexStyle(direction: Axis.horizontal, columnGap: 2),
      box: A2uiBoxStyle(
        padding: const EdgeInsets.all(2),
        borderWidth: outline ? 1 : 0,
        decoration: BoxDecoration(
          color: theme.color(A2uiColorToken.surfaceSecondary),
          border: outline
              ? Border.all(color: theme.color(A2uiColorToken.borderDefault))
              : null,
          borderRadius: trackRadius,
        ),
      ),
      children: [
        for (var i = 0; i < options.length; i++)
          CssFlexItem(
            style: widget.block
                ? const A2uiFlexItemStyle(grow: 1, basis: A2uiLength.percent(0))
                : A2uiFlexItemStyle.normal,
            child: segment(i),
          ),
      ],
    );
    track = Opacity(opacity: widget.disabled ? .5 : 1, child: track);
    final label = widget.label;
    final check = widget.check;
    return FieldFrame(
      label: label,
      check: check != null && (_touched || hasCheckValue(widget.rawValue))
          ? check
          : null,
      control: Semantics(
        container: true,
        role: SemanticsRole.radioGroup,
        label: label == null || label.isEmpty ? null : label,
        child: track,
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
