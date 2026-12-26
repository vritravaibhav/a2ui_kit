// The playground's Heatmap, RadarChart, CandlestickChart, Treemap,
// SankeyChart and Gauge with odd inputs (RULEBOOK section 6 item 3: values
// that are not finite, of the wrong type or missing, 1e308, nothing, zero
// totals, one item, circles) and with new data under a live focus. No
// number that is not finite may reach a Canvas call, with no focus or any
// the keys reach. Expected values are worked out from charts.tsx and the
// published source of @tanstack/charts 1.1.0, d3-hierarchy 3.1.2 and
// d3-sankey 0.12.3, cited next to each.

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
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/finite_canvas.dart';
import '../helpers/harness.dart';

final _playground = A2uiKitTheme.playground(Brightness.light);

const String _none = 'No data yet';
const String _waiting = 'Waiting for complete data';

Future<void> _settle(WidgetTester tester) async {
  // The empty state's pulse never settles.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<TestSurfaces> _pump(
  WidgetTester tester,
  Map<String, Object?> props, {
  Object? data,
}) async {
  final surfaces = await pumpComponents(
    tester,
    theme: _playground,
    data: data,
    [
      {'id': 'root', ...props},
    ],
  );
  await _settle(tester);
  return surfaces;
}

class _Node extends Fake implements KitNode {}

const Map<String, ComponentWidgetBuilder> _builders = {
  'Heatmap': buildHeatmap,
  'RadarChart': buildRadarChart,
  'CandlestickChart': buildCandlestickChart,
  'Treemap': buildTreemap,
  'SankeyChart': buildSankeyChart,
  'Gauge': buildGauge,
};

/// Builds [name] from [props] with nothing before it: a surface refuses
/// props its schema does not allow (NodeGuard), so a chart's own guards
/// (`pickRows`, `isNum`) see such rows only here.
Future<void> _direct(
  WidgetTester tester,
  String name,
  Map<String, Object?> props,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: [_playground]),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: 360,
            child: Builder(
              builder: (context) => _builders[name]!(
                context,
                _Node(),
                ComponentProps(props),
                (_) => const SizedBox(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
}

List<TanstackScene> _scenes(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
    if (paint.painter case final ChartScenePainter painter)
      if (painter.scene case final TanstackScene scene) scene,
];

T _scene<T extends TanstackScene>(WidgetTester tester) =>
    _scenes(tester).whereType<T>().single;

/// The rows of the hidden table.
List<List<String>> _table(WidgetTester tester) =>
    tester.widget<ChartTableSemantics>(find.byType(ChartTableSemantics)).rows;

/// The heading of the tooltip shown (its title, or its plain text), or null.
String? _tooltip(WidgetTester tester) {
  final shown = find.byType(PlaygroundChartTooltip).evaluate();
  if (shown.isEmpty) return null;
  final content = (shown.single.widget as PlaygroundChartTooltip).content;
  return content.title ?? content.text;
}

/// Hovers across the plot, clicks it, then the keys; the exceptions any of
/// it raised.
Future<List<String>> _interact(WidgetTester tester) async {
  final problems = <String>[];
  void take(String what) {
    if (tester.takeException() case final e?) problems.add('$what: $e');
  }

  final plot = find.byType(ChartPlot);
  if (plot.evaluate().isNotEmpty) {
    final rect = tester.getRect(plot);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    for (final f in [.02, .25, .5, .75, .98]) {
      await mouse.moveTo(
        Offset(rect.left + rect.width * f, rect.top + rect.height * f),
      );
      await tester.pump();
      take('hover $f');
    }
    await mouse.down(rect.center);
    await tester.pump();
    await mouse.up();
    await tester.pump();
    take('click');
    await mouse.moveTo(const Offset(5000, 5000));
    await mouse.removePointer();
    await tester.pump();
    take('mouse leaves');
  }
  for (final key in [
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.escape,
  ]) {
    await tester.sendKeyEvent(key);
    await tester.pump(const Duration(milliseconds: 450));
    take('key ${key.keyLabel}');
  }
  return problems;
}

/// The arguments of every call of [method] that [scene] makes.
List<List<Object?>> _calls(PlotScene scene, Symbol method) {
  final canvas = TestRecordingCanvas();
  scene.paint(canvas, null);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == method)
        call.invocation.positionalArguments,
  ];
}

