import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/focus_target.dart';
import 'package:a2ui_kit/src/components/standard/inputs/select.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/format/date_time.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/interaction/checks.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/form_scope.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What a DateTimeInput asks for: CopilotKit's `dateTimeMode`.
enum DateTimeMode {
  /// A date.
  date,

  /// A time.
  time,

  /// A date and a time, in two fields.
  datetime,
}

/// The date (`YYYY-MM-DD`) and the time (`HH:MM`, seconds kept when given)
/// of a value, each "" while it is missing: CopilotKit's `DateTimeParts`.
typedef DateTimeParts = ({String date, String time});

const DateTimeParts _noParts = (date: '', time: '');

/// The date and the time of an ISO 8601 [value]: a date, a time, or both
/// (CopilotKit's `splitDateTime`, inputs.tsx:617-624).
DateTimeParts splitDateTime(String value) {
  final pieces = value.split('T');
  if (pieces.length > 1) return (date: pieces[0], time: pieces[1]);
  if (_startsWithYear.hasMatch(value)) return (date: value, time: '');
  if (_startsWithTime.hasMatch(value)) return (date: '', time: value);
  return _noParts;
}

final RegExp _startsWithYear = RegExp(r'^\d{4}-');
final RegExp _startsWithTime = RegExp(r'^\d{1,2}:\d{2}');

/// The value of [parts], or "" while a part [mode] needs is missing
/// (`joinDateTime`, inputs.tsx:627-631).
String joinDateTime(DateTimeParts parts, DateTimeMode mode) => switch (mode) {
  DateTimeMode.date => parts.date,
  DateTimeMode.time => parts.time,
  DateTimeMode.datetime =>
    parts.date.isNotEmpty && parts.time.isNotEmpty
        ? '${parts.date}T${parts.time}'
        : '',
};

final RegExp _isoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final RegExp _clockTime = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?');

/// [parts] in words, in [locale]: `Fri, Oct 23, 2026, 2:30 PM` (CopilotKit's
/// `describeDateTime`, inputs.tsx:637-700). Null for an incomplete value,
/// and for an impossible one such as February 30.
String? describeDateTime(
  DateTimeParts parts,
  DateTimeMode mode, {
  String locale = 'en-US',
}) {
  final date = _isoDate.firstMatch(parts.date);
  final time = _clockTime.firstMatch(parts.time);
  final hasDate = mode != DateTimeMode.time;
  final hasTime = mode != DateTimeMode.date;
  if ((hasDate && date == null) || (hasTime && time == null)) return null;
  // The value has no time zone: it is formatted as written, in UTC, so a
  // daylight-saving gap of the viewer cannot shift it.
  final at = DateTime.utc(
    date == null ? 2000 : int.parse(date[1]!),
    date == null ? 1 : int.parse(date[2]!),
    date == null ? 1 : int.parse(date[3]!),
    time == null ? 0 : int.parse(time[1]!),
    time == null ? 0 : int.parse(time[2]!),
  );
  // DateTime.utc rolls an impossible value over, as JavaScript's does.
  final exact =
      (date == null ||
          (at.year == int.parse(date[1]!) &&
              at.month == int.parse(date[2]!) &&
              at.day == int.parse(date[3]!))) &&
      (time == null ||
          (at.hour == int.parse(time[1]!) && at.minute == int.parse(time[2]!)));
  if (!exact) return null;
  return formatShortDateTime(at, date: hasDate, time: hasTime, locale: locale);
}

String _two(int value) => '$value'.padLeft(2, '0');

/// "HH:MM" of a minute of the day.
String _minuteToTime(int minute) =>
    '${_two(minute ~/ 60)}:${_two(minute % 60)}';

/// "HH:MM:SS" of a time, so that times compare as text.
String _fullTime(String time) {
  final match = _clockTime.firstMatch(time);
  if (match == null) return time;
  return '${match[1]!.padLeft(2, '0')}:${match[2]}:${match[3] ?? '00'}';
}

