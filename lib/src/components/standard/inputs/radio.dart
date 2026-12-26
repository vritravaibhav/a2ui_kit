import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/choices.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/focus_target.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/form_scope.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The standard `Radio`: one radio button and its `label` (else its
/// `value`), 8px apart.
///
/// It writes nothing, as in CopilotKit, whose radio is uncontrolled: a click
/// or Space chooses it and it stays chosen. A RadioGroup or a ChoicePicker
/// is what holds a choice. `disabled` stops it without greying it out.
/// `required` is told to screen readers only: a browser's radio with no
/// `name` belongs to no group, so it never holds a Form back (Chromium 159:
/// `validity.valid` is true for one that is not chosen).
Widget buildRadio(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = RadioProps(props);
  return _RadioView(
    label: view.label ?? view.value ?? '',
    disabled: view.disabled ?? false,
    required: view.required ?? false,
    envelope: KitEnvelope.of(props),
  );
}

class _RadioView extends StatefulWidget {
  const _RadioView({
    required this.label,
    required this.disabled,
    required this.required,
    required this.envelope,
  });

  final String label;
  final bool disabled;
  final bool required;

  /// The envelope's name: the `<input>` takes it (`controlAria`,
  /// inputs.tsx:1268), its `<label>` only hidden and live (:1252).
  final KitEnvelope envelope;

  @override
  State<_RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<_RadioView> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final envelope = widget.envelope;
    // In NodeView's node while it puts one there ([KitEnvelope.wrapped]),
    // named by the envelope's label in place of the radio's own.
    return Semantics(
      container: !envelope.wrapped,
      inMutuallyExclusiveGroup: true,
      checked: _checked,
      enabled: !widget.disabled,
      isRequired: widget.required ? true : null,
      label: envelope.label == null ? widget.label : null,
      child: FocusTarget(
        enabled: !widget.disabled,
        onPressed: () => setState(() => _checked = true),
        onEnter: () => A2uiFormScope.maybeOf(context)?.submitImplicitly(),
        builder: (context, {required focusVisible}) => ExcludeSemantics(
          child: CssFlex(
            flex: const A2uiFlexStyle(
              direction: Axis.horizontal,
              align: A2uiAlign.center,
              columnGap: 8,
            ),
            box: const A2uiBoxStyle(fill: false),
            children: [
              CssFlexItem(
                style: const A2uiFlexItemStyle(shrink: 0),
                child: FocusRing(
                  visible: focusVisible,
                  borderRadius: BorderRadius.circular(10),
                  child: CheckMark(
                    kind: CheckMarkKind.radio,
                    checked: _checked,
                  ),
                ),
              ),
              // Only the check itself has the pointer cursor (styles.ts:54);
              // a `<label>` has the arrow.
              MouseRegion(
                cursor: SystemMouseCursors.basic,
                child: Text(
                  widget.label,
                  style: controlTextStyle(context, A2uiTextSize.md),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
