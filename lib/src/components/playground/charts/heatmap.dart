// The playground's Heatmap, after `Heatmap` in the playground's
// `charts.tsx` (MIT, (c) Atai Barkai), which draws it with TanStack Charts
// 1.1.0 (MIT, (c) Tanner Linsley): `dist/rect.js` (`cell`) and
// `dist/text.js`, over `cartesian.dart`. See NOTICE.md.

import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/scale.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/css/css_color.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/functions/calc.dart';
import 'package:a2ui_kit/src/theme/playground_tokens.dart';
import 'package:flutter/widgets.dart';

/// The playground `Heatmap`: a matrix of values, x by y, shaded by value.
///
/// - Rows need a text `x` and `y` and a finite `value`; others are left
///   out. Columns and rows come in the order they first appear, the first
///   row at the top, on band scales with no gaps; a repeated pair draws over
///   the one before it.
/// - Each cell sits 1.5px inside its band with 4px corners, filled with the
///   first chart colour mixed into the low heat colour in OKLCH: 4% at the
///   lowest value, 100% at the highest, by the 0.8 power of its place
///   between them.
/// - Up to 48 cells in at most 12 columns, each cell also reads its value
///   (10.5px semibold; compact, or `format`, a currency compact too), dark
///   on a shade past 55% of the way.
/// - Beside the title: the lowest value, an 80px ramp and the highest one,
///   compact (or a currency) with `unit`.
/// - `height`, else 30px a row and 36px more, from 150 to 320px.
/// - The pointer on a cell, or within 48px of its edge, focuses it: a 1.5px
///   ring and a tooltip with its row, column and value. The arrow keys step
///   through the cells in screen order, twice over a cell that reads its
///   value: TanStack's text is a point of its own.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart` has no heatmap.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not
/// drawn; the playground's CSS wipe-in is (700ms, none under reduced
/// motion). Labels are measured by their advance width and the font's
/// ascent and descent, as Flutter has no ink bounds (TanStack measures the
/// canvas' painted bounds), and SVG's middle baseline is half an x-height
/// above the alphabetic one, half an em standing in for the x-height:
/// margins and label thinning can differ by a pixel or two. The shades are
/// mixed from the theme's sRGB colours, where the browser mixes the first
/// chart colour before it is clipped to sRGB: in the dark look, whose first
/// colour is outside sRGB, a shade's blue can differ by up to 6 of 255. A
/// pinned tooltip ignores the pointer (TanStack's takes it, so its text can
/// be selected). Chart text in goldens: painted text: alchemist's CI
/// goldens draw it as black blocks. Chart accessibility: every chart is an
/// image named by its title, followed by hidden rows that read each cell
/// after its column.
Widget buildHeatmap(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = HeatmapProps(props);
  final tokens = playgroundTokens(context);
  final cells = pickRows(view.data, (row) {
    final x = rowField(row, 'x');
    final y = rowField(row, 'y');
    final value = rowField(row, 'value');
    if (x is! String || y is! String) return null;
    if (value is! num || !value.isFinite) return null;
    return HeatCell(x, y, value.toDouble());
  });
  final format = view.format;
  final unit = view.unit;
  final shades = HeatShades.of(tokens, cells);
  final rowCount = {for (final c in cells) c.y}.length;
  // charts.tsx:896-897
  final height =
      view.height ??
      math.min(320, math.max(150, rowCount * 30 + 36)).toDouble();
  return PlaygroundChartFrame(
    title: view.title,
    subtitle: view.subtitle,
    empty: cells.isEmpty,
    aside: cells.isEmpty
        ? null
        : _HeatLegend(shades: shades, format: format, unit: unit),
    child: guardChart(
      () => PlaygroundPlot(
        height: height,
        // `rows` is `useMemo`'d on `props.data` (charts.tsx:786-794).
        rowsKey: view.data,
        label: view.title ?? 'Heatmap',
        columns: const ['x', 'y', 'value'],
        rows: [
          for (final c in cells) [c.x, c.y, fmtValue(c.value, format, unit)],
        ],
        scene: (size, style) => HeatmapScene(
          size: size,
          style: style,
          cells: cells,
          shades: shades,
          format: format,
          unit: unit,
        ),
      ),
    ),
  );
}

