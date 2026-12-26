// The layout of the playground's SankeyChart: nodes in columns, the flows
// between them, spread to cross as little as they can.
//
// Ported from the published source of d3-sankey 0.12.3 (BSD 3-Clause, (c)
// 2015 Mike Bostock): `src/sankey.js` and `src/align.js` (`justify`), with
// the defaults @tanstack/charts 1.1.0 (MIT, (c) Tanner Linsley) gives it in
// `dist/network-sankey.js`. See NOTICE.md.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A flow a Sankey chart refuses: a circle of links, or a number of the
/// layout that is not finite. TanStack throws on it, and the playground's
/// `ChartBoundary` then shows "Waiting for complete data".
class SankeyLayoutError extends Error {
  /// The error saying [message].
  SankeyLayoutError(this.message);

  /// What is wrong.
  final String message;

  @override
  String toString() => 'SankeyLayoutError: $message';
}

/// A node of a [SankeyLayout].
class SankeyNode {
  SankeyNode._(this.index);

  /// Its place in the nodes given.
  final int index;

  /// The links that leave it, from the top down.
  final List<SankeyLink> sourceLinks = [];

  /// The links that reach it, from the top down.
  final List<SankeyLink> targetLinks = [];

  /// What flows through it: the larger of what reaches it and what leaves.
  double value = 0;

  /// How many links the longest way to it has.
  int depth = 0;

  /// Its column.
  int layer = 0;

  /// Its left edge.
  double x0 = 0;

  /// Its right edge.
  double x1 = 0;

  /// Its top edge.
  double y0 = 0;

  /// Its bottom edge.
  double y1 = 0;

  /// Its box; no height below 0.
  Rect get rect => Rect.fromLTRB(x0, math.min(y0, y1), x1, math.max(y0, y1));

  /// The middle of its height.
  double get y => (y0 + y1) / 2;
}

/// A link of a [SankeyLayout].
class SankeyLink {
  SankeyLink._(this.index, this.source, this.target, this.value);

  /// Its place in the links given.
  final int index;

  /// Where it leaves.
  final SankeyNode source;

  /// Where it arrives.
  final SankeyNode target;

  /// How much flows.
  final double value;

  /// Its thickness.
  double width = 0;

  /// The middle of its end at [source].
  double y0 = 0;

  /// The middle of its end at [target].
  double y1 = 0;
}

/// A Sankey layout: [nodeCount] nodes and their links, in an [extent].
///
/// Each node's column is the length of the longest way to it, a node
/// nothing leaves in the last one; the nodes and links are as tall as
/// their values, by one scale for the whole chart; six passes from the
/// right and the left move each node to where its links run straightest,
/// and push apart those that overlap.
class SankeyLayout {
  /// Lays out [links] (the indexes of the nodes each joins, and its value)
  /// in [extent], nodes [nodeWidth] wide and at least [nodePadding] apart
  /// (less where a column has no room).
  ///
  /// Throws [SankeyLayoutError] for links that run in a circle and for a
  /// layout with a number that is not finite.
  // d3-sankey 0.12.3 src/sankey.js:66-75
  SankeyLayout({
    required this.nodeCount,
    required List<({int source, int target, double value})> links,
    required this.extent,
    required this.nodeWidth,
    required this.nodePadding,
    this.iterations = 6,
  }) : nodes = [for (var i = 0; i < nodeCount; i++) SankeyNode._(i)] {
    // :126-140 (`computeNodeLinks`)
    for (final (i, l) in links.indexed) {
      final link = SankeyLink._(i, nodes[l.source], nodes[l.target], l.value);
      this.links.add(link);
      link.source.sourceLinks.add(link);
      link.target.targetLinks.add(link);
    }
    // :149-155 (`computeNodeValues`)
    for (final node in nodes) {
      node.value = math.max(_sum(node.sourceLinks), _sum(node.targetLinks));
    }
    _computeDepths();
    _computeBreadths();
    _computeLinkBreadths();
    _check();
  }

  /// How many nodes there are.
  final int nodeCount;

  /// The box the nodes keep to.
  final Rect extent;

  /// The width of a node.
  final double nodeWidth;

  /// The least gap between two nodes of a column.
  final double nodePadding;

  /// How many times the nodes are moved.
  final int iterations;

  /// The nodes, in the order given.
  final List<SankeyNode> nodes;

  /// The links, in the order given.
  final List<SankeyLink> links = [];

  /// The number of the last column.
  int get lastLayer => nodes.fold(0, (layer, n) => math.max(layer, n.layer));

