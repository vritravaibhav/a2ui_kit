import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/choices.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/focus_target.dart';
import 'package:a2ui_kit/src/components/standard/inputs/text_field.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/checks.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/form_scope.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `ChoicePicker`: a labelled list of options that writes the
/// chosen values, always as a list.
///
/// One option can be chosen (`mutuallyExclusive`, radios), and choosing it
/// again clears it, or several (`multipleSelection`, checkboxes). With
/// `displayStyle: "chips"` both are wrapping pills. `filterable` puts a
/// search field above, which keeps the options whose label contains the
/// text. The arrow keys move between radios and choose, as in a browser. A
/// `required` picker needs a choice before a Form submits, unless it is
/// disabled. `checks` show under it once it was left or has a choice.
///
/// Deliberate difference (Chrome's search field draws a clear button while
/// it has text): the filter field has none, because Flutter's text field
/// has no search type; Escape clears it, as in Chrome.
Widget buildChoicePicker(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ChoicePickerProps(props);
  return _ChoicePickerView(
    label: view.label,
    options: InputOption.listOf(view.options),
    value: [for (final item in view.value) ComponentProps.unwrap(item)],
    multiple: view.variant == ChoicePickerVariant.multipleSelection,
    chips: view.displayStyle == ChoicePickerDisplayStyle.chips,
    filterable: view.filterable,
    disabled: view.disabled ?? false,
    required: view.required ?? false,
    check: firstFailedCheck(node),
    write: valueWriter(node, props, 'value'),
  );
}

class _ChoicePickerView extends StatefulWidget {
  const _ChoicePickerView({
    required this.label,
    required this.options,
    required this.value,
    required this.multiple,
    required this.chips,
    required this.filterable,
    required this.disabled,
    required this.required,
    required this.check,
    required this.write,
  });

  final String? label;
  final List<InputOption> options;
  final List<Object?> value;
  final bool multiple;
  final bool chips;
  final bool filterable;
  final bool disabled;
  final bool required;
  final FailedCheck? check;
  final bool Function(Object? value)? write;

  @override
  State<_ChoicePickerView> createState() => _ChoicePickerViewState();
}

/// The invisible `<input required>` of a required ChoicePicker (inputs.tsx:
/// 1005-1030): a text field that holds the choice, so that an empty one
/// holds a Form back.
class _Sentinel implements FormFieldValidity {
  _Sentinel(this.picker);

  final _ChoicePickerViewState picker;

  @override
  BuildContext get context => picker.context;

  @override
  bool get blocksImplicitSubmission => true;

  @override
  String? get validationMessage =>
      // `value={chosen.join(",")}`: one empty value is an empty text.
      !picker.widget.disabled && picker._chosen.join(',').isEmpty
      ? FormValidationMessages.fillOut
      : null;

  @override
  void reportValidity(String message) => picker._report(message);
}

class _ChoicePickerViewState extends State<_ChoicePickerView> {
  final List<FocusNode> _nodes = [];
  late final _Sentinel _sentinel = _Sentinel(this);
  A2uiFormController? _form;
  late List<Object?> _chosen = widget.value;
  String _filter = '';
  bool _touched = false;
  String? _reported;

  /// Whether the user chose in a picker with a literal value: the choice
  /// then wins over the literal, as CopilotKit's local overrides do.
  bool _edited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  void _attach() {
    final form = widget.required ? A2uiFormScope.maybeOf(context) : null;
    if (form == _form) return;
    _form?.removeField(_sentinel);
    _form = form?..addField(_sentinel);
  }

