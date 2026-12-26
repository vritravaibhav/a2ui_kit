// The playground's RadarChart, after `RadarChart` in the playground's
// `charts.tsx` (MIT, (c) Atai Barkai), which draws it with TanStack Charts
// 1.1.0 (MIT, (c) Tanner Linsley): `dist/polar.js` (`polar`, `radialArea`,
// `radialDot`, `radialGrid`, `angleGrid`), through
// `foundation/chart/tanstack_polar.dart`. See NOTICE.md.

import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_polar.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_scale.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The playground `RadarChart`: a profile over several axes, a polygon per
/// series.
///
/// - Rows need a text `axis` and a finite `value`; `series` is optional.
///   Fewer than 3 axes show the empty state.
/// - The axes share the turn clockwise from 12 o'clock in the order they
///   first appear, on a circle 78% of the largest that fits; their names,
///   cut at 16 characters, stand 12px outside it. Values run from 0 at the
///   centre to `max`, or, without a `max` above 0, to the largest value (at
///   least 1); a value past `max` leaves the circle, one below 0 crosses the
///   centre, as TanStack clamps neither.
/// - Four rings (a quarter of the scale apart) and a spoke per axis in 8%
///   and 7% ink; a polygon per series through its values in data order
///   (20% fill, 1.75px line) and a 2.75px dot on each value.
/// - The axis names (12px) grow with the reader's text size as long as they
///   fit in the plot; upstream's never grow.
/// - 280px tall unless `height` says otherwise; the legend shows with more
///   than one series.
/// - The pointer within 48px of a spoke focuses its axis: a ring on the
///   nearest value and a tooltip with every series' value there. The arrow
///   keys step from axis to axis.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart`'s radar draws no
/// TanStack rings, label places or spoke focus, and its tooltip would
/// differ from the other charts'.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not drawn;
/// the playground's CSS wipe-in is (700ms, none under reduced motion). An axis
/// name beside the circle is centred half an x-height above its baseline, half
/// an em standing in for the x-height, and one below it hangs from 80% of the
/// font's ascent, as Flutter has neither measure. A chart whose numbers
/// overflow says "Waiting for complete data", where TanStack throws outside the
/// playground's error boundary and the whole surface goes. A pinned tooltip
/// ignores the pointer (TanStack's takes it, so its text can be selected).
/// Chart text in goldens: painted text: alchemist's CI goldens draw it as black
/// blocks. Chart accessibility: every chart is an image named by its title,
/// followed by hidden rows that read each cell after its column.
Widget buildRadarChart(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = RadarChartProps(props);
  final tokens = playgroundTokens(context);
  final rows = pickRows(view.data, (row) {
    final axis = rowField(row, 'axis');
    final value = rowField(row, 'value');
    final series = rowField(row, 'series');
    if (axis is! String || value is! num || !value.isFinite) return null;
    return ChartRow(
      axis,
      value.toDouble(),
      series is String && series.isNotEmpty ? series : null,
    );
  });
  final names = seriesNames(rows.map((r) => r.series));
  final colors = [for (var i = 0; i < names.length; i++) paletteAt(tokens, i)];
  final axes = xDomainOf(rows);
  // charts.tsx:1102-1105
  final asked = view.max;
  final max = asked != null && asked > 0
      ? asked
      : rows.fold<double>(1, (m, r) => math.max(m, r.y));
  final (columns, table) = xyTable(rows, names, view.format, view.unit);
  return PlaygroundChartFrame(
    title: view.title,
    subtitle: view.subtitle,
    legend: legendItems(names, colors),
    empty: rows.isEmpty || axes.length < 3,
    child: guardChart(() {
      // @tanstack/charts 1.1.0 dist/scales/linear.js:82-89 (`pair`): a
      // domain end that is not finite is refused.
      if (!max.isFinite) throw ArgumentError.value(max, 'max');
      return PlaygroundPlot(
        height: view.height ?? 280,
        // `rows` is `useMemo`'d on `props.data` (charts.tsx:1077-1092).
        rowsKey: view.data,
        label: view.title ?? 'Radar chart',
        columns: ['axis', ...columns.skip(1)],
        rows: table,
        scene: (size, style) => RadarScene(
          size: size,
          style: style,
          rows: rows,
          axes: axes,
          names: names,
          colors: colors,
          max: max,
          format: view.format,
          unit: view.unit,
        ),
      );
    }),
  );
}

