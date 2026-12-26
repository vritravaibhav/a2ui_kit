// The playground's SankeyChart, after `SankeyChart` in the playground's
// `charts.tsx` (MIT, (c) Atai Barkai), which draws it with TanStack Charts
// 1.1.0 (MIT, (c) Tanner Linsley): `dist/network-sankey.js`, `dist/link.js`,
// `dist/rect.js` and `dist/text.js`, over the layout of d3-sankey 0.12.3
// (`foundation/chart/sankey_layout.dart`), with the playground's own `bumpX`
// (chart-kit.tsx:171). See NOTICE.md.

import 'dart:convert';
import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/sankey_layout.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_stack.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The playground `SankeyChart`: how a quantity flows from stage to stage.
///
/// - Links need a text `source` and a `target` that differs from it, and a
///   finite `value` above 0; two links of one pair add up, and a link that
///   would close a circle is left out. The nodes are the names the links
///   use.
/// - Nodes are 10px bars with 2.5px corners in the chart colours, in
///   columns by the longest way to them (a node nothing leaves in the last
///   one), as tall as what flows through them; links are curves in their
///   source's colour at 28%, as thick as their value (at least 1px).
/// - Beside each node: its name, cut at 22 characters, and its value
///   (11px; compact with `unit`, or a currency), left of the last column's
///   bars and right of the others'. They grow with the reader's text size as
///   long as they fit in the plot and off each other; upstream's never grow.
/// - 280px tall unless `height` says otherwise.
/// - The pointer on a node, or nearest within 48px to a node's edge, a
///   link's middle or a label's start, focuses it: a tooltip reads the node
///   or the link and its value, no ring. The arrow keys step through the
///   links, the nodes and their labels in screen order, as TanStack's do.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart` has no Sankey
/// chart.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not
/// drawn; the playground's CSS wipe-in is (700ms, none under reduced
/// motion). SVG's middle baseline (the labels) is half an x-height above
/// the alphabetic one, half an em standing in for the x-height. In a box
/// narrower than 14px the chart is blank, where TanStack throws and the
/// playground says "Waiting for complete data": Flutter knows the width
/// only once the chart is being laid out. Links whose sum overflows say
/// "Waiting for complete data", where TanStack throws outside the
/// playground's error boundary and the whole surface goes. A pinned tooltip
/// ignores the pointer (TanStack's takes it, so its text can be selected).
/// Chart text in goldens: painted text: alchemist's CI goldens draw it as
/// black blocks. Chart accessibility: every chart is an image named by its
/// title, followed by hidden rows that read each cell after its column.
Widget buildSankeyChart(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = SankeyChartProps(props);
  final graph = SankeyGraph.of(view.links);
  final format = view.format;
  final unit = view.unit;
  final height = plotHeight(view.height ?? 280);
  return PlaygroundChartFrame(
    title: view.title,
    subtitle: view.subtitle,
    empty: graph.links.isEmpty,
    child: guardChart(() {
      // What TanStack refuses whatever the width (a number that is not
      // finite, no height left between the insets) throws here, before the
      // drawing is laid out; the width moves nothing up or down.
      SankeyScene.layoutOf(graph, Size(kTanstackFallbackWidth, height));
      return PlaygroundPlot(
        height: height,
        // `graph` is `useMemo`'d on `props.links` (charts.tsx:1459-1503).
        rowsKey: view.links,
        label: view.title ?? 'Sankey chart',
        columns: const ['source', 'target', 'value'],
        rows: [
          for (final l in graph.links)
            [l.source, l.target, fmtValue(l.value, format, unit)],
        ],
        scene: (size, style) => SankeyScene(
          size: size,
          style: style,
          graph: graph,
          format: format,
          unit: unit,
        ),
      );
    }),
  );
}

/// One link of a SankeyChart: `{source, target, value}`.
@immutable
class SankeyFlow {
  /// A link.
  const SankeyFlow(this.source, this.target, this.value);

  /// The name of the node it leaves.
  final String source;

  /// The name of the node it reaches.
  final String target;

  /// How much flows.
  final double value;
}

/// The links and nodes of a SankeyChart's data.
@immutable
class SankeyGraph {
  const SankeyGraph._(this.links, this.nodes);

