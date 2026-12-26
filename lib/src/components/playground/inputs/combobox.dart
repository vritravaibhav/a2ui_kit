// The search list is cmdk's: cmdk@1.1.1 (dist/index.mjs, its published
// build; MIT; fetched and checked against CopilotKit's pnpm-lock.yaml, read
// and never run).

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/command_score.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The playground `Combobox`: one choice from a long list of `options`,
/// found by typing, under an optional `label`.
///
/// The button shows the chosen option's label, else the `placeholder`, else
/// "Search options", and opens a list under it with a search field that has
/// the focus. Options are objects with a string `value` and an optional
/// `label` (the value when it has none); anything else is skipped.
///
/// The search looks in labels and values, best match first
/// ([commandScore]); "No match found" shows when there is none. The arrows
/// move the highlight without wrapping (so do Ctrl+N, J, P and K), Home and
/// End go to the ends, Enter chooses, Escape closes. Choosing writes the
/// value to the path `value` is bound to and closes the list; a literal or
/// missing value stays editable, and a value the agent sets shows at once.
///
/// For screen readers the control is a button, expanded while its list is
/// open and valued by the choice, and each option a button, the highlighted
/// one selected, in a container named "Suggestions": Flutter's combobox role
/// has no semantics checks and fails them in debug.
///
/// In a Modal its popover opens over the dialog, not under it as in
/// CopilotKit (z-index 50 against 1000), where nobody can reach it.
Widget buildCombobox(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ComboboxProps(props);
  return _Combobox(
    label: view.label,
    value: view.value,
    options: cleanOptions(view.options),
    placeholder: view.placeholder,
    write: valueWriter(node, props, 'value'),
  );
}

class _Combobox extends StatefulWidget {
  const _Combobox({
    required this.label,
    required this.value,
    required this.options,
    required this.placeholder,
    required this.write,
  });

  final String? label;
  final String? value;
  final List<InputOption> options;
  final String? placeholder;
  final bool Function(Object? value)? write;

  @override
  State<_Combobox> createState() => _ComboboxState();
}

class _ComboboxState extends State<_Combobox> {
  late final BoundValue<String> _bound = BoundValue(widget.value ?? '');
  final FocusNode _trigger = FocusNode(debugLabel: 'a2ui combobox');
  bool _open = false;

  @override
  void didUpdateWidget(_Combobox oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bound.follow(widget.value ?? '', widget.write);
  }

  @override
  void dispose() {
    _trigger.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    if (mounted && open != _open) setState(() => _open = open);
  }

  void _choose(String value) {
    setState(() {
      _bound.edit(value, widget.write);
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final label = widget.label;
    final selected = widget.options
        .where((option) => option.value == _bound.value)
        .firstOrNull;
    final text = selected?.label ?? widget.placeholder ?? 'Search options';
    final named = label != null && label.isNotEmpty;
    return PlaygroundField(
      label: label,
      onLabelTap: () => _setOpen(!_open),
      control: PlaygroundPopover(
        open: _open,
        onClose: () => _setOpen(false),
        triggerFocus: _trigger,
        matchTrigger: true,
        minWidth: 208,
        // A combobox, collapsed or expanded: a button with that state, as
        // the standard Select's (Flutter's combobox role has no semantics
        // checks and fails them in debug, INV-003).
        trigger: Semantics(
          container: true,
          button: true,
          expanded: _open,
          label: named ? label : text,
          value: named ? text : null,
          child: ShadcnPressable(
            focusNode: _trigger,
            onPressed: () => _setOpen(!_open),
            borderRadius: BorderRadius.circular(10),
            builder: (context, state) => ControlBox(
              state: state,
              open: _open,
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        text,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: playgroundText(
                          13,
                          color: selected == null
                              ? tokens.mutedForeground
                              : tokens.foreground,
                        ),
                      ),
                    ),
                  ),
                  LucideGlyph(
                    lucideImport('ChevronsUpDown', LucideRelease.playground),
                    size: 14,
                    color: tokens.mutedForeground,
                  ),
                ],
              ),
            ),
          ),
        ),
        content: (context) => _Command(
          options: widget.options,
          value: _bound.value,
          onChoose: _choose,
        ),
      ),
    );
  }
}

