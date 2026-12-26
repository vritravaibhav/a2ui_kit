// Tests the running review found missing (RUN-8) for the playground's
// CandlestickChart, Heatmap and Treemap: each fails on a careless edit the
// older tests let through. What is expected is charts.tsx's, cited by line.

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/paint_calls.dart';

// globals.css:161-162 and :186-187, `--a2-positive` and `--a2-negative`:
// oklch(0.52 0.13 160) and oklch(0.56 0.2 22), in the dark
// oklch(0.78 0.15 160) and oklch(0.7 0.18 18), as sRGB.
const Map<Brightness, ({Color up, Color down})> _tones = {
  Brightness.light: (up: Color(0xff007f4e), down: Color(0xffd02a3a)),
  Brightness.dark: (up: Color(0xff4ad496), down: Color(0xfffa6773)),
};

Future<void> _pump(
  WidgetTester tester,
  Map<String, Object?> props, {
  Brightness brightness = Brightness.light,
}) async {
  await pumpComponents(
    tester,
    brightness: brightness,
    theme: A2uiKitTheme.playground(brightness),
    [
      {'id': 'root', ...props},
    ],
  );
  // The wipe-in.
  await tester.pumpAndSettle();
}

/// The colour [text] is drawn in.
int _ink(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(find.text(text))
    .text
    .style!
    .color!
    .toARGB32();

void main() {
  group('CandlestickChart', () {
    /// One candle from [open] to [close].
    Map<String, Object?> candle(num open, num close) => {
      'component': 'CandlestickChart',
      'title': 'HLVR',
      'data': [
        {'date': 'a', 'open': open, 'high': 9, 'low': 1, 'close': close},
      ],
    };

    for (final MapEntry(key: brightness, value: tone) in _tones.entries) {
      testWidgets('a candle that closes where it opened is drawn as a rise '
          '(${brightness.name})', (tester) async {
        final plot = find.byType(ChartPlot);
        // charts.tsx:1206, `r.close >= r.open ? "Up" : "Down"`, and :1227,
        // :1261 for the colours.
        await _pump(tester, candle(5, 5), brightness: brightness);
        expect(
          plot,
          paints
            ..something(paintedLine(color: tone.up, strokeWidth: 1.25))
            ..something(paintedRRect(color: tone.up)),
        );
        expect(plot, isNot(paints..something(paintedLine(color: tone.down))));
        expect(plot, isNot(paints..something(paintedRRect(color: tone.down))));
      });

      testWidgets('no change over the period is written as a rise '
          '(${brightness.name})', (tester) async {
        // charts.tsx:1312, `change >= 0 ? POSITIVE : NEGATIVE`.
        await _pump(tester, candle(5, 5), brightness: brightness);
        expect(_ink(tester, '+0.00% over period'), tone.up.toARGB32());
        await _pump(tester, candle(5, 4), brightness: brightness);
        expect(_ink(tester, '-20.00% over period'), tone.down.toARGB32());
      });
    }
  });

  group('Heatmap', () {
    Map<String, Object?> cells([String? format]) => {
      'component': 'Heatmap',
      'format': ?format,
      'data': [
        {'x': 'a', 'y': 'p', 'value': 1200},
        {'x': 'b', 'y': 'p', 'value': 45600},
      ],
    };

    testWidgets('its legend writes a currency in full and any other number '
        'compact', (tester) async {
      // charts.tsx:907-911 and :920-924.
      await _pump(tester, cells('currency'));
      expect(find.text(r'$1,200'), findsOneWidget);
      expect(find.text(r'$45,600'), findsOneWidget);
      for (final format in [null, 'number']) {
        await _pump(tester, cells(format));
        expect(find.text('1.2K'), findsOneWidget, reason: '$format');
        expect(find.text('45.6K'), findsOneWidget, reason: '$format');
      }
    });
  });

  group('Treemap', () {
    testWidgets('an empty group is no group: no legend and no "Other"', (
      tester,
    ) async {
      // charts.tsx:1348-1349, `r.group ? clean(r.group) : ""`, and :1437,
      // :1442 for the legend.
      await _pump(tester, {
        'component': 'Treemap',
        'data': [
          {'name': 'A', 'value': 3, 'group': ''},
          {'name': 'B', 'value': 2},
        ],
      });
      expect(find.byType(ChartPlot), findsOneWidget);
      expect(find.byType(ChartLegend), findsNothing);
      expect(find.text('Other'), findsNothing);
    });
  });
}
