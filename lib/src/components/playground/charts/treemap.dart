// The playground's Treemap, after `Treemap` in the playground's
// `charts.tsx` (MIT, (c) Atai Barkai), which draws it with TanStack Charts
// 1.1.0 (MIT, (c) Tanner Linsley): `dist/hierarchy-treemap.js`, over the
// layout of d3-hierarchy 3.1.2 (`foundation/chart/treemap_layout.dart`).
// See NOTICE.md.

import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/cartesian.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/chart/plot.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_stack.dart';
import 'package:a2ui_kit/src/foundation/chart/treemap_layout.dart';
import 'package:a2ui_kit/src/foundation/format/chart_format.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/functions/calc.dart';
import 'package:flutter/widgets.dart';

/// The playground `Treemap`: parts of a whole as rectangles, in groups.
///
/// - Rows need a text `name` and a finite `value` above 0; `group` is
///   optional. A `|` in a name reads `/`, spaces round it go and an empty
///   one is "Other"; rows of one name in one group add up.
/// - Cells tile the chart in squarified rows, the largest first, 3px apart
///   and 1.5px from the edge, with 6px corners; with more than one group,
///   each group's together, 6px from the next group's and 3px from the
///   edge. One cell alone fills the chart. They fill at 88% in their
///   group's colour (their own without a group), and read their name
///   (11.5px semibold) where it fits 6px inside.
/// - 260px tall unless `height` says otherwise; with a group, a legend
///   names the groups.
/// - The pointer on a cell, or within 48px of its edge, focuses it: it
///   fills whole, with a 1.5px ring round it and round its name's letters,
///   and a tooltip shows its group, value and share of the total. The arrow
///   keys step through the cells in screen order.
///
/// A `CustomPaint` draws it, not `fl_chart`: `fl_chart` has no treemap.
///
/// Differences from CopilotKit: TanStack's own SVG transitions are not
/// drawn; the playground's CSS wipe-in is (700ms, none under reduced
/// motion). Labels are measured by their advance width and the font's
/// ascent and descent, as Flutter has no ink bounds (TanStack measures the
/// canvas' painted bounds): a name can show in a cell a pixel or two
/// smaller or larger. A treemap with no rows says "No data yet", and values
/// whose sum overflows say "Waiting for complete data": TanStack throws on
/// both while CopilotKit's component renders, outside its own error
/// boundary, which takes the whole surface down. A pinned tooltip ignores
/// the pointer (TanStack's takes it, so its text can be selected). Chart
/// text in goldens: painted text: alchemist's CI goldens draw it as black
/// blocks. Chart accessibility: every chart is an image named by its title,
/// followed by hidden rows that read each cell after its column.
Widget buildTreemap(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = TreemapProps(props);
  final tokens = playgroundTokens(context);
  final leaves = treemapLeaves(view.data);
  final groups = [
    ...{for (final leaf in leaves) leaf.key},
  ];
  final format = view.format;
  final unit = view.unit;
  final height = plotHeight(view.height ?? 260);
  return PlaygroundChartFrame(
    title: view.title,
    subtitle: view.subtitle,
    // charts.tsx:1437, 1442
    legend: leaves.any((leaf) => leaf.group.isNotEmpty)
        ? [
            for (final (i, group) in groups.indexed)
              LegendItem(group, paletteAt(tokens, i)),
          ]
        : const [],
    // BUG(port): `{"component": "Treemap", "data": []}`: CopilotKit means to
    // show its empty state (charts.tsx:1443), but builds the chart first,
    // and `treemap([])` throws "treemap: no root" (dist/hierarchy-flat-
    // internal.js:9-22, d3-hierarchy 3.1.2 src/stratify.js:77) in the
    // component's own render, outside ChartBoundary: the surface is gone.
    // The empty state shows here.
    empty: leaves.isEmpty,
    child: guardChart(() {
      final root = treemapTree(
        [for (final leaf in leaves) leaf.path],
        [for (final leaf in leaves) leaf.value],
        delimiter: '|',
      );
      // A layout TanStack refuses (dist/hierarchy-treemap.js:236-243) at the
      // width it draws at first, before it measures its box.
      _layOut(root, Size(kTanstackFallbackWidth, height));
      if (!root.leaves.every((node) => node.rect.isFinite)) {
        throw TreemapDataError('layout produced non-finite coordinates');
      }
      return PlaygroundPlot(
        height: height,
        // `leaves` is `useMemo`'d on `props.data` (charts.tsx:1335-1363).
        rowsKey: view.data,
        label: view.title ?? 'Treemap',
        columns: const ['name', 'group', 'value'],
        rows: [
          for (final leaf in leaves)
            [leaf.name, leaf.group, fmtValue(leaf.value, format, unit)],
        ],
        scene: (size, style) => TreemapScene(
          size: size,
          style: style,
          leaves: leaves,
          groups: groups,
          root: root,
          format: format,
          unit: unit,
        ),
      );
    }),
  );
}

