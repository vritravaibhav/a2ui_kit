// MapLibre's camera (lib/src/foundation/map/mercator_camera.dart).

import 'package:a2ui_kit/src/foundation/map/mercator_camera.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _size = Size(300, 200);

void main() {
  test('a place and its camera agree', () {
    for (final (lat, lng) in [(48.2, 16.37), (-33.9, 151.2), (0.0, 0.0)]) {
      final camera = MercatorCamera(mercatorOf(lat, lng), 5);
      expect(camera.latitude, closeTo(lat, 1e-9));
      expect(camera.longitude, closeTo(lng, 1e-9));
      expect(
        camera.toScreen(mercatorOf(lat, lng), _size),
        const Offset(150, 100),
      );
    }
    // The world is 512px wide at zoom 0.
    expect(const MercatorCamera(Offset(.5, .5), 0).world, 512);
    expect(const MercatorCamera(Offset(.5, .5), 3).world, 4096);
  });

  test('a place is drawn in the nearest copy of the world', () {
    final camera = MercatorCamera(mercatorOf(0, 179), 2);
    final at = camera.toScreen(mercatorOf(0, -179), _size);
    expect(at.dx, closeTo(150 + 2 / 360 * 2048, 1e-6));
  });

  test('fit shows every place inside the padding, no nearer than allowed', () {
    final places = [mercatorOf(48.2, 16.37), mercatorOf(47.07, 15.44)];
    final camera = MercatorCamera.fit(places, _size, padding: 48, maxZoom: 14)!;
    final inside = (Offset.zero & _size).deflate(48 - 1e-6);
    final screen = [for (final p in places) camera.toScreen(p, _size)];
    for (final at in screen) {
      expect(inside.contains(at), isTrue, reason: '$at');
    }
    // As near as they fit: one side is used up.
    expect((screen[0].dy - screen[1].dy).abs(), closeTo(104, 1e-6));
    expect(MercatorCamera.fit(places, _size, padding: 48, maxZoom: 4)!.zoom, 4);
    // One spot: the nearest zoom allowed.
    expect(
      MercatorCamera.fit(
        [places[0], places[0]],
        _size,
        padding: 48,
        maxZoom: 14,
      )!.zoom,
      14,
    );
    expect(
      MercatorCamera.fit(places, const Size(90, 90), padding: 48, maxZoom: 9),
      isNull,
    );
  });

  test('zooming around a point keeps it there', () {
    final camera = MercatorCamera(mercatorOf(48.2, 16.37), 6);
    const focal = Offset(40, 170);
    final next = camera.zoomAround(8, focal, _size);
    expect(next.zoom, 8);
    // The place under the pointer, before and after.
    Offset under(MercatorCamera camera) =>
        camera.center + (focal - _size.center(Offset.zero)) / camera.world;
    expect(under(next).dx, closeTo(under(camera).dx, 1e-12));
    expect(under(next).dy, closeTo(under(camera).dy, 1e-12));
  });

  test('the world covers the map`s height, from pole to pole', () {
    const tall = Size(300, 1024);
    final camera = const MercatorCamera(Offset(.5, .1), 0).constrain(tall);
    expect(camera.zoom, 1);
    expect(camera.center.dy, .5);
    final top = const MercatorCamera(Offset(1.25, 0), 4).constrain(_size);
    expect(top.center.dx, closeTo(.25, 1e-12));
    expect(top.center.dy * top.world, closeTo(100, 1e-9));
    expect(const MercatorCamera(Offset(.5, .5), 40).constrain(_size).zoom, 22);
    expect(top.zoom, 4);
  });
}