/// One row of a Heatmap: `{x, y, value}`.
@immutable
class HeatCell {
  /// A cell.
  const HeatCell(this.x, this.y, this.value);

  /// The column.
  final String x;

  /// The row.
  final String y;

  /// The value.
  final double value;
}

/// The shades of a Heatmap's values, from the lowest to the highest.
@immutable
class HeatShades {
  /// The shades from [low] to [high], mixed from [highColor] into
  /// [lowColor].
  const HeatShades({
    required this.low,
    required this.high,
    required this.highColor,
    required this.lowColor,
  });

  /// The shades of [cells] in the playground's [tokens]; 0 to 1 without
  /// cells.
  // charts.tsx:798-807
  factory HeatShades.of(A2uiPlaygroundTokens tokens, List<HeatCell> cells) {
    var low = cells.isEmpty ? 0.0 : cells.first.value;
    var high = cells.isEmpty ? 1.0 : cells.first.value;
    for (final c in cells) {
      low = math.min(low, c.value);
      high = math.max(high, c.value);
    }
    return HeatShades(
      low: low,
      high: high,
      highColor: paletteAt(tokens, 0),
      lowColor: tokens.charts.heatLow,
    );
  }

  /// The lowest value.
  final double low;

  /// The highest value.
  final double high;

  /// The colour of the highest value.
  final Color highColor;

  /// The colour the lowest values fade into.
  final Color lowColor;

  /// The distance between the ends, 1 when they are the same.
  // charts.tsx:809 (`max - min || 1`)
  double get span => high - low == 0 ? 1 : high - low;

  /// How far [value] is from the lowest to the highest value; NaN when the
  /// distance between them overflows a double and [value] is the far end.
  double fraction(double value) => (value - low) / span;

  /// The share of [highColor] in [value]'s shade, in percent (4 to 100);
  /// NaN where [fraction] is.
  // charts.tsx:811-812; `Math.min` and `Math.max` keep NaN
  double percent(double value) {
    final t = fraction(value);
    if (t.isNaN) return t;
    return jsMathRound(4 + math.pow(math.max(0, math.min(1, t)), .8) * 96);
  }

  /// The shade of [value], or null where the browser has no colour for it.
  // charts.tsx:810-814: `color-mix(in oklch, var(--ts-chart-1) NaN%, …)` is
  // not a colour
  Color? shade(double value) {
    final share = percent(value);
    return share.isNaN ? null : mixOklch(highColor, share / 100, lowColor);
  }
}

/// The scale beside a Heatmap's title: the lowest value, a ramp and the
/// highest value.
// charts.tsx:903-929
class _HeatLegend extends StatelessWidget {
  const _HeatLegend({
    required this.shades,
    required this.format,
    required this.unit,
  });

  final HeatShades shades;
  final A2uiValueFormat? format;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final style = playgroundText(
      11,
      color: tokens.mutedForeground,
      tabular: true,
    );
    final end = format == A2uiValueFormat.currency
        ? A2uiValueFormat.currency
        : A2uiValueFormat.compact;
    return CssFlex(
      flex: const A2uiFlexStyle(
        direction: Axis.horizontal,
        align: A2uiAlign.center,
        columnGap: 8,
      ),
      box: const A2uiBoxStyle(padding: EdgeInsets.only(top: 2), fill: false),
      children: [
        Text(fmtValue(shades.low, end, unit), style: style),
        Container(
          width: 80,
          height: 6,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
              colors: oklabGradient(
                mixOklch(shades.highColor, .06, tokens.charts.heatLegendLow),
                shades.highColor,
              ),
            ),
          ),
        ),
        Text(fmtValue(shades.high, end, unit), style: style),
      ],
    );
  }
}