/// One of the charts made of rows.
class _Chart {
  const _Chart(this.name, this.prop, this.numbers, this.texts, this.row);

  final String name;

  /// The prop its rows are in.
  final String prop;

  /// The fields that are numbers.
  final List<String> numbers;

  /// The fields that are texts.
  final List<String> texts;

  /// A good row, its first argument naming it.
  final Map<String, Object?> Function(String id, num value) row;

  Map<String, Object?> props(Object? rows) => {'component': name, prop: rows};

  Map<String, Object?> of(List<String> ids) =>
      props([for (final (i, id) in ids.indexed) row(id, i + 2)]);
}

final _charts = [
  _Chart(
    'Heatmap',
    'data',
    ['value'],
    ['x', 'y'],
    (id, v) => {'x': id, 'y': 'row', 'value': v},
  ),
  _Chart(
    'RadarChart',
    'data',
    ['value'],
    ['axis'],
    (id, v) => {'axis': id, 'value': v},
  ),
  _Chart(
    'CandlestickChart',
    'data',
    ['open', 'high', 'low', 'close'],
    ['date'],
    (id, v) => {
      'date': id,
      'open': v,
      'high': v + 3,
      'low': v - 1,
      'close': v + 1,
    },
  ),
  _Chart(
    'Treemap',
    'data',
    ['value'],
    ['name'],
    (id, v) => {'name': id, 'value': v},
  ),
  _Chart(
    'SankeyChart',
    'links',
    ['value'],
    ['source', 'target'],
    (id, v) => {'source': id, 'target': 'T', 'value': v},
  ),
];

void main() {
  _oddRowTests();
  _hugeTests();
  _edgeTests();
  _liveTests();
}

