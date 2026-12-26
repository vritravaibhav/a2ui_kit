// The playground's CandlestickChart, after `CandlestickChart` in the
// playground's `charts.tsx` (MIT, (c) Atai Barkai), which draws it with
// TanStack Charts 1.1.0 (MIT, (c) Tanner Linsley): `dist/link.js` and
// `dist/rect.js`, over `cartesian.dart`. See NOTICE.md.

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
import 'package:a2ui_kit/src/foundation/chart/tanstack_scale.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/functions/calc.dart';
import 'package:a2ui_kit/src/theme/playground_tokens.dart';
import 'package:flutter/widgets.dart';

/// The playground `CandlestickChart`: open, high, low and close per date.
///
/// - Rows need a text `date` and finite `open`, `high`, `low` and `close`;
///   others are left out. The high and low widen to take in the open and
///   the close. Dates come in the order they first appear, on a band scale
///   (padding .36), their labels cut at 8 characters; prices on a nice
///   linear scale asked for 5 ticks, over a dashed grid.
/// - A candle is green when it closes at or above its open, else red: a
///   1.25px wick from low to high, then a body from open to close with
///   1.5px corners, never shorter than 0.6% of the chart's price range.
/// - Beside the title: the last close, and the change from the first open
///   to it in percent.
/// - 240px tall unless `height` says otherwise.
/// - The pointer anywhere on the chart focuses the nearest candle (the one
///   whose body it is on first): a tooltip with the four prices and the
///   change over the candle, no ring. The arrow keys step through the
///   candles by date, twice over each: TanStack's wick and body are a point
///   each.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart`'s candles have no
/// least body and no band scale of dates, and its axes and tooltip would
/// differ from the other charts'.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not
/// drawn; the playground's CSS wipe-in is (700ms, none under reduced
/// motion). Labels are measured by their advance width and the font's
/// ascent and descent, as Flutter has no ink bounds (TanStack measures the
/// canvas' painted bounds), and SVG's middle baseline (the y labels) is
/// half an x-height above the alphabetic one, half an em standing in for
/// the x-height: margins and label thinning can differ by a pixel or two. A
/// pinned tooltip ignores the pointer (TanStack's takes it, so its text can
/// be selected). Chart text in goldens: painted text: alchemist's CI
/// goldens draw it as black blocks. Chart accessibility: every chart is an
/// image named by its title, followed by hidden rows that read each cell
/// after its column.
Widget buildCandlestickChart(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = CandlestickChartProps(props);
  final candles = pickRows(view.data, (row) {
    final date = rowField(row, 'date');
    if (date is! String) return null;
    double? price(String key) => switch (rowField(row, key)) {
      final num n when n.isFinite => n.toDouble(),
      _ => null,
    };
    final open = price('open');
    final high = price('high');
    final low = price('low');
    final close = price('close');
    if (open == null || high == null || low == null || close == null) {
      return null;
    }
    // charts.tsx:1203-1204
    return Candle(
      date: date,
      open: open,
      high: math.max(high, math.max(open, close)),
      low: math.min(low, math.min(open, close)),
      close: close,
    );
  });
  final format = view.format;
  final unit = view.unit;
  String price(double value) => fmtValue(value, format, unit);
  return PlaygroundChartFrame(
    title: view.title,
    subtitle: view.subtitle,
    empty: candles.isEmpty,
    aside: candles.isEmpty
        ? null
        : _LastPrice(
            close: price(candles.last.close),
            change: _percentChange(candles.first.open, candles.last.close),
          ),
    child: guardChart(
      () => PlaygroundPlot(
        height: view.height ?? 240,
        // `rows` is `useMemo`'d on `props.data` (charts.tsx:1192-1211).
        rowsKey: view.data,
        label: view.title ?? 'Candlestick chart',
        columns: const ['date', 'open', 'high', 'low', 'close'],
        rows: [
          for (final c in candles)
            [
              c.date,
              price(c.open),
              price(c.high),
              price(c.low),
              price(c.close),
            ],
        ],
        scene: (size, style) => CandlestickScene(
          size: size,
          style: style,
          candles: candles,
          format: format,
          unit: unit,
        ),
      ),
    ),
  );
}

/// The change from [from] to [to] in percent, 0 from 0.
// charts.tsx:1270, 1297-1298
double _percentChange(double from, double to) =>
    from == 0 ? 0 : (to - from) / from * 100;