/// The scene of a Heatmap: a cell per row of the data on two band scales
/// with no padding, 1.5px inside its band, its corners 4px; the values
/// written on them when they are few; the cell in focus ringed 1.5px.
class HeatmapScene extends CartesianScene {
  /// The scene of [cells] at [size].
  HeatmapScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.cells,
    required this.shades,
    required this.format,
    required this.unit,
  }) : super(size, style) {
    _build();
  }

  /// The data.
  final List<HeatCell> cells;

  /// The shades of the values.
  final HeatShades shades;

  /// The value format.
  final A2uiValueFormat? format;

  /// The value unit.
  final String? unit;

  final List<Rect> _rects = [];
  List<TanstackLabel> _labels = const [];

  /// The cells' boxes, in data order, for tests.
  List<Rect> get cellRects => List.unmodifiable(_rects);

  /// The values written on the cells, in data order; none on a large map.
  List<TanstackLabel> get valueLabels => List.unmodifiable(_labels);

  /// A Heatmap has no focus strategy: the nearest cell.
  @override
  TanstackFocus? get focusStrategy => null;

  static const double _inset = 1.5;
  static const double _radius = 4;

  void _build() {
    final xs = [
      ...{for (final c in cells) c.x},
    ];
    final ys = [
      ...{for (final c in cells) c.y},
    ];
    final columnOf = {for (final (i, x) in xs.indexed) x: i};
    final rowOf = {for (final (i, y) in ys.indexed) y: i};
    final x = BandScale.padded(xs, 0);
    final y = BandScale.padded(ys, 0);
    // charts.tsx:815
    final showText = xs.length * ys.length <= 48 && xs.length <= 12;
    final labelFormat = switch (format) {
      null || A2uiValueFormat.currency => A2uiValueFormat.compact,
      final other => other,
    };
    // A band scale maps a category to the middle of its band
    // (@tanstack/charts 1.1.0 dist/configured-scale.js:26-29), a y band from the
    // top down (:12).
    List<TanstackLabel> labels(Rect chart) => [
      if (showText)
        for (final c in cells)
          TanstackLabel(
            text: fmtValue(c.value, labelFormat),
            x: x.center(columnOf[c.x]!, chart.left, chart.right),
            y: y.center(rowOf[c.y]!, chart.top, chart.bottom),
            fontSize: style.text.size(10.5),
            fontWeight: FontWeight.w600,
            // charts.tsx:843-846
            color: shades.fraction(c.value) > .55
                ? style.tokens.charts.heatInkHigh
                : style.tokens.charts.heatInkLow,
            anchor: TanstackAnchor.middle,
            // dist/text.js:70
            baseline: TanstackBaseline.middle,
          ),
    ];
    lay(
      TanstackAxisGuide(
        padding: 6,
        categorical: true,
        ticks: (chart) => [
          for (final (i, name) in xs.indexed)
            TanstackTick(name, x.center(i, chart.left, chart.right), name),
        ],
      ),
      TanstackAxisGuide(
        categorical: true,
        ticks: (chart) => [
          for (final (i, name) in ys.indexed)
            TanstackTick(name, y.center(i, chart.top, chart.bottom), name),
        ],
      ),
      // dist/text.js:88-91 (`layoutLabels`)
      markLabels: labels,
    );
    final chart = plot;
    final width = x.bandwidth(chart.left, chart.right);
    final height = y.bandwidth(chart.top, chart.bottom);
    for (final (i, c) in cells.indexed) {
      // dist/rect.js:99-109
      final left = x.center(columnOf[c.x]!, chart.left, chart.right);
      final top = y.center(rowOf[c.y]!, chart.top, chart.bottom);
      final rect = Rect.fromLTWH(
        left - width / 2 + _inset,
        top - height / 2 + _inset,
        math.max(0, width - _inset * 2),
        math.max(0, height - _inset * 2),
      );
      _rects.add(rect);
      final point = TanstackPoint(
        // charts.tsx:823 (`key`); dist/rect.js:105
        key: tanstackPointKey('rect-0', null, '${c.y}\u0000${c.x}'),
        markId: 'rect-0',
        group: null,
        datum: i,
        x: left,
        y: top,
        xValue: c.x,
        yValue: c.y,
        color: shades.shade(c.value) ?? _noPaint,
      );
      points.add(point);
      targets.add(
        TanstackTarget.rect(
          rect,
          affinity: TanstackAffinity.xy,
          point: point,
          cornerRadii: const [_radius, _radius, _radius, _radius],
        ),
      );
    }
    _labels = labels(chart);
    // The values are points too, but no target (dist/text.js:111-123).
    final xValues = [for (final c in cells) c.x];
    final yValues = [for (final c in cells) c.y];
    final keys = tanstackInferredKeys(
      [for (final _ in cells) null],
      [
        xValues,
        yValues,
        tanstackCompositeKeys([xValues, yValues]),
      ],
    );
    for (final (i, label) in _labels.indexed) {
      points.add(
        TanstackPoint(
          key: tanstackPointKey('text-1', null, keys[i]),
          markId: 'text-1',
          group: null,
          datum: i,
          x: label.x,
          y: label.y,
          xValue: cells[i].x,
          yValue: cells[i].y,
          color: label.color,
        ),
      );
    }
  }

  /// The swatch of a value the browser has no colour for: its `background`
  /// is dropped, so it is clear.
  static const Color _noPaint = Color(0x00000000);

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    final primary = focus == null ? null : primaryOf(focus);
    for (final (i, rect) in _rects.indexed) {
      // SVG 2, 7.4: a `<rect>` with no width or no height is not drawn. (A
      // cell's box is always finite: the scales are bands.)
      if (rect.width <= 0 || rect.height <= 0) continue;
      final value = cells[i].value;
      final color = shades.shade(value);
      // `rx` alone is given, so `ry` is `rx`, each at most half its side
      // (SVG 2, 7.4).
      final shape = RRect.fromRectAndRadius(
        rect,
        Radius.elliptical(
          math.min(_radius, rect.width / 2),
          math.min(_radius, rect.height / 2),
        ),
      );
      // A `fill` that is no colour (a value past a span that overflows a
      // double) falls back to the inherited one, SVG's initial black: a new
      // Paint's colour.
      final fill = Paint();
      if (color != null) fill.color = color;
      canvas.drawRRect(shape, fill);
      marks.add(
        SceneMark(
          'cell',
          rect,
          value: value,
          series: cells[i].y,
          color: fill.color,
        ),
      );
      // charts.tsx:826-831: `{when: {focus: "primary"}}`.
      if (primary != null && tanstackSameFocusedPoint(points[i], primary)) {
        final ring = style.tokens.charts.focus;
        canvas.drawRRect(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ring,
        );
        marks.add(SceneMark('ring', rect, value: value, color: ring));
      }
    }
    for (final (i, label) in _labels.indexed) {
      style.text.paint(canvas, label);
      marks.add(
        SceneMark(
          'label',
          style.text.labelBounds(label),
          value: cells[i].value,
          series: label.text,
          color: label.color,
        ),
      );
    }
    paintAxes(canvas);
  }

  // charts.tsx:878-892
  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) {
    final primary = primaryOf(focus);
    if (primary == null) return null;
    final c = cells[primary.datum];
    return ChartTooltipContent(
      title: '${c.y} · ${c.x}',
      rows: [
        ChartTooltipRow(
          label: 'Value',
          value: fmtValue(c.value, format, unit),
          color: shades.shade(c.value) ?? _noPaint,
        ),
      ],
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