/// The order cmdk shows its items in as the search changes: a list of
/// indices into the items.
///
/// cmdk moves the items' elements: a search sorts the ones on the page by
/// their score, best first, those that no longer match go, and React puts
/// those that match again before the next item (in the options' order) that
/// stayed. So an item that comes back as the search gets shorter is not
/// sorted in, and a cleared search leaves the last order.
@visibleForTesting
class CommandOrder {
  /// The order of the items with the search texts [values].
  CommandOrder(this.values)
    : shown = [for (var i = 0; i < values.length; i++) i];

  /// What each item is searched by.
  final List<String> values;

  /// The items that show, in order.
  List<int> shown;

  /// The search is [text] now.
  void search(String text) {
    double score(String value) {
      if (text.isEmpty) return 1;
      return value.isEmpty ? 0 : commandScore(value, text);
    }

    final scores = [for (final value in values) score(value)];
    if (text.isNotEmpty) {
      mergeSort(shown, compare: (a, b) => scores[b].compareTo(scores[a]));
      shown.removeWhere((index) => scores[index] <= 0);
    }
    final stayed = {...shown};
    for (var i = 0; i < values.length; i++) {
      if (scores[i] <= 0 || stayed.contains(i)) continue;
      final next = [
        for (var j = i + 1; j < values.length; j++)
          if (stayed.contains(j)) j,
      ].firstOrNull;
      shown.insert(next == null ? shown.length : shown.indexOf(next), i);
    }
  }
}

/// shadcn's `Command` over cmdk: a search field and the options it finds.
class _Command extends StatefulWidget {
  const _Command({
    required this.options,
    required this.value,
    required this.onChoose,
  });

  final List<InputOption> options;
  final String value;
  final ValueChanged<String> onChoose;

  @override
  State<_Command> createState() => _CommandState();
}

class _CommandState extends State<_Command> {
  final TextEditingController _search = TextEditingController();
  late CommandOrder _order = CommandOrder(_values());
  List<GlobalKey> _keys = [];

  /// The highlighted option's search text (cmdk's `value`).
  String? _highlight;

  /// What cmdk knows each option by: `value={`${o.label} ${o.value}`}`.
  List<String> _values() => [
    for (final option in widget.options)
      '${option.label} ${option.value}'.trim(),
  ];

  @override
  void initState() {
    super.initState();
    _keys = [for (final _ in widget.options) GlobalKey()];
    _highlightFirst();
  }

