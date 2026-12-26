// Tests of the playground's Heatmap, RadarChart, CandlestickChart, Treemap,
// SankeyChart and Gauge (after charts.tsx, over @tanstack/charts 1.1.0,
// d3-hierarchy 3.1.2 and d3-sankey 0.12.3): the geometry against values
// worked out by hand from the source, the colours in both looks, the frame,
// the tooltip, the keys, the hidden table, reduced motion, 320px and text
// scale 2. The layouts alone are in
// test/foundation/later_chart_layouts_test.dart, odd inputs and a focus
// across new data in playground_later_charts_odd_inputs_test.dart.

import 'dart:math' as math;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/playground/charts/candlestick_chart.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/charts/gauge.dart';
import 'package:a2ui_kit/src/components/playground/charts/heatmap.dart';
import 'package:a2ui_kit/src/components/playground/charts/radar_chart.dart';
import 'package:a2ui_kit/src/components/playground/charts/sankey_chart.dart';
import 'package:a2ui_kit/src/components/playground/charts/treemap.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/treemap_layout.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../goldens/chart_samples.dart';
import '../helpers/finite_canvas.dart';
import '../helpers/harness.dart';

final _light = A2uiKitTheme.playground(Brightness.light);
final _dark = A2uiKitTheme.playground(Brightness.dark);

const _samples = [
  'heatmap',
  'radar_chart',
  'candlestick_chart',
  'treemap',
  'sankey_chart',
  'gauge',
];

PlaygroundChartStyle _style({A2uiKitTheme? theme, double textScale = 1}) =>
    PlaygroundChartStyle(
      (theme ?? _light).playground,
      const TextStyle(fontFamily: 'FlutterTest'),
      TextScaler.linear(textScale),
    );

Future<TestSurfaces> _pump(
  WidgetTester tester,
  Map<String, Object?> props, {
  A2uiKitTheme? theme,
  double width = 360,
  double textScale = 1,
  Object? data,
}) async {
  final surfaces = await pumpComponents(
    tester,
    data: data,
    theme: theme ?? _light,
    width: width,
    textScale: textScale,
    [
      {'id': 'root', ...props},
    ],
  );
  // The wipe-in; the empty state's pulse never settles.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  return surfaces;
}

T _scene<T extends TanstackScene>(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
    if (paint.painter case final ChartScenePainter painter)
      if (painter.scene case final T scene) scene,
].single;

Future<TestGesture> _hover(WidgetTester tester, Offset local) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await gesture.moveTo(tester.getTopLeft(find.byType(ChartPlot)) + local);
  await tester.pump();
  return gesture;
}

/// The arguments of every [method] call [scene] makes with [focus].
List<List<Object?>> _calls(PlotScene scene, Symbol method, [PlotFocus? focus]) {
  final canvas = TestRecordingCanvas();
  scene.paint(canvas, focus);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == method)
        call.invocation.positionalArguments,
  ];
}

Matcher _near(double value, [double by = 1e-6]) => closeTo(value, by);

void _expectRect(Rect rect, List<double> ltrb, {double by = 1e-6}) {
  expect(rect.left, _near(ltrb[0], by), reason: '$rect left of $ltrb');
  expect(rect.top, _near(ltrb[1], by), reason: '$rect top of $ltrb');
  expect(rect.right, _near(ltrb[2], by), reason: '$rect right of $ltrb');
  expect(rect.bottom, _near(ltrb[3], by), reason: '$rect bottom of $ltrb');
}

void _expectOffset(Offset at, double x, double y, {double by = 1e-6}) {
  expect(at.dx, _near(x, by), reason: '$at');
  expect(at.dy, _near(y, by), reason: '$at');
}

/// [color] within [by] of each channel of the ARGB [value].
void _expectColor(Color? color, int value, {int by = 1}) {
  final want = Color(value);
  for (final (name, a, b) in [
    ('alpha', color!.a, want.a),
    ('red', color.r, want.r),
    ('green', color.g, want.g),
    ('blue', color.b, want.b),
  ]) {
    expect(
      (a * 255).round(),
      closeTo((b * 255).round(), by),
      reason: '$name of $color',
    );
  }
}

/// The rows of [tooltip]: label, value, colour.
List<(String, String, Color?)> _tooltipRows(ChartTooltipContent? tooltip) => [
  for (final row in tooltip!.rows) (row.label, row.value, row.color),
];

void main() {
  _heatmapTests();
  _radarTests();
  _candlestickTests();
  _treemapTests();
  _sankeyTests();
  _gaugeTests();
  _sharedTests();
}

Map<String, Object?> _cell(String x, String y, num value) => {
  'x': x,
  'y': y,
  'value': value,
};

HeatmapScene _heatmap(
  List<HeatCell> cells, {
  Size size = const Size(400, 200),
  A2uiKitTheme? theme,
  A2uiValueFormat? format,
}) {
  final style = _style(theme: theme);
  return HeatmapScene(
    size: size,
    style: style,
    cells: cells,
    shades: HeatShades.of(style.tokens, cells),
    format: format,
    unit: null,
  );
}