/// The minute of the day of a time, rounded up to a whole minute; null for
/// what is no time (JavaScript's NaN).
int? _timeToMinute(String time) {
  final match = _clockTime.firstMatch(_fullTime(time));
  if (match == null) return null;
  return int.parse(match[1]!) * 60 +
      int.parse(match[2]!) +
      (int.parse(match[3]!) > 0 ? 1 : 0);
}

/// Whether [time] lies within [min] to [max], seconds included (CopilotKit's
/// `timeInRange`, inputs.tsx:726-732). A [min] after [max] is a range over
/// midnight, such as 22:00 to 02:00.
bool timeInRange(String time, [String? min, String? max]) {
  final at = _fullTime(time);
  final from = min == null || min.isEmpty ? null : _fullTime(min);
  final to = max == null || max.isEmpty ? null : _fullTime(max);
  final afterStart = from == null || at.compareTo(from) >= 0;
  final beforeEnd = to == null || at.compareTo(to) <= 0;
  if (from != null && to != null && from.compareTo(to) > 0) {
    return afterStart || beforeEnd;
  }
  return afterStart && beforeEnd;
}

/// The times [step] minutes apart from [min] (or midnight) up to [max] (or
/// the end of the day), "HH:MM" (CopilotKit's `timeSlots`, inputs.tsx:
/// 741-773). A range over midnight continues after 23:59. [current] is added
/// when it is set and not one of them, so the list shows the value it holds
/// even when that value is out of range.
List<String> timeSlots(int step, [String? min, String? max, String? current]) {
  const day = 24 * 60;
  final hasMin = min != null && min.isNotEmpty;
  final hasMax = max != null && max.isNotEmpty;
  final start = hasMin ? _timeToMinute(min) : 0;
  final last = hasMax ? _timeToMinute(max) : day - 1;
  final slots = <String>[];
  if (start != null && last != null) {
    var end = hasMax && !_fullTime(max).endsWith(':00') ? last - 1 : last;
    if (end < start) end += day;
    for (
      var minute = start;
      minute <= end && minute < start + day;
      minute += step
    ) {
      slots.add(_minuteToTime(minute % day));
    }
  }
  if (current == null || current.isEmpty) return slots;
  final shown = current.length > 5 ? current.substring(0, 5) : current;
  if (slots.contains(shown)) return slots;
  // In order from the start of the range.
  int? offset(String time) {
    final minute = _timeToMinute(time);
    if (minute == null || start == null) return null;
    return (minute - start + day) % day;
  }

  final at = offset(shown);
  final index = at == null
      ? -1
      : slots.indexWhere((slot) => offset(slot)! > at);
  return slots..insert(index < 0 ? slots.length : index, shown);
}