  /// The gap between the nodes of a column (`py`).
  late double _gap;

  static double _sum(List<SankeyLink> links) =>
      links.fold(0, (sum, link) => sum + link.value);

  // :157-173 (`computeNodeDepths`)
  void _computeDepths() {
    var current = {...nodes};
    var x = 0;
    while (current.isNotEmpty) {
      final next = <SankeyNode>{};
      for (final node in current) {
        node.depth = x;
        for (final link in node.sourceLinks) {
          next.add(link.target);
        }
      }
      if (++x > nodes.length) throw SankeyLayoutError('circular link');
      current = next;
    }
  }

  // :193-209 (`computeNodeLayers`) with src/align.js:15-17 (`justify`)
  List<List<SankeyNode>> _computeLayers() {
    final count = nodes.fold(0, (depth, n) => math.max(depth, n.depth)) + 1;
    final step = (extent.width - nodeWidth) / (count - 1);
    final columns = [for (var i = 0; i < count; i++) <SankeyNode>[]];
    for (final node in nodes) {
      final layer = node.sourceLinks.isEmpty ? count - 1 : node.depth;
      node
        ..layer = layer
        ..x0 = extent.left + layer * step
        ..x1 = extent.left + layer * step + nodeWidth;
      columns[layer].add(node);
    }
    return columns;
  }

  // :233-243 (`computeNodeBreadths`)
  void _computeBreadths() {
    if (nodes.isEmpty) return;
    final columns = _computeLayers();
    final most = columns.fold(0, (n, column) => math.max(n, column.length));
    // `py = Math.min(dy, (y1 - y0) / (max(columns, c => c.length) - 1))`
    _gap = math.min(nodePadding, extent.height / (most - 1));
    _initialize(columns);
    for (var i = 0; i < iterations; i++) {
      final alpha = math.pow(.99, i).toDouble();
      final beta = math.max(1 - alpha, (i + 1) / iterations);
      _relaxRightToLeft(columns, alpha, beta);
      _relaxLeftToRight(columns, alpha, beta);
    }
  }

  // :211-231 (`initializeNodeBreadths`)
  void _initialize(List<List<SankeyNode>> columns) {
    double sum(List<SankeyNode> column) =>
        column.fold(0, (total, node) => total + node.value);
    final scale = columns
        .map(
          (column) =>
              (extent.height - (column.length - 1) * _gap) / sum(column),
        )
        .reduce(math.min);
    for (final column in columns) {
      var y = extent.top;
      for (final node in column) {
        node
          ..y0 = y
          ..y1 = y + node.value * scale;
        y = node.y1 + _gap;
        for (final link in node.sourceLinks) {
          link.width = link.value * scale;
        }
      }
      y = (extent.bottom - y + _gap) / (column.length + 1);
      for (final (i, node) in column.indexed) {
        node
          ..y0 += y * (i + 1)
          ..y1 += y * (i + 1);
      }
      // :331-338 (`reorderLinks`)
      for (final node in column) {
        mergeSort(node.sourceLinks, compare: _byTarget);
        mergeSort(node.targetLinks, compare: _bySource);
      }
    }
  }

  // :246-266 (`relaxLeftToRight`): each node by what reaches it
  void _relaxLeftToRight(
    List<List<SankeyNode>> columns,
    double alpha,
    double beta,
  ) {
    for (var i = 1; i < columns.length; i++) {
      final column = columns[i];
      for (final target in column) {
        var y = 0.0;
        var w = 0.0;
        for (final link in target.targetLinks) {
          final v = link.value * (target.layer - link.source.layer);
          y += _targetTop(link.source, target) * v;
          w += v;
        }
        if (!(w > 0)) continue;
        _move(target, (y / w - target.y0) * alpha);
      }
      mergeSort(column, compare: _byBreadth);
      _resolveCollisions(column, beta);
    }
  }

  // :269-289 (`relaxRightToLeft`): each node by what leaves it
  void _relaxRightToLeft(
    List<List<SankeyNode>> columns,
    double alpha,
    double beta,
  ) {
    for (var i = columns.length - 2; i >= 0; i--) {
      final column = columns[i];
      for (final source in column) {
        var y = 0.0;
        var w = 0.0;
        for (final link in source.sourceLinks) {
          final v = link.value * (link.target.layer - source.layer);
          y += _sourceTop(source, link.target) * v;
          w += v;
        }
        if (!(w > 0)) continue;
        _move(source, (y / w - source.y0) * alpha);
      }
      mergeSort(column, compare: _byBreadth);
      _resolveCollisions(column, beta);
    }
  }