/// The scene of a RadarChart: rings and spokes, then a polygon and dots per
/// series, then the axes' names; the focus is a whole axis.
class RadarScene extends TanstackScene {
  /// The scene of [rows] at [size].
  RadarScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.rows,
    required this.axes,
    required this.names,
    required this.colors,
    required this.max,
    required this.format,
    required this.unit,
  }) : super(size, style) {
    _build();
  }

  /// The data: `x` the axis, `y` the value.
  final List<ChartRow> rows;

  /// The axes, in order.
  final List<String> axes;

  /// The series, in order.
  final List<String> names;

  /// The colour of each series.
  final List<Color> colors;

  /// The value at the circle.
  final double max;

  /// The value format.
  final A2uiValueFormat? format;

  /// The value unit.
  final String? unit;

  /// The circle.
  late final TanstackPolarLayout layout;

  /// The axes' names, for tests.
  late final List<TanstackLabel> axisLabels;

  /// Each series' polygons, from the centre; a value that maps to no
  /// finite place splits them.
  final List<({int series, List<Offset> vertices})> _areas = [];

  /// The dots' places, from the centre, by row.
  final List<({int row, Offset at})> _dots = [];

  /// The polygons' vertices on the scene, for tests.
  List<List<Offset>> get polygons => [
    for (final a in _areas) [for (final v in a.vertices) layout.center + v],
  ];

  /// The angle of each axis (radians, clockwise from 12 o'clock).
  late final List<double> angles = [
    for (var i = 0; i < axes.length; i++) tanstackWrappedAngle(axes, i),
  ];

  /// The focus is TanStack's `focusGroupAngle`, not one of the axis
  /// strategies ([focusAt], [navigate], [focusPoints]).
  @override
  TanstackFocus? get focusStrategy => null;

  List<TanstackPolarPoint> get _polar => [
    ...points.whereType<TanstackPolarPoint>(),
  ];

  String _seriesOf(int row) => rows[row].series ?? kSeriesFallback;

  Color _colorOf(int row) => colors[math.max(0, names.indexOf(_seriesOf(row)))];

  void _build() {
    // `margin: {top: 4, bottom: 4}`, no guides (charts.tsx:1154-1155).
    // @tanstack/charts 1.1.0 dist/scene.js:566-572
    final chart = Rect.fromLTWH(
      0,
      4,
      math.max(1, size.width),
      math.max(1, size.height - 8),
    );
    layout = TanstackPolarLayout(chart, radiusRatio: .78);
    final scale = TanstackLinearScale(0, max);
    final angleOf = {for (final (i, axis) in axes.indexed) axis: angles[i]};
    final radii = [for (final r in rows) scale.map(r.y, 0, layout.radius)];

    // dist/polar.js:799-804: the axis when unique in its series, else the
    // row's index.
    final areaKeys = tanstackInferredKeys(
      [for (var i = 0; i < rows.length; i++) _seriesOf(i)],
      [
        [for (final r in rows) r.xText],
      ],
    );
    TanstackPolarPoint point(String markId, Object key, int i) =>
        TanstackPolarPoint(
          layout: layout,
          angle: angleOf[rows[i].xText]!,
          radius: radii[i],
          key: tanstackPointKey(markId, _seriesOf(i), key),
          markId: markId,
          group: _seriesOf(i),
          datum: i,
          xValue: rows[i].xText,
          yValue: rows[i].y,
          color: _colorOf(i),
        );
    // dist/polar.js:834-908: a polygon per series, its vertices in data
    // order. `linearClosed` closes the outer line on itself; the inner one,
    // every vertex at the centre, draws nothing. A place that is not finite
    // is not `defined` (:856-858) and has no point (:880), so the polygon
    // stops before it and another starts after it (d3-shape 3.2.0
    // src/area.js:32-46).
    for (final (s, name) in names.indexed) {
      var vertices = <Offset>[];
      for (var i = 0; i < rows.length; i++) {
        if (_seriesOf(i) != name) continue;
        if (!radii[i].isFinite) {
          if (vertices.isNotEmpty) _areas.add((series: s, vertices: vertices));
          vertices = [];
          continue;
        }
        vertices.add(d3PointRadial(angleOf[rows[i].xText]!, radii[i]));
        points.add(point('polar-0:radial-area-0', areaKeys[i], i));
      }
      if (vertices.isNotEmpty) _areas.add((series: s, vertices: vertices));
    }
    // dist/polar.js:1224, 1256-1312: a dot per value, keyed by its row.
    for (var i = 0; i < rows.length; i++) {
      if (!radii[i].isFinite) continue;
      _dots.add((row: i, at: d3PointRadial(angleOf[rows[i].xText]!, radii[i])));
      points.add(point('polar-0:radial-dot-1', i, i));
    }
    List<TanstackLabel> labelsAt(double fontSize) => [
      for (var i = 0; i < axes.length; i++)
        _axisLabel(axes[i], angles[i], fontSize),
    ];
    axisLabels = labelsAt(style.text.fittedSize(12, size, labelsAt(12)));
  }

  // dist/polar.js:1467-1500 (`angleGrid`: `labelOffset: 12`, 12px)
  TanstackLabel _axisLabel(String axis, double angle, double fontSize) {
    final at = d3PointRadial(angle, layout.radius + 12);
    return TanstackLabel(
      text: shortLabel(axis, 16),
      x: layout.center.dx + at.dx,
      y: layout.center.dy + at.dy,
      fontSize: fontSize,
      color: style.tokens.charts.muted,
      anchor: tanstackOutsideAnchor(angle),
      baseline: tanstackOutsideBaseline(at.dy),
    );
  }

  // @tanstack/charts 1.1.0 dist/renderer.js:878-882
  @override
  List<TanstackPoint> focusPoints(PlotFocus focus) {
    final primary = primaryOf(focus);
    return primary is TanstackPolarPoint
        ? tanstackAngleFocusGroup(_polar, primary)
        : const [];
  }

  // No node of a polar area or dot answers the pointer itself (dist/
  // polar.js:862-877, 1275-1289 set no `interaction`), so the strategy
  // decides alone.
  @override
  PlotFocus? focusAt(Offset position) {
    final focused = tanstackAngleFocusResolve(
      _polar,
      position.dx,
      position.dy,
      maxFocusDistance,
    );
    return focused.isEmpty ? null : focusOn(focused.first);
  }

  @override
  PlotFocus? navigate(PlotFocus? focus, PlotNavigation key) => focusOn(
    tanstackPointFromNavigationOrder(
      tanstackAngleFocusNavigation(_polar),
      focus == null ? null : primaryOf(focus),
      switch (key) {
        PlotNavigation.next => TanstackKey.next,
        PlotNavigation.previous => TanstackKey.previous,
        PlotNavigation.first => TanstackKey.first,
        PlotNavigation.last => TanstackKey.last,
      },
    ),
  );

  Path _polygon(List<Offset> vertices) =>
      Path()..addPolygon([for (final v in vertices) layout.center + v], true);

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    final ink = style.tokens.ink;
    // dist/polar.js:1347-1378 (`radialGrid`, `shape: "polygon"`)
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = ink.withValues(alpha: ink.a * .08);
    final scale = TanstackLinearScale(0, max);
    for (final f in const [.25, .5, .75, 1.0]) {
      final radius = scale.map(f * max, 0, layout.radius);
      canvas.drawPath(
        _polygon([for (final a in angles) d3PointRadial(a, radius)]),
        ring,
      );
    }
    // dist/polar.js:1449-1466 (`angleGrid`)
    final spoke = Paint()
      ..strokeWidth = 1
      ..color = ink.withValues(alpha: ink.a * .07);
    for (final a in angles) {
      canvas.drawLine(
        layout.center,
        layout.center + d3PointRadial(a, layout.radius),
        spoke,
      );
    }
    for (final area in _areas) {
      final color = colors[area.series];
      final path = _polygon(area.vertices);
      canvas
        ..drawPath(path, Paint()..color = color.withValues(alpha: color.a * .2))
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.75
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        );
      marks.add(
        SceneMark(
          'area',
          path.getBounds(),
          series: names[area.series],
          color: color,
        ),
      );
    }
    for (final dot in _dots) {
      final color = _colorOf(dot.row);
      final at = layout.center + dot.at;
      canvas.drawCircle(at, 2.75, Paint()..color = color);
      marks.add(
        SceneMark(
          'dot',
          Rect.fromCircle(center: at, radius: 2.75),
          value: rows[dot.row].y,
          series: _seriesOf(dot.row),
          color: color,
        ),
      );
    }
    for (final label in axisLabels) {
      style.text.paint(canvas, label);
    }
    paintFocusRings(canvas, focus, points);
  }

  // charts.tsx:1161-1168
  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) {
    final ordered = tanstackTooltipOrder(focusPoints(focus));
    if (ordered.isEmpty) return null;
    return ChartTooltipContent(
      title: rows[ordered.first.datum].xText,
      rows: [
        for (final p in ordered)
          ChartTooltipRow(
            label: _seriesOf(p.datum),
            value: fmtValue(rows[p.datum].y, format, unit),
            color: p.color,
          ),
      ],
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