/// The date an `<input type="date">` holds for [text], or null when it holds
/// none (an impossible date is empty).
DateTime? _dateOf(String text) {
  final match = _isoDate.firstMatch(text);
  if (match == null) return null;
  final (year, month, day) = (
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
  final date = DateTime(year, month, day);
  final exact =
      year > 0 && date.year == year && date.month == month && date.day == day;
  return exact ? date : null;
}

final RegExp _htmlTime = RegExp(r'^\d{2}:\d{2}(?::\d{2}(?:\.\d{1,3})?)?$');

/// The seconds of the day an `<input type="time">` holds for [text], or null
/// when it holds none.
double? _secondsOf(String text) {
  if (!_htmlTime.hasMatch(text)) return null;
  final pieces = text.split(':');
  final hours = int.parse(pieces[0]);
  final minutes = int.parse(pieces[1]);
  final seconds = pieces.length > 2 ? double.parse(pieces[2]) : 0.0;
  if (hours > 23 || minutes > 59 || seconds >= 60) return null;
  return hours * 3600 + minutes * 60 + seconds;
}

/// The standard `DateTimeInput`: a date, a time (`enableTime` alone), or
/// both. It writes `YYYY-MM-DD`, `HH:MM` or `YYYY-MM-DDTHH:MM`.
///
/// A date and a time are two fields under one label, and the value is
/// written once both are set ("" until then). Under them stands the value in
/// words, in the catalog's locale, so that the day and AM or PM are plain.
/// `timeStep` offers the times as a list, that many minutes apart. `min` and
/// `max` bound both; a bound's time applies on its own day only. In a Form,
/// an empty `required` field, half a date and time, and a value out of
/// bounds hold the submit back. `clearable` adds a button that empties the
/// value while it has one. `checks` show under the fields once they were
/// left or have a value. `block` changes nothing to see: the fields fill the
/// width either way, as in CopilotKit.
///
/// Deliberate difference (a browser's date and time inputs are typed into,
/// segment by segment, and open the browser's own picker): each field is a
/// button that opens Material's date or time picker, which can be typed into
/// as well, because Flutter has no native date or time input. Backspace or
/// Delete empties the focused field, as it empties a browser's segment.
Widget buildDateTimeInput(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = DateTimeInputProps(props);
  // `enableDate` defaults to "no time", not to true (inputs.tsx:600-604).
  final hasTime = view.enableTime ?? false;
  final hasDate = props.boolean('enableDate') ?? !hasTime;
  return _DateTimeView(
    label: view.label,
    value: asInputText(props.value('value')),
    rawValue: props.value('value'),
    mode: hasDate && hasTime
        ? DateTimeMode.datetime
        : hasTime
        ? DateTimeMode.time
        : DateTimeMode.date,
    timeStep: view.timeStep?.toInt(),
    min: splitDateTime(view.min ?? ''),
    max: splitDateTime(view.max ?? ''),
    placeholder: view.placeholder,
    disabled: view.disabled ?? false,
    required: view.required ?? false,
    clearable: view.clearable ?? false,
    check: firstFailedCheck(node),
    write: valueWriter(node, props, 'value'),
    envelope: KitEnvelope.of(props),
  );
}

class _DateTimeView extends StatefulWidget {
  const _DateTimeView({
    required this.label,
    required this.value,
    required this.rawValue,
    required this.mode,
    required this.timeStep,
    required this.min,
    required this.max,
    required this.placeholder,
    required this.disabled,
    required this.required,
    required this.clearable,
    required this.check,
    required this.write,
    required this.envelope,
  });

  final String? label;
  final String value;
  final Object? rawValue;
  final DateTimeMode mode;
  final int? timeStep;
  final DateTimeParts min;
  final DateTimeParts max;
  final String? placeholder;
  final bool disabled;
  final bool required;
  final bool clearable;
  final FailedCheck? check;
  final bool Function(Object? value)? write;

  /// The envelope's name: one field takes it, two are in a group that does
  /// (`controlAria`, inputs.tsx:836-847, :896).
  final KitEnvelope envelope;

  @override
  State<_DateTimeView> createState() => _DateTimeViewState();
}

class _DateTimeViewState extends State<_DateTimeView> {
  late DateTimeParts _parts = splitDateTime(widget.value);

  /// The last value this control wrote. A different value comes from the
  /// data model and replaces the parts; the control's own write keeps a
  /// half-filled date and time as they are.
  String? _written;

  /// Whether the user edited a control with a literal value: the edit then
  /// wins over the literal, as CopilotKit's local overrides do.
  bool _edited = false;
  bool _touched = false;
  String? _reported;

  @override
  void didUpdateWidget(_DateTimeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value ||
        widget.value == _written ||
        (widget.write == null && _edited)) {
      return;
    }
    _written = null;
    _parts = splitDateTime(widget.value);
  }

  void _write(DateTimeParts next) {
    final value = joinDateTime(next, widget.mode);
    final before = _written;
    _written = value;
    final write = widget.write;
    // Written even when unchanged: the write makes the value the user's, so
    // a later agent write does not replace a half-filled date and time.
    if (write == null) {
      _edited = true;
    } else if (!write(value)) {
      _written = before;
      return;
    }
    setState(() {
      _parts = next;
      _reported = null;
    });
  }

  void _blurred() => setState(() => _touched = true);

  void _report(String message) => setState(() {
    _reported = message;
    _touched = true;
  });

  @override
  Widget build(BuildContext context) => withMaterialLocalizations(
    context,
    // Under the localizations the fields' texts and pickers need.
    Builder(builder: _build),
  );

  Widget _build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final locale = A2uiKitScope.maybeOf(context)?.options.locale ?? 'en-US';
    final mode = widget.mode;
    final parts = _parts;
    final isSplit = mode == DateTimeMode.datetime;

    // A bound on the time applies on its own day only, when there is a date.
    String? timeBound(DateTimeParts bound) {
      final applies = mode == DateTimeMode.time || parts.date == bound.date;
      return applies && bound.time.isNotEmpty ? bound.time : null;
    }

    final timeMin = timeBound(widget.min);
    final timeMax = timeBound(widget.max);
    String inWords(String time) =>
        describeDateTime(
          (date: '', time: time),
          DateTimeMode.time,
          locale: locale,
        ) ??
        '';

    // A list does not enforce min and max like a time field does: a time
    // left out of range (the date moved to the day of a bound) is invalid.
    final outOfRange =
        widget.timeStep != null &&
        parts.time.isNotEmpty &&
        !timeInRange(parts.time, timeMin, timeMax);
    String orElse(String? time, String otherwise) {
      final words = time == null ? '' : inWords(time);
      return words.isEmpty ? otherwise : words;
    }

    final rangeError = outOfRange
        ? FailedCheck(
            message:
                'Pick a time from '
                '${orElse(timeMin, 'the start of the day')} to '
                '${orElse(timeMax, 'the end of the day')}',
            severity: A2uiCheckSeverity.error,
            code: 'TIME_OUT_OF_RANGE',
          )
        : null;
    // Half a date and time is no value: the empty field is invalid, so a
    // form does not drop what the user entered. Both empty stays valid.
    final halfFilled = isSplit && parts.date.isEmpty != parts.time.isEmpty;
    final dateMessage = halfFilled && parts.date.isEmpty
        ? 'Pick a date too'
        : null;
    final timeMessage =
        rangeError?.message ??
        (halfFilled && parts.time.isEmpty ? 'Pick a time too' : null);

    final check = widget.check;
    final failed = check != null && (_touched || hasCheckValue(widget.rawValue))
        ? check
        : null;
    final summary = describeDateTime(parts, mode, locale: locale);

    final label = widget.label;
    final hasLabel = label != null && label.isNotEmpty;
    final envelope = widget.envelope;
    // One field names itself after the label; two fields are named "Date"
    // and "Time" inside a group the label names.
    String? nameOf(String half) => isSplit
        ? half
        : envelope.label ?? (hasLabel ? label : widget.placeholder);
    final hint = summary ?? (isSplit ? null : envelope.description);
    final em = MediaQuery.textScalerOf(context).scale(baseFontSize(context));
    A2uiFlexItemStyle basis(double ems) => A2uiFlexItemStyle(
      grow: 1,
      basis: A2uiLength.px(ems * em),
      minWidth: A2uiLength.zero,
    );

    final timeStep = widget.timeStep;
    final children = [
      if (mode != DateTimeMode.time)
        CssFlexItem(
          key: const ValueKey('date'),
          style: basis(10),
          child: _DateTimeField(
            kind: _FieldKind.date,
            value: parts.date,
            min: widget.min.date,
            max: widget.max.date,
            name: nameOf('Date'),
            hint: hint,
            disabled: widget.disabled,
            required: widget.required,
            invalid: failed?.isError ?? false,
            customValidity: dateMessage,
            onChanged: (date) => _write((date: date, time: _parts.time)),
            onBlur: _blurred,
            onReport: _report,
          ),
        ),
      if (mode != DateTimeMode.date)
        CssFlexItem(
          key: const ValueKey('time'),
          style: basis(8),
          child: timeStep == null
              ? _DateTimeField(
                  kind: _FieldKind.time,
                  value: parts.time,
                  min: timeMin ?? '',
                  max: timeMax ?? '',
                  name: nameOf('Time'),
                  hint: hint,
                  disabled: widget.disabled,
                  required: widget.required,
                  invalid: failed?.isError ?? false,
                  customValidity: timeMessage,
                  onChanged: (time) => _write((date: _parts.date, time: time)),
                  onBlur: _blurred,
                  onReport: _report,
                )
              : KitSelect(
                  framed: false,
                  label: nameOf('Time'),
                  envelope: KitEnvelope(description: hint),
                  options: [
                    for (final slot in timeSlots(
                      timeStep,
                      timeMin,
                      timeMax,
                      parts.time,
                    ))
                      InputOption(value: slot, label: orElse(slot, slot)),
                  ],
                  value: parts.time.length > 5
                      ? parts.time.substring(0, 5)
                      : parts.time,
                  // `<option value="">` comes first whatever the value.
                  clearable: true,
                  clearLabel: widget.placeholder ?? 'Time',
                  size: A2uiControlSize.xl,
                  pill: false,
                  block: true,
                  disabled: widget.disabled,
                  required: widget.required,
                  invalid: (failed?.isError ?? false) || outOfRange,
                  customValidity: timeMessage,
                  write: (time) {
                    _write((date: _parts.date, time: time! as String));
                    return true;
                  },
                  onBlur: _blurred,
                  onReport: _report,
                ),
        ),
      if (widget.clearable && (parts.date.isNotEmpty || parts.time.isNotEmpty))
        // BUG(port): Clear stays on, and works, in a `disabled` input: its
        // `<button>` takes no `disabled` (inputs.tsx:918-935).
        _ClearButton(
          key: const ValueKey('clear'),
          onPressed: () => _write(_noParts),
          onBlur: _blurred,
        ),
    ];
    // The wrapping row is a child of the Field's column, which stretches it
    // with `block` or without (inputs.tsx:897-904).
    Widget fields = CssFlex(
      flex: const A2uiFlexStyle(
        direction: Axis.horizontal,
        wrap: A2uiWrap.wrap,
        align: A2uiAlign.center,
        rowGap: 8,
        columnGap: 8,
      ),
      children: children,
    );
    if (isSplit) {
      fields = Semantics(
        container: true,
        explicitChildNodes: true,
        // `aria-labelledby` wins over the envelope's `aria-label`.
        label: hasLabel ? label : envelope.label,
        hint: envelope.description,
        child: fields,
      );
    }
    final reported = _reported;
    return FieldFrame(
      label: label,
      check: reported == null
          ? failed ?? rangeError
          : FailedCheck(message: reported, severity: A2uiCheckSeverity.error),
      control: CssFlex(
        flex: const A2uiFlexStyle(rowGap: 8),
        children: [
          fields,
          if (summary != null)
            Semantics(
              container: true,
              child: Text(
                summary,
                style: controlTextStyle(
                  context,
                  A2uiTextSize.sm,
                ).copyWith(color: theme.color(A2uiColorToken.textSecondary)),
              ),
            ),
        ],
      ),
    );
  }
}