  // :258-261, 281-284 and 320-329 (`reorderNodeLinks`)
  void _move(SankeyNode node, double dy) {
    node
      ..y0 += dy
      ..y1 += dy;
    for (final link in node.targetLinks) {
      mergeSort(link.source.sourceLinks, compare: _byTarget);
    }
    for (final link in node.sourceLinks) {
      mergeSort(link.target.targetLinks, compare: _bySource);
    }
  }

  // :291-298 (`resolveCollisions`)
  void _resolveCollisions(List<SankeyNode> column, double alpha) {
    final i = column.length >> 1;
    final subject = column[i];
    _pushUp(column, subject.y0 - _gap, i - 1, alpha);
    _pushDown(column, subject.y1 + _gap, i + 1, alpha);
    _pushUp(column, extent.bottom, column.length - 1, alpha);
    _pushDown(column, extent.top, 0, alpha);
  }

  // :301-308 (`resolveCollisionsTopToBottom`)
  void _pushDown(List<SankeyNode> column, double from, int first, double a) {
    var y = from;
    for (var i = first; i < column.length; i++) {
      final node = column[i];
      final dy = (y - node.y0) * a;
      if (dy > 1e-6) {
        node
          ..y0 += dy
          ..y1 += dy;
      }
      y = node.y1 + _gap;
    }
  }

  // :311-318 (`resolveCollisionsBottomToTop`)
  void _pushUp(List<SankeyNode> column, double from, int first, double a) {
    var y = from;
    for (var i = first; i >= 0; i--) {
      final node = column[i];
      final dy = (node.y1 - y) * a;
      if (dy > 1e-6) {
        node
          ..y0 -= dy
          ..y1 -= dy;
      }
      y = node.y0 - _gap;
    }
  }

  // :341-352 (`targetTop`): the target's top that would make the link from
  // [source] run straight
  double _targetTop(SankeyNode source, SankeyNode target) {
    var y = source.y0 - (source.sourceLinks.length - 1) * _gap / 2;
    for (final link in source.sourceLinks) {
      if (identical(link.target, target)) break;
      y += link.width + _gap;
    }
    for (final link in target.targetLinks) {
      if (identical(link.source, source)) break;
      y -= link.width;
    }
    return y;
  }

  // :355-366 (`sourceTop`): the source's top that would make the link to
  // [target] run straight
  double _sourceTop(SankeyNode source, SankeyNode target) {
    var y = target.y0 - (target.targetLinks.length - 1) * _gap / 2;
    for (final link in target.targetLinks) {
      if (identical(link.source, source)) break;
      y += link.width + _gap;
    }
    for (final link in source.sourceLinks) {
      if (identical(link.target, target)) break;
      y -= link.width;
    }
    return y;
  }

  // :39-52 (`computeLinkBreadths`)
  void _computeLinkBreadths() {
    for (final node in nodes) {
      var y0 = node.y0;
      var y1 = y0;
      for (final link in node.sourceLinks) {
        link.y0 = y0 + link.width / 2;
        y0 += link.width;
      }
      for (final link in node.targetLinks) {
        link.y1 = y1 + link.width / 2;
        y1 += link.width;
      }
    }
  }

  // @tanstack/charts 1.1.0 dist/network-sankey.js:148-197, 316-323
  // (`resolvedFinite`): every number a mark reads is finite, or it throws.
  void _check() {
    for (final node in nodes) {
      if (!node.value.isFinite || !node.rect.isFinite) {
        throw SankeyLayoutError('non-finite node ${node.index}');
      }
    }
    for (final link in links) {
      if (!link.width.isFinite || !link.y0.isFinite || !link.y1.isFinite) {
        throw SankeyLayoutError('non-finite link ${link.index}');
      }
    }
  }

  // :5-15: JavaScript's `a.y0 - b.y0 || a.index - b.index`
  static int _byBreadth(SankeyNode a, SankeyNode b) =>
      a.y0 == b.y0 ? 0 : a.y0.compareTo(b.y0);

  static int _byTarget(SankeyLink a, SankeyLink b) {
    final order = _byBreadth(a.target, b.target);
    return order != 0 ? order : a.index - b.index;
  }

  static int _bySource(SankeyLink a, SankeyLink b) {
    final order = _byBreadth(a.source, b.source);
    return order != 0 ? order : a.index - b.index;
  }
}

// PORT STATUS: confidence=high todos=0 upstream=d3-sankey@0.12.3