void _oddRowTests() {
  group('a row with an odd field is left out, the others drawn', () {
    for (final chart in _charts) {
      testWidgets(chart.name, (tester) async {
        const oddNumbers = <Object?>[
          double.infinity,
          double.negativeInfinity,
          double.nan,
          '',
          '5',
          null,
          true,
          [1],
          {'a': 1},
        ];
        const oddTexts = <Object?>[
          null,
          5,
          true,
          ['a'],
          double.nan,
        ];
        final good = [
          for (final (i, id) in ['A', 'B', 'C'].indexed) chart.row(id, i + 2),
        ];
        final odd = <Object?>[
          for (final key in chart.numbers) ...[
            for (final value in oddNumbers)
              {...chart.row('odd', 4), key: value},
            {...chart.row('odd', 4)}..remove(key),
          ],
          for (final key in chart.texts) ...[
            for (final value in oddTexts) {...chart.row('odd', 4), key: value},
            {...chart.row('odd', 4)}..remove(key),
          ],
          null,
          5,
          'row',
          const <Object?>[],
          const <String, Object?>{},
        ];
        await _direct(tester, chart.name, {
          chart.prop: [...odd, ...good, ...odd],
        });
        expect(tester.takeException(), isNull);
        expect(_table(tester), hasLength(3));
        expect(
          _table(tester).expand((row) => row).toSet(),
          containsAll(<String>['A', 'B', 'C']),
        );
        for (final scene in _scenes(tester)) {
          expect(nonFiniteScene(scene), isEmpty);
        }
        expect(await _interact(tester), isEmpty);
        // Only odd rows: nothing to draw.
        await _direct(tester, chart.name, {chart.prop: odd});
        expect(find.text(_none), findsOneWidget);
        // No list at all.
        for (final rows in <Object?>[
          null,
          'rows',
          5,
          const <String, Object?>{},
        ]) {
          await _direct(tester, chart.name, {chart.prop: rows});
          expect(find.text(_none), findsOneWidget, reason: '$rows');
        }
      });
    }

    testWidgets('on a surface a value that is not finite is left out, and '
        'one of another type refuses the chart, as in the other charts', (
      tester,
    ) async {
      for (final chart in _charts) {
        for (final (value, drawn) in <(Object?, bool)>[
          (double.infinity, true),
          (double.negativeInfinity, true),
          (double.nan, true),
          ('', false),
          ('5', false),
          (null, false),
        ]) {
          await _pump(
            tester,
            chart.props([
              for (final (i, id) in ['A', 'B', 'C'].indexed)
                chart.row(id, i + 2),
              {...chart.row('odd', 4), chart.numbers.last: value},
            ]),
          );
          final why = '${chart.name}: $value';
          expect(tester.takeException(), isNull, reason: why);
          if (drawn) {
            expect(_table(tester), hasLength(3), reason: why);
          } else {
            expect(find.byType(ChartPlot), findsNothing, reason: why);
          }
        }
      }
    });

    testWidgets('empty texts are texts', (tester) async {
      await _pump(tester, {
        'component': 'Heatmap',
        'data': [
          {'x': '', 'y': '', 'value': 1},
        ],
      });
      expect(_table(tester), [
        ['', '', '1'],
      ]);
      await _pump(tester, {
        'component': 'SankeyChart',
        'links': [
          {'source': '', 'target': ' ', 'value': 1},
          {'source': '', 'target': '', 'value': 1},
        ],
      });
      expect(_table(tester), [
        ['', ' ', '1'],
      ]);
      // An empty series and group are none.
      await _pump(tester, {
        'component': 'RadarChart',
        'data': [
          for (final axis in ['a', 'b', 'c'])
            {'axis': axis, 'value': 1, 'series': ''},
        ],
      });
      expect(_scene<RadarScene>(tester).names, [kSeriesFallback]);
    });
  });

  group('odd settings', () {
    for (final chart in _charts) {
      testWidgets('${chart.name}: heights of 0, less, a pixel, and not '
          'finite', (tester) async {
        for (final height in <double>[
          0,
          -20,
          1,
          13,
          double.nan,
          double.infinity,
        ]) {
          await _pump(tester, {
            ...chart.of(['A', 'B', 'C']),
            'height': height,
          });
          expect(tester.takeException(), isNull, reason: '$height');
          for (final scene in _scenes(tester)) {
            expect(nonFiniteScene(scene), isEmpty, reason: '$height');
          }
          expect(await _interact(tester), isEmpty, reason: '$height');
          // One that is not finite is 1px (dist/scene.js:1288-1290), in
          // which a Sankey has no room between its insets
          // (dist/network-sankey.js:57-96).
          final plot = find.byType(ChartPlot);
          if (chart.name == 'SankeyChart' && plotHeight(height) <= 12) {
            expect(plot, findsNothing, reason: '$height');
            expect(find.text(_waiting), findsOneWidget, reason: '$height');
          } else {
            final want = height.isFinite && height > 0
                ? height
                : height.isFinite
                ? 0
                : 1;
            expect(tester.getSize(plot).height, want, reason: '$height');
          }
        }
      });
    }

    testWidgets('a LineChart of a height that is not finite is 1px tall too', (
      tester,
    ) async {
      for (final height in [double.nan, double.infinity]) {
        await _pump(tester, {
          'component': 'LineChart',
          'height': height,
          'data': [
            for (final x in ['a', 'b']) {'x': x, 'y': 1},
          ],
        });
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(ChartPlot)).height, 1);
      }
    });

    testWidgets('a RadarChart whose max is past a double waits for one, one '
        'that is no number is none', (tester) async {
      Future<void> radar(Object? max, [num value = 3]) => _direct(
        tester,
        'RadarChart',
        {
          'max': max,
          'data': [
            for (final axis in ['a', 'b', 'c']) {'axis': axis, 'value': value},
          ],
        },
      );
      for (final max in [double.nan, 'x', null, double.negativeInfinity]) {
        await radar(max);
        expect(_scene<RadarScene>(tester).max, 3, reason: '$max');
      }
      // The smallest double: a value of 1e308 is past any place, so it has
      // no polygon, no dot and no point (dist/polar.js:856-880).
      await radar(double.minPositive, 1e308);
      final scene = _scene<RadarScene>(tester);
      expect(scene.points, isEmpty);
      expect(scene.polygons, isEmpty);
      expect(nonFiniteScene(scene), isEmpty);
      expect(await _interact(tester), isEmpty);
      // dist/scales/linear.js:82-89
      await radar(double.infinity);
      expect(find.text(_waiting), findsOneWidget);
    });
  });
}

