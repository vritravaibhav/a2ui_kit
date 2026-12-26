// How components share a Row and a Table cell, from the CSS of their React
// renderers' roots: `w-full min-w-0` components share a Row's width, and
// inline-level ones sit on a line with a cell's text.

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/node_guard.dart';
import 'package:a2ui_kit/src/foundation/layout/bottom_baseline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';

const _wide = {
  'title': 'A long title that would take more than its half of the Row',
};
const List<Map<String, Object?>> _points = [
  {'label': 'a', 'value': 1},
  {'label': 'b', 'value': 2},
];

/// Components whose root is `width: 100%`, with the props they require.
const Map<String, Map<String, Object?>> _full = {
  'Section': {..._wide, 'children': <String>[]},
  'CodeBlock': {'code': 'const answer = 42;'},
  'Quote': {'text': 'Less is more.'},
  'ImageGallery': {'images': <Object>[]},
  'VideoEmbed': {'url': 'https://example.com/a'},
  'DataTable': {'columns': <Object>[], 'rows': <Object>[]},
  'StatGroup': {'items': <Object>[]},
  'KeyValueList': {..._wide, 'items': <Object>[]},
  'Timeline': {..._wide, 'items': <Object>[]},
  'Progress': {'value': 40},
  'RadialProgress': {'value': 40, 'label': 'Done'},
  'TagList': {
    'tags': ['one', 'two'],
  },
  'Agenda': {'days': <Object>[]},
  'ComparisonTable': {'options': <Object>[], 'rows': <Object>[]},
  'LineChart': {..._wide, 'data': <Object>[]},
  'AreaChart': {..._wide, 'data': <Object>[]},
  'BarChart': {..._wide, 'data': <Object>[]},
  'PieChart': {..._wide, 'data': _points},
  'ScatterChart': {..._wide, 'data': <Object>[]},
  'Heatmap': {..._wide, 'data': <Object>[]},
  'Sparkline': {
    'values': [1, 2, 3],
  },
  'RadarChart': {..._wide, 'data': <Object>[]},
  'CandlestickChart': {..._wide, 'data': <Object>[]},
  'Treemap': {..._wide, 'data': <Object>[]},
  'SankeyChart': {..._wide, 'links': <Object>[]},
  'Gauge': {'value': 40},
  'MapView': {'markers': <Object>[]},
  'RouteMap': {'from': 'Paris', 'to': 'Rome', 'coordinates': <Object>[]},
  'LocationCard': {'name': 'Cafe', 'lat': 1, 'lon': 1},
  'PlaceList': {'places': <Object>[]},
  'Combobox': {'options': <Object>[]},
  'Switch': {'label': 'Alerts'},
  'DatePicker': <String, Object?>{},
  'ButtonGroup': {
    'options': [
      {'value': 'a', 'label': 'A'},
    ],
  },
  'ChipSelect': {
    'options': [
      {'value': 'a', 'label': 'A'},
    ],
  },
  'Callout': {'text': 'Mind the gap.'},
  'EmptyState': {'title': 'Nothing here'},
  'Alert': {'title': 'Saved'},
  'WeatherCard': {'location': 'Paris', 'temp': 21, 'condition': 'sunny'},
  'ProfileCard': {'name': 'Ada Lovelace'},
  'ReceiptCard': {'merchant': 'Cafe', 'items': <Object>[]},
  'EventCard': {'title': 'Launch', 'date': '2026-03-02'},
  'StockTicker': {'symbol': 'ACME', 'price': 12},
  'RecipeCard': {
    'title': 'Toast',
    'ingredients': <Object>[],
    'steps': <Object>[],
  },
  'Skeleton': <String, Object?>{},
  'Chart': {'data': _points},
  'LinkCard': {'title': 'Docs', 'href': 'https://example.com'},
  'EntityCard': {'title': 'Ada'},
};

void main() {
  group('in a Row, half of it each', () {
    for (final MapEntry(key: component, value: props) in _full.entries) {
      testWidgets(component, (tester) async {
        await pumpComponents(
          tester,
          theme: A2uiKitTheme.playground(Brightness.light),
          width: 792,
          catalog: a2uiKitCatalog(
            options: const A2uiKitOptions(mapTiles: A2uiMapTiles.offlineTiles),
          ),
          [
            {
              'id': 'root',
              'component': 'Row',
              'gap': 2,
              'children': ['a', 'b'],
            },
            {'id': 'a', 'component': component, ...props},
            {'id': 'b', 'component': 'TextField', 'label': 'Right'},
          ],
        );
        // (792 - 8) / 2 wide, and 8px between.
        expect(tester.getTopLeft(find.text('Right')).dx, 400);
      });
    }
  });

  testWidgets('EmptyState fills a page that centres its surface', (
    tester,
  ) async {
    final surfaces = TestSurfaces()
      ..create([
        {'id': 'root', 'component': 'EmptyState', 'title': 'None'},
      ]);
    addTearDown(surfaces.dispose);
    await tester.pumpWidget(
      surfaceApp(
        surfaces.surface,
        width: 600,
        theme: A2uiKitTheme.playground(Brightness.light),
        view: Center(child: A2uiSurface(surface: surfaces.surface)),
      ),
    );
    expect(tester.getSize(find.byType(NodeGuard)).width, 600);
  });

  testWidgets('an Avatar in a Row shrinks below its name', (tester) async {
    await pumpComponents(
      tester,
      theme: A2uiKitTheme.playground(Brightness.light),
      width: 300,
      [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['a', 'b'],
        },
        {
          'id': 'a',
          'component': 'Avatar',
          'name': 'A name much longer than the room there is for it in a Row',
        },
        {'id': 'b', 'component': 'Badge', 'label': 'Host'},
      ],
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Host')).right, lessThanOrEqualTo(300));
  });

  group('in a Table cell, on the line of its text', () {
    for (final (name, component, shown)
        in <(String, Map<String, Object?>, Finder Function())>[
          (
            'Kbd',
            {
              'component': 'Kbd',
              'keys': ['K'],
            },
            () => find.text('K', findRichText: true),
          ),
          (
            'CheckBox',
            {'component': 'CheckBox', 'label': 'Done', 'value': true},
            () => find.text('Done', findRichText: true),
          ),
          (
            'Radio',
            {'component': 'Radio', 'label': 'One', 'value': 'one'},
            () => find.text('One', findRichText: true),
          ),
          (
            'PulseIndicator',
            {'component': 'PulseIndicator', 'label': 'Live'},
            () => find.byType(BottomBaseline),
          ),
          (
            'an inline Row',
            {
              'component': 'Row',
              'inline': true,
              'children': ['t'],
            },
            () => find.text('Within', findRichText: true),
          ),
        ]) {
      testWidgets(name, (tester) async {
        await pumpComponents(
          tester,
          theme: A2uiKitTheme.playground(Brightness.light),
          [
            {
              'id': 'root',
              'component': 'Table',
              'children': ['r'],
            },
            {
              'id': 'r',
              'component': 'TableRow',
              'children': ['c'],
            },
            {
              'id': 'c',
              'component': 'TableCell',
              'text': 'Press',
              'children': ['x'],
            },
            {'id': 'x', ...component},
            {'id': 't', 'component': 'Text', 'text': 'Within', 'inline': true},
          ],
        );
        expect(tester.takeException(), isNull);
        final line = tester.getRect(
          find.textContaining('Press', findRichText: true),
        );
        final inline = tester.getRect(shown());
        expect(inline.center.dy, inInclusiveRange(line.top, line.bottom));
        expect(inline.left, greaterThan(line.left + 20));
      });
    }
  });
}