  @override
  void didUpdateWidget(_ChoicePickerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.write != null || !_edited) _chosen = widget.value;
    _attach();
  }

  @override
  void dispose() {
    _form?.removeField(_sentinel);
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      final node = FocusNode(debugLabel: 'a2ui choice ${_nodes.length}');
      _nodes.add(node..addListener(_focusMoved));
    }
    return _nodes[index];
  }

  /// The radios' tab stop depends on which of them has the focus.
  void _focusMoved() {
    if (mounted) setState(() {});
  }

  void _report(String message) {
    setState(() {
      _reported = message;
      _touched = true;
    });
    if (_nodes.isNotEmpty) focusAndShow(_nodes.first);
  }

  void _blurred() => setState(() => _touched = true);

  void _toggle(String value) {
    final chosen = _chosen;
    final next = widget.multiple
        ? chosen.contains(value)
              ? [
                  for (final item in chosen)
                    if (item != value) item,
                ]
              : [...chosen, value]
        : [if (!chosen.contains(value)) value];
    final write = widget.write;
    if (write == null) {
      _edited = true;
    } else if (!write(next)) {
      return;
    }
    setState(() {
      _chosen = next;
      _reported = null;
    });
  }

  /// A native radio's arrow keys: the next or previous radio of the group,
  /// wrapping, takes the focus and a click.
  bool _radioKey(LogicalKeyboardKey key, int index, List<InputOption> shown) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return false;
    }
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final delta = switch (key) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowRight => rtl ? -1 : 1,
      LogicalKeyboardKey.arrowLeft => rtl ? 1 : -1,
      _ => 0,
    };
    if (delta == 0 || shown.length < 2) return false;
    final next = (index + delta + shown.length) % shown.length;
    focusAndShow(_node(next));
    _toggle(shown[next].value);
    return true;
  }

  Widget _chip(int index, InputOption option) {
    final theme = A2uiKitScope.themeOf(context);
    final isSelected = _chosen.contains(option.value);
    final radius = BorderRadius.circular(9999);
    return Semantics(
      container: true,
      button: true,
      toggled: isSelected,
      enabled: !widget.disabled,
      label: option.label,
      child: FocusTarget(
        node: _node(index),
        enabled: !widget.disabled,
        onPressed: () => _toggle(option.value),
        onBlur: _blurred,
        builder: (context, {required focusVisible}) => FocusRing(
          visible: focusVisible,
          borderRadius: radius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.color(A2uiColorToken.surfaceSecondary)
                  : null,
              border: Border.all(
                color: theme.color(
                  isSelected
                      ? A2uiColorToken.accent
                      : A2uiColorToken.borderDefault,
                ),
              ),
              borderRadius: radius,
            ),
            child: ExcludeSemantics(
              child: Text(
                option.label,
                textAlign: TextAlign.center,
                style: controlTextStyle(
                  context,
                  A2uiTextSize.md,
                ).copyWith(color: theme.color(A2uiColorToken.textDefault)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(int index, List<InputOption> shown, {required int checked}) {
    final theme = A2uiKitScope.themeOf(context);
    final option = shown[index];
    final description = option.description;
    final multiple = widget.multiple;
    final isChecked = multiple
        ? _chosen.contains(option.value)
        : index == checked;
    // One radio is the group's tab stop: the checked one, or, with none
    // checked, whichever Tab meets first, until one of them has the focus.
    final focused = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    final tabStop =
        multiple ||
        (checked >= 0 ? isChecked : focused < 0 || focused == index);
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: multiple ? null : true,
      checked: isChecked,
      enabled: !widget.disabled,
      label: option.label,
      hint: description,
      child: FocusTarget(
        node: _node(index),
        enabled: !widget.disabled,
        tabStop: tabStop,
        onPressed: () => _toggle(option.value),
        onEnter: () => A2uiFormScope.maybeOf(context)?.submitImplicitly(),
        onKey: multiple ? null : (key) => _radioKey(key, index, shown),
        onBlur: _blurred,
        builder: (context, {required focusVisible}) => ExcludeSemantics(
          child: CssFlex(
            flex: const A2uiFlexStyle(
              direction: Axis.horizontal,
              align: A2uiAlign.center,
              columnGap: 8,
            ),
            children: [
              CssFlexItem(
                style: const A2uiFlexItemStyle(shrink: 0),
                child: FocusRing(
                  visible: focusVisible,
                  borderRadius: BorderRadius.circular(10),
                  child: CheckMark(
                    kind: multiple ? CheckMarkKind.round : CheckMarkKind.radio,
                    checked: isChecked,
                  ),
                ),
              ),
              CssFlex(
                flex: const A2uiFlexStyle(),
                box: const A2uiBoxStyle(fill: false),
                children: [
                  Text(
                    option.label,
                    style: controlTextStyle(context, A2uiTextSize.md),
                  ),
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      style: controlTextStyle(context, A2uiTextSize.sm)
                          .copyWith(
                            color: theme.color(A2uiColorToken.textSecondary),
                          ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chips = widget.chips;
    final filter = _filter.toLowerCase();
    final shown = filter.isEmpty
        ? widget.options
        : [
            for (final option in widget.options)
              if (option.label.toLowerCase().contains(filter)) option,
          ];
    // The radios share a name, so of several chosen ones a browser keeps
    // the last checked.
    final checked = shown.lastIndexWhere(
      (option) => _chosen.contains(option.value),
    );
    final check = widget.check;
    final failed = check != null && (_touched || hasCheckValue(_chosen))
        ? check
        : null;
    final reported = _reported;
    final label = widget.label;
    final group = Semantics(
      container: true,
      explicitChildNodes: true,
      role: chips || widget.multiple ? null : SemanticsRole.radioGroup,
      label: label == null || label.isEmpty ? null : label,
      isRequired: widget.required ? true : null,
      validationResult: checkValidation(failed),
      child: Opacity(
        opacity: widget.disabled ? .5 : 1,
        child: CssFlex(
          flex: A2uiFlexStyle(
            direction: chips ? Axis.horizontal : Axis.vertical,
            wrap: chips ? A2uiWrap.wrap : A2uiWrap.nowrap,
            rowGap: 8,
            columnGap: 8,
          ),
          children: [
            for (var i = 0; i < shown.length; i++)
              KeyedSubtree(
                key: ValueKey((shown[i].value, i)),
                child: chips
                    ? _chip(i, shown[i])
                    : _row(i, shown, checked: checked),
              ),
          ],
        ),
      ),
    );
    return FieldFrame(
      label: label,
      check: reported == null
          ? failed
          : FailedCheck(message: reported, severity: A2uiCheckSeverity.error),
      control: CssFlex(
        flex: const A2uiFlexStyle(rowGap: 8),
        children: [
          if (widget.filterable)
            KeyedSubtree(key: const ValueKey('filter'), child: _filterField()),
          KeyedSubtree(key: const ValueKey('options'), child: group),
        ],
      ),
    );
  }

  /// `<input type="search" aria-label="Filter options">`.
  Widget _filterField() => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) {
      if (!focused) _blurred();
    },
    onKeyEvent: (node, event) {
      if (event is! KeyDownEvent ||
          event.logicalKey != LogicalKeyboardKey.escape ||
          _filter.isEmpty) {
        return KeyEventResult.ignored;
      }
      setState(() => _filter = '');
      return KeyEventResult.handled;
    },
    child: KitTextControl(
      value: _filter,
      variant: TextFieldVariant.shortText,
      size: A2uiControlSize.lg,
      pill: true,
      placeholder: 'Filter…',
      envelope: const KitEnvelope(label: 'Filter options'),
      disabled: widget.disabled,
      write: (value) {
        setState(() => _filter = value! as String);
        return true;
      },
    ),
  );
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
