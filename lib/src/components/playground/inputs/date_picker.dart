// The calendar is react-day-picker's: react-day-picker@10.0.2 (dist/esm; MIT;
// fetched and checked against CopilotKit's pnpm-lock.yaml, read and never
// run): its keys (DayPicker.js:175-203), what the focus lands on
// (useFocus.js, helpers/calculateFocusTarget.js, helpers/getNextFocus.js)
// and its labels (labels/).

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/format/parse_iso.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/functions/formatting.dart';
import 'package:a2ui_kit/src/theme/a2ui_kit_theme.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The playground `DatePicker`: a date chosen from a calendar, under an
/// optional `label`.
///
/// The button shows the date as "Sat, Dec 26, 2026", else the `placeholder`,
/// else "Pick a date", and opens a month under it. `value` is an ISO date
/// or date and time ([parseIsoDate]); one that is no date shows the
/// placeholder. Choosing a day writes `yyyy-MM-dd` to the path `value` is
/// bound to and closes the calendar; choosing the same day again only closes
/// it. A literal or missing value stays editable, and a date the agent sets
/// shows at once.
///
/// In the calendar the arrows move by a day or a week (with Shift by a month
/// or a year), Page Up and Page Down by a month (with Shift by a year), Home
/// and End to the ends of the week; Escape closes it.
///
/// For screen readers the month is a container named by its title and each
/// day a button named by its long date: Flutter has no grid role. The days
/// grow with the text size as far as the screen has room.
///
/// In a Modal its popover opens over the dialog, not under it as in
/// CopilotKit (z-index 50 against 1000), where nobody can reach it.
Widget buildDatePicker(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = DatePickerProps(props);
  return _DatePicker(
    label: view.label,
    value: view.value,
    placeholder: view.placeholder,
    write: valueWriter(node, props, 'value'),
  );
}

class _DatePicker extends StatefulWidget {
  const _DatePicker({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.write,
  });

  final String? label;
  final String? value;
  final String? placeholder;
  final bool Function(Object? value)? write;

  @override
  State<_DatePicker> createState() => _DatePickerState();
}

class _DatePickerState extends State<_DatePicker> {
  late final BoundValue<String> _bound = BoundValue(widget.value ?? '');
  final FocusNode _trigger = FocusNode(debugLabel: 'a2ui date picker');
  bool _open = false;