/// The box a chart of [size] lays its marks out in (`margin: 0`).
// @tanstack/charts 1.1.0 dist/scene.js:566-572
Size _chartSize(Size size) =>
    Size(math.max(1, size.width), math.max(1, size.height));

// charts.tsx:1382-1383
void _layOut(TreemapNode root, Size size) {
  final chart = _chartSize(size);
  layoutTreemap(
    root,
    chart.width,
    chart.height,
    paddingInner: 3,
    paddingOuter: 1.5,
  );
}

/// One leaf of a Treemap: rows of one [name] in one [group] added up.
@immutable
class TreemapLeaf {
  /// A leaf; [group] is empty without one.
  const TreemapLeaf(this.name, this.group, this.value);

  /// The name.
  final String name;

  /// The group, or empty.
  final String group;

  /// The value.
  final double value;

  /// What its colour stands for: its group, else its name (`keyOf`).
  String get key => group.isEmpty ? name : group;

  /// Its path from the root (charts.tsx:1357).
  String get path => group.isEmpty ? 'root|$name' : 'root|g:$group|$name';
}

/// The leaves of the rows [data], in the order their names first appear.
// charts.tsx:1336-1354
List<TreemapLeaf> treemapLeaves(Object? data) {
  String clean(String text) {
    final cleaned = text.replaceAll('|', '/').trim();
    return cleaned.isEmpty ? 'Other' : cleaned;
  }

  final rows = pickRows(data, (row) {
    final name = rowField(row, 'name');
    final value = rowField(row, 'value');
    final group = rowField(row, 'group');
    if (name is! String || value is! num || !value.isFinite) return null;
    if (value <= 0) return null;
    return TreemapLeaf(
      clean(name),
      group is String && group.isNotEmpty ? clean(group) : '',
      value.toDouble(),
    );
  });
  final byPath = <String, TreemapLeaf>{};
  for (final row in rows) {
    byPath.update(
      '${row.group}|${row.name}',
      (leaf) => TreemapLeaf(leaf.name, leaf.group, leaf.value + row.value),
      ifAbsent: () => row,
    );
  }
  return [...byPath.values];
}

/// A cell of a [TreemapScene].
class _Cell {
  _Cell(this.leaf, this.rect, this.color, this.label);

  final TreemapLeaf leaf;
  final Rect rect;
  final Color color;

  /// Its name, or null where it does not fit.
  final TanstackLabel? label;
}

/// The scene of a Treemap: a cell per leaf, its name where it fits; the
/// cell in focus filled whole and ringed.
class TreemapScene extends TanstackScene {
  /// The scene of the tree [root] of [leaves] at [size].
  TreemapScene({
    required Size size,
    required PlaygroundChartStyle style,
    required this.leaves,
    required this.groups,
    required this.root,
    required this.format,
    required this.unit,
  }) : super(size, style) {
    _build();
  }

  /// The leaves.
  final List<TreemapLeaf> leaves;

  /// The groups (and ungrouped names), in the order their colours take.
  final List<String> groups;

  /// The tree of the leaves' paths.
  final TreemapNode root;

  /// The value format.
  final A2uiValueFormat? format;

  /// The value unit.
  final String? unit;

  /// The sum of the leaves.
  // charts.tsx:1364
  late final double total = leaves.fold(0, (sum, leaf) => sum + leaf.value);

  final List<_Cell> _cells = [];

  /// The cells drawn, in the tree's order, for tests: the name, the box and
  /// whether it reads its name.
  List<({String name, Rect rect, bool labelled})> get cells => [
    for (final c in _cells)
      (name: c.leaf.name, rect: c.rect, labelled: c.label != null),
  ];

  /// A Treemap has no focus strategy: the nearest cell.
  @override
  TanstackFocus? get focusStrategy => null;

  static const double _radius = 6;

  /// The room a name keeps on every side (`labelPadding`; `inset` is 0).
  static const double _labelPadding = 6;