  @override
  void didUpdateWidget(_Command oldWidget) {
    super.didUpdateWidget(oldWidget);
    final values = _values();
    if (listEquals(values, _order.values)) return;
    _order = CommandOrder(values)..search(_search.text);
    _keys = [for (final _ in values) GlobalKey()];
    if (_highlighted < 0) _highlightFirst();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _highlightFirst() {
    final first = _order.shown.firstOrNull;
    final value = first == null ? '' : _order.values[first];
    _highlight = value.isEmpty ? null : value;
  }

  /// The place of the highlighted option among those shown, or -1.
  int get _highlighted => _highlight == null
      ? -1
      : _order.shown.indexWhere((index) => _order.values[index] == _highlight);

  void _changed(String text) {
    setState(() {
      _order.search(text);
      _highlightFirst();
    });
    _reveal();
  }

  /// Highlights the option at [place]; nothing happens past the ends.
  void _go(int place) {
    if (place < 0 || place >= _order.shown.length) return;
    setState(() => _highlight = _order.values[_order.shown[place]]);
    _reveal();
  }

  /// `scrollIntoView({block: "nearest"})`.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final place = _highlighted;
      if (place < 0) return;
      final item = _keys[_order.shown[place]].currentContext;
      if (item == null) return;
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(item, alignmentPolicy: policy);
      }
    });
  }

  void _enter() {
    final place = _highlighted;
    if (place >= 0) {
      widget.onChoose(widget.options[_order.shown[place]].value);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _search.value.isComposingRangeValid) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final control = keyboard.isControlPressed;
    final meta = keyboard.isMetaPressed;
    final last = _order.shown.length - 1;
    final place = _highlighted;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.keyN when control:
      case LogicalKeyboardKey.keyJ when control:
        _go(meta ? last : place + 1);
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.keyP when control:
      case LogicalKeyboardKey.keyK when control:
        _go(meta ? 0 : place - 1);
      case LogicalKeyboardKey.home:
        _go(0);
      case LogicalKeyboardKey.end:
        _go(last);
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        _enter();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final shown = _order.shown;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: _SearchField(
                controller: _search,
                onChanged: _changed,
                onSubmitted: _enter,
              ),
            ),
            Flexible(
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Suggestions',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 288),
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(scrollbars: false),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (shown.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Text(
                                'No match found',
                                textAlign: TextAlign.center,
                                style: playgroundText(
                                  12.5,
                                  color: tokens.mutedForeground,
                                ),
                              ),
                            ),
                          if (shown.isNotEmpty || _search.text.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final index in shown) _item(index),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(int index) {
    final option = widget.options[index];
    final text = _order.values[index];
    return _CommandItem(
      key: _keys[index],
      label: option.label,
      highlighted: text.isNotEmpty && text == _highlight,
      checked: option.value == widget.value,
      onHover: () {
        if (text != _highlight) setState(() => _highlight = text);
      },
      onPressed: () => widget.onChoose(option.value),
    );
  }
}

/// shadcn's `CommandInput`: 32px tall, a 16px search icon and 13px text.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final input = ShadcnColors.of(theme).input;
    final faint = input.withValues(alpha: input.a * .3);
    // The surface's own font and spacing: a TextField's style starts from
    // the app's Material theme.
    final text = DefaultTextStyle.of(
      context,
    ).style.merge(playgroundText(13, color: tokens.foreground));
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: faint,
        border: Border.all(color: faint),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 6,
        children: [
          Opacity(
            opacity: .5,
            child: LucideGlyph(
              lucideImport('Search', LucideRelease.playground),
              size: 16,
              color: tokens.mutedForeground,
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: onChanged,
              // The list keeps the focus in the field after a soft
              // keyboard's Enter and after a press on an option.
              onEditingComplete: () {},
              onSubmitted: (_) => onSubmitted(),
              onTapOutside: (_) {},
              style: text,
              cursorColor: tokens.foreground,
              decoration: InputDecoration.collapsed(
                hintText: 'Search',
                // Tailwind's preflight: half of the text's colour.
                hintStyle: text.copyWith(
                  color: tokens.foreground.withValues(
                    alpha: tokens.foreground.a * .5,
                  ),
                ),
                constraints: const BoxConstraints(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// shadcn's `CommandItem`: a 13px option, on the muted fill while it is
/// highlighted, with a tick at the end of the chosen one.
class _CommandItem extends StatelessWidget {
  const _CommandItem({
    required this.label,
    required this.highlighted,
    required this.checked,
    required this.onHover,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool highlighted;
  final bool checked;
  final VoidCallback onHover;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: highlighted,
        child: MouseRegion(
          onHover: (_) => onHover(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: highlighted ? ShadcnColors.of(theme).muted : null,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: playgroundText(13, color: tokens.foreground),
                    ),
                  ),
                  if (checked)
                    LucideGlyph(
                      lucideImport('Check', LucideRelease.playground),
                      size: 16,
                      color: tokens.foreground,
                    )
                  else
                    const SizedBox.square(dimension: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/components/ui/command.tsx, examples/showcases/a2ui-playground/src/components/ui/input-group.tsx, cmdk@1.1.1 dist/index.mjs
