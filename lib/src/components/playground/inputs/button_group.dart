// The group's keys and roles are Radix's: @radix-ui/react-toggle-group@1.2.1
// and @radix-ui/react-roving-focus@1.2.1 (dist/index.mjs; MIT; fetched and
// checked against CopilotKit's pnpm-lock.yaml, read and never run).

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_color.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:a2ui_kit/src/theme/shadows.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// The playground `ButtonGroup`: a segmented control that holds one of its
/// `options`, under an optional `label`.
///
/// Options are objects with a string `value` and an optional `label` (the
/// value when it has none); anything else is skipped. Choosing one writes
/// its value to the path `value` is bound to; choosing it again keeps it. A
/// literal or missing value stays editable, and a value the agent sets
/// shows at once.
///
/// The group is one tab stop. The arrows move the focus and wrap, Home and
/// End go to the ends, and Enter or Space chooses; a group wider than its
/// room scrolls sideways.
Widget buildButtonGroup(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ButtonGroupProps(props);
  return _ButtonGroup(
    label: view.label,
    value: view.value,
    options: cleanOptions(view.options),
    write: valueWriter(node, props, 'value'),
  );
}

class _ButtonGroup extends StatefulWidget {
  const _ButtonGroup({
    required this.label,
    required this.value,
    required this.options,
    required this.write,
  });

  final String? label;
  final String? value;
  final List<InputOption> options;
  final bool Function(Object? value)? write;

  @override
  State<_ButtonGroup> createState() => _ButtonGroupState();
}

class _ButtonGroupState extends State<_ButtonGroup> {
  late final BoundValue<String> _bound = BoundValue(widget.value ?? '');
  final RovingFocus _roving = RovingFocus();

  @override
  void didUpdateWidget(_ButtonGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bound.follow(widget.value ?? '', widget.write);
  }

  @override
  void dispose() {
    _roving.dispose();
    super.dispose();
  }

  void _choose(String value) {
    // `(v) => v && setValue(v)`: pressing the chosen one gives "", and an
    // option whose value is "" can't be chosen.
    if (value.isEmpty || value == _bound.value) return;
    setState(() => _bound.edit(value, widget.write));
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final options = widget.options;
    final value = _bound.value;
    final active = value.isEmpty
        ? -1
        : options.indexWhere((option) => option.value == value);
    final nodes = _roving.nodes(options.length, active);
    return PlaygroundField(
      label: widget.label,
      control: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.radioGroup,
          child: Container(
            decoration: BoxDecoration(
              color: blackOrWhite(theme.brightness, .025),
              border: Border.all(color: blackOrWhite(theme.brightness, .09)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(2),
                  child: Row(
                    children: [
                      for (final (index, option) in options.indexed)
                        _Segment(
                          option: option,
                          on: index == active,
                          focusNode: nodes[index],
                          onKeyEvent: (event) => _roving.onKey(index, event),
                          onPressed: () => _choose(option.value),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One option: 28px tall with 8px corners and 12.5px medium text.
///
/// Its side padding is 8px, not the `px-3` its class asks for: the toggle
/// group's own `group-data-[spacing=0]/toggle-group:px-2` is the more
/// specific rule (toggle-group.tsx:73), and tailwind-merge keeps both, as
/// their variants differ.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.option,
    required this.on,
    required this.focusNode,
    required this.onKeyEvent,
    required this.onPressed,
  });

  final InputOption option;
  final bool on;
  final FocusNode focusNode;
  final KeyEventResult Function(KeyEvent event) onKeyEvent;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final colors = ShadcnColors.of(theme);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(8);
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: on,
      child: ShadcnPressable(
        onPressed: onPressed,
        borderRadius: radius,
        focusNode: focusNode,
        onKeyEvent: onKeyEvent,
        builder: (context, state) => Container(
          constraints: const BoxConstraints(minHeight: 28, minWidth: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: on
                ? (dark
                      ? blackOrWhite(theme.brightness, .09)
                      : const Color(0xffffffff))
                : (state.hovered ? colors.muted : null),
            borderRadius: radius,
            boxShadow: on
                ? [
                    cssShadow(
                      0,
                      1,
                      2,
                      dark ? oklch(0, 0, 0, .35) : oklch(.21, .012, 285, .16),
                    ),
                  ]
                : null,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              option.label,
              maxLines: 1,
              softWrap: false,
              style: playgroundText(
                12.5,
                weight: FontWeight.w500,
                color: on || state.hovered
                    ? tokens.foreground
                    : tokens.mutedForeground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/components/ui/toggle-group.tsx, examples/showcases/a2ui-playground/src/components/ui/toggle.tsx