void _hugeTests() {
  group('1e308 and Number.MAX_VALUE', () {
    const sets = <String, List<double>>{
      'huge': [1e308, -1e308, 1e308],
      'max': [double.maxFinite, -double.maxFinite, double.maxFinite],
      'mixed': [3, 1e308, -1e308, 7],
      'one side': [3, 1e308, 7],
      'max with 0': [-double.maxFinite, 0, 5],
      'tiny': [double.minPositive, double.minPositive, 1e-300],
    };
    for (final chart in _charts) {
      testWidgets('${chart.name}: nothing that is not finite reaches a '
          'Canvas call, and nothing throws', (tester) async {
        final problems = <String>[];
        for (final MapEntry(key: set, value: values) in sets.entries) {
          await _pump(
            tester,
            chart.props([
              for (final (i, v) in values.indexed)
                {
                  ...chart.row('id$i', 1),
                  for (final key in chart.numbers) key: v,
                },
            ]),
          );
          if (tester.takeException() case final e?) problems.add('$set: $e');
          final waits = find.text(_waiting).evaluate().isNotEmpty;
          final none = find.text(_none).evaluate().isNotEmpty;
          if (_scenes(tester).isEmpty && !waits && !none) {
            problems.add('$set: neither a chart nor a word');
          }
          for (final scene in _scenes(tester)) {
            for (final problem in nonFiniteScene(scene)) {
              problems.add('$set, $problem');
            }
          }
          for (final problem in await _interact(tester)) {
            problems.add('$set, $problem');
          }
          await tester.pumpWidget(const SizedBox());
        }
        expect(problems, isEmpty);
      });
    }

    testWidgets('a Heatmap whose span overflows: its far end has no shade '
        '(NaN%), so its cell is black and its swatch clear', (tester) async {
      await _pump(tester, {
        'component': 'Heatmap',
        'data': [
          // 13 columns: no values on the cells, whose hundreds of digits
          // would push the plot's margins out (dist/text.js:88-91).
          for (final (i, v) in [
            -1e308,
            for (var i = 0; i < 11; i++) 5.0,
            1e308,
          ].indexed)
            {'x': 'x$i', 'y': 'y', 'value': v},
        ],
      });
      final scene = _scene<HeatmapScene>(tester);
      // -1e308: 0 / Infinity = 0; 5: 1e308 / Infinity = 0; 1e308: Infinity /
      // Infinity = NaN (charts.tsx:809-814).
      expect(scene.shades.percent(-1e308), 4);
      expect(scene.shades.percent(5), 4);
      expect(scene.shades.percent(1e308), isNaN);
      expect(
        (_calls(scene, #drawRRect).last[1]! as Paint).color,
        const Color(0xff000000),
      );
      final focus = scene.focusAt(scene.cellRects.last.center)!;
      expect(scene.tooltipOf(focus)!.rows.single.color!.a, 0);
    });

    testWidgets('a CandlestickChart whose range overflows has no bodies: '
        'the least one is endless (charts.tsx:1216-1218)', (tester) async {
      await _pump(tester, {
        'component': 'CandlestickChart',
        'data': [
          {'date': 'a', 'open': 0, 'high': 1e308, 'low': -1e308, 'close': 1},
          {'date': 'b', 'open': 0, 'high': 1, 'low': 0, 'close': 1},
        ],
      });
      final scene = _scene<CandlestickScene>(tester);
      expect(scene.bodies, [null, null]);
      expect(scene.points, hasLength(2));
      expect(scene.points.first.markId, 'link-0');
      // The keys reach both candles all the same.
      expect(
        {for (final f in keyboardFoci(scene)) scene.tooltipOf(f)!.title},
        {'a', 'b'},
      );
    });

    testWidgets('a change past a double is written as JavaScript does', (
      tester,
    ) async {
      await _pump(tester, {
        'component': 'CandlestickChart',
        'title': 'T',
        'data': [
          {'date': 'a', 'open': 1e-300, 'high': 1, 'low': 0, 'close': 1e300},
        ],
      });
      expect(find.text('+Infinity% over period'), findsOneWidget);
    });

    testWidgets('a Treemap or SankeyChart whose sums overflow waits', (
      tester,
    ) async {
      for (final names in [
        ['a', 'b'],
        ['a', 'a'],
      ]) {
        await _pump(tester, {
          'component': 'Treemap',
          'data': [
            for (final name in names) {'name': name, 'value': 1e308},
          ],
        });
        expect(find.text(_waiting), findsOneWidget, reason: '$names');
        await _pump(tester, {
          'component': 'SankeyChart',
          'links': [
            for (final name in names)
              {'source': name, 'target': 'T', 'value': 1e308},
          ],
        });
        expect(find.text(_waiting), findsOneWidget, reason: '$names');
      }
    });

    testWidgets('a Gauge between ends past a double, and at every odd '
        'value', (tester) async {
      for (final (value, min, max) in <(Object?, Object?, Object?)>[
        (0, -1e308, 1e308),
        (1e308, -1e308, 1e308),
        (1e308, 1e308, 1e308),
        (double.maxFinite, null, null),
        (double.nan, double.nan, double.nan),
        (double.infinity, double.negativeInfinity, double.infinity),
        ('5', '', null),
        (null, null, null),
        (-0.0, 0, 0),
      ]) {
        await _direct(tester, 'Gauge', {
          'value': value,
          'min': min,
          'max': max,
          'label': 'odd',
        });
        final why = '$value in $min..$max';
        expect(tester.takeException(), isNull, reason: why);
        expect(find.text('odd'), findsOneWidget, reason: why);
        expect(
          nonFiniteScene(_scene<GaugeScene>(tester)),
          isEmpty,
          reason: why,
        );
      }
      // (1e308 - -1e308) / (1e308 - -1e308) is NaN: a track, no arc.
      expect(GaugeRange.of(1e308, -1e308, 1e308).fraction, isNaN);
      // 1e308 + 1 is 1e308: 0 / 0.
      expect(GaugeRange.of(1e308, 1e308, 1e308).fraction, isNaN);
      expect(GaugeRange.of(0, -1e308, 1e308).fraction, 0);
    });
  });
}

void _edgeTests() {
  group('few, equal and circular', () {
    testWidgets('one item each', (tester) async {
      for (final chart in _charts) {
        await _pump(tester, chart.of(['A']));
        expect(tester.takeException(), isNull);
        if (chart.name == 'RadarChart') {
          expect(find.text(_none), findsOneWidget);
          continue;
        }
        final scene = _scenes(tester).single;
        expect(scene.points, isNotEmpty, reason: chart.name);
        expect(nonFiniteScene(scene), isEmpty, reason: chart.name);
        expect(await _interact(tester), isEmpty, reason: chart.name);
      }
      // One cell fills the Treemap: the made-up root gives way to it.
      await _pump(tester, {
        'component': 'Treemap',
        'data': [
          {'name': 'A', 'value': 1, 'group': 'G'},
        ],
      });
      final scene = _scene<TreemapScene>(tester);
      expect(scene.cells.single.rect, Offset.zero & scene.size);
    });

    testWidgets('all zero, all equal, all below zero', (tester) async {
      for (final chart in _charts) {
        for (final value in [0, 5, -5]) {
          await _pump(
            tester,
            chart.props([
              for (final id in ['A', 'B', 'C'])
                {
                  ...chart.row(id, 1),
                  for (final key in chart.numbers) key: value,
                },
            ]),
          );
          final why = '${chart.name} at $value';
          expect(tester.takeException(), isNull, reason: why);
          final sums = chart.name == 'Treemap' || chart.name == 'SankeyChart';
          if (sums && value <= 0) {
            expect(find.text(_none), findsOneWidget, reason: why);
            continue;
          }
          final scene = _scenes(tester).single;
          expect(nonFiniteScene(scene), isEmpty, reason: why);
          expect(await _interact(tester), isEmpty, reason: why);
        }
      }
    });

    testWidgets('a SankeyChart of nothing but a circle keeps the links '
        'before the one that closes it', (tester) async {
      await _pump(tester, {
        'component': 'SankeyChart',
        'links': [
          for (final (s, t) in [('a', 'b'), ('b', 'c'), ('c', 'a')])
            {'source': s, 'target': t, 'value': 1},
          {'source': 'x', 'target': 'x', 'value': 1},
        ],
      });
      final scene = _scene<SankeyScene>(tester);
      expect(scene.graph.nodes, ['a', 'b', 'c']);
      expect(scene.layout!.links, hasLength(2));
      expect([for (final n in scene.layout!.nodes) n.layer], [0, 1, 2]);
    });

    testWidgets('a SankeyChart in a box too narrow for it is blank, and '
        'waits where it has no height', (tester) async {
      final chart = _charts.last;
      final surfaces = TestSurfaces()
        ..create([
          {
            'id': 'root',
            ...chart.of(['A', 'B']),
          },
        ]);
      addTearDown(surfaces.dispose);
      // 13px inside the borders and the paddings: 2px off each side leaves
      // 9, less than a node (dist/network-sankey.js:57-96); 14 leaves 10.
      for (final (width, blank) in [(47.0, true), (48.0, false)]) {
        await tester.pumpWidget(
          surfaceApp(surfaces.surface, theme: _playground, width: width),
        );
        await _settle(tester);
        tester.takeException();
        final scene = _scene<SankeyScene>(tester);
        expect(scene.layout == null, blank, reason: '${scene.size}');
        expect(nonFiniteScene(scene), isEmpty);
      }
      await tester.pumpWidget(const SizedBox());
      for (final (height, waits) in [(12, true), (13, false)]) {
        await _pump(tester, {
          ...chart.of(['A', 'B']),
          'height': height,
        });
        expect(
          find.text(_waiting),
          waits ? findsOneWidget : findsNothing,
          reason: '$height',
        );
      }
    });

    testWidgets('a repeated Heatmap pair draws over the first; a focus '
        'stays on its own row while the rows stay', (tester) async {
      await _pump(tester, {
        'component': 'Heatmap',
        'data': [
          for (final v in [1, 9]) {'x': 'a', 'y': 'b', 'value': v},
        ],
      });
      final scene = _scene<HeatmapScene>(tester);
      expect(_calls(scene, #drawRRect), hasLength(2));
      expect(scene.points[0].key, scene.points[1].key);
      // The last cell drawn is the one hit.
      final focus = scene.focusAt(scene.cellRects.first.center)!;
      expect(scene.primaryOf(focus)!.datum, 1);
      final key = scene.focusKeyOf(focus)!;
      expect(scene.focusOfKey(key, sameRows: true), focus);
    });

    testWidgets('repeated Candlestick dates share a band', (tester) async {
      await _pump(tester, _charts[2].of(['A', 'A', 'B']));
      final scene = _scene<CandlestickScene>(tester);
      expect([for (final t in scene.bottomTicks) t.label], ['A', 'B']);
      expect(scene.bodies[0]!.left, scene.bodies[1]!.left);
      expect(await _interact(tester), isEmpty);
    });

    testWidgets('hundreds of rows', (tester) async {
      for (final chart in _charts) {
        await _pump(tester, chart.of([for (var i = 0; i < 300; i++) 'n$i']));
        expect(tester.takeException(), isNull, reason: chart.name);
        for (final scene in _scenes(tester)) {
          expect(nonFiniteCalls(scene), isEmpty, reason: chart.name);
        }
      }
    });
  });
}

// @tanstack/charts 1.1.0 dist/renderer.js:159-177: on new data the
// pointer's focus is resolved again where it rests, the keyboard's and a
// pinned one are found again by their point's key.
void _liveTests() {
  /// Whether [heading] is of the row [id].
  bool names(String? heading, String id) =>
      heading != null &&
      (heading == id ||
          heading.endsWith('· $id') ||
          heading.startsWith('$id:') ||
          heading.startsWith('$id →'));

  List<Object?> rows(_Chart chart, List<String> ids) => [
    // A row keeps its values wherever it stands.
    for (final id in ids) chart.row(id, id.codeUnitAt(0) - 60),
  ];

  Future<TestSurfaces> pumpLive(
    WidgetTester tester,
    _Chart chart,
    List<String> ids,
  ) => _pump(
    tester,
    {
      'component': chart.name,
      chart.prop: {'@path': '/rows'},
    },
    data: {'rows': rows(chart, ids)},
  );

  Future<void> set(
    WidgetTester tester,
    TestSurfaces surfaces,
    _Chart chart,
    List<String> ids,
  ) async {
    surfaces.setData('/rows', rows(chart, ids));
    await _settle(tester);
  }

  /// Tab, then the arrow until the tooltip is on [id] and [where] holds.
  Future<void> keysTo(
    WidgetTester tester,
    String id, {
    bool Function(String markId)? where,
  }) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      if (names(_tooltip(tester), id)) {
        final painter =
            tester
                    .widgetList<CustomPaint>(find.byType(CustomPaint))
                    .map((paint) => paint.painter)
                    .firstWhere((painter) => painter is ChartScenePainter)!
                as ChartScenePainter;
        final point = (painter.scene as TanstackScene).primaryOf(
          painter.focus!,
        )!;
        if (where == null || where(point.markId)) return;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
    }
    fail('no $id: ${_tooltip(tester)}');
  }

  Future<(TestGesture, Offset)> hover(WidgetTester tester, String id) async {
    final scene = _scenes(tester).single;
    final focus = keyboardFoci(scene).firstWhere((f) {
      final content = scene.tooltipOf(f)!;
      if (!names(content.title ?? content.text, id)) return false;
      final hit = scene.focusAt(scene.anchorOf(f));
      if (hit == null) return false;
      final found = scene.tooltipOf(hit)!;
      return names(found.title ?? found.text, id);
    });
    final local = scene.anchorOf(focus);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getTopLeft(find.byType(ChartPlot)) + local);
    await tester.pump();
    expect(names(_tooltip(tester), id), isTrue, reason: _tooltip(tester));
    return (mouse, local);
  }

  /// What the pointer at [local] finds now.
  String? under(WidgetTester tester, Offset local) {
    final scene = _scenes(tester).single;
    final focus = scene.focusAt(local);
    if (focus == null) return null;
    final content = scene.tooltipOf(focus)!;
    return content.title ?? content.text;
  }

  for (final chart in _charts) {
    // A wick is keyed by its row's index (dist/link.js:23, no candidate):
    // its focus stays at the index. The body's is named by its values.
    bool isBody(String markId) => markId == 'rect-1';
    final body = chart.name == 'CandlestickChart' ? isBody : null;
    group('${chart.name}, new data under a focus', () {
      testWidgets('the keyboard’s stays on its row as rows shrink and as one '
          'is put first, and goes when the row goes', (tester) async {
        final surfaces = await pumpLive(tester, chart, ['A', 'B', 'C', 'D']);
        await keysTo(tester, 'B', where: body);
        await set(tester, surfaces, chart, ['B', 'C', 'D']);
        expect(names(_tooltip(tester), 'B'), isTrue, reason: _tooltip(tester));
        await set(tester, surfaces, chart, ['Z', 'A', 'B', 'C', 'D']);
        expect(names(_tooltip(tester), 'B'), isTrue, reason: _tooltip(tester));
        await set(tester, surfaces, chart, ['A', 'C', 'D']);
        expect(_tooltip(tester), isNull);
        expect(tester.takeException(), isNull);
        // The keys go on from there.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(_tooltip(tester), isNotNull);
      });

      testWidgets('a hover is resolved again where the pointer rests', (
        tester,
      ) async {
        final surfaces = await pumpLive(tester, chart, ['A', 'B', 'C', 'D']);
        final (_, local) = await hover(tester, 'C');
        for (final ids in [
          ['A', 'B', 'C'],
          ['Z', 'A', 'B', 'C'],
        ]) {
          await set(tester, surfaces, chart, ids);
          expect(_tooltip(tester), under(tester, local), reason: '$ids');
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('a pin stays on its row', (tester) async {
        final surfaces = await pumpLive(tester, chart, ['A', 'B', 'C', 'D']);
        await hover(tester, 'B').then((at) async {
          final (mouse, local) = at;
          final place = tester.getTopLeft(find.byType(ChartPlot)) + local;
          await mouse.down(place);
          await mouse.up();
          await tester.pump();
        });
        final scene = _scenes(tester).single;
        final wick =
            body != null &&
            !body(
              scene
                  .primaryOf(
                    scene.focusAt(
                      scene.anchorOf(
                        keyboardFoci(
                          scene,
                        ).firstWhere((f) => scene.tooltipOf(f)!.title == 'B'),
                      ),
                    )!,
                  )!
                  .markId,
            );
        await set(tester, surfaces, chart, ['Z', 'A', 'B', 'C', 'D']);
        expect(
          names(_tooltip(tester), wick ? 'A' : 'B'),
          isTrue,
          reason: _tooltip(tester),
        );
      });

      testWidgets('rows going altogether take the focus with them', (
        tester,
      ) async {
        final surfaces = await pumpLive(tester, chart, ['A', 'B', 'C']);
        await keysTo(tester, 'A');
        await set(tester, surfaces, chart, []);
        expect(find.text(_none), findsOneWidget);
        expect(_tooltip(tester), isNull);
        await set(tester, surfaces, chart, ['A', 'B', 'C']);
        expect(find.byType(ChartPlot), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('CandlestickChart: a focus on a wick stays at its index', (
    tester,
  ) async {
    final chart = _charts[2];
    final surfaces = await pumpLive(tester, chart, ['A', 'B', 'C']);
    await keysTo(tester, 'B', where: (markId) => markId == 'link-0');
    await set(tester, surfaces, chart, ['Z', 'A', 'B', 'C']);
    expect(_tooltip(tester), 'A');
  });

  testWidgets('a Gauge follows its value', (tester) async {
    final surfaces = await _pump(
      tester,
      {
        'component': 'Gauge',
        'value': {'@path': '/v'},
      },
      data: {'v': 10},
    );
    expect(_scene<GaugeScene>(tester).fraction, .1);
    surfaces.setData('/v', 95);
    await _settle(tester);
    expect(_scene<GaugeScene>(tester).fraction, .95);
    expect(find.text('95'), findsOneWidget);
  });
}
