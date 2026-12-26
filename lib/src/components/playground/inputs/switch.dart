import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/widgets.dart';

/// The playground `Switch`: an on/off setting in a well, its `label` (13px
/// medium) and `description` (11.5px muted) at the start and a 32px switch
/// at the end.
///
/// A click on the switch or its label, Enter or Space turns it over and
/// writes the bool to the path `value` is bound to; a literal or missing
/// value stays editable (false at first). A value the agent sets shows at
/// once.
Widget buildSwitch(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = SwitchProps(props);
  return _Switch(
    label: view.label ?? '',
    description: view.description,
    value: view.value,
    write: valueWriter(node, props, 'value'),
  );
}

class _Switch extends StatefulWidget {
  const _Switch({
    required this.label,
    required this.description,
    required this.value,
    required this.write,
  });

  final String label;
  final String? description;
  final bool? value;
  final bool Function(Object? value)? write;

  @override
  State<_Switch> createState() => _SwitchState();
}

class _SwitchState extends State<_Switch> {
  late final BoundValue<bool> _bound = BoundValue(widget.value ?? false);

  @override
  void didUpdateWidget(_Switch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bound.follow(widget.value ?? false, widget.write);
  }

  void _toggle() => setState(() => _bound.edit(!_bound.value, widget.write));

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final description = widget.description;
    return Container(
      // `px-3.5 py-3`, less the room round the switch that also presses it
      // ([_Track]).
      padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 2, 4),
      // `.a2-well` (globals.css:219-223).
      decoration: BoxDecoration(
        color: tokens.ink.withValues(alpha: .03),
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 4,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  // The switch takes the label as its name.
                  ExcludeSemantics(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggle,
                      child: Text(
                        widget.label,
                        style: playgroundText(
                          13,
                          weight: FontWeight.w500,
                          color: tokens.foreground.withValues(
                            alpha: tokens.foreground.a * .9,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      style: playgroundText(
                        11.5,
                        height: 1.625,
                        color: tokens.mutedForeground,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Semantics(
            container: true,
            toggled: _bound.value,
            label: widget.label,
            child: _Track(on: _bound.value, onPressed: _toggle),
          ),
        ],
      ),
    );
  }
}

/// shadcn's Switch: a 32x18.4px track, its 16px thumb 1px inside; a press
/// within 12px beside it or 8px above or below counts
/// (`after:-inset-x-3 after:-inset-y-2`).
class _Track extends StatelessWidget {
  const _Track({required this.on, required this.onPressed});

  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final colors = ShadcnColors.of(theme);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(9.2);
    // `transition-all`, Tailwind's 150ms.
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    const curve = Cubic(.4, 0, .2, 1);
    // `dark:data-unchecked:bg-input/80`.
    final off = dark
        ? colors.input.withValues(alpha: colors.input.a * .8)
        : colors.input;
    final thumb = dark
        ? (on ? colors.primaryForeground : theme.playground.foreground)
        : colors.background;
    return ShadcnPressable(
      onPressed: onPressed,
      borderRadius: radius,
      hitSlop: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      builder: (context, state) => AnimatedContainer(
        duration: duration,
        curve: curve,
        width: 32,
        height: 18.4,
        decoration: BoxDecoration(
          color: on ? colors.primary : off,
          borderRadius: radius,
          border: Border.all(
            color: state.focusVisible ? colors.ring : const Color(0x00000000),
          ),
        ),
        // `translate-x-[calc(100%-2px)]`: 14px, the room left.
        child: AnimatedAlign(
          duration: duration,
          curve: curve,
          alignment: on
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: AnimatedContainer(
            duration: duration,
            curve: curve,
            width: 16,
            height: 16,
            decoration: BoxDecoration(color: thumb, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/components/ui/switch.tsx
