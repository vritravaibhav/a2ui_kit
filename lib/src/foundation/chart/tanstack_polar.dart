// TanStack Charts' polar layout: the circle of a polar mark, its point
// scale of angles, and the focus of `focusGroupAngle`. The polar parts of
// the playground's RadarChart and Gauge.
//
// Ported from the published source of @tanstack/charts 1.1.0 (MIT, (c)
// Tanner Linsley): `dist/polar.js` (`resolvePolarLayout`,
// `resolvePolarScale`, `outsideRadialAnchor`) and
// `dist/polar-focus-internal.js`; `pointRadial` is d3-shape 3.2.0's (ISC,
// (c) Mike Bostock). See NOTICE.md.

import 'dart:math' as math;

import 'package:a2ui_kit/src/foundation/chart/scale.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_interaction.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_stack.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The circle of a TanStack `polar` mark in a plot box.
@immutable
class TanstackPolarLayout {
  /// The circle in [chart]: half its shorter side less [inset], times
  /// [radiusRatio], round its middle.
  // @tanstack/charts 1.1.0 dist/polar.js:1530-1539
  TanstackPolarLayout(Rect chart, {double inset = 0, double radiusRatio = 1})
    : center = chart.center,
      radius =
          math.max(0, math.min(chart.width, chart.height) / 2 - inset) *
          radiusRatio;

  /// The middle.
  final Offset center;

  /// The radius.
  final double radius;
}

/// The angle (radians, clockwise from 12 o'clock) of category [index] of
/// [domain] on a point scale round a whole turn: [domain] shares the turn
/// evenly, the first at 0.
// @tanstack/charts 1.1.0 dist/polar.js:1615-1622: a wrapped point scale
// ends one step short of the turn
double tanstackWrappedAngle(List<String> domain, int index) {
  final n = domain.length;
  final end = n > 1 ? math.pi * 2 * (n - 1) / n : 0.0;
  return PointScale(domain).position(index, 0, end);
}

/// The offset from the centre of a point at [angle] (radians, clockwise
/// from 12 o'clock) and [radius].
// d3-shape 3.2.0 src/pointRadial.js:1-3
Offset d3PointRadial(double angle, double radius) => Offset(
  radius * math.cos(angle - math.pi / 2),
  radius * math.sin(angle - math.pi / 2),
);

/// How a label outside the circle at [angle] sits on its point: centred at
/// the top and bottom, else leading away from the circle (left to right).
// @tanstack/charts 1.1.0 dist/polar.js:1737-1741 (`outsideRadialAnchor`)
TanstackAnchor tanstackOutsideAnchor(double angle) {
  final horizontal = math.sin(angle);
  if (horizontal.abs() <= 1e-6) return TanstackAnchor.middle;
  return horizontal < 0 ? TanstackAnchor.end : TanstackAnchor.start;
}

/// How a label [y] below the centre sits on its point: its middle there
/// near the centre's height, else its near edge.
// @tanstack/charts 1.1.0 dist/polar.js:1492-1496 (`angleGrid`)
TanstackBaseline tanstackOutsideBaseline(double y) => y.abs() < 1
    ? TanstackBaseline.middle
    : y < 0
    ? TanstackBaseline.alphabetic
    : TanstackBaseline.hanging;

/// A point of a polar mark, with the geometry its focus reads
/// (`withPolarFocusGeometry`).
class TanstackPolarPoint extends TanstackPoint {
  /// A point at [angle] and [radius] of [layout].
  // @tanstack/charts 1.1.0 dist/polar.js:883-906 (`x: layout.centerX + x`)
  TanstackPolarPoint({
    required this.layout,
    required this.angle,
    required this.radius,
    required super.key,
    required super.markId,
    required super.group,
    required super.datum,
    required super.color,
    super.xValue,
    super.yValue,
  }) : super(
         x: layout.center.dx + d3PointRadial(angle, radius).dx,
         y: layout.center.dy + d3PointRadial(angle, radius).dy,
       );