  /// The graph of the rows [data]: malformed rows and links from a node to
  /// itself left out, parallel links added up, then each link that would
  /// close a circle left out, in order.
  // charts.tsx:1459-1503
  factory SankeyGraph.of(Object? data) {
    final rows = pickRows(data, (row) {
      final source = rowField(row, 'source');
      final target = rowField(row, 'target');
      final value = rowField(row, 'value');
      if (source is! String || target is! String || source == target) {
        return null;
      }
      if (value is! num || !value.isFinite || value <= 0) return null;
      return SankeyFlow(source, target, value.toDouble());
    });
    final merged = <String, SankeyFlow>{};
    for (final l in rows) {
      merged.update(
        '${l.source}\u0000${l.target}',
        (was) => SankeyFlow(was.source, was.target, was.value + l.value),
        ifAbsent: () => l,
      );
    }
    final out = <String, List<String>>{};
    bool reaches(String from, String to) {
      final seen = <String>{};
      final stack = [from];
      while (stack.isNotEmpty) {
        final node = stack.removeLast();
        if (node == to) return true;
        if (seen.add(node)) stack.addAll(out[node] ?? const []);
      }
      return false;
    }

    final links = <SankeyFlow>[];
    for (final l in merged.values) {
      if (reaches(l.target, l.source)) continue;
      out.putIfAbsent(l.source, () => []).add(l.target);
      links.add(l);
    }
    return SankeyGraph._(links, [
      ...{
        for (final l in links) ...[l.source, l.target],
      },
    ]);
  }

  /// The links drawn.
  final List<SankeyFlow> links;

  /// The nodes' names, in the order the links name them.
  final List<String> nodes;
}