/// A change in percent as the chart writes it: a plus sign unless it is
/// below 0, two decimals.
// charts.tsx:1285, 1314-1315
String _changeText(double change) =>
    '${change >= 0 ? '+' : ''}${jsToFixed(change, 2)}%';

/// The last close and the change over the period, beside the title.
// charts.tsx:1304-1319
class _LastPrice extends StatelessWidget {
  const _LastPrice({required this.close, required this.change});

  final String close;
  final double change;

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          close,
          textAlign: TextAlign.right,
          style: playgroundText(
            15,
            weight: FontWeight.w600,
            trackingEm: -.025,
            color: tokens.foreground,
            tabular: true,
          ),
        ),
        Text(
          '${_changeText(change)} over period',
          textAlign: TextAlign.right,
          style: playgroundText(
            11,
            weight: FontWeight.w500,
            color: candleColor(tokens, up: change >= 0),
            tabular: true,
          ),
        ),
      ],
    );
  }
}

/// The colour of a rise ([up]) or a fall (`POSITIVE`, `NEGATIVE`).
Color candleColor(A2uiPlaygroundTokens tokens, {required bool up}) =>
    tokens.toneColor(up ? A2uiTone.positive : A2uiTone.negative);

/// One row of a CandlestickChart.
@immutable
class Candle {
  /// A candle.
  const Candle({
    required this.date,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  /// The date, as text.
  final String date;

  /// The first price.
  final double open;

  /// The highest price.
  final double high;

  /// The lowest price.
  final double low;

  /// The last price.
  final double close;

  /// Whether it closed at or above its open (`dir` "Up").
  bool get up => close >= open;
}

/// The scene of a CandlestickChart: a wick and a body per candle on a band
/// scale of dates and a nice linear scale of prices.
class CandlestickScene extends CartesianScene {
  /// The scene of [candles] at [size].
  CandlestickScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.candles,
    required this.format,
    required this.unit,
  }) : super(size, style) {
    _build();
  }

  /// The data.
  final List<Candle> candles;

  /// The price format.
  final A2uiValueFormat? format;

  /// The price unit.
  final String? unit;

  final List<({Offset low, Offset high})> _wicks = [];

  /// The bodies by candle; null where TanStack has none.
  final List<Rect?> _bodies = [];

  /// The wicks, for tests.
  List<({Offset low, Offset high})> get wicks => List.unmodifiable(_wicks);

  /// The bodies, by candle, for tests.
  List<Rect?> get bodies => List.unmodifiable(_bodies);

  // charts.tsx:1263-1264
  @override
  TanstackFocus get focusStrategy => TanstackFocus.nearestX;

  @override
  double get maxFocusDistance => double.infinity;

  static const double _radius = 1.5;

  /// The end of each body away from its open: the close, or the least
  /// body's end.
  // charts.tsx:1216-1218, 1233-1236
  static List<double> _bodyEnds(List<Candle> candles) {
    var high = double.negativeInfinity;
    var low = double.infinity;
    for (final c in candles) {
      high = math.max(high, c.high);
      low = math.min(low, c.low);
    }
    final range = high - low;
    final least = (range == 0 ? 1 : range) * .006;
    return [
      for (final c in candles)
        if ((c.close - c.open).abs() < least)
          c.open + (c.up ? least : -least)
        else
          c.close,
    ];
  }

