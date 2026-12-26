// The treemap of the playground's Treemap: a tree built from paths and laid
// out as squarified rectangles.
//
// Ported from the published source of d3-hierarchy 3.1.2 (ISC, (c)
// 2010-2021 Mike Bostock): `src/stratify.js`, `src/hierarchy/sum.js`,
// `src/hierarchy/sort.js`, `src/treemap/index.js`, `src/treemap/
// squarify.js`, `src/treemap/dice.js` and `src/treemap/slice.js`; and of
// @tanstack/charts 1.1.0 (MIT, (c) Tanner Linsley), which feeds it:
// `dist/hierarchy-flat-internal.js`. See NOTICE.md.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Data a treemap refuses: a path used twice, or a sum that is not finite.
/// TanStack throws on it outside the playground's `ChartBoundary`
/// (charts.tsx:1371), which takes the whole surface; here the Treemap says
/// "Waiting for complete data" (README, "Playground charts").
class TreemapDataError extends Error {
  /// The error saying [message].
  TreemapDataError(this.message);

  /// What is wrong.
  final String message;

  @override
  String toString() => 'TreemapDataError: $message';
}

/// A node of a treemap's tree.
class TreemapNode {
  /// The node [id] of row [datum] (null for a node no row names).
  TreemapNode(this.id, this.datum);

  /// Its path, from the root down, its names parted by slashes.
  final String id;

  /// The index of its row, or null.
  final int? datum;

  /// Its children, largest first.
  final List<TreemapNode> children = [];

  /// Its row's value and its children's.
  double value = 0;

  /// Its left edge.
  double x0 = 0;

  /// Its top edge.
  double y0 = 0;

  /// Its right edge.
  double x1 = 0;

  /// Its bottom edge.
  double y1 = 0;

  /// Its box, as [layoutTreemap] placed it.
  Rect get rect => Rect.fromLTRB(x0, y0, x1, y1);

  /// The nodes under it with no children, in order; itself when it has none.
  // d3-hierarchy 3.1.2 src/hierarchy/leaves.js:1-9
  Iterable<TreemapNode> get leaves =>
      children.isEmpty ? [this] : children.expand((child) => child.leaves);
}

/// The tree of [paths], one per row, names parted by [delimiter] (one
/// character; a backslash before it keeps it in the name): the nodes the
/// paths go through are made up where no row names them, and a made-up
/// root with one child gives way to that child. Each node's value is its
/// row's (of [values]) and its children's; children are sorted from the
/// largest down, equal ones in the order they come.
///
/// Throws [TreemapDataError] for a path used twice or a sum that is not
/// finite.
// @tanstack/charts 1.1.0 dist/hierarchy-flat-internal.js:3-67
// (`buildFlatHierarchy`), 89-107 (`aggregateFlatHierarchyValues`) and
// d3-hierarchy 3.1.2 src/stratify.js:21-98
TreemapNode treemapTree(
  List<String> paths,
  List<double> values, {
  String delimiter = '/',
}) {
  // stratify.js:36-46: each row's id, then those of the parents no row
  // names, in the order they are missed.
  final ids = [
    for (final path in paths) _normalize(_slashDelimiter(path, delimiter)),
  ];
  final known = <String>{};
  for (final id in ids) {
    if (!known.add(id)) throw TreemapDataError('duplicate hierarchy id "$id"');
  }
  final nodes = [for (final (i, id) in ids.indexed) TreemapNode(id, i)];
  final parents = [for (final id in ids) _parentOf(id)];
  known.add('');
  for (var i = 0; i < parents.length; i++) {
    final id = parents[i];
    if (!known.add(id)) continue;
    nodes.add(TreemapNode(id, null));
    parents.add(_parentOf(id));
  }
  // stratify.js:51-75
  final byId = {for (final node in nodes) node.id: node};
  TreemapNode? top;
  for (final (i, node) in nodes.indexed) {
    if (parents[i].isEmpty) {
      top = node;
    } else {
      byId[parents[i]]!.children.add(node);
    }
  }
  if (top == null) throw TreemapDataError('no root');
  // stratify.js:81-84: "only introduce roots if needed"
  var root = top;
  while (root.datum == null && root.children.length == 1) {
    root = root.children.single;
  }
  _sum(root, values);
  _sort(root);
  return root;
}

