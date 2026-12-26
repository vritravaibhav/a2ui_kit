// The playground's Gauge, after `Gauge` in the playground's `charts.tsx`
// (MIT, (c) Atai Barkai), which draws its ring with TanStack Charts 1.1.0
// (MIT, (c) Tanner Linsley): `dist/polar.js` (`polar`, `radialArc`) and
// `dist/polar-pie.js`, with d3-shape 3.2.0's `arc`. See NOTICE.md.

import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/arc.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_polar.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_stack.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The playground `Gauge`: one value on a half ring between two ends.
///
/// - `min` is 0 and `max` 100 by default; a `max` not above `min` is `min`
///   plus 1, and a missing `value` is `min`. The ring fills by how far the
///   value is between them, no less than empty and no more than full.
/// - The half ring is at most 236px across, a fifth of its radius (22%)
///   thick with round ends, on a 7% ink track; it is the first chart
///   colour, and the negative one from 90% of the way.
/// - In its middle the value (26px semibold, in `format`, a plain number
///   without one) over the `label` (11.5px, muted); under it the two ends
///   (10.5px, muted), compact, or currencies with that format.
/// - The `title` is 13.5px semibold, one line, over it. The ring takes
///   neither the pointer nor the keyboard.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart` has no gauge, and
/// its pie rounds no corner as d3's arc does.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not
/// drawn; the playground's CSS wipe-in is (700ms, none under reduced
/// motion). Chart accessibility: every chart is an image named by its
/// title, followed by hidden rows that read each cell after its column.
Widget buildGauge(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = GaugeProps(props);
  final tokens = playgroundTokens(context);
  final range = GaugeRange.of(view.value, view.min, view.max);
  final format = view.format ?? A2uiValueFormat.number;
  // charts.tsx:1707, 1710
  final endFormat = format == A2uiValueFormat.currency
      ? A2uiValueFormat.currency
      : A2uiValueFormat.compact;
  final value = fmtValue(range.value, format);
  final low = fmtValue(range.min, endFormat);
  final high = fmtValue(range.max, endFormat);
  final title = view.title;
  final label = view.label;
  final endStyle = playgroundText(
    10.5,
    color: tokens.mutedForeground,
    tabular: true,
  );
  // `w-full max-w-[240px]`
  const ring = A2uiFlexItemStyle(
    shrink: 0,
    width: A2uiPercent(1),
    maxWidth: A2uiPx(240),
  );
  return Container(
    decoration: playgroundCardDecoration(tokens),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: tokens.chartInk),
      // `flex w-full min-w-0 flex-col items-center px-4 pb-3 pt-3.5`
      child: CssFlex(
        flex: const A2uiFlexStyle(align: A2uiAlign.center),
        box: const A2uiBoxStyle(padding: EdgeInsets.fromLTRB(16, 14, 16, 12)),
        children: [
          if (title != null && title.isNotEmpty)
            CssFlexItem(
              style: const A2uiFlexItemStyle(width: A2uiPercent(1)),
              child: Text(
                title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: playgroundText(
                  13.5,
                  weight: FontWeight.w600,
                  trackingEm: -.025,
                  color: tokens.foreground,
                ),
              ),
            ),
          CssFlexItem(
            style: ring,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              // `overflow-hidden`, 124px tall: the lower half is cut off.
              child: SizedBox(
                height: 124,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      right: 0,
                      // `keyboard: false` takes the ring out of the Tab order
                      // (@tanstack/charts 1.1.0 dist/adapter-shared.js:
                      // 10-12) and `pointer: false` off the pointer.
                      child: ExcludeFocus(
                        child: IgnorePointer(
                          child: PlaygroundPlot(
                            height: 240,
                            label: title ?? 'Gauge',
                            columns: const ['value', 'min', 'max'],
                            rows: [
                              [value, low, high],
                            ],
                            scene: (size, style) => GaugeScene(
                              size: size,
                              style: style,
                              fraction: range.fraction,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              value,
                              textAlign: TextAlign.center,
                              style: playgroundText(
                                26,
                                weight: FontWeight.w600,
                                height: 1,
                                trackingEm: -.025,
                                color: tokens.foreground,
                                tabular: true,
                              ),
                            ),
                            if (label != null && label.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: playgroundText(
                                    11.5,
                                    color: tokens.mutedForeground,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          CssFlexItem(
            style: ring,
            // `mt-1 flex justify-between`
            child: CssFlex(
              flex: const A2uiFlexStyle(
                direction: Axis.horizontal,
                justify: A2uiJustify.spaceBetween,
              ),
              box: const A2uiBoxStyle(padding: EdgeInsets.only(top: 4)),
              children: [
                Text(low, style: endStyle),
                Text(high, style: endStyle),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The value of a Gauge between its ends.
@immutable
class GaugeRange {
  const GaugeRange._(this.value, this.min, this.max);

  /// The range of [value], [min] and [max] as given: 0 and 100 for ends
  /// that are missing or not finite, `min` plus 1 for a `max` not above
  /// it, `min` for a missing value.
  // charts.tsx:1616-1623
  factory GaugeRange.of(double? value, double? min, double? max) {
    double or(double? number, double fallback) =>
        number != null && number.isFinite ? number : fallback;
    final low = or(min, 0);
    final asked = or(max, 100);
    return GaugeRange._(or(value, low), low, asked > low ? asked : low + 1);
  }

  /// The value.
  final double value;

  /// The low end.
  final double min;

  /// The high end.
  final double max;

  /// How far [value] is from [min] to [max], from 0 to 1; NaN where the
  /// distance between them is 0 (1e308 plus 1 is 1e308) or overflows a
  /// double and so does the value's.
  // charts.tsx:1624; `Math.min` and `Math.max` keep NaN
  double get fraction {
    final t = (value - min) / (max - min);
    return t.isNaN ? t : math.max(0, math.min(1, t));
  }
}

/// The scene of a Gauge: the track and the value's arc, the upper half of a
/// ring; it has no focus.
class GaugeScene extends TanstackScene {
  /// The scene of a ring filled to [fraction] at [size].
  GaugeScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.fraction,
  }) : super(size, style);

  /// How much of the ring is filled, from 0 to 1, or NaN for none.
  final double fraction;

  /// The circle: 2px inside the box (`inset: 2`).
  // charts.tsx:1645-1646, 1669; @tanstack/charts 1.1.0 dist/scene.js:566-572
  late final TanstackPolarLayout layout = TanstackPolarLayout(
    Rect.fromLTWH(0, 0, math.max(1, size.width), math.max(1, size.height)),
    inset: 2,
  );

  /// The angles the value's arc runs between (radians, clockwise from 12
  /// o'clock), or null when it has none.
  // charts.tsx:1627-1635, 1655. A NaN share is no value for `pie`
  // (@tanstack/charts 1.1.0 dist/polar-pie.js:18-19): no slice.
  late final ({double start, double end})? valueArc = () {
    if (fraction.isNaN || fraction <= 0) return null;
    final slice = tanstackPie(
      [fraction, 1 - fraction],
      startAngle: -math.pi / 2,
      endAngle: math.pi / 2,
    ).first;
    return (start: slice.startAngle, end: slice.endAngle);
  }();

  /// The value's colour: the negative tone from 90% on.
  // charts.tsx:1625
  Color get tone => fraction >= .9
      ? style.tokens.toneColor(A2uiTone.negative)
      : paletteAt(style.tokens, 0);

  /// No focus: `pointer: false`, `keyboard: false` (charts.tsx:1671-1672).
  @override
  TanstackFocus? get focusStrategy => null;

  // charts.tsx:1649-1650, 1657-1658; dist/polar.js:172-178
  Path _arc(double start, double end) => d3ArcPath(
    center: layout.center,
    innerRadius: layout.radius * .78,
    outerRadius: layout.radius,
    startAngle: start,
    endAngle: end,
    cornerRadius: 999,
  );

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    final ink = style.tokens.ink;
    void draw(String kind, Path path, Color color) {
      canvas.drawPath(path, Paint()..color = color);
      marks.add(SceneMark(kind, path.getBounds(), color: color));
    }

    draw(
      'track',
      _arc(-math.pi / 2, math.pi / 2),
      ink.withValues(alpha: ink.a * .07),
    );
    if (valueArc case final arc?) {
      draw('value', _arc(arc.start, arc.end), tone);
    }
  }

  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) => null;
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