  @override
  void didUpdateWidget(_DatePicker oldWidget) {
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

  void _choose(DateTime? day) {
    if (day != null) {
      final value =
          '${'${day.year}'.padLeft(4, '0')}-'
          '${'${day.month}'.padLeft(2, '0')}-'
          '${'${day.day}'.padLeft(2, '0')}';
      _bound.edit(value, widget.write);
    }
    _setOpen(false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final label = widget.label;
    final value = _bound.value;
    final date = value.isEmpty ? null : parseIsoDate(value);
    final text = date == null
        ? (widget.placeholder ?? 'Pick a date')
        : '${formatDatePattern(date, 'EEE, MMM d, ', 'en_US')}'
              '${'${date.year}'.padLeft(4, '0')}';
    final named = label != null && label.isNotEmpty;
    return PlaygroundField(
      label: label,
      onLabelTap: () => _setOpen(!_open),
      control: PlaygroundPopover(
        open: _open,
        onClose: () => _setOpen(false),
        triggerFocus: _trigger,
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
                spacing: 8,
                children: [
                  LucideGlyph(
                    lucideImport('CalendarDays', LucideRelease.playground),
                    size: 14,
                    color: tokens.mutedForeground,
                  ),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        text,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: playgroundText(
                          13,
                          color: date == null
                              ? tokens.mutedForeground
                              : tokens.foreground,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        content: (context) => _Calendar(
          selected: date == null
              ? null
              : DateTime.utc(date.year, date.month, date.day),
          onSelect: _choose,
        ),
      ),
    );
  }
}

/// [date] a number of [months] later: date-fns's `addMonths`, the last day
/// of a shorter month.
DateTime _addMonths(DateTime date, int months) {
  final last = DateTime.utc(date.year, date.month + months + 1, 0);
  return DateTime.utc(
    last.year,
    last.month,
    date.day > last.day ? last.day : date.day,
  );
}

DateTime _addDays(DateTime date, int days) =>
    DateTime.utc(date.year, date.month, date.day + days);

/// The day of the week from Sunday, 0.
int _weekday(DateTime date) => date.weekday % 7;

/// date-fns's `PPPP` in English: "Saturday, December 26th, 2026".
String _longDate(DateTime date) {
  final day = date.day;
  final teens = day % 100 > 10 && day % 100 < 20;
  final suffix = teens
      ? 'th'
      : switch (day % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  final start = formatDatePattern(date, 'EEEE, MMMM d', 'en_US');
  return '$start$suffix, ${date.year}';
}

/// shadcn's `Calendar` over react-day-picker, choosing one day: a month of
/// 28px days from Sunday, with the days of the months beside it muted. The
/// dates are midnights UTC, so no change of clocks moves a day.
class _Calendar extends StatefulWidget {
  const _Calendar({required this.selected, required this.onSelect});

  final DateTime? selected;

  /// Called with the day pressed, or null when it was the chosen one.
  final ValueChanged<DateTime?> onSelect;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  late final DateTime _today = () {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }();
  late DateTime _month = _firstOf(widget.selected ?? _today);

  /// The day that has the focus, and the last that had it.
  DateTime? _focused;
  DateTime? _lastFocused;

  /// The days' focus nodes, by day; those of another month go as it does.
  Map<DateTime, FocusNode> _nodes = {};

  static DateTime _firstOf(DateTime date) =>
      DateTime.utc(date.year, date.month);

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _nodeOf(DateTime day) => _nodes.putIfAbsent(day, () {
    final node = FocusNode(debugLabel: 'a2ui calendar day');
    node.addListener(() {
      if (!mounted || _nodes[day] != node) return;
      if (node.hasFocus) {
        setState(() => _focused = day);
      } else if (_focused == day) {
        setState(() {
          _lastFocused = day;
          _focused = null;
        });
      }
    });
    return node;
  });

  void _goTo(DateTime month) {
    if (month == _month) return;
    final old = _nodes;
    setState(() {
      _month = month;
      _nodes = {};
    });
    // The old days still hold their nodes until the next build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in old.values) {
        node.dispose();
      }
    });
  }

  KeyEventResult _key(DateTime day, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft =>
        shift ? _addMonths(day, -1) : _addDays(day, -1),
      LogicalKeyboardKey.arrowRight =>
        shift ? _addMonths(day, 1) : _addDays(day, 1),
      LogicalKeyboardKey.arrowUp =>
        shift ? _addMonths(day, -12) : _addDays(day, -7),
      LogicalKeyboardKey.arrowDown =>
        shift ? _addMonths(day, 12) : _addDays(day, 7),
      LogicalKeyboardKey.pageUp => _addMonths(day, shift ? -12 : -1),
      LogicalKeyboardKey.pageDown => _addMonths(day, shift ? 12 : 1),
      LogicalKeyboardKey.home => _addDays(day, -_weekday(day)),
      LogicalKeyboardKey.end => _addDays(day, 6 - _weekday(day)),
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    // A day of the month beside this one shows its own month.
    _goTo(_firstOf(next));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focusAndShow(_nodeOf(next));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final first = _addDays(_month, -_weekday(_month));
    final end = DateTime.utc(_month.year, _month.month + 1, 0);
    final weeks = (end.difference(first).inDays ~/ 7) + 1;
    bool inMonth(DateTime? day) =>
        day != null && day.year == _month.year && day.month == _month.month;
    // The one day Tab reaches (`calculateFocusTarget`).
    final target = [
      _focused,
      _lastFocused,
      widget.selected,
      _today,
    ].firstWhere(inMonth, orElse: () => _month)!;
    final title = formatDatePattern(_month, 'MMMM y', 'en_US');
    return LayoutBuilder(
      builder: (context, constraints) {
        // `--cell-size`, 28px; larger with the text, as far as there is
        // room.
        final room = (constraints.maxWidth - 16) / 7;
        final cell = MediaQuery.textScalerOf(
          context,
        ).scale(28).clamp(28, room < 28 ? 28 : room).toDouble();
        return SingleChildScrollView(
          child: Container(
            width: cell * 7 + 16,
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _NavButton(
                      icon: 'ChevronLeft',
                      label: 'Go to the Previous Month',
                      size: cell,
                      onPressed: () => _goTo(_addMonths(_month, -1)),
                    ),
                    Expanded(
                      child: Semantics(
                        container: true,
                        role: SemanticsRole.status,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: playgroundText(
                            14,
                            weight: FontWeight.w500,
                            color: tokens.foreground,
                          ),
                        ),
                      ),
                    ),
                    _NavButton(
                      icon: 'ChevronRight',
                      label: 'Go to the Next Month',
                      size: cell,
                      onPressed: () => _goTo(_addMonths(_month, 1)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  label: title,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < 7; i++)
                            Expanded(child: _weekdayName(_addDays(first, i))),
                        ],
                      ),
                      for (var week = 0; week < weeks; week++)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              for (var i = 0; i < 7; i++)
                                _day(
                                  _addDays(first, week * 7 + i),
                                  column: i,
                                  size: cell,
                                  target: target,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _weekdayName(DateTime day) {
    final name = formatDatePattern(day, 'EEEE', 'en_US');
    return Semantics(
      label: name,
      child: ExcludeSemantics(
        child: Text(
          name.substring(0, 2),
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: playgroundText(
            12.8,
            color: playgroundTokens(context).mutedForeground,
          ),
        ),
      ),
    );
  }

  Widget _day(
    DateTime day, {
    required int column,
    required double size,
    required DateTime target,
  }) {
    final selected = day == widget.selected;
    final node = _nodeOf(day)..skipTraversal = day != target;
    return _Day(
      key: ValueKey((_month, day)),
      day: day,
      size: size,
      column: column,
      selected: selected,
      today: day == _today,
      outside: day.month != _month.month,
      focused: day == _focused,
      focusNode: node,
      onKeyEvent: (event) => _key(day, event),
      onPressed: () => widget.onSelect(selected ? null : day),
    );
  }
}

/// A `<` or `>` beside the month: shadcn's ghost Button, 28px square.
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.size,
    required this.onPressed,
  });

  final String icon;
  final String label;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final colors = ShadcnColors.of(theme);
    final radius = BorderRadius.circular(10);
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: ShadcnPressable(
        onPressed: onPressed,
        borderRadius: radius,
        pressShift: true,
        builder: (context, state) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: state.hovered ? _ghostHover(theme) : null,
            borderRadius: radius,
            border: Border.all(
              color: state.focusVisible ? colors.ring : const Color(0x00000000),
            ),
          ),
          child: LucideGlyph(
            lucideImport(icon, LucideRelease.playground),
            size: 16,
            color: theme.playground.foreground,
          ),
        ),
      ),
    );
  }
}