void _heatmapTests() {
  group('Heatmap', () {
    const cells = [
      HeatCell('a', 'p', 0),
      HeatCell('b', 'p', 10),
      HeatCell('a', 'q', 5),
      HeatCell('b', 'q', 2.5),
    ];

    test('two by two: each cell a quarter of the plot, 1.5px inside, the '
        'first row at the top', () {
      final scene = _heatmap(cells);
      final p = scene.plot;
      final w = p.width / 2;
      final h = p.height / 2;
      for (final (i, (column, row)) in const [
        (0, 0),
        (1, 0),
        (0, 1),
        (1, 1),
      ].indexed) {
        final left = p.left + column * w;
        final top = p.top + row * h;
        _expectRect(scene.cellRects[i], [
          left + 1.5,
          top + 1.5,
          left + w - 1.5,
          top + h - 1.5,
        ]);
      }
      final drawn = _calls(scene, #drawRRect);
      expect(drawn, hasLength(4));
      expect((drawn.first.first! as RRect).tlRadius, const Radius.circular(4));
      expect([for (final t in scene.bottomTicks) t.label], ['a', 'b']);
      expect([for (final t in scene.leftTicks) t.label], ['p', 'q']);
    });

    test('a corner is at most half its side', () {
      // One row in a plot whose cells are under 8px wide.
      final scene = _heatmap([
        for (var i = 0; i < 48; i++) HeatCell('$i', 'p', i.toDouble()),
      ]);
      final rect = scene.cellRects.first;
      expect(rect.width, lessThan(8));
      final shape = _calls(scene, #drawRRect).first.first! as RRect;
      expect(shape.tlRadiusX, _near(rect.width / 2));
      expect(shape.tlRadiusY, 4);
    });

    test('the share of the high colour: 4% to 100%, by the power .8', () {
      final shades = HeatShades.of(_light.playground, cells);
      // .5^.8 = .57435 and .25^.8 = .32988: 4 + 55.14 and 4 + 31.67.
      expect(
        [for (final c in cells) shades.percent(c.value)],
        [4, 100, 59, 36],
      );
      // One value, or equal ones: a span of 1 (`max - min || 1`).
      final one = HeatShades.of(_light.playground, const [
        HeatCell('a', 'p', 7),
      ]);
      expect(one.span, 1);
      expect(one.percent(7), 4);
    });

    // The colours the browser computes from the playground's own oklch()
    // variables (RULEBOOK section 2; worked out by CSS Color 4 and 5).
    test('the shades in the light look', () {
      final shades = HeatShades.of(_light.playground, cells);
      _expectColor(shades.shade(0), 0xffededf7);
      _expectColor(shades.shade(5), 0xffa397eb);
      _expectColor(shades.shade(10), 0xff7850da);
      final scene = _heatmap(cells);
      expect(
        (_calls(scene, #drawRRect)[1][1]! as Paint).color.toARGB32(),
        shades.shade(10)!.toARGB32(),
      );
    });

    test('the shades in the dark look, whose first colour is clipped to '
        'sRGB before it is mixed: within 6 of 255', () {
      final shades = HeatShades.of(_dark.playground, cells);
      _expectColor(shades.shade(0), 0xff2a2a33);
      _expectColor(shades.shade(5), 0xff6c62a6, by: 6);
      _expectColor(shades.shade(10), 0xffa88dff);
    });

    test('a value reads dark on light up to 55% of the way, light on dark '
        'past it', () {
      final scene = _heatmap(const [
        HeatCell('a', 'p', 0),
        HeatCell('b', 'p', 10),
        HeatCell('c', 'p', 5.5),
        HeatCell('d', 'p', 5.51),
      ]);
      final charts = _light.playground.charts;
      expect(
        [for (final l in scene.valueLabels) l.color],
        [
          charts.heatInkLow,
          charts.heatInkHigh,
          charts.heatInkLow,
          charts.heatInkHigh,
        ],
      );
      final label = scene.valueLabels[2];
      expect((label.text, label.fontSize), ('5.5', 10.5));
      expect(label.fontWeight, FontWeight.w600);
      _expectOffset(
        Offset(label.x, label.y),
        scene.cellRects[2].center.dx,
        scene.cellRects[2].center.dy,
      );
    });

    test('values show up to 48 places in up to 12 columns', () {
      int labels(int columns, int rows) => _heatmap([
        for (var y = 0; y < rows; y++)
          for (var x = 0; x < columns; x++) HeatCell('x$x', 'y$y', 1),
      ]).valueLabels.length;
      expect(labels(12, 4), 48);
      expect(labels(7, 7), 0);
      expect(labels(13, 1), 0);
      expect(labels(1, 48), 48);
      expect(labels(1, 49), 0);
      // The places count, not the rows: 8 by 7 with 8 cells has 56.
      expect(
        _heatmap([
          for (var i = 0; i < 8; i++) HeatCell('x$i', 'y${i % 7}', 1),
        ]).valueLabels,
        isEmpty,
      );
    });

    test('its values are compact, in the format given, a currency compact '
        'too; the tooltip in full', () {
      const big = [HeatCell('a', 'p', 12345)];
      String label(A2uiValueFormat? format) =>
          _heatmap(big, format: format).valueLabels.single.text;
      expect(label(null), '12.3K');
      expect(label(A2uiValueFormat.currency), '12.3K');
      expect(label(A2uiValueFormat.number), '12,345');
      final scene = _heatmap(big, format: A2uiValueFormat.currency);
      final tooltip = scene.tooltipOf(const PlotFocus(0))!;
      expect(tooltip.title, 'p · a');
      expect(_tooltipRows(tooltip).single.$2, r'$12,345');
    });

    test('a focus rings its cell alone, 1.5px in the focus colour; the '
        'keys go cell, then its value, from the left', () {
      final scene = _heatmap(cells);
      expect(_calls(scene, #drawRRect), hasLength(4));
      final focus = scene.focusAt(scene.cellRects[1].center)!;
      final strokes = [
        for (final [shape, paint] in _calls(scene, #drawRRect, focus))
          if ((paint! as Paint).style == PaintingStyle.stroke)
            (shape! as RRect, paint as Paint),
      ];
      final (shape, paint) = strokes.single;
      expect(shape.outerRect, scene.cellRects[1]);
      expect(paint.strokeWidth, 1.5);
      expect(paint.color.toARGB32(), _light.playground.charts.focus.toARGB32());
      final foci = keyboardFoci(scene);
      expect(foci, hasLength(8));
      expect(
        [for (final f in foci) scene.points[f.group].datum],
        [0, 0, 2, 2, 1, 1, 3, 3],
      );
    });

    test('the pointer takes a cell 48px from its edge, not farther', () {
      final scene = _heatmap(cells);
      final edge = scene.cellRects[0].centerLeft;
      expect(scene.focusAt(edge - const Offset(47.9, 0)), isNotNull);
      expect(scene.focusAt(edge - const Offset(48.1, 0)), isNull);
    });

    testWidgets('30px a row and 36 more, 150 to 320px, or the height given', (
      tester,
    ) async {
      Future<double> height(int rows, [num? given]) async {
        await _pump(tester, {
          'component': 'Heatmap',
          'height': ?given,
          'data': [for (var i = 0; i < rows; i++) _cell('a', 'y$i', i)],
        });
        return tester.getSize(find.byType(ChartPlot)).height;
      }

      expect(await height(3), 150);
      expect(await height(4), 156);
      expect(await height(9), 306);
      expect(await height(10), 320);
      expect(await height(10, 200), 200);
    });

    testWidgets('beside the title: the lowest, an 80 by 6 ramp, the highest', (
      tester,
    ) async {
      await _pump(tester, {
        'component': 'Heatmap',
        'title': 'Requests',
        'unit': 'rpm',
        'data': [_cell('a', 'p', 1500), _cell('b', 'p', 24000)],
      });
      expect(find.text('1.5K rpm'), findsOneWidget);
      expect(find.text('24K rpm'), findsOneWidget);
      final ramp = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).gradient != null,
      );
      expect(tester.getSize(ramp), const Size(80, 6));
      final gradient =
          (tester.widget<Container>(ramp).decoration! as BoxDecoration)
                  .gradient!
              as LinearGradient;
      expect(gradient.colors.last, _light.playground.chart[0]);
      expect(gradient.colors, hasLength(17));
    });
  });
}

RadarScene _radar(
  List<(String, double, String?)> data, {
  double max = 10,
  Size size = const Size(300, 280),
}) {
  final rows = [for (final (axis, value, s) in data) ChartRow(axis, value, s)];
  final names = seriesNames(rows.map((r) => r.series));
  final style = _style();
  return RadarScene(
    size: size,
    style: style,
    rows: rows,
    axes: xDomainOf(rows),
    names: names,
    colors: [for (var i = 0; i < names.length; i++) paletteAt(style.tokens, i)],
    max: max,
    format: null,
    unit: null,
  );
}

void _radarTests() {
  group('RadarChart', () {
    // 300 by 280, 4px off the top and bottom: a circle of 272 / 2 * .78 =
    // 106.08 round (150, 140).
    const radius = 106.08;
    const data = [
      ('N', 10.0, null),
      ('E', 5.0, null),
      ('S', 20.0, null),
      ('W', -5.0, null),
    ];

    test('its vertices by hand: a value past the end leaves the circle, one '
        'below 0 crosses the centre', () {
      final scene = _radar(data);
      expect(scene.layout.center, const Offset(150, 140));
      expect(scene.layout.radius, _near(radius));
      final [n, e, s, w] = scene.polygons.single;
      _expectOffset(n, 150, 140 - radius);
      _expectOffset(e, 150 + radius / 2, 140);
      _expectOffset(s, 150, 140 + radius * 2);
      _expectOffset(w, 150 + radius / 2, 140);
    });

    test('four rings a quarter apart and a spoke an axis, in 8% and 7% ink; '
        'a 20% fill under a 1.75px line; 2.75px dots', () {
      final scene = _radar(data);
      final paths = [
        for (final [path, paint] in _calls(scene, #drawPath))
          (path! as Path, paint! as Paint),
      ];
      expect(paths, hasLength(6));
      final ink = _light.playground.ink;
      for (final (i, (path, paint)) in paths.take(4).indexed) {
        final r = radius * (i + 1) / 4;
        _expectRect(path.getBounds(), [
          150 - r,
          140 - r,
          150 + r,
          140 + r,
        ], by: 1e-3);
        // A polygon through the spokes, not a circle.
        expect(path.contains(Offset(150 + r * .6, 140 - r * .6)), isFalse);
        expect(paint.strokeWidth, 1);
        expect(paint.color.a, _near(ink.a * .08, 1e-3));
      }
      final color = _light.playground.chart[0];
      expect(paths[4].$2.style, PaintingStyle.fill);
      expect(paths[4].$2.color.a, _near(color.a * .2, 1e-3));
      expect(paths[5].$2.style, PaintingStyle.stroke);
      expect(paths[5].$2.strokeWidth, 1.75);
      expect(paths[5].$2.color.toARGB32(), color.toARGB32());
      final spokes = _calls(scene, #drawLine);
      expect(spokes, hasLength(4));
      _expectOffset(spokes[1][1]! as Offset, 150 + radius, 140);
      expect((spokes[1][2]! as Paint).color.a, _near(ink.a * .07, 1e-3));
      final dots = _calls(scene, #drawCircle);
      expect(dots, hasLength(4));
      expect(dots.first[1], 2.75);
    });

    test('axis names 12px outside, cut at 16 characters, leading away', () {
      final scene = _radar([
        ('North', 1, null),
        ('A name past sixteen', 1, null),
        ('S', 1, null),
        ('W', 1, null),
      ]);
      final [n, e, s, w] = scene.axisLabels;
      _expectOffset(Offset(n.x, n.y), 150, 140 - radius - 12);
      expect(
        (n.anchor, n.baseline),
        (TanstackAnchor.middle, TanstackBaseline.alphabetic),
      );
      _expectOffset(Offset(e.x, e.y), 150 + radius + 12, 140);
      expect(
        (e.anchor, e.baseline),
        (TanstackAnchor.start, TanstackBaseline.middle),
      );
      expect(e.text, 'A name past six…');
      expect(
        (s.anchor, s.baseline),
        (TanstackAnchor.middle, TanstackBaseline.hanging),
      );
      expect(w.anchor, TanstackAnchor.end);
      expect(n.fontSize, 12);
    });

    test('a spoke is a focus: every series there, the one nearest first, '
        'ringed; none past 48px', () {
      final scene = _radar([
        ('N', 8, 'A'),
        ('E', 8, 'A'),
        ('S', 8, 'A'),
        ('N', 4, 'B'),
        ('E', 4, 'B'),
        ('S', 4, 'B'),
      ]);
      // Up the north spoke, near B's 4.
      final focus = scene.focusAt(const Offset(152, 140 - radius * .45))!;
      expect([for (final p in scene.focusPoints(focus)) p.group], ['B', 'A']);
      final tooltip = scene.tooltipOf(focus);
      expect(tooltip!.title, 'N');
      final chart = _light.playground.chart;
      expect(_tooltipRows(tooltip).toSet(), {
        ('A', '8', chart[0]),
        ('B', '4', chart[1]),
      });
      // The ring: a 4.5px disc and a 2px circle at B's point.
      final rings = [
        for (final call in _calls(scene, #drawCircle, focus))
          if (call[1] == 4.5) call,
      ];
      expect(rings, isNotEmpty);
      for (final ring in rings) {
        _expectOffset(ring[0]! as Offset, 150, 140 - radius * .4);
      }
      // 48px straight above the circle's top and past it.
      const top = 140 - radius;
      expect(scene.focusAt(const Offset(150, top - 47.9)), isNotNull);
      expect(scene.focusAt(const Offset(150, top - 48.1)), isNull);
    });

    test('the keys go round from 12 o’clock, one stop an axis, and stop at '
        'the ends', () {
      final scene = _radar(data);
      expect(
        [for (final f in keyboardFoci(scene)) scene.tooltipOf(f)!.title],
        ['N', 'E', 'S', 'W'],
      );
    });

    testWidgets('the scale ends at max, else at the largest value, 1 at '
        'least; a max of 0 or less is none', (tester) async {
      Future<double> max(num? given, List<num> values) async {
        await _pump(tester, {
          'component': 'RadarChart',
          'max': ?given,
          'data': [
            for (final (i, v) in values.indexed) {'axis': 'a$i', 'value': v},
          ],
        });
        return _scene<RadarScene>(tester).max;
      }

      expect(await max(100, [1, 2, 3]), 100);
      expect(await max(null, [1, 2, 3]), 3);
      expect(await max(null, [0, .25, .5]), 1);
      expect(await max(0, [1, 2, 3]), 3);
      expect(await max(-5, [1, 2, 3]), 3);
      expect(await max(2, [1, 2, 30]), 2);
    });

    testWidgets('under 3 axes there is no data yet; a legend for two series '
        'only; 280px', (tester) async {
      Map<String, Object?> radar(int axes, List<String?> series) => {
        'component': 'RadarChart',
        'data': [
          for (final s in series)
            for (var i = 0; i < axes; i++)
              {'axis': 'a$i', 'value': i + 1, 'series': ?s},
        ],
      };
      await _pump(tester, radar(2, ['A', 'B']));
      expect(find.text('No data yet'), findsOneWidget);
      expect(find.byType(ChartPlot), findsNothing);
      await _pump(tester, radar(3, [null]));
      expect(find.byType(ChartPlot), findsOneWidget);
      expect(find.byType(ChartLegend), findsNothing);
      expect(tester.getSize(find.byType(ChartPlot)).height, 280);
      await _pump(tester, radar(3, ['A', 'B']));
      expect(find.byType(ChartLegend), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
    });
  });
}

CandlestickScene _candles(
  List<Candle> candles, {
  A2uiKitTheme? theme,
  Size size = const Size(400, 240),
}) => CandlestickScene(
  size: size,
  style: _style(theme: theme),
  candles: candles,
  format: null,
  unit: null,
);

void _candlestickTests() {
  group('CandlestickChart', () {
    const data = [
      Candle(date: 'd1', open: 10, high: 14, low: 8, close: 12),
      Candle(date: 'd2', open: 12, high: 13, low: 6, close: 7),
      Candle(date: 'd3', open: 7, high: 9, low: 7, close: 7.01),
      Candle(date: 'd4', open: 9, high: 9, low: 8, close: 8.99),
    ];

    test('wicks and bodies by hand; a body is .6% of the range at least, '
        'its way', () {
      final scene = _candles(data);
      final p = scene.plot;
      // Prices 6..14 (nice as it is), 5 ticks asked: a step of 2.
      expect(
        [for (final t in scene.leftTicks) t.label],
        ['6', '8', '10', '12', '14'],
      );
      double y(double price) => p.bottom - (price - 6) / 8 * p.height;
      // d3's band, 4 bands with .36 inside and out: a step of w / 4.36,
      // each band .64 of it, the first .36 in.
      final step = p.width / 4.36;
      double x(int i) => p.left + step * (.36 + .32 + i);
      for (final (i, c) in data.indexed) {
        _expectOffset(scene.wicks[i].low, x(i), y(c.low));
        _expectOffset(scene.wicks[i].high, x(i), y(c.high));
      }
      // (14 - 6) * .006 = .048: d3's .01 up becomes .048 up, d4's .01 down
      // .048 down.
      final half = step * .64 / 2;
      for (final (i, (top, bottom)) in [
        (12.0, 10.0),
        (12.0, 7.0),
        (7.048, 7.0),
        (9.0, 8.952),
      ].indexed) {
        _expectRect(scene.bodies[i]!, [
          x(i) - half,
          y(top),
          x(i) + half,
          y(bottom),
        ]);
      }
    });

    test('a body exactly .6% of the range tall stays as it is', () {
      // Range 1000: 6 at least.
      final scene = _candles(const [
        Candle(date: 'a', open: 0, high: 1000, low: 0, close: 6),
        Candle(date: 'b', open: 0, high: 1000, low: 0, close: 5.9),
      ]);
      expect(scene.bodies[0]!.height, _near(scene.plot.height * .006));
      expect(scene.bodies[1]!.height, _near(scene.plot.height * .006));
    });

    test('1.25px round wicks; bodies with 1.5px corners, half their height '
        'at most; green up, red down', () {
      for (final (theme, name) in [(_light, 'light'), (_dark, 'dark')]) {
        final scene = _candles(data, theme: theme);
        final up = theme.playground.toneColor(A2uiTone.positive);
        final down = theme.playground.toneColor(A2uiTone.negative);
        expect(up, isNot(down));
        final wicks = [
          for (final call in _calls(scene, #drawLine))
            if (call[2]! case final Paint paint when paint.strokeWidth == 1.25)
              paint,
        ];
        expect(
          [for (final w in wicks) w.color.toARGB32()],
          [
            for (final c in [up, down, up, down]) c.toARGB32(),
          ],
          reason: name,
        );
        expect(wicks.first.strokeCap, StrokeCap.round);
        final bodies = _calls(scene, #drawRRect);
        expect(
          [for (final b in bodies) (b[1]! as Paint).color.toARGB32()],
          [
            for (final c in [up, down, up, down]) c.toARGB32(),
          ],
          reason: name,
        );
        final tall = bodies[0][0]! as RRect;
        expect((tall.tlRadiusX, tall.tlRadiusY), (1.5, 1.5));
        final flat = bodies[2][0]! as RRect;
        expect(flat.tlRadiusX, 1.5);
        expect(flat.tlRadiusY, _near(flat.height / 2));
      }
    });

    test('the pointer takes the candle nearest in x, however far; the '
        'tooltip has its prices and change', () {
      final scene = _candles(data);
      final focus = scene.focusAt(Offset(scene.wicks[1].low.dx + 3, 1))!;
      final tooltip = scene.tooltipOf(focus);
      expect(tooltip!.title, 'd2');
      final red = _light.playground.toneColor(A2uiTone.negative);
      // (7 - 12) / 12.
      expect(_tooltipRows(tooltip), [
        ('Open', '12', null),
        ('High', '13', null),
        ('Low', '6', null),
        ('Close', '7', red),
        ('Change', '-41.67%', red),
      ]);
      expect(tooltip.rows.last.active, isTrue);
      expect(scene.focusAt(const Offset(-5000, 9000)), isNotNull);
      // No ring round it.
      expect(_calls(scene, #drawCircle, focus), isEmpty);
    });

    test('the keys go by date, over the wick and the body of each', () {
      final scene = _candles(data);
      expect(
        [for (final f in keyboardFoci(scene)) scene.tooltipOf(f)!.title],
        ['d1', 'd1', 'd2', 'd2', 'd3', 'd3', 'd4', 'd4'],
      );
    });

    testWidgets('the high and the low take in the open and the close; dates '
        'are cut at 8; 240px', (tester) async {
      await _pump(tester, {
        'component': 'CandlestickChart',
        'data': [
          {'date': '2026-09-01', 'open': 5, 'high': 6, 'low': 5.5, 'close': 9},
        ],
      });
      final scene = _scene<CandlestickScene>(tester);
      final c = scene.candles.single;
      expect((c.low, c.high), (5, 9));
      expect(scene.bottomTicks.single.label, '2026-09…');
      expect(tester.getSize(find.byType(ChartPlot)).height, 240);
    });

    testWidgets('beside the title: the last close and the change over the '
        'period', (tester) async {
      Future<void> candles(num open, num close) => _pump(tester, {
        'component': 'CandlestickChart',
        'title': 'HLVR',
        'format': 'currency',
        'data': [
          {'date': 'a', 'open': open, 'high': 9, 'low': 1, 'close': 3},
          {'date': 'b', 'open': 3, 'high': 9, 'low': 1, 'close': close},
        ],
      });
      Color? color(String text) =>
          tester.widget<Text>(find.text(text)).style!.color;
      await candles(4, 5);
      expect(find.text(r'$5.00'), findsOneWidget);
      expect(
        color('+25.00% over period'),
        _light.playground.toneColor(A2uiTone.positive),
      );
      await candles(4, 3);
      expect(
        color('-25.00% over period'),
        _light.playground.toneColor(A2uiTone.negative),
      );
      // No change, and one from 0, are +0.00%.
      await candles(4, 4);
      expect(find.text('+0.00% over period'), findsOneWidget);
      await candles(0, 4);
      expect(find.text('+0.00% over period'), findsOneWidget);
    });
  });
}

TreemapScene _treemap(
  List<TreemapLeaf> leaves, {
  Size size = const Size(100, 100),
  A2uiKitTheme? theme,
}) => TreemapScene(
  size: size,
  style: _style(theme: theme),
  leaves: leaves,
  groups: [
    ...{for (final leaf in leaves) leaf.key},
  ],
  root: treemapTree(
    [for (final leaf in leaves) leaf.path],
    [for (final leaf in leaves) leaf.value],
    delimiter: '|',
  ),
  format: null,
  unit: null,
);

void _treemapTests() {
  group('Treemap', () {
    test('50, 30 and 20 in 100 by 100, by hand', () {
      // Tiles of 80 by 62.5, 80 by 37.5 and 20 by 100
      // (later_chart_layouts_test.dart), each 1.5px smaller all round.
      final scene = _treemap(const [
        TreemapLeaf('C', '', 20),
        TreemapLeaf('A', '', 50),
        TreemapLeaf('B', '', 30),
      ]);
      expect([for (final c in scene.cells) c.name], ['A', 'B', 'C']);
      _expectRect(scene.cells[0].rect, [1.5, 1.5, 78.5, 61]);
      _expectRect(scene.cells[1].rect, [1.5, 64, 78.5, 98.5]);
      _expectRect(scene.cells[2].rect, [81.5, 1.5, 98.5, 98.5]);
      expect(
        (_calls(scene, #drawRRect).first[0]! as RRect).tlRadius,
        const Radius.circular(6),
      );
    });

    test("the playground's sample at 640 by 200 (a second transcription)", () {
      final data = chartSamples['treemap']!.single['data']! as List;
      final scene = _treemap(treemapLeaves(data), size: const Size(640, 200));
      const want = <String, List<double>>{
        'VMs': [3, 3, 162.1243, 197],
        'Functions': [165.1243, 3, 237.4683, 112.5714],
        'Containers': [165.1243, 115.5714, 237.4683, 197],
        'SQL': [243.4683, 3, 406.163, 105.9263],
        'Key-value': [409.163, 3, 467.3711, 105.9263],
        'Cache': [470.3711, 3, 500.7573, 105.9263],
        'Objects': [243.4683, 111.9263, 398.7122, 197],
        'Disks': [401.7122, 111.9263, 481.5314, 197],
        'Archive': [484.5314, 111.9263, 500.7573, 197],
        'Inference': [506.7573, 3, 637, 84.4405],
        'Training': [506.7573, 87.4405, 637, 123],
        'CDN': [506.7573, 129, 582.0824, 197],
        'Egress': [585.0824, 129, 637, 197],
      };
      expect([for (final c in scene.cells) c.name], want.keys);
      for (final cell in scene.cells) {
        _expectRect(cell.rect, want[cell.name]!, by: 1e-3);
      }
    });

    test('a cell takes its group’s colour at 88%, its own without a group; '
        'names are oklch(.17 .02 285) in both looks', () {
      const leaves = [
        TreemapLeaf('A', 'G', 5),
        TreemapLeaf('B', 'G', 4),
        TreemapLeaf('C', '', 3),
      ];
      for (final theme in [_light, _dark]) {
        final scene = _treemap(
          leaves,
          size: const Size(400, 300),
          theme: theme,
        );
        final chart = theme.playground.chart;
        final fills = [
          for (final [_, paint] in _calls(scene, #drawRRect))
            (paint! as Paint).color,
        ];
        expect(
          [for (final c in fills) c.toARGB32()],
          [
            for (final c in [chart[0], chart[0], chart[1]])
              c.withValues(alpha: c.a * .88).toARGB32(),
          ],
        );
        // oklch(.17 .02 285), by CSS Color 4.
        _expectColor(theme.playground.charts.treemapLabel, 0xff0e0e18);
      }
    });

    test('a name shows where it fits 6px inside, exactly or not at all', () {
      final style = _style();
      final text = style.text.labelBounds(
        TanstackLabel(
          text: 'Name',
          x: 0,
          y: 0,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xff000000),
        ),
      );
      bool labelled(double width, double height) => _treemap(const [
        TreemapLeaf('Name', '', 1),
      ], size: Size(width, height)).cells.single.labelled;
      final fits = text.width + 12;
      expect(labelled(fits + .01, 100), isTrue);
      expect(labelled(fits - .01, 100), isFalse);
      expect(labelled(200, text.height + 30), isTrue);
      expect(labelled(200, text.height), isFalse);
    });

    test('a focus fills its cell whole, rings it and its name 1.5px; the '
        'tooltip has the group, the value and the share', () {
      final scene = _treemap(const [
        TreemapLeaf('A', 'G', 5),
        TreemapLeaf('B', 'G', 3),
        TreemapLeaf('C', '', 1),
      ], size: const Size(400, 300));
      final focus = scene.focusAt(scene.cells[1].rect.center)!;
      final ring = _light.playground.charts.focus;
      final [..., fill, stroke, _] = [
        for (final [shape, paint] in _calls(scene, #drawRRect, focus))
          (shape! as RRect, paint! as Paint),
      ];
      final color = _light.playground.chart[0];
      expect(fill.$1.outerRect, scene.cells[1].rect);
      expect(fill.$2.color.toARGB32(), color.toARGB32());
      expect(stroke.$1.outerRect, scene.cells[1].rect);
      expect(stroke.$2.style, PaintingStyle.stroke);
      expect(stroke.$2.strokeWidth, 1.5);
      expect(stroke.$2.color.toARGB32(), ring.toARGB32());
      // Its name is drawn twice: its fill, then its outline.
      expect(
        _calls(scene, #drawParagraph, focus).length,
        _calls(scene, #drawParagraph).length + 1,
      );
      final tooltip = scene.tooltipOf(focus);
      expect(tooltip!.title, 'B');
      expect(_tooltipRows(tooltip), [
        ('Group', 'G', color),
        ('Value', '3', null),
        ('Share', '33.3%', null),
      ]);
      final alone = scene.tooltipOf(scene.focusAt(scene.cells[2].rect.center)!);
      expect(_tooltipRows(alone), [
        ('Value', '1', _light.playground.chart[1]),
        ('Share', '11.1%', null),
      ]);
    });

    test('rows of one name in one group add up; bars and blanks are cleaned; '
        'values of 0 or less go', () {
      final leaves = treemapLeaves([
        {'name': 'a', 'value': 1, 'group': 'g'},
        {'name': 'b', 'value': 5},
        {'name': ' a ', 'value': 2, 'group': 'g '},
        {'name': 'a', 'value': 4},
        {'name': 'x|y', 'value': 1, 'group': '|'},
        {'name': '  ', 'value': 1, 'group': ' '},
        {'name': 'zero', 'value': 0},
        {'name': 'less', 'value': -3},
      ]);
      expect(
        [for (final l in leaves) (l.name, l.group, l.value)],
        [
          ('a', 'g', 3.0),
          ('b', '', 5.0),
          ('a', '', 4.0),
          ('x/y', '/', 1.0),
          ('Other', 'Other', 1.0),
        ],
      );
    });

    testWidgets('260px; a legend of the groups only where there is one', (
      tester,
    ) async {
      await _pump(tester, {
        'component': 'Treemap',
        'data': [
          {'name': 'A', 'value': 3},
          {'name': 'B', 'value': 2},
        ],
      });
      expect(tester.getSize(find.byType(ChartPlot)).height, 260);
      expect(find.byType(ChartLegend), findsNothing);
      await _pump(tester, {
        'component': 'Treemap',
        'height': 120,
        'data': [
          {'name': 'A', 'value': 3, 'group': 'G'},
          {'name': 'B', 'value': 2},
        ],
      });
      expect(tester.getSize(find.byType(ChartPlot)).height, 120);
      expect(find.byType(ChartLegend), findsOneWidget);
      expect(find.text('G'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
    });
  });
}

SankeyScene _sankey(
  List<(String, String, num)> links, {
  Size size = const Size(114, 112),
  A2uiValueFormat? format,
  String? unit,
}) => SankeyScene(
  size: size,
  style: _style(),
  graph: SankeyGraph.of([
    for (final (source, target, value) in links)
      {'source': source, 'target': target, 'value': value},
  ]),
  format: format,
  unit: unit,
);

void _sankeyTests() {
  group('SankeyChart', () {
    test(
      'two links by hand: 2px off the sides, 6px off the top and bottom',
      () {
        // 110 by 100 inside; 10px of padding (5% of 112 is less): a scale of
        // min(100 / 40, 90 / 40) = 2.25: a 90 tall, b 67.5, c 22.5, and b
        // and c with their gap fill the height.
        final scene = _sankey([('a', 'b', 30), ('a', 'c', 10)]);
        final [a, b, c] = scene.layout!.nodes;
        expect((a.x0, a.x1), (2, 12));
        expect(a.y1 - a.y0, _near(90));
        _expectRect(b.rect, [102, 6, 112, 73.5]);
        _expectRect(c.rect, [102, 83.5, 112, 106]);
        final [ab, ac] = scene.layout!.links;
        expect(ab.width, _near(67.5));
        expect(ab.y1, _near(39.75));
        expect(ac.width, _near(22.5));
        expect(ac.y1, _near(94.75));
        expect(ab.y0, _near(a.y0 + 33.75));
        expect(ac.y0, _near(a.y0 + 78.75));
      },
    );

    test('nodes keep 5% of the height apart where that is over 10px', () {
      final scene = _sankey([
        ('a', 'b', 1),
        ('a', 'c', 1),
      ], size: const Size(300, 400));
      final [_, b, c] = scene.layout!.nodes;
      expect(c.y0 - b.y1, _near(20));
    });

    test("a link is d3's bump: level at both ends, through the middle", () {
      final link = _sankey([('a', 'b', 30), ('a', 'c', 10)]).layout!.links[1];
      final metric = SankeyScene.linkPath(link).computeMetrics().single;
      final start = metric.getTangentForOffset(0)!;
      final end = metric.getTangentForOffset(metric.length)!;
      _expectOffset(start.position, 12, link.y0, by: 1e-3);
      _expectOffset(end.position, 102, link.y1, by: 1e-3);
      expect(start.vector.dy, _near(0, 1e-3));
      expect(end.vector.dy, _near(0, 1e-3));
      // The cubic (12, y0) (57, y0) (57, y1) (102, y1) at a quarter: x
      // weights 27, 27, 9, 1 of 64.
      const x = (12 * 27 + 57 * 36 + 102) / 64;
      final y = (link.y0 * 54 + link.y1 * 10) / 64;
      var nearest = double.infinity;
      for (var i = 0; i <= 2000; i++) {
        final at = metric
            .getTangentForOffset(metric.length * i / 2000)!
            .position;
        nearest = math.min(nearest, (at - Offset(x, y)).distance);
      }
      expect(nearest, lessThan(.1));
    });

    test('links at 28% of their source’s colour, 1px thick at least; nodes '
        'whole with 2.5px corners', () {
      final scene = _sankey([('a', 'b', 10000), ('c', 'b', 1)]);
      final chart = _light.playground.chart;
      final paints = [
        for (final [_, paint] in _calls(scene, #drawPath)) paint! as Paint,
      ];
      expect(
        [for (final p in paints) p.color.toARGB32()],
        [
          for (final c in [chart[0], chart[2]])
            c.withValues(alpha: c.a * .28).toARGB32(),
        ],
      );
      expect(paints[0].strokeWidth, _near(scene.layout!.links[0].width, 1e-3));
      expect(scene.layout!.links[1].width, lessThan(1));
      expect(paints[1].strokeWidth, 1);
      expect(paints[1].strokeCap, StrokeCap.butt);
      final nodes = _calls(scene, #drawRRect);
      final tall = nodes[0][0]! as RRect;
      expect((tall.tlRadiusX, tall.tlRadiusY), (2.5, 2.5));
      expect((nodes[1][1]! as Paint).color.toARGB32(), chart[1].toARGB32());
      final thin = nodes[2][0]! as RRect;
      expect(thin.tlRadiusY, _near(thin.height / 2));
    });

    test('names right of a node, left of the last column’s; cut at 22; the '
        'value compact with its unit, a currency without', () {
      const long = 'A name of 26 characters ok';
      const links = [(long, 'b', 1500), ('b', 'c', 1500)];
      final scene = _sankey(links, size: const Size(400, 200), unit: 'u');
      final [first, middle, last] = scene.labels;
      final nodes = scene.layout!.nodes;
      expect(first.text, 'A name of 26 characte… 1.5K u');
      expect(first.anchor, TanstackAnchor.start);
      _expectOffset(Offset(first.x, first.y), nodes[0].x1 + 7, nodes[0].y);
      expect(middle.anchor, TanstackAnchor.start);
      expect(last.anchor, TanstackAnchor.end);
      _expectOffset(Offset(last.x, last.y), nodes[2].x0 - 7, nodes[2].y);
      expect((last.fontSize, last.baseline), (11, TanstackBaseline.middle));
      expect(
        _sankey(
          links,
          size: const Size(400, 200),
          unit: 'u',
          format: A2uiValueFormat.currency,
        ).labels.last.text,
        r'c $1,500',
      );
    });

    test('a tooltip is one line: a link, or a node; no ring', () {
      final scene = _sankey([('a', 'b', 1500), ('a', 'c', 500)]);
      final sankey = scene.layout!;
      String? at(Offset position) =>
          scene.tooltipOf(scene.focusAt(position)!)!.text;
      expect(at(sankey.nodes[0].rect.center), 'a: 2,000');
      expect(at(sankey.nodes[2].rect.center), 'c: 500');
      final link = sankey.links[1];
      final middle = Offset(57, (link.y0 + link.y1) / 2);
      expect(at(middle), 'a → c: 500');
      final focus = scene.focusAt(middle)!;
      expect(paintCalls(scene, focus: focus), paintCalls(scene));
    });

    test('the keys stop at every link, node and label', () {
      final scene = _sankey([('a', 'b', 3), ('a', 'c', 1)]);
      expect(keyboardFoci(scene), hasLength(2 + 3 + 3));
    });

    test('links to themselves go, those of one pair add up, and one that '
        'would close a circle goes', () {
      final graph = SankeyGraph.of([
        for (final (s, t, v) in const [
          ('a', 'a', 9),
          ('a', 'b', 1),
          ('b', 'c', 2),
          ('a', 'b', 4),
          ('c', 'a', 8),
          ('b', 'a', 8),
          ('d', 'c', 0),
          ('a', 'c', 3),
        ])
          {'source': s, 'target': t, 'value': v},
      ]);
      expect(
        [for (final l in graph.links) (l.source, l.target, l.value)],
        [('a', 'b', 5.0), ('b', 'c', 2.0), ('a', 'c', 3.0)],
      );
      expect(graph.nodes, ['a', 'b', 'c']);
    });

    testWidgets('280px; a plain tooltip shows its text alone', (tester) async {
      await _pump(tester, {
        'component': 'SankeyChart',
        'format': 'currency',
        'links': [
          {'source': 'a', 'target': 'b', 'value': 1200},
        ],
      });
      expect(tester.getSize(find.byType(ChartPlot)).height, 280);
      final scene = _scene<SankeyScene>(tester);
      await _hover(tester, scene.layout!.nodes[0].rect.center);
      expect(
        find.descendant(
          of: find.byType(PlaygroundChartTooltip),
          matching: find.text(r'a: $1,200'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(PlaygroundChartTooltip),
                matching: find.byType(Text),
              ),
            )
            .length,
        1,
      );
    });
  });
}

GaugeScene _gauge(
  double fraction, {
  A2uiKitTheme? theme,
  Size size = const Size(240, 240),
}) => GaugeScene(
  size: size,
  style: _style(theme: theme),
  fraction: fraction,
);

void _gaugeTests() {
  group('Gauge', () {
    // 240 by 240 less 2px: a circle of 118 round (120, 120), its ring from
    // .78 of that, 92.04.
    const center = Offset(120, 120);
    Offset at(double degrees, double radius) =>
        center +
        Offset(
          radius * math.sin(degrees * math.pi / 180),
          -radius * math.cos(degrees * math.pi / 180),
        );

    test('a track over the upper half and the value’s arc on it', () {
      final scene = _gauge(.5);
      expect(scene.layout.center, center);
      expect(scene.layout.radius, 118);
      final [track, value] = [
        for (final [path, _] in _calls(scene, #drawPath)) path! as Path,
      ];
      for (final degrees in [-80.0, -45.0, 0.0, 45.0, 80.0]) {
        expect(track.contains(at(degrees, 92.2)), isTrue, reason: '$degrees');
        expect(track.contains(at(degrees, 117.8)), isTrue, reason: '$degrees');
        expect(track.contains(at(degrees, 91.8)), isFalse, reason: '$degrees');
        expect(track.contains(at(degrees, 118.2)), isFalse, reason: '$degrees');
      }
      expect(track.contains(at(100, 105)), isFalse);
      // Half way: from the left to the top.
      expect(value.contains(at(-45, 105)), isTrue);
      expect(value.contains(at(-1, 105)), isTrue);
      expect(value.contains(at(1, 105)), isFalse);
      // Its ends are round, half the ring's 25.96px across: the corner of
      // the ring at the top is outside it.
      expect(value.contains(at(-1, 117)), isFalse);
      expect(value.contains(at(-1, 93)), isFalse);
      expect(scene.valueArc!.start, _near(-math.pi / 2));
      expect(scene.valueArc!.end, _near(0));
    });

    test('no arc for nothing or NaN, a whole one for 1', () {
      expect(_calls(_gauge(0), #drawPath), hasLength(1));
      expect(_calls(_gauge(double.nan), #drawPath), hasLength(1));
      expect(_gauge(1).valueArc!.end, _near(math.pi / 2));
      // A sliver is drawn.
      expect(_calls(_gauge(.001), #drawPath), hasLength(2));
    });

    for (final (theme, name) in [(_light, 'light'), (_dark, 'dark')]) {
      test('7% ink under the first chart colour, red from 90%, in the $name '
          'look', () {
        List<Color> colors(double fraction) => [
          for (final [_, paint] in _calls(
            _gauge(fraction, theme: theme),
            #drawPath,
          ))
            (paint! as Paint).color,
        ];
        final tokens = theme.playground;
        expect(colors(.5).first.a, _near(tokens.ink.a * .07, 1e-3));
        expect(colors(.89).last.toARGB32(), tokens.chart[0].toARGB32());
        expect(
          colors(.9).last.toARGB32(),
          tokens.toneColor(A2uiTone.negative).toARGB32(),
        );
      });
    }

    test('the range: 0 to 100, a max not above min is min and 1, a missing '
        'value is min, and the arc stays within', () {
      (double, double, double, double) range(
        double? value,
        double? min,
        double? max,
      ) {
        final r = GaugeRange.of(value, min, max);
        return (r.value, r.min, r.max, r.fraction);
      }

      expect(range(25, null, null), (25, 0, 100, .25));
      expect(range(null, 20, null), (20, 20, 100, 0));
      expect(range(5, 10, 5), (5, 10, 11, 0));
      expect(range(5, 5, 5), (5, 5, 6, 0));
      expect(range(150, 0, 100), (150, 0, 100, 1));
      expect(range(-5, 0, 100), (-5, 0, 100, 0));
      expect(range(double.nan, double.nan, double.infinity), (0, 0, 100, 0));
    });

    testWidgets('the value over the label in the ring, the ends under it, '
        'the title on top', (tester) async {
      await _pump(tester, {
        'component': 'Gauge',
        'title': 'Spend',
        'label': 'of budget',
        'format': 'currency',
        'value': 1500,
        'max': 6000,
      });
      final value = tester.getRect(find.text(r'$1,500'));
      final label = tester.getRect(find.text('of budget'));
      final low = tester.getRect(find.text(r'$0.00'));
      final high = tester.getRect(find.text(r'$6,000'));
      final title = tester.getRect(find.text('Spend'));
      final plot = tester.getRect(find.byType(ChartPlot));
      expect(plot.size, const Size(240, 240));
      // The card's 1px border and its padding.
      expect(title.left, 17);
      expect(plot.top, _near(title.bottom + 8));
      expect(value.center.dx, _near(plot.center.dx, .5));
      expect(label.top, _near(value.bottom + 6));
      expect(label.bottom, _near(plot.top + 124));
      expect(value.height, 26);
      expect(low.left, _near(plot.left));
      expect(high.right, _near(plot.right));
      expect(low.top, _near(plot.top + 124 + 4));
    });

    testWidgets('the ends are compact without a currency; no title, no label', (
      tester,
    ) async {
      await _pump(tester, {
        'component': 'Gauge',
        'title': '',
        'label': '',
        'value': 1234,
        'max': 20000,
      });
      expect(
        [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data],
        ['1,234', '0', '20K'],
      );
      // `ariaLabel={props.title ?? "Gauge"}`: an empty title is a name too.
      await _pump(tester, {'component': 'Gauge', 'value': 1});
      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Gauge'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('neither the pointer nor Tab reaches it', (tester) async {
      await _pump(tester, {'component': 'Gauge', 'value': 50});
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, isNot('chart'));
      await _hover(tester, const Offset(30, 100));
      expect(find.byType(PlaygroundChartTooltip), findsNothing);
      expect(
        _scene<GaugeScene>(tester).navigate(null, PlotNavigation.first),
        isNull,
      );
    });

    testWidgets('in a narrow box the ring shrinks and stays 120px down', (
      tester,
    ) async {
      await _pump(tester, {'component': 'Gauge', 'value': 50}, width: 200);
      final scene = _scene<GaugeScene>(tester);
      expect(scene.size.height, 240);
      expect(scene.size.width, lessThan(200));
      expect(scene.layout.radius, _near(scene.size.width / 2 - 2));
      expect(scene.layout.center.dy, 120);
    });
  });
}

void _sharedTests() {
  /// How many rows each sample's hidden table has, and what one says.
  const tables = <String, (int, String)>{
    'heatmap': (56, 'x: 00, y: Mon, value: 57'),
    'radar_chart': (6, 'axis: Reasoning, Model A: 92, Model B: 81'),
    'candlestick_chart': (30, r'date: Sep 1, open: $182.40, '),
    'treemap': (13, r'name: VMs, group: Compute, value: $48,200'),
    'sankey_chart': (7, 'source: Organic, target: Visited pricing, value: 21K'),
    'gauge': (1, 'value: 72%, min: 0, max: 100'),
  };
  group("the playground's samples", () {
    for (final name in _samples) {
      final props = chartSamples[name]!.single;
      testWidgets('$name: an image named by its title, then a table', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, props);
        expect(find.bySemanticsLabel(props['title']! as String), findsWidgets);
        final (count, row) = tables[name]!;
        final table = tester.widget<ChartTableSemantics>(
          find.byType(ChartTableSemantics),
        );
        expect(table.rows, hasLength(count));
        expect(
          find.bySemanticsLabel(RegExp('^${RegExp.escape(row)}')),
          findsOneWidget,
        );
        handle.dispose();
      });

      testWidgets('$name fits 320px at text scale 2, a tooltip too', (
        tester,
      ) async {
        await _pump(tester, props, width: 320, textScale: 2);
        expect(tester.takeException(), isNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (name != 'gauge') {
          expect(find.byType(PlaygroundChartTooltip), findsOneWidget);
        }
      });

      testWidgets('$name in the dark look and the standard one', (
        tester,
      ) async {
        await _pump(tester, props, theme: _dark);
        expect(tester.takeException(), isNull);
        final scene = _scene<TanstackScene>(tester);
        expect(scene.style.tokens, _dark.playground);
        expect(scene.marks, isNotEmpty);
        await _pump(
          tester,
          props,
          theme: A2uiKitTheme.standard(Brightness.light),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name wipes in, at once under reduced motion', (
        tester,
      ) async {
        bool clipped() => tester
            .widgetList(find.byType(ClipRect))
            .cast<ClipRect>()
            .any((c) => c.clipper != null);
        await pumpComponents(tester, theme: _light, [
          {'id': 'root', ...props},
        ]);
        await tester.pump(const Duration(milliseconds: 200));
        final wiping = clipped();
        await tester.pump(const Duration(seconds: 1));
        final done = clipped();
        await tester.pumpWidget(const SizedBox());
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await pumpComponents(tester, theme: _light, [
          {'id': 'root', ...props},
        ]);
        await tester.pump();
        expect((wiping, done, clipped()), (true, false, false));
      });
    }

    testWidgets('text grows with the text scale where it fits, the marks do '
        'not', (tester) async {
      const links = [
        {'source': 'A', 'target': 'B', 'value': 3},
      ];
      await _pump(tester, {
        'component': 'SankeyChart',
        'links': links,
      }, textScale: 2);
      final scene = _scene<SankeyScene>(tester);
      expect(scene.labels.first.fontSize, 22);
      expect(scene.layout!.nodes.first.rect.width, 10);
    });

    for (final (name, css) in [('RadarChart', 12.0), ('SankeyChart', 11.0)]) {
      testWidgets("$name's names stay in the plot and off each other as the "
          'text grows', (tester) async {
        final props = name == 'RadarChart'
            ? {
                'component': name,
                'data': [
                  for (final axis in ['Speed', 'Cost', 'Tools', 'Reach', 'Fit'])
                    {'axis': axis, 'value': 3},
                ],
              }
            : {
                'component': name,
                'links': [
                  {'source': 'Seen', 'target': 'Tried', 'value': 9},
                  {'source': 'Tried', 'target': 'Paid', 'value': 5},
                  {'source': 'Tried', 'target': 'Left', 'value': 4},
                ],
              };
        for (final scale in [1.0, 1.3, 1.6, 2.0]) {
          await _pump(tester, props, width: 560, textScale: scale);
          final scene = _scene<TanstackScene>(tester);
          final names = scene is RadarScene
              ? scene.axisLabels
              : (scene as SankeyScene).labels;
          final size = names.first.fontSize;
          expect(size, inInclusiveRange(css, css * scale), reason: '$scale');
          final boxes = names.map(scene.style.text.labelBounds).toList();
          for (final (i, box) in boxes.indexed) {
            expect(box.left, greaterThanOrEqualTo(0), reason: '$scale');
            expect(box.right, lessThanOrEqualTo(scene.size.width));
            for (final other in boxes.skip(i + 1)) {
              expect(box.overlaps(other), isFalse, reason: '$scale');
            }
          }
          if (scale == 1.3) expect(size, greaterThan(css));
        }
      });
    }
  });

  group('with nothing to draw', () {
    const components = {
      'Heatmap': 'data',
      'RadarChart': 'data',
      'CandlestickChart': 'data',
      'Treemap': 'data',
      'SankeyChart': 'links',
    };
    for (final MapEntry(key: name, value: prop) in components.entries) {
      testWidgets('$name says so, the title still there', (tester) async {
        await _pump(
          tester,
          {
            'component': name,
            'title': 'Later',
            prop: {'@path': '/rows'},
          },
          data: {'rows': const <Object?>[]},
        );
        expect(find.text('No data yet'), findsOneWidget);
        expect(find.text('Later'), findsOneWidget);
        expect(find.byType(ChartPlot), findsNothing);
      });
    }
  });
}
