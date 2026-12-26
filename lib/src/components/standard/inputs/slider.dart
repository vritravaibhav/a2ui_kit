import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/js_decimal.dart';
import 'package:a2ui_kit/src/foundation/interaction/checks.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/functions/calc.dart' show jsonNumber;
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerDeviceKind, kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `Slider`: a browser's range input as CopilotKit draws it, a
/// 20px thumb on a 24px pill track with no filled part. It writes a number.
///
/// Above it are the `label` and, with a `label` or a `unit`, the value and
/// its unit; under it the `marks`, spread evenly whatever their values, as
/// in CopilotKit. The range is 0 to 100 in steps of 1 unless `min`, `max`
/// and `step` say so; `steps` divides the range into equal steps instead.
/// `sliderStyle: "discrete"` lets the thumb snap to a mark it is dragged
/// within 5px of. The arrow keys move one step, Page Up and Page Down a
/// tenth of the range, Home and End to its ends, as in Chrome. `checks` show
/// under it once it was left or has a value. `name` names a Slider with no
/// label for screen readers.
Widget buildSlider(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = SliderProps(props);
  final min = view.min;
  final max = view.max;
  final steps = view.steps;
  return _SliderView(
    label: view.label,
    name: view.name,
    value: view.value,
    range: HtmlRange(
      min: min,
      max: max,
      // BUG(port): `steps: 3` from 0 to 10 never reaches 10: three steps of
      // 3.3333333333333335 pass the maximum, so the browser stops at
      // 6.66666666666667 (inputs.tsx:1513; Chromium 159's range input).
      step: steps == null || steps == 0 ? view.step : (max - min) / steps,
    ),
    unit: view.unit,
    marks: [
      for (final raw in view.marks)
        if (ComponentProps.unwrap(raw) case final Map<Object?, Object?> mark)
          if (ComponentProps.asNumber(mark['value']) case final double value)
            (
              value: value,
              label:
                  ComponentProps.asString(mark['label']) ?? asInputText(value),
            ),
    ],
    snaps: view.sliderStyle == SliderStyle.discrete,
    disabled: view.disabled ?? false,
    check: firstFailedCheck(node),
    write: valueWriter(node, props, 'value'),
    envelope: KitEnvelope.of(props),
  );
}

/// The values an HTML `<input type="range">` can hold: [min], then every
/// [step] up to [max].
///
/// Blink's `StepRange` (`ClampValue`, `RoundByStep`), checked against
/// Chromium 159's own input: a maximum below the minimum is the minimum, a
/// step that is not positive is 1, a value goes to the nearest step (half
/// way, up), and the arithmetic is decimal, written with 15 digits.
@immutable
class HtmlRange {
  /// The range from [min] to [max] by [step].
  const HtmlRange({
    required this.min,
    required double max,
    required double step,
  }) : max = max < min ? min : max,
       step = step > 0 ? step : 1;

  /// The least value.
  final double min;

  /// The upper bound, itself a value only when it is on a step.
  final double max;

  /// The distance between two values.
  final double step;

  /// The value the input holds when it is given [value].
  double hold(double value) {
    final inRange = value.clamp(min, max);
    final base = JsDecimal.fromNum(min);
    final size = JsDecimal.fromNum(step);
    final half = JsDecimal.parse('0.5');
    final raised = (JsDecimal.fromNum(inRange) - base) / size + half;
    final whole = raised - raised.remainder(JsDecimal.fromNum(1));
    var held = base + whole * size;
    if (JsDecimal.fromNum(max) < held) held -= size;
    if (held < base) return inRange;
    return double.parse(held.toDouble().toStringAsPrecision(15));
  }

  /// How far along the range [value] is, from 0 to 1.
  double fractionOf(double value) =>
      max == min ? 0 : ((value - min) / (max - min)).clamp(0, 1);
}

typedef _Mark = ({double value, String label});

class _SliderView extends StatefulWidget {
  const _SliderView({
    required this.label,
    required this.name,
    required this.value,
    required this.range,
    required this.unit,
    required this.marks,
    required this.snaps,
    required this.disabled,
    required this.check,
    required this.write,
    required this.envelope,
  });

  final String? label;
  final String? name;
  final double? value;
  final HtmlRange range;
  final String? unit;
  final List<_Mark> marks;

  /// Whether the marks are the input's `list`, which its thumb snaps to.
  final bool snaps;
  final bool disabled;
  final FailedCheck? check;
  final bool Function(Object? value)? write;

  /// The envelope's name: the `<input>` takes it (`controlAria`,
  /// inputs.tsx:1582), its wrapper only hidden and live (:1520).
  final KitEnvelope envelope;

