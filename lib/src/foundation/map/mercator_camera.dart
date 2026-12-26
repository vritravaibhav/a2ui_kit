import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Web Mercator's place of a latitude and longitude: the world is the unit
/// square, 180°W 85.05°N at its top left.
Offset mercatorOf(double lat, double lng) {
  final radians = lat.clamp(-_maxLatitude, _maxLatitude) * math.pi / 180;
  return Offset(
    (lng + 180) / 360,
    .5 - math.log(math.tan(math.pi / 4 + radians / 2)) / (2 * math.pi),
  );
}

/// The latitude at which Web Mercator is square.
const double _maxLatitude = 85.0511287798066;

/// Where a MapLibre map looks (maplibre-gl 5.24.0): its [center] on the
/// Mercator square ([mercatorOf]) and its [zoom], in MapLibre's numbers (the
/// world is 512px wide at zoom 0). North is up; there is no tilt.
@immutable
class MercatorCamera {
  /// Looks at [center] from [zoom].
  const MercatorCamera(this.center, this.zoom);

  /// MapLibre's own zoom range.
  static const double minZoom = 0;

  /// See [minZoom].
  static const double maxZoom = 22;

  static const double _tile = 512;

  /// The point in the middle.
  final Offset center;

  /// The zoom.
  final double zoom;

  /// The width of the world in pixels.
  double get world => _tile * math.pow(2, zoom);

  /// The middle's latitude in degrees.
  double get latitude =>
      math.atan(_sinh(math.pi * (1 - 2 * center.dy))) * 180 / math.pi;

  /// The middle's longitude in degrees.
  double get longitude => center.dx * 360 - 180;

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

  /// Where [point] is drawn in a map of [size]: in the copy of the world
  /// nearest the middle (MapLibre's `smartWrap`).
  Offset toScreen(Offset point, Size size) {
    var dx = point.dx - center.dx;
    dx -= dx.roundToDouble();
    return size.center(Offset(dx * world, (point.dy - center.dy) * world));
  }

  /// This camera as MapLibre keeps it in a map of [size]: the zoom in its
  /// range, the world at least as high as the map with no gap above or
  /// below it, the middle in the first world.
  MercatorCamera constrain(Size size) {
    var zoom = this.zoom.clamp(minZoom, maxZoom);
    final height = size.height;
    if (height > _tile * math.pow(2, zoom)) {
      zoom = math.log(height / _tile) / math.ln2;
    }
    final half = height / 2 / (_tile * math.pow(2, zoom));
    return MercatorCamera(
      Offset(
        center.dx - center.dx.floorToDouble(),
        center.dy.clamp(math.min(half, .5), math.max(1 - half, .5)),
      ),
      zoom,
    );
  }

  /// This camera moved by [pixels].
  MercatorCamera panBy(Offset pixels) =>
      MercatorCamera(center + pixels / world, zoom);

  /// This camera at [zoom], what is at [focal] in a map of [size] staying
  /// there.
  MercatorCamera zoomAround(double zoom, Offset focal, Size size) {
    final next = zoom.clamp(minZoom, maxZoom);
    final from = focal - size.center(Offset.zero);
    return MercatorCamera(
      center + from / world - from / MercatorCamera(center, next).world,
      next,
    );
  }

  /// MapLibre's `fitBounds`: the camera that shows all of [points] in a map
  /// of [size], [padding] from its edges and no nearer than [maxZoom]; null
  /// when the padding leaves no room.
  static MercatorCamera? fit(
    List<Offset> points,
    Size size, {
    required double padding,
    required double maxZoom,
  }) {
    if (points.isEmpty) return null;
    var bounds = points.first & Size.zero;
    for (final point in points) {
      bounds = Rect.fromLTRB(
        math.min(bounds.left, point.dx),
        math.min(bounds.top, point.dy),
        math.max(bounds.right, point.dx),
        math.max(bounds.bottom, point.dy),
      );
    }
    final width = size.width - 2 * padding;
    final height = size.height - 2 * padding;
    if (width < 0 || height < 0) return null;
    // Points on one spot (or one line) leave that side no limit.
    final scale = math.min(
      bounds.width > 0 ? width / (bounds.width * _tile) : double.infinity,
      bounds.height > 0 ? height / (bounds.height * _tile) : double.infinity,
    );
    final zoom = scale <= 0 ? minZoom : math.log(scale) / math.ln2;
    return MercatorCamera(
      bounds.center,
      math.min(zoom, maxZoom).clamp(minZoom, MercatorCamera.maxZoom),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MercatorCamera && other.center == center && other.zoom == zoom;

  @override
  int get hashCode => Object.hash(center, zoom);

  @override
  String toString() =>
      'MercatorCamera(${latitude.toStringAsFixed(4)}, '
      '${longitude.toStringAsFixed(4)}, zoom ${zoom.toStringAsFixed(2)})';
}

// PORT STATUS: confidence=high todos=0 upstream=none