  /// The circle it is on.
  final TanstackPolarLayout layout;

  /// Its angle (radians, clockwise from 12 o'clock).
  final double angle;

  /// Its distance from the centre.
  final double radius;
}

/// The points `focusGroupAngle` focuses for a pointer at ([x], [y]): the
/// point on the spoke nearest the pointer (then nearest the pointer
/// itself), then the others of its category; none when no spoke is within
/// [maxDistance].
// @tanstack/charts 1.1.0 dist/polar-focus-internal.js:17-46
List<TanstackPolarPoint> tanstackAngleFocusResolve(
  List<TanstackPolarPoint> points,
  double x,
  double y,
  double maxDistance,
) {
  TanstackPolarPoint? nearest;
  var primaryDistance = math.max<double>(0, maxDistance);
  var secondaryDistance = double.infinity;
  for (final point in points) {
    final nextPrimary = _distanceToRay(
      x - point.layout.center.dx,
      y - point.layout.center.dy,
      point.angle,
      point.layout.radius,
    );
    if (nextPrimary > primaryDistance) continue;
    final nextSecondary = _hypot(point.x - x, point.y - y);
    if (nextPrimary < primaryDistance || nextSecondary < secondaryDistance) {
      nearest = point;
      primaryDistance = nextPrimary;
      secondaryDistance = nextSecondary;
    }
  }
  return nearest == null ? const [] : tanstackAngleFocusGroup(points, nearest);
}

/// The points `focusGroupAngle` shows with [point]: it, then the first of
/// every other series in its category, from the centre outwards.
// @tanstack/charts 1.1.0 dist/polar-focus-internal.js:47-50, 72-88
// (`groupAnglePoints`)
List<TanstackPolarPoint> tanstackAngleFocusGroup(
  List<TanstackPolarPoint> points,
  TanstackPolarPoint point,
) {
  final value = tanstackValueKey(point.xValue);
  final unique = <String, TanstackPolarPoint>{
    tanstackValueKey(point.group): point,
  };
  for (final candidate in points) {
    if (tanstackValueKey(candidate.xValue) != value) continue;
    unique.putIfAbsent(tanstackValueKey(candidate.group), () => candidate);
  }
  final sorted = [...unique.values];
  mergeSort(sorted, compare: (l, r) => l.radius.compareTo(r.radius));
  return [point, ...sorted.where((candidate) => !identical(candidate, point))];
}

/// The keyboard's order of `focusGroupAngle`: clockwise from 12 o'clock,
/// from the centre outwards, one point per category.
// @tanstack/charts 1.1.0 dist/polar-focus-internal.js:51-67
List<TanstackPolarPoint> tanstackAngleFocusNavigation(
  List<TanstackPolarPoint> points,
) {
  final sorted = [...points];
  mergeSort(
    sorted,
    compare: (l, r) {
      final order = l.angle.compareTo(r.angle);
      return order != 0 ? order : l.radius.compareTo(r.radius);
    },
  );
  final seen = <String>{};
  return [
    for (final point in sorted)
      if (seen.add(tanstackValueKey(point.xValue))) point,
  ];
}

// @tanstack/charts 1.1.0 dist/polar-focus-internal.js:89-99
// (`distanceToPolarRay`)
double _distanceToRay(
  double deltaX,
  double deltaY,
  double angle,
  double radius,
) {
  final unitX = math.sin(angle);
  final unitY = -math.cos(angle);
  final projection = math.min(
    math.max<double>(deltaX * unitX + deltaY * unitY, 0),
    math.max<double>(0, radius),
  );
  return _hypot(deltaX - projection * unitX, deltaY - projection * unitY);
}

double _hypot(double x, double y) => math.sqrt(x * x + y * y);

// PORT STATUS: confidence=high todos=0 upstream=@tanstack/charts@1.1.0