// d3-hierarchy 3.1.2 src/hierarchy/sum.js:1-9 (the children from the last
// to the first)
void _sum(TreemapNode node, List<double> values) {
  final datum = node.datum;
  var sum = datum == null ? 0.0 : values[datum];
  for (final child in node.children) {
    _sum(child, values);
  }
  for (final child in node.children.reversed) {
    sum += child.value;
  }
  if (!sum.isFinite) {
    throw TreemapDataError('aggregate value for node "${node.id}" is $sum');
  }
  node.value = sum;
}

// d3-hierarchy 3.1.2 src/hierarchy/sort.js:1-7, by charts.tsx:1375 (`(a, b)
// => b.value - a.value`)
void _sort(TreemapNode node) {
  mergeSort(node.children, compare: (a, b) => b.value.compareTo(a.value));
  node.children.forEach(_sort);
}

const int _backslash = 0x5c;
const int _slash = 0x2f;

/// [input] with its unescaped [delimiter]s turned into slashes, and its own
/// slashes escaped.
// @tanstack/charts 1.1.0 dist/hierarchy-flat-internal.js:153-200
// (`pathNormalizer`, `slashDelimiter`)
String _slashDelimiter(String input, String delimiter) {
  if (delimiter == '/') return input;
  final delimiterCode = delimiter.codeUnitAt(0);
  var text = input;
  var afterBackslash = false;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (code == _backslash) {
      if (!afterBackslash) {
        afterBackslash = true;
        continue;
      }
    } else if (code == delimiterCode) {
      if (afterBackslash) {
        text = text.substring(0, i - 1) + text.substring(i);
        i -= 1;
      } else {
        text = '${text.substring(0, i)}/${text.substring(i + 1)}';
      }
    } else if (code == _slash) {
      final escape = afterBackslash ? r'\\' : r'\';
      text = '${text.substring(0, i)}$escape${text.substring(i)}';
      i += escape.length;
    }
    afterBackslash = false;
  }
  return text;
}

// d3-hierarchy 3.1.2 src/stratify.js:118-123 (`normalize`)
String _normalize(String input) {
  var path = input;
  final i = path.length;
  if (_isSlash(path, i - 1) && !_isSlash(path, i - 2)) {
    path = path.substring(0, i - 1);
  }
  return path.startsWith('/') ? path : '/$path';
}

// d3-hierarchy 3.1.2 src/stratify.js:128-133 (`parentof`)
String _parentOf(String path) {
  var i = path.length;
  if (i < 2) return '';
  while (--i > 1) {
    if (_isSlash(path, i)) break;
  }
  return path.substring(0, i);
}

// d3-hierarchy 3.1.2 src/stratify.js:138-145 (`slash`): a slash after an
// even number of backslashes
bool _isSlash(String path, int index) {
  if (index < 0 || path.codeUnitAt(index) != _slash) return false;
  var escapes = 0;
  for (var i = index - 1; i >= 0 && path.codeUnitAt(i) == _backslash; i--) {
    escapes++;
  }
  return escapes.isEven;
}

/// The ratio squarified tiles aim for.
// d3-hierarchy 3.1.2 src/treemap/squarify.js:4 (`phi`)
final double _phi = (1 + math.sqrt(5)) / 2;