/// CopilotKit's Clear button: a bare `×`, at least 24px square with the
/// padding of a browser's button, 1px and 6px.
class _ClearButton extends StatelessWidget {
  const _ClearButton({
    required this.onPressed,
    required this.onBlur,
    super.key,
  });

  final VoidCallback onPressed;
  final VoidCallback onBlur;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: true,
    label: 'Clear',
    child: FocusTarget(
      onPressed: onPressed,
      onBlur: onBlur,
      builder: (context, {required focusVisible}) => FocusRing(
        visible: focusVisible,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: ExcludeSemantics(
                child: Text(
                  '×',
                  style: TextStyle(
                    color: A2uiKitScope.themeOf(
                      context,
                    ).color(A2uiColorToken.textSecondary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

enum _FieldKind { date, time }

/// An `<input type="date">` or `<input type="time">` as a button that opens
/// Material's picker: CopilotKit's control look, the value as the app's
/// locale writes it (or the input's own empty text), and the picker's icon.
class _DateTimeField extends StatefulWidget {
  const _DateTimeField({
    required this.kind,
    required this.value,
    required this.min,
    required this.max,
    required this.name,
    required this.hint,
    required this.disabled,
    required this.required,
    required this.invalid,
    required this.customValidity,
    required this.onChanged,
    required this.onBlur,
    required this.onReport,
  });

  final _FieldKind kind;
  final String value;
  final String min;
  final String max;
  final String? name;
  final String? hint;
  final bool disabled;
  final bool required;
  final bool invalid;
  final String? customValidity;
  final ValueChanged<String> onChanged;
  final VoidCallback onBlur;
  final ValueChanged<String> onReport;

  @override
  State<_DateTimeField> createState() => _DateTimeFieldState();
}

class _DateTimeFieldState extends State<_DateTimeField>
    implements FormFieldValidity {
  late final FocusNode _node = FocusNode(
    debugLabel: 'a2ui ${widget.kind.name} field',
  );
  A2uiFormController? _form;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = A2uiFormScope.maybeOf(context);
    if (form != _form) {
      _form?.removeField(this);
      _form = form?..addField(this);
    }
  }

  @override
  void dispose() {
    _form?.removeField(this);
    _node.dispose();
    super.dispose();
  }

  bool get _isDate => widget.kind == _FieldKind.date;

  /// [text] as the field shows it, or null when the input would hold no
  /// value for it.
  String? _display(String text) {
    final material = MaterialLocalizations.of(context);
    if (_isDate) {
      final date = _dateOf(text);
      return date == null ? null : material.formatCompactDate(date);
    }
    final seconds = _secondsOf(text);
    if (seconds == null) return null;
    final minute = seconds ~/ 60;
    final clock = material.formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final rest = seconds - minute * 60;
    if (rest == 0) return clock;
    // The input shows the seconds a value has, after its minutes.
    final minutes = clock.lastIndexOf(_two(minute % 60));
    if (minutes < 0) return clock;
    return clock.replaceRange(
      minutes + 2,
      minutes + 2,
      ':${_two(rest.floor())}',
    );
  }

  @override
  bool get blocksImplicitSubmission => true;

  /// Chrome's constraint validation of a date and a time input: the custom
  /// message, then a missing value, the bounds, and a time's whole minutes
  /// (its default `step`). The messages are Chromium 159's.
  @override
  String? get validationMessage {
    if (widget.disabled) return null;
    final custom = widget.customValidity;
    if (custom != null) return custom;
    final shown = _display(widget.value);
    if (shown == null) {
      return widget.required ? FormValidationMessages.fillOut : null;
    }
    final min = _display(widget.min);
    final max = _display(widget.max);
    double read(String text) => _isDate
        ? _dateOf(text)!.millisecondsSinceEpoch.toDouble()
        : _secondsOf(text)!;
    final at = read(widget.value);
    final low = min == null ? null : read(widget.min);
    final high = max == null ? null : read(widget.max);
    final under = low != null && at < low;
    final over = high != null && at > high;
    if (low != null && high != null && low > high) {
      if (_isDate) {
        return 'Minimum date ($min) must come before Maximum date ($max).';
      }
      // A time's range may pass midnight.
      if (under && over) return 'Value must be between $min and $max.';
    } else if (under || over) {
      if (low == high) return 'Value must be $min.';
      return under
          ? 'Value must be $min or later.'
          : 'Value must be $max or earlier.';
    }
    return _isDate ? null : _stepMessage(at, low ?? 0, high);
  }

  String? _stepMessage(double at, double base, double? high) {
    final steps = (at - base) / 60;
    if (steps == steps.roundToDouble()) return null;
    String clock(double seconds) {
      final whole = seconds.floor();
      return _display(
        '${_two(whole ~/ 3600)}:${_two(whole ~/ 60 % 60)}'
        ':${_two(whole % 60)}',
      )!;
    }

    final before = base + steps.floor() * 60;
    final after = before + 60;
    if (after > (high == null || high < base ? 86399 : high)) {
      return 'Please enter a valid value. The nearest valid value is '
          '${clock(before)}.';
    }
    return 'Please enter a valid value. The two nearest valid values are '
        '${clock(before)} and ${clock(after)}.';
  }

  @override
  void reportValidity(String message) {
    widget.onReport(message);
    focusAndShow(_node);
  }

  /// An input's change event: nothing when the value stays the same.
  void _change(String value) {
    if (value != (_display(widget.value) == null ? '' : widget.value)) {
      widget.onChanged(value);
    }
  }

  Future<void> _open() async {
    _node.requestFocus();
    // An app without a Navigator has nowhere to show a picker.
    if (Navigator.maybeOf(context, rootNavigator: true) == null) return;
    final picked = _isDate ? await _pickDate() : await _pickTime();
    if (picked != null && mounted) _change(picked);
  }

  Future<T?> _show<T>(Widget dialog) => showDialog<T>(
    context: context,
    animationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    // The route is above the localizations this surface supplies.
    builder: (context) => withMaterialLocalizations(context, dialog),
  );

  Future<String?> _pickDate() async {
    final first = _dateOf(widget.min) ?? DateTime(1);
    var last = _dateOf(widget.max) ?? DateTime(9999, 12, 31);
    // A maximum before the minimum allows no date; the picker needs one, and
    // the constraint above then holds the form back, as in a browser.
    if (last.isBefore(first)) last = first;
    var initial = _dateOf(widget.value) ?? DateUtils.dateOnly(DateTime.now());
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final date = await _show<DateTime>(
      DatePickerDialog(
        initialDate: initial,
        firstDate: first,
        lastDate: last,
        helpText: widget.name,
      ),
    );
    if (date == null) return null;
    return '${'${date.year}'.padLeft(4, '0')}-${_two(date.month)}'
        '-${_two(date.day)}';
  }

  Future<String?> _pickTime() async {
    final seconds = _secondsOf(widget.value);
    final time = await _show<TimeOfDay>(
      TimePickerDialog(
        initialTime: seconds == null
            ? TimeOfDay.now()
            : TimeOfDay(hour: seconds ~/ 3600, minute: seconds ~/ 60 % 60),
        helpText: widget.name,
      ),
    );
    return time == null ? null : '${_two(time.hour)}:${_two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    const size = A2uiControlSize.xl;
    final shown = _display(widget.value);
    final ink = theme.color(A2uiColorToken.textDefault);
    final icon = lucideIcon(
      _isDate ? 'calendar' : 'clock',
      release: LucideRelease.reactCore,
    );
    return Semantics(
      container: true,
      button: true,
      enabled: !widget.disabled,
      isRequired: widget.required ? true : null,
      label: widget.name,
      value: shown ?? '',
      hint: widget.hint,
      validationResult: checkValidation(null, invalid: widget.invalid),
      child: FocusTarget(
        node: _node,
        enabled: !widget.disabled,
        onPressed: () => unawaited(_open()),
        onKey: (key) {
          if (key != LogicalKeyboardKey.backspace &&
              key != LogicalKeyboardKey.delete) {
            return false;
          }
          _change('');
          return true;
        },
        onBlur: widget.onBlur,
        builder: (context, {required focusVisible}) => ExcludeSemantics(
          child: Opacity(
            opacity: widget.disabled ? .5 : 1,
            child: FocusRing(
              visible: focusVisible,
              borderRadius: BorderRadius.circular(theme.radius('md') ?? 8),
              child: Container(
                constraints: BoxConstraints(minHeight: controlHeight(size)),
                padding: EdgeInsets.symmetric(horizontal: controlPadX(size)),
                decoration: controlDecoration(
                  theme,
                  pill: false,
                  invalid: false,
                ),
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  spacing: 8,
                  children: [
                    // The input's own insides, no flex box of CopilotKit's.
                    Expanded(
                      child: Text(
                        shown ??
                            (_isDate
                                ? MaterialLocalizations.of(context).dateHelpText
                                : '--:--'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: baseFontSize(context) * controlFontEm(size),
                          color: ink,
                        ),
                      ),
                    ),
                    if (icon != null) LucideGlyph(icon, size: 16, color: ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