  void _build() {
    _layOut(root, size);
    for (final node in root.leaves) {
      // Every leaf of the tree is a row's: only parents are made up.
      final leaf = leaves[node.datum!];
      final rect = node.rect;
      // A cell with no width or height (a chart thinner than its gaps) has
      // no mark and no point (@tanstack/charts 1.1.0 dist/
      // hierarchy-treemap.js:90); one that is not finite TanStack refuses
      // (:236-243).
      if (!rect.isFinite || rect.width <= 0 || rect.height <= 0) continue;
      final color = paletteAt(style.tokens, groups.indexOf(leaf.key));
      final index = _cells.length;
      _cells.add(_Cell(leaf, rect, color, _label(leaf, rect)));
      final point = TanstackPoint(
        // dist/hierarchy-treemap.js:127-141
        key: 'treemap-0:node:${tanstackValueKey(node.id)}',
        markId: 'treemap-0',
        group: leaf.key,
        datum: index,
        x: rect.center.dx,
        y: rect.center.dy,
        xValue: node.id,
        yValue: node.value,
        color: color,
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

  /// [leaf]'s name in the middle of [rect], or null where it doesn't fit.
  // @tanstack/charts 1.1.0 dist/hierarchy-treemap.js:256-286
  // (`materializeLabels`)
  TanstackLabel? _label(TreemapLeaf leaf, Rect rect) {
    final label = TanstackLabel(
      text: leaf.name,
      x: rect.center.dx,
      y: rect.center.dy,
      fontSize: style.text.size(11.5),
      fontWeight: FontWeight.w600,
      color: style.tokens.charts.treemapLabel,
      anchor: TanstackAnchor.middle,
      baseline: TanstackBaseline.middle,
    );
    final bounds = style.text.labelBounds(label);
    final room = Rect.fromLTRB(
      rect.left + _labelPadding,
      rect.top + _labelPadding,
      rect.right - _labelPadding,
      rect.bottom - _labelPadding,
    );
    return bounds.left >= room.left &&
            bounds.right <= room.right &&
            bounds.top >= room.top &&
            bounds.bottom <= room.bottom
        ? label
        : null;
  }

  @override
  void paint(Canvas canvas, PlotFocus? focus) {
    marks.clear();
    final primary = focus == null ? null : primaryOf(focus);
    final ring = style.tokens.charts.focus;
    for (final (i, cell) in _cells.indexed) {
      // charts.tsx:1393-1402: the state's style goes on every node of the
      // point, its label too (`pointOwner`, dist/hierarchy-treemap.js:176).
      final focused =
          primary != null && tanstackSameFocusedPoint(points[i], primary);
      final rect = cell.rect;
      final shape = RRect.fromRectAndRadius(
        rect,
        Radius.elliptical(
          math.min(_radius, rect.width / 2),
          math.min(_radius, rect.height / 2),
        ),
      );
      final color = cell.color;
      final fill = color.withValues(alpha: color.a * (focused ? 1 : .88));
      canvas.drawRRect(shape, Paint()..color = fill);
      marks.add(
        SceneMark(
          'cell',
          rect,
          value: cell.leaf.value,
          series: cell.leaf.key,
          color: fill,
        ),
      );
      if (focused) {
        canvas.drawRRect(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ring,
        );
        marks.add(SceneMark('ring', rect, color: ring));
      }
      final label = cell.label;
      if (label == null) continue;
      style.text.paint(
        canvas,
        label,
        stroke: focused ? ring : null,
        strokeWidth: 1.5,
      );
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

  // charts.tsx:1412-1433
  @override
  ChartTooltipContent? tooltipOf(PlotFocus focus) {
    final primary = primaryOf(focus);
    if (primary == null) return null;
    final leaf = _cells[primary.datum].leaf;
    final grouped = leaf.group.isNotEmpty;
    final share = leaf.value / (total == 0 ? 1 : total) * 100;
    return ChartTooltipContent(
      title: leaf.name,
      rows: [
        if (grouped)
          ChartTooltipRow(
            label: 'Group',
            value: leaf.group,
            color: primary.color,
          ),
        ChartTooltipRow(
          label: 'Value',
          value: fmtValue(leaf.value, format, unit),
          color: grouped ? null : primary.color,
        ),
        ChartTooltipRow(label: 'Share', value: '${jsToFixed(share, 1)}%'),
      ],
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/charts.tsx