/// Places [root]'s nodes in a box [width] by [height]: each node's children
/// tile it, [paddingInner] apart and [paddingOuter] inside its edge, in
/// squarified rows. A node thinner than its padding shrinks to its middle.
// d3-hierarchy 3.1.2 src/treemap/index.js:18-51 (`treemap`, `positionNode`,
// not rounded)
void layoutTreemap(
  TreemapNode root,
  double width,
  double height, {
  double paddingInner = 0,
  double paddingOuter = 0,
}) {
  root
    ..x0 = 0
    ..y0 = 0
    ..x1 = width
    ..y1 = height;
  // `paddingStack`: half the inner padding under every parent, none round
  // the root.
  final half = paddingInner / 2;
  void position(TreemapNode node, double p) {
    var x0 = node.x0 + p;
    var y0 = node.y0 + p;
    var x1 = node.x1 - p;
    var y1 = node.y1 - p;
    if (x1 < x0) x0 = x1 = (x0 + x1) / 2;
    if (y1 < y0) y0 = y1 = (y0 + y1) / 2;
    node
      ..x0 = x0
      ..y0 = y0
      ..x1 = x1
      ..y1 = y1;
    if (node.children.isEmpty) return;
    final outer = paddingOuter - half;
    x0 += outer;
    y0 += outer;
    x1 -= outer;
    y1 -= outer;
    if (x1 < x0) x0 = x1 = (x0 + x1) / 2;
    if (y1 < y0) y0 = y1 = (y0 + y1) / 2;
    _squarify(node, x0, y0, x1, y1);
    for (final child in node.children) {
      position(child, half);
    }
  }

  position(root, 0);
}

// d3-hierarchy 3.1.2 src/treemap/squarify.js:6-53 (`squarifyRatio`)
void _squarify(
  TreemapNode parent,
  double left,
  double top,
  double x1,
  double y1,
) {
  final nodes = parent.children;
  final n = nodes.length;
  var x0 = left;
  var y0 = top;
  var value = parent.value;
  var i0 = 0;
  var i1 = 0;
  while (i0 < n) {
    final dx = x1 - x0;
    final dy = y1 - y0;
    // "Find the next non-empty node."
    double sumValue;
    do {
      sumValue = nodes[i1++].value;
    } while (sumValue == 0 && i1 < n);
    var minValue = sumValue;
    var maxValue = sumValue;
    final alpha = math.max(dy / dx, dx / dy) / (value * _phi);
    var beta = sumValue * sumValue * alpha;
    var minRatio = math.max(maxValue / beta, beta / minValue);
    // "Keep adding nodes while the aspect ratio maintains or improves."
    for (; i1 < n; i1++) {
      final nodeValue = nodes[i1].value;
      sumValue += nodeValue;
      if (nodeValue < minValue) minValue = nodeValue;
      if (nodeValue > maxValue) maxValue = nodeValue;
      beta = sumValue * sumValue * alpha;
      final newRatio = math.max(maxValue / beta, beta / minValue);
      if (newRatio > minRatio) {
        sumValue -= nodeValue;
        break;
      }
      minRatio = newRatio;
    }
    // "Position and record the row orientation."
    final row = nodes.sublist(i0, i1);
    if (dx < dy) {
      final end = value != 0 ? y0 + dy * sumValue / value : y1;
      _dice(row, sumValue, x0, y0, x1, end);
      if (value != 0) y0 = end;
    } else {
      final end = value != 0 ? x0 + dx * sumValue / value : x1;
      _slice(row, sumValue, x0, y0, end, y1);
      if (value != 0) x0 = end;
    }
    value -= sumValue;
    i0 = i1;
  }
}

// d3-hierarchy 3.1.2 src/treemap/dice.js:1-12: side by side
void _dice(
  List<TreemapNode> row,
  double value,
  double left,
  double y0,
  double x1,
  double y1,
) {
  final k = value == 0 ? 0.0 : (x1 - left) / value;
  var x = left;
  for (final node in row) {
    node
      ..y0 = y0
      ..y1 = y1
      ..x0 = x
      ..x1 = x += node.value * k;
  }
}

// d3-hierarchy 3.1.2 src/treemap/slice.js:1-12: one above the other
void _slice(
  List<TreemapNode> row,
  double value,
  double x0,
  double top,
  double x1,
  double y1,
) {
  final k = value == 0 ? 0.0 : (y1 - top) / value;
  var y = top;
  for (final node in row) {
    node
      ..x0 = x0
      ..x1 = x1
      ..y0 = y
      ..y1 = y += node.value * k;
  }
}

// PORT STATUS: confidence=high todos=0 upstream=d3-hierarchy@3.1.2
