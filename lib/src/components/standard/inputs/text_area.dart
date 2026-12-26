import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/text_field.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/checks.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The standard `TextArea`: a labelled text area that writes what the user
/// types to the path `value` is bound to, as a string.
///
/// It is `rows` lines tall (3) and scrolls past them; with `autoResize` it
/// grows with its text from the user's first edit on. `maxRows` caps either
/// height. The default size is `xl`. `checks` show under the field once it
/// was left or holds a value; a `required` one must be filled in before a
/// Form submits. Enter starts a new line and never submits. `name` is
/// accepted and ignored, as in CopilotKit (there is no native form post).
///
/// Deliberate difference (a browser draws a handle in the corner of a text
/// area without `autoResize`, to drag it taller): there is no handle,
/// because Flutter's text field has none.
Widget buildTextArea(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = TextAreaProps(props);
  // `max-height` is set while `maxRows` is truthy (inputs.tsx:584).
  final maxRows = view.maxRows;
  return KitTextControl(
    label: view.label,
    placeholder: view.placeholder,
    value: asInputText(props.value('value')),
    rawValue: props.value('value'),
    variant: TextFieldVariant.longText,
    required: view.required ?? false,
    disabled: view.disabled ?? false,
    invalid: view.invalid ?? false,
    size: view.size,
    pill: false,
    rows: _htmlRows(view.rows),
    maxRows: maxRows == 0 ? null : maxRows,
    autoResize: view.autoResize ?? false,
    check: firstFailedCheck(node),
    write: valueWriter(node, props, 'value'),
    envelope: KitEnvelope.of(props),
  );
}

/// The `rows` of a `<textarea>` as HTML reads it: a whole number (2.5 is 2),
/// and its default of 2 for anything below 1.
double _htmlRows(double rows) => rows >= 1 ? rows.floorToDouble() : 2;

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