  @override
  State<_SliderView> createState() => _SliderViewState();
}

class _SliderViewState extends State<_SliderView> {
  static const double _padding = 2;
  static const double _thumb = 20;

  final GlobalKey _track = GlobalKey(debugLabel: 'a2ui Slider track');
  late final FocusNode _node = FocusNode(debugLabel: 'a2ui Slider');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_focusChanged);
  late double? _value = widget.value;
  bool _touched = false;

  /// Where the drag under way began, and whether it moves the thumb.
  ({Offset from, bool slides}) _drag = (from: Offset.zero, slides: false);

  /// Whether the user moved a slider with a literal value: the move then
  /// wins over the literal, as CopilotKit's local overrides do.
  bool _edited = false;

  void _focusChanged() => setState(() {});

  @override
  void didUpdateWidget(_SliderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.write != null || (!_edited && widget.value != oldWidget.value)) {
      _value = widget.value;
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_focusChanged)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  /// `props.value ?? min`: what the value text shows.
  double get _shown => _value ?? widget.range.min;

  /// What the range input holds for it.
  double get _held => widget.range.hold(_shown);

  /// The input's change event: nothing when the value stays the same.
  void _change(double value) {
    if (widget.disabled || value == _held) return;
    final write = widget.write;
    if (write == null) {
      _edited = true;
    } else if (!write(jsonNumber(value))) {
      return;
    }
    setState(() => _value = value);
  }

  /// A screen reader's increase or decrease: one step.
  void _step(int direction) =>
      _change(widget.range.hold(_held + direction * widget.range.step));

  bool get _rtl => Directionality.maybeOf(context) == TextDirection.rtl;

  /// Blink's `RangeInputType::HandleKeydownEvent`.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || widget.disabled) return KeyEventResult.ignored;
    final range = widget.range;
    final step = range.step;
    final page = math.max((range.max - range.min) / 10, step);
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => _held + step,
      LogicalKeyboardKey.arrowDown => _held - step,
      LogicalKeyboardKey.arrowRight => _held + (_rtl ? -step : step),
      LogicalKeyboardKey.arrowLeft => _held + (_rtl ? step : -step),
      LogicalKeyboardKey.pageUp => _held + page,
      LogicalKeyboardKey.pageDown => _held - page,
      LogicalKeyboardKey.home => range.min,
      LogicalKeyboardKey.end => range.max,
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    _change(range.hold(next));
    return KeyEventResult.handled;
  }

  /// The width the thumb's start edge moves over.
  double get _travel =>
      (_track.currentContext!.size!.width - 2 * _padding - _thumb).clamp(
        0,
        double.infinity,
      );

  /// Blink's `SliderThumbElement::SetPositionFromPoint`: the thumb centred
  /// on [dx], a point on the track.
  void _moveTo(double dx) {
    final travel = _travel;
    if (travel == 0) return;
    final range = widget.range;
    final left = (dx - _padding - _thumb / 2).clamp(0, travel);
    final position = _rtl ? travel - left : left;
    var value = range.hold(
      range.min + position / travel * (range.max - range.min),
    );
    if (widget.snaps) {
      double? closest;
      for (final (value: mark, label: _) in widget.marks) {
        // Only a value the input can hold is a tick.
        if (mark < range.min || mark > range.max || range.hold(mark) != mark) {
          continue;
        }
        if (closest == null || (mark - value).abs() < (closest - value).abs()) {
          closest = mark;
        }
      }
      if (closest != null &&
          (range.fractionOf(closest) * travel - position).abs() <= 5) {
        value = closest;
      }
    }
    _change(value);
  }

  /// A drag moves the thumb. A finger's that goes up or down does not
  /// (Blink's `SliderContainerElement` leaves a vertical slide to the page),
  /// and it gets here where nothing scrolls.
  void _dragged(DragUpdateDetails details) {
    final (:from, :slides) = _drag;
    if (!slides) {
      final moved = details.globalPosition - from;
      if (moved.dx.abs() < moved.dy.abs()) return;
      _drag = (from: from, slides: true);
    }
    _moveTo(details.localPosition.dx);
  }

  bool _onThumb(double dx) {
    final along = widget.range.fractionOf(_held);
    final start = _padding + (_rtl ? 1 - along : along) * _travel;
    return dx >= start && dx <= start + _thumb;
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final range = widget.range;
    final disabled = widget.disabled;
    final held = _held;
    final label = widget.label;
    final hasLabel = label != null && label.isNotEmpty;
    final unit = widget.unit;
    final hasUnit = unit != null && unit.isNotEmpty;
    String textOf(double value) =>
        hasUnit ? '${asInputText(value)} $unit' : asInputText(value);
    final check = widget.check;
    final shownCheck =
        check != null && (_touched || hasCheckValue(widget.value))
        ? check
        : null;
    final small = controlTextStyle(context, A2uiTextSize.sm);

    // Always there, 0px tall with neither a label nor a unit: the gap under
    // it stays (inputs.tsx:1533-1567).
    final header = CssFlex(
      flex: const A2uiFlexStyle(
        direction: Axis.horizontal,
        justify: A2uiJustify.spaceBetween,
        align: A2uiAlign.center,
        columnGap: 8,
      ),
      children: [
        if (hasLabel)
          Text(label, style: fieldLabelStyle(context))
        else
          const SizedBox.shrink(),
        if (hasLabel || hasUnit)
          Text(
            textOf(_shown),
            style: small.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );

    final radius = BorderRadius.circular(9999);
    final Widget track = Container(
      key: _track,
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: _padding),
      decoration: BoxDecoration(
        color: theme.color(A2uiColorToken.sliderTrack),
        borderRadius: radius,
      ),
      child: Align(
        alignment: AlignmentDirectional(range.fractionOf(held) * 2 - 1, 0),
        child: Container(
          width: _thumb,
          height: _thumb,
          decoration: BoxDecoration(
            color: theme.color(A2uiColorToken.control),
            border: Border.all(
              color: theme.color(A2uiColorToken.borderDefault),
            ),
            borderRadius: radius,
            boxShadow: theme.shadow(A2uiShadowToken.xs),
          ),
        ),
      ),
    );

    final up = range.hold(held + range.step);
    final down = range.hold(held - range.step);
    final canRaise = !disabled && up != held;
    final canLower = !disabled && down != held;
    final envelope = widget.envelope;
    // In NodeView's node while it puts one there ([KitEnvelope.wrapped]),
    // named by the envelope's label in place of the slider's own.
    final slider = Semantics(
      container: !envelope.wrapped,
      slider: true,
      enabled: !disabled,
      label: envelope.label != null
          ? null
          : hasLabel
          ? label
          : widget.name,
      // `aria-valuetext` with a unit; else the browser's own value.
      value: hasUnit ? textOf(_shown) : asInputText(held),
      minValue: asInputText(range.min),
      maxValue: asInputText(range.max),
      increasedValue: canRaise ? textOf(up) : null,
      decreasedValue: canLower ? textOf(down) : null,
      onIncrease: canRaise ? () => _step(1) : null,
      onDecrease: canLower ? () => _step(-1) : null,
      child: MouseRegion(
        cursor: disabled
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.click,
        child: Focus(
          focusNode: _node,
          canRequestFocus: !disabled,
          onKeyEvent: _key,
          onFocusChange: (focused) {
            if (!focused) setState(() => _touched = true);
          },
          child: _focus.listen(
            child: Listener(
              // A mouse press moves the thumb at once, unless it grabs it.
              onPointerDown: (event) {
                if (event.kind == PointerDeviceKind.mouse &&
                    event.buttons == kPrimaryButton &&
                    !_onThumb(event.localPosition.dx)) {
                  _moveTo(event.localPosition.dx);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: (details) {
                  if (details.kind != PointerDeviceKind.mouse) {
                    _moveTo(details.localPosition.dx);
                  }
                },
                onHorizontalDragStart: (details) => _drag = (
                  from: details.globalPosition,
                  slides: details.kind == PointerDeviceKind.mouse,
                ),
                onHorizontalDragUpdate: _dragged,
                child: Opacity(
                  opacity: disabled ? .5 : 1,
                  child: FocusRing(
                    visible: _focus.visible,
                    borderRadius: radius,
                    child: track,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final marks = widget.marks;
    return CssFlex(
      flex: const A2uiFlexStyle(rowGap: 8),
      children: [
        // The slider is named by its label and says its value.
        ExcludeSemantics(child: header),
        slider,
        if (marks.isNotEmpty)
          ExcludeSemantics(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: baseFontSize(context) * .875,
                height: 1.3,
                color: theme.color(A2uiColorToken.textSecondary),
              ),
              child: CssFlex(
                flex: const A2uiFlexStyle(
                  direction: Axis.horizontal,
                  justify: A2uiJustify.spaceBetween,
                  columnGap: 8,
                ),
                children: [for (final mark in marks) Text(mark.label)],
              ),
            ),
          ),
        if (shownCheck != null) CheckMessage(shownCheck),
      ],
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