/// The scene of a SankeyChart: links, then nodes, then their labels.
class SankeyScene extends TanstackScene {
  /// The scene of [graph] at [size].
  SankeyScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.graph,
    required this.format,
    required this.unit,
  }) : super(size, style) {
    _build();
  }

  /// The data.
  final SankeyGraph graph;

  /// The value format.
  final A2uiValueFormat? format;

  /// The value unit.
  final String? unit;

  /// The layout, or null in a box too narrow for one.
  late final SankeyLayout? layout;

  /// The nodes' labels, for tests.
  late final List<TanstackLabel> labels;

  /// A SankeyChart has no focus strategy: the nearest point.
  @override
  TanstackFocus? get focusStrategy => null;

  static const double _nodeWidth = 10;
  static const double _radius = 2.5;

  /// The layout of [graph] in a chart of [size], or null when the box is
  /// narrower than a node and the insets.
  ///
  /// Throws [SankeyLayoutError] when the insets leave no height, or the
  /// layout has a number that is not finite.
  // charts.tsx:1522-1524; @tanstack/charts 1.1.0 dist/scene.js:566-572 (the
  // chart's box, `margin` 0), dist/network-sankey.js:57-96
  static SankeyLayout? layoutOf(SankeyGraph graph, Size size) {
    final width = math.max<double>(1, size.width);
    final height = math.max<double>(1, size.height);
    final extent = Rect.fromLTRB(2, 6, width - 2, height - 6);
    if (extent.right - extent.left < _nodeWidth) return null;
    if (extent.bottom <= extent.top) {
      throw SankeyLayoutError('inset leaves no vertical layout space');
    }
    final indexOf = {for (final (i, id) in graph.nodes.indexed) id: i};
    return SankeyLayout(
      nodeCount: graph.nodes.length,
      links: [
        for (final l in graph.links)
          (
            source: indexOf[l.source]!,
            target: indexOf[l.target]!,
            value: l.value,
          ),
      ],
      extent: extent,
      nodeWidth: _nodeWidth,
      nodePadding: math.max(10, height * .05),
    );
  }

  Color _colorOf(int node) => paletteAt(style.tokens, node);

  void _build() {
    final sankey = layout = layoutOf(graph, size);
    if (sankey == null) {
      labels = const [];
      return;
    }
    // dist/resolved-layout-child.js:17-28: the marks are named under the
    // diagram, and their numbers are pixels.
    for (final link in sankey.links) {
      final flow = graph.links[link.index];
      // dist/network-sankey.js:223-232: no two links share a pair.
      final pair = jsonEncode([
        tanstackValueKey(flow.source),
        tanstackValueKey(flow.target),
      ]);
      // dist/link.js:108-126: half way, no target.
      points.add(
        TanstackPoint(
          key: tanstackPointKey('sankey-0:link-0', null, 'link:$pair:0'),
          markId: 'sankey-0:link-0',
          group: null,
          datum: link.index,
          x: (link.source.x1 + link.target.x0) / 2,
          y: (link.y0 + link.y1) / 2,
          xValue: link.target.x0,
          yValue: link.y1,
          color: _colorOf(link.source.index),
        ),
      );
    }
    for (final node in sankey.nodes) {
      final rect = node.rect;
      // dist/rect.js:103-149; a node is another datum than any link.
      final point = TanstackPoint(
        key: tanstackPointKey('sankey-0:rect-1', null, graph.nodes[node.index]),
        markId: 'sankey-0:rect-1',
        group: null,
        datum: graph.links.length + node.index,
        x: rect.left + rect.width / 2,
        y: rect.top + rect.height / 2,
        xValue: node.index,
        yValue: node.y1,
        color: _colorOf(node.index),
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
    final last = sankey.lastLayer;
    final right = math.max<double>(1, size.width);
    List<TanstackLabel> names(double fontSize) => [
      for (final node in sankey.nodes)
        _label(
          node,
          right,
          fontSize,
          flip: node.layer == last && node.layer > 0,
        ),
    ];
    labels = names(style.text.fittedSize(11, size, names(11)));
    for (final (i, label) in labels.indexed) {
      points.add(
        TanstackPoint(
          key: tanstackPointKey('sankey-0:text-2', null, graph.nodes[i]),
          markId: 'sankey-0:text-2',
          group: null,
          datum: graph.links.length + i,
          x: label.x,
          y: label.y,
          xValue: label.x,
          yValue: label.y,
          color: label.color,
        ),
      );
    }
  }

  // charts.tsx:1553-1563
  TanstackLabel _label(
    SankeyNode node,
    double right,
    double fontSize, {
    required bool flip,
  }) {
    final currency = format == A2uiValueFormat.currency;
    final value = fmtValue(
      node.value,
      currency ? A2uiValueFormat.currency : A2uiValueFormat.compact,
      currency ? null : unit,
    );
    return TanstackLabel(
      // Two spaces upstream, which SVG text collapses into one (SVG 2,
      // 11.7, `white-space: normal`).
      text: '${shortLabel(graph.nodes[node.index], 22)} $value',
      x: flip ? math.min(node.x0, right) - 7 : node.x1 + 7,
      y: node.y,
      fontSize: fontSize,
      fontWeight: const FontWeight(550),
      color: style.tokens.charts.label,
      anchor: flip ? TanstackAnchor.end : TanstackAnchor.start,
      baseline: TanstackBaseline.middle,
    );
  }

  /// The curve of [link].
  // `bumpX`, chart-kit.tsx:171-179.
  static Path linkPath(SankeyLink link) {
    final x1 = link.source.x1;
    final x2 = link.target.x0;
    final middle = (x1 + x2) / 2;
    return Path()
      ..moveTo(x1, link.y0)
      ..cubicTo(middle, link.y0, middle, link.y1, x2, link.y1);
  }

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    final sankey = layout;
    if (sankey == null) return;
    for (final link in sankey.links) {
      final color = _colorOf(link.source.index);
      final width = math.max<double>(1, link.width);
      final stroke = color.withValues(alpha: color.a * .28);
      canvas.drawPath(
        linkPath(link),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.butt
          ..strokeJoin = StrokeJoin.round
          ..color = stroke,
      );
      marks.add(
        SceneMark(
          'link',
          Rect.fromLTRB(
            link.source.x1,
            math.min(link.y0, link.y1) - width / 2,
            link.target.x0,
            math.max(link.y0, link.y1) + width / 2,
          ),
          value: link.value,
          series: graph.links[link.index].source,
          color: stroke,
        ),
      );
    }
    for (final node in sankey.nodes) {
      final rect = node.rect;
      // SVG 2, 7.4: a `<rect>` with no height is not drawn (values whose sum
      // overflows a double leave every node none).
      if (rect.height <= 0) continue;
      final color = _colorOf(node.index);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.elliptical(_radius, math.min(_radius, rect.height / 2)),
        ),
        Paint()..color = color,
      );
      marks.add(
        SceneMark(
          'node',
          rect,
          value: node.value,
          series: graph.nodes[node.index],
          color: color,
        ),
      );
    }
    for (final label in labels) {
      style.text.paint(canvas, label);
      marks.add(
        SceneMark(
          'label',
          style.text.labelBounds(label),
          series: label.text,
          color: label.color,
        ),
      );
    }
  }

  // charts.tsx:1578-1593
  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) {
    final primary = primaryOf(focus);
    final sankey = layout;
    if (primary == null || sankey == null) return null;
    final datum = primary.datum;
    if (datum < graph.links.length) {
      final l = graph.links[datum];
      return ChartTooltipContent.plain(
        '${l.source} → ${l.target}: ${fmtValue(l.value, format, unit)}',
      );
    }
    final node = sankey.nodes[datum - graph.links.length];
    return ChartTooltipContent.plain(
      '${graph.nodes[node.index]}: ${fmtValue(node.value, format, unit)}',
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
