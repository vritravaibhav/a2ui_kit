// The group's keys and roles are Radix's: @radix-ui/react-toggle-group@1.2.1
// and @radix-ui/react-roving-focus@1.2.1 (dist/index.mjs; MIT; fetched and
// checked against CopilotKit's pnpm-lock.yaml, read and never run).

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The playground `ChipSelect`: any number of `options` as chips that wrap,
/// under an optional `label`, with "N selected" at the end of its line.
///
/// Options are objects with a string `value` and an optional `label` (the
/// value when it has none); anything else is skipped. A press adds the
/// option's value to the list, after those chosen before it, or takes it
/// away, and writes the list to the path `value` is bound to; a literal or
/// missing value stays editable, and a list the agent sets shows at once.
/// Values that no option has are kept and counted.
///
/// The chips are one tab stop. The arrows move the focus and wrap, Home and
/// End go to the ends, and Enter or Space presses. For screen readers each
/// chip is a toggle button; Radix's `role="toolbar"` round them has no
/// counterpart in Flutter.
Widget buildChipSelect(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ChipSelectProps(props);
  return _ChipSelect(
    label: view.label,
    value: [for (final value in view.value) ComponentProps.unwrap(value)],
    options: cleanOptions(view.options),
    write: valueWriter(node, props, 'value'),
  );
}

class _ChipSelect extends StatefulWidget {
  const _ChipSelect({
    required this.label,
    required this.value,
    required this.options,
    required this.write,
  });

  final String? label;
  final List<Object?> value;
  final List<InputOption> options;
  final bool Function(Object? value)? write;

  @override
  State<_ChipSelect> createState() => _ChipSelectState();
}

class _ChipSelectState extends State<_ChipSelect> {
  late final BoundValue<List<Object?>> _bound = BoundValue(widget.value);
  final RovingFocus _roving = RovingFocus();

  @override
  void didUpdateWidget(_ChipSelect oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bound.follow(widget.value, widget.write, equals: listEquals);
  }

  @override
  void dispose() {
    _roving.dispose();
    super.dispose();
  }

  void _toggle(String value) {
    final chosen = _bound.value;
    final next = chosen.contains(value)
        ? [
            for (final other in chosen)
              if (other != value) other,
          ]
        : [...chosen, value];
    setState(() => _bound.edit(next, widget.write));
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final chosen = _bound.value;
    final nodes = _roving.nodes(
      options.length,
      options.indexWhere((option) => chosen.contains(option.value)),
    );
    return PlaygroundField(
      label: widget.label,
      right: chosen.isEmpty ? null : '${chosen.length} selected',
      control: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (index, option) in options.indexed)
                _Chip(
                  option: option,
                  on: chosen.contains(option.value),
                  focusNode: nodes[index],
                  onKeyEvent: (event) => _roving.onKey(index, event),
                  onPressed: () => _toggle(option.value),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One option: a pill 28px tall, in the accent with a tick when it is on.
class _Chip extends StatelessWidget {
  const _Chip({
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
    final accent = tokens.tones[A2uiTone.accent]!;
    const radius = BorderRadius.all(Radius.circular(999));
    // `transition-colors`, Tailwind's 150ms.
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    return Semantics(
      container: true,
      button: true,
      toggled: on,
      child: ShadcnPressable(
        onPressed: onPressed,
        borderRadius: radius,
        focusNode: focusNode,
        onKeyEvent: onKeyEvent,
        builder: (context, state) {
          // The toggle's `hover:text-foreground` outranks both inks.
          final ink = state.hovered
              ? tokens.foreground
              : on
              ? accent
              : tokens.foreground.withValues(alpha: tokens.foreground.a * .8);
          return AnimatedContainer(
            duration: duration,
            curve: const Cubic(.4, 0, .2, 1),
            constraints: const BoxConstraints(minHeight: 28, minWidth: 32),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: on
                  ? accent.withValues(alpha: accent.a * .14)
                  : blackOrWhite(theme.brightness, state.hovered ? .05 : .02),
              borderRadius: radius,
              border: Border.all(
                color: state.focusVisible
                    ? colors.ring
                    : on
                    ? accent.withValues(alpha: accent.a * .5)
                    : blackOrWhite(theme.brightness, .1),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                if (on)
                  LucideGlyph(
                    lucideImport('Check', LucideRelease.playground),
                    size: 12,
                    strokeWidth: 2.75,
                    color: ink,
                  ),
                Flexible(
                  child: Text(
                    option.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: playgroundText(
                      12.5,
                      weight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/components/ui/toggle-group.tsx, examples/showcases/a2ui-playground/src/components/ui/toggle.tsx