/// `hover:bg-muted dark:hover:bg-muted/50`.
Color _ghostHover(A2uiKitTheme theme) {
  final muted = ShadcnColors.of(theme).muted;
  return theme.brightness == Brightness.dark
      ? muted.withValues(alpha: muted.a * .5)
      : muted;
}

/// A day (`CalendarDayButton`, calendar.tsx:176-220).
class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.size,
    required this.column,
    required this.selected,
    required this.today,
    required this.outside,
    required this.focused,
    required this.focusNode,
    required this.onKeyEvent,
    required this.onPressed,
    super.key,
  });

  final DateTime day;
  final double size;
  final int column;
  final bool selected;
  final bool today;
  final bool outside;
  final bool focused;
  final FocusNode focusNode;
  final KeyEventResult Function(KeyEvent event) onKeyEvent;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tokens = theme.playground;
    final colors = ShadcnColors.of(theme);
    final dark = theme.brightness == Brightness.dark;
    // The button's `rounded-lg`; a chosen day at an end of its week has the
    // cell's 8px corners on that side.
    const large = Radius.circular(10);
    const cell = Radius.circular(8);
    final start = selected && column == 0 ? cell : large;
    final end = selected && column == 6 ? cell : large;
    final radius = BorderRadius.only(
      topLeft: start,
      bottomLeft: start,
      topRight: end,
      bottomRight: end,
    );
    final name = _longDate(day);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${today ? 'Today, ' : ''}$name${selected ? ', selected' : ''}',
      // The cell: today's is muted, with square corners once chosen.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: today ? colors.muted : null,
          borderRadius: selected ? null : const BorderRadius.all(cell),
        ),
        child: ShadcnPressable(
          onPressed: onPressed,
          borderRadius: radius,
          focusNode: focusNode,
          onKeyEvent: onKeyEvent,
          pressShift: true,
          // `group-data-[focused=true]/day:ring-[3px]`: however it came.
          ring: focused,
          builder: (context, state) {
            // In the dark `dark:hover:` outranks the chosen day's fill.
            final chosen = selected && !(dark && state.hovered);
            return Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: chosen
                    ? colors.primary
                    : state.hovered
                    ? _ghostHover(theme)
                    : null,
                borderRadius: radius,
              ),
              child: ExcludeSemantics(
                child: Text(
                  '${day.day}',
                  maxLines: 1,
                  softWrap: false,
                  style: playgroundText(
                    14,
                    height: 1,
                    color: chosen
                        ? colors.primaryForeground
                        : state.hovered || !outside
                        ? tokens.foreground
                        : tokens.mutedForeground,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/components/ui/calendar.tsx, react-day-picker@10.0.2 dist/esm/DayPicker.js