  void _build() {
    final dates = [
      ...{for (final c in candles) c.date},
    ];
    final indexOf = {for (final (i, date) in dates.indexed) date: i};
    final ends = _bodyEnds(candles);
    // @tanstack/charts 1.1.0 dist/link.js:31-34 and dist/rect.js:72-75: the
    // lows and highs, the opens and the bodies' ends; a value that is not
    // finite is no chart value.
    final prices = tanstackLinearScale([
      for (final c in candles) c.low,
      for (final c in candles) c.high,
      for (final c in candles) c.open,
      for (final end in ends)
        if (end.isFinite) end,
    ], niceCount: kValueTickCount);
    final band = BandScale.padded(dates, .36);
    final tick = playgroundTickFormatter(format, unit);
    lay(
      TanstackAxisGuide(
        categorical: true,
        ticks: (chart) => [
          for (final (i, date) in dates.indexed)
            TanstackTick(
              date,
              band.center(i, chart.left, chart.right),
              shortLabel(date, 8),
            ),
        ],
      ),
      TanstackAxisGuide(
        ticks: (chart) => [
          for (final t in prices.ticks(kValueTickCount))
            TanstackTick(t, prices.map(t, chart.bottom, chart.top), tick(t)),
        ],
      ),
    );
    final chart = plot;
    final width = band.bandwidth(chart.left, chart.right);
    double y(double price) => prices.map(price, chart.bottom, chart.top);
    double x(Candle c) =>
        band.center(indexOf[c.date]!, chart.left, chart.right);
    // dist/link.js:43-127: the wicks and their points, half way up, keyed
    // by their rows (:23, no candidate).
    for (final (i, c) in candles.indexed) {
      final low = Offset(x(c), y(c.low));
      final high = Offset(x(c), y(c.high));
      _wicks.add((low: low, high: high));
      points.add(
        TanstackPoint(
          key: tanstackPointKey('link-0', null, i),
          markId: 'link-0',
          group: null,
          datum: i,
          x: low.dx,
          y: (low.dy + high.dy) / 2,
          xValue: c.date,
          yValue: c.high,
          color: candleColor(style.tokens, up: c.up),
        ),
      );
    }
    // dist/rect.js:56-63: the ends of each body name it when they are
    // unique.
    final keys = tanstackInferredKeys(
      [for (final _ in candles) null],
      [
        tanstackCompositeKeys([
          [for (final c in candles) c.date],
          [for (final c in candles) c.date],
          [for (final c in candles) c.open],
          ends,
        ]),
      ],
    );
    for (final (i, c) in candles.indexed) {
      // dist/rect.js:91-92: a body with an end that is not finite (a price
      // range that overflows a double) is left out, point and all.
      if (!ends[i].isFinite) {
        _bodies.add(null);
        continue;
      }
      // dist/rect.js:93-109 (`inset: 0`)
      final from = y(c.open);
      final to = y(ends[i]);
      final rect = Rect.fromLTWH(
        x(c) - width / 2,
        math.min(from, to),
        width,
        (to - from).abs(),
      );
      _bodies.add(rect);
      final point = TanstackPoint(
        key: tanstackPointKey('rect-1', null, keys[i]),
        markId: 'rect-1',
        group: null,
        datum: i,
        x: x(c),
        y: rect.top + rect.height / 2,
        xValue: c.date,
        yValue: ends[i],
        color: candleColor(style.tokens, up: c.up),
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
  }

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    paintGrid(canvas, leftTicks);
    for (final (i, wick) in _wicks.indexed) {
      // A price at the end of a range that overflows a double maps to NaN:
      // the wick is not drawn (RULEBOOK section 6 item 3).
      if (!wick.low.isFinite || !wick.high.isFinite) continue;
      final color = candleColor(style.tokens, up: candles[i].up);
      canvas.drawLine(
        wick.low,
        wick.high,
        Paint()
          ..strokeWidth = 1.25
          // dist/link.js:82
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
      marks.add(
        SceneMark(
          'wick',
          Rect.fromPoints(wick.low, wick.high),
          value: candles[i].high,
          color: color,
        ),
      );
    }
    for (final (i, body) in _bodies.indexed) {
      if (body == null || !body.isFinite) continue;
      // SVG 2, 7.4: a `<rect>` with no width or no height is not drawn.
      if (body.width <= 0 || body.height <= 0) continue;
      final color = candleColor(style.tokens, up: candles[i].up);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          body,
          Radius.elliptical(
            math.min(_radius, body.width / 2),
            math.min(_radius, body.height / 2),
          ),
        ),
        Paint()..color = color,
      );
      marks.add(SceneMark('body', body, value: candles[i].close, color: color));
    }
    paintAxes(canvas);
  }

  // charts.tsx:1267-1291
  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) {
    final primary = primaryOf(focus);
    if (primary == null) return null;
    final c = candles[primary.datum];
    final color = candleColor(style.tokens, up: c.up);
    String price(double value) => fmtValue(value, format, unit);
    return ChartTooltipContent(
      title: c.date,
      rows: [
        ChartTooltipRow(label: 'Open', value: price(c.open)),
        ChartTooltipRow(label: 'High', value: price(c.high)),
        ChartTooltipRow(label: 'Low', value: price(c.low)),
        ChartTooltipRow(label: 'Close', value: price(c.close), color: color),
        ChartTooltipRow(
          label: 'Change',
          value: _changeText(_percentChange(c.open, c.close)),
          color: color,
          active: true,
        ),
      ],
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
