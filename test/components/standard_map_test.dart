// Widget tests of the standard Map: what the parity tests
// (test/parity/data_test.dart, data_media_parity_test.dart) do not cover.
// The tiles are offline (test/helpers/harness.dart).

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/map/cooperative_map.dart';
import 'package:a2ui_kit/src/foundation/map/open_free_map_layer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap, MapCamera;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart';

const Map<String, Object?> _vienna = {
  'label': 'Vienna',
  'lat': 48.2,
  'lng': 16.37,
};
const Map<String, Object?> _graz = {
  'label': 'Graz',
  'lat': 47.07,
  'lng': 15.44,
  'category': 'City',
};

Map<String, Object?> _map(Map<String, Object?> props) => {
  'id': 'root',
  'component': 'Map',
  ...props,
};

Finder get _canvas => find.byType(CooperativeMap);

/// The pins, in the markers' order.
Finder get _pins =>
    find.byWidgetPredicate((widget) => widget.runtimeType.toString() == '_Pin');

Finder get _popups => find.byWidgetPredicate(
  (widget) => widget.runtimeType.toString() == '_Popup',
);

/// The popup that shows [label].
Finder _popup(String label) =>
    find.descendant(of: _popups, matching: find.text(label));

/// Where flutter_map's camera is: MapLibre's zoom and one more.
MapCamera _camera(WidgetTester tester) =>
    tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!.camera;

double _zoom(WidgetTester tester) => _camera(tester).zoom - 1;

/// The place pin [i] points at, on the screen.
Offset _tip(WidgetTester tester, int i) =>
    tester.getCenter(_pins.at(i)) + const Offset(0, 14);

double _hint(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: find.textContaining('the map'),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

SemanticsFinder _place(String label) => find.semantics.byPredicate(
  (node) => node.flagsCollection.isButton && node.label.startsWith(label),
  describeMatch: (_) => 'the place "$label"',
);

void main() {
  testWidgets('one marker: 240px high, zoom 10, the pin on its place', (
    tester,
  ) async {
    await pumpComponents(tester, theme: standardLight, [
      _map({
        'markers': [_vienna],
      }),
    ]);
    expect(tester.getSize(_canvas), const Size(358, 240));
    expect(_zoom(tester), closeTo(10, 1e-9));
    expect(_camera(tester).center.latitude, closeTo(48.2, 1e-6));
    expect(_camera(tester).center.longitude, closeTo(16.37, 1e-6));
    final tip = _tip(tester, 0) - tester.getCenter(_canvas);
    expect(tip.distance, lessThan(1.5));
    expect(tester.getSize(_pins), const Size(27, 41));
  });

  testWidgets('center, zoom and height; the world from 20°N with nothing', (
    tester,
  ) async {
    await pumpComponents(tester, [
      _map({
        'center': {'lat': 10, 'lng': 20},
        'zoom': 5,
        'height': 100,
      }),
    ]);
    expect(tester.getSize(_canvas).height, 100);
    expect(_zoom(tester), closeTo(5, 1e-9));
    expect(_camera(tester).center.latitude, closeTo(10, 1e-6));
    await pumpComponents(tester, [_map({})]);
    expect(_zoom(tester), closeTo(1, 1e-9));
    expect(_camera(tester).center.latitude, closeTo(20, 1e-6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('two markers fit, again on a resize, until the user drags', (
    tester,
  ) async {
    Future<void> pump(double width) => pumpComponents(tester, width: width, [
      _map({
        'markers': [_vienna, _graz],
        'route': true,
      }),
    ]);
    await pump(360);
    void expectFit() {
      final inside = tester.getRect(_canvas).deflate(47);
      for (var i = 0; i < 2; i++) {
        expect(inside.contains(_tip(tester, i)), isTrue, reason: 'pin $i');
      }
    }

    expectFit();
    // The same surface, narrower.
    final surfaces = TestSurfaces()
      ..create([
        _map({
          'markers': [_vienna, _graz],
          'height': 300,
        }),
      ]);
    addTearDown(surfaces.dispose);
    await tester.pumpWidget(surfaceApp(surfaces.surface, width: 700));
    await tester.pump();
    final wide = _zoom(tester);
    await tester.pumpWidget(surfaceApp(surfaces.surface, width: 160));
    await tester.pump();
    expect(_zoom(tester), lessThan(wide));
    expectFit();
    final before = _tip(tester, 0);
    await tester.dragFrom(
      tester.getRect(_canvas).topLeft + const Offset(12, 40),
      const Offset(30, -20),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(_tip(tester, 0), isNot(before));
    final moved = _zoom(tester);
    await tester.pumpWidget(surfaceApp(surfaces.surface, width: 700));
    await tester.pump();
    expect(_zoom(tester), moved);
  });

  testWidgets('zoom only limits the fit of two markers', (tester) async {
    await pumpComponents(tester, [
      _map({
        'markers': [_vienna, _graz],
        'zoom': 3,
      }),
    ]);
    expect(_zoom(tester), closeTo(3, 1e-9));
  });

  testWidgets('a pin opens its popup and writes its label; the map closes it', (
    tester,
  ) async {
    final surfaces = await pumpComponents(
      tester,
      [
        _map({
          'markers': [_vienna, _graz],
          'selected': {'@path': '/city'},
        }),
      ],
      data: {'city': ''},
    );
    await tester.tap(_pins.at(0));
    await tester.pump();
    expect(surfaces.surface.dataModel.get('/city'), 'Vienna');
    expect(_popup('Vienna'), findsOneWidget);
    // Another pin's takes its place.
    await tester.tap(_pins.at(1));
    await tester.pump();
    expect(surfaces.surface.dataModel.get('/city'), 'Graz');
    expect(_popups, findsOneWidget);
    expect(_popup('Graz'), findsOneWidget);
    // Its own closes it.
    await tester.tap(_pins.at(1));
    await tester.pump();
    expect(_popups, findsNothing);
    await tester.tap(_pins.at(1));
    await tester.pump();
    await tester.tapAt(
      tester.getRect(_canvas).topRight + const Offset(-10, 10),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(_popups, findsNothing);
    expect(surfaces.surface.dataModel.get('/city'), 'Graz');
  });

  testWidgets('a popup goes above its place, or where there is room', (
    tester,
  ) async {
    await pumpComponents(tester, [
      _map({
        'markers': [_vienna],
      }),
    ]);
    await tester.tap(_pins);
    await tester.pump();
    final popup = tester.getRect(_popups);
    final tip = _tip(tester, 0);
    expect(popup.bottom, closeTo(tip.dy - 24, 1.5));
    expect(popup.center.dx, closeTo(tip.dx, 1.5));
    // Panned to the top left, it hangs under the place, to its right.
    await tester.dragFrom(
      tester.getRect(_canvas).center + const Offset(100, 90),
      tester.getRect(_canvas).topLeft + const Offset(10, 20) - tip,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final corner = _tip(tester, 0);
    final moved = tester.getRect(_popups);
    expect(moved.left, closeTo(corner.dx + 17, 1.5));
    expect(moved.top, closeTo(corner.dy + 17, 1.5));
  });

  group('gestures', () {
    final markers = {
      'markers': [_vienna],
    };

    testWidgets('a plain wheel scrolls the page and says how to zoom', (
      tester,
    ) async {
      await pumpComponents(tester, [_map(markers)]);
      final pointer = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(tester.getCenter(_canvas));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(_zoom(tester), closeTo(10, 1e-9));
      expect(find.text('Use Ctrl + scroll to zoom the map'), findsOneWidget);
      expect(_hint(tester), 1);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(_hint(tester), 1);
      await tester.pumpAndSettle();
      expect(_hint(tester), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('Ctrl and the wheel zoom the map around the mouse', (
      tester,
    ) async {
      await pumpComponents(tester, [_map(markers)]);
      final pointer = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(tester.getCenter(_canvas));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -100)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(_zoom(tester), closeTo(10.15, .02));
      expect(
        (_tip(tester, 0) - tester.getCenter(_canvas)).distance,
        lessThan(1.5),
      );
      expect(_hint(tester), 0);
      // A browser's pinch.
      await tester.sendEventToBinding(
        PointerScaleEvent(position: tester.getCenter(_canvas), scale: 2),
      );
      await tester.pump();
      expect(_zoom(tester), closeTo(11.15, .02));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('one finger scrolls the page, two move the map', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['m', 'n'],
        },
        {..._map(markers), 'id': 'm', 'height': 500},
        {..._map({}), 'id': 'n', 'height': 500},
      ]);
      expect(surfaces.errors, isEmpty);
      final map = _canvas.first;
      final page = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final start = tester.getCenter(map) + const Offset(60, 60);
      await tester.dragFrom(start, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 60));
      expect(page.pixels, greaterThan(0));
      expect(_camera0(tester).center.latitude, closeTo(48.2, 1e-6));
      // The hint itself: media_running_review_test.dart.
      await tester.pumpAndSettle();

      final scrolled = page.pixels;
      final at = tester.getCenter(map);
      final first = await tester.startGesture(at - const Offset(50, 0));
      final second = await tester.startGesture(
        at + const Offset(50, 0),
        pointer: 7,
      );
      for (var i = 0; i < 5; i++) {
        await first.moveBy(const Offset(0, -10));
        await second.moveBy(const Offset(0, -10));
        await tester.pump();
      }
      await first.up();
      await second.up();
      await tester.pump();
      expect(page.pixels, scrolled);
      // The fingers moved up, and the map with them.
      expect(_camera0(tester).center.latitude, lessThan(48.2));
      expect(_camera0(tester).zoom - 1, closeTo(10, .01));
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a double click zooms in, with Shift out', (tester) async {
      await pumpComponents(tester, [_map(markers)]);
      final at = tester.getRect(_canvas).topLeft + const Offset(30, 30);
      Future<void> doubleClick() async {
        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
      }

      await doubleClick();
      expect(_zoom(tester), closeTo(11, 1e-9));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await doubleClick();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(_zoom(tester), closeTo(10, 1e-9));
      // Two clicks far apart in time are two clicks.
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_zoom(tester), closeTo(10, 1e-9));
    });

    testWidgets('the keyboard moves and zooms the focused map', (tester) async {
      await pumpComponents(tester, [_map(markers)]);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final ring = tester.widget<FocusRing>(
        find.descendant(of: _canvas, matching: find.byType(FocusRing)).first,
      );
      expect(ring.visible, isTrue);
      final before = _tip(tester, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_tip(tester, 0).dx - before.dx, closeTo(-100, 1.5));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(_tip(tester, 0).dy - before.dy, closeTo(100, 1.5));
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(_zoom(tester), closeTo(11, 1e-9));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(_zoom(tester), closeTo(9, 1e-9));
    });

    testWidgets('with reduced motion the map moves at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpComponents(tester, [_map(markers)]);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      expect(_zoom(tester), closeTo(11, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('the list of places', () {
    testWidgets('is hidden, read by a screen reader, and shows while the '
        'keyboard is in it', (tester) async {
      await pumpComponents(tester, theme: standardLight, [
        _map({
          'markers': [_vienna, _graz],
          'selected': 'Graz',
        }),
      ]);
      final box = find.byType(Container).first;
      expect(tester.getSize(box).height, 242);
      expect(_place('Vienna'), isSemantics(hasToggledState: true));
      expect(
        _place('Graz'),
        isSemantics(hasToggledState: true, isToggled: true),
      );
      expect(
        find.semantics.byPredicate((node) => node.label == 'Map places'),
        findsOne,
      );
      // The map itself is not read.
      expect(
        find.semantics.byPredicate((node) => node.label.contains('OpenStreet')),
        findsNothing,
      );
      // A picker`s click on where the hidden list lies hits the map.
      expect(find.text('Vienna').hitTestable(), findsNothing);

      // Tab: the map, two pins, three links, then the list.
      for (var i = 0; i < 7; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(find.text('Vienna').hitTestable(), findsOneWidget);
      expect(tester.getSize(box).height, greaterThan(300));
      // A literal `selected`: the pick wins over it.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_place('Vienna'), isSemantics(isToggled: true));
      expect(
        _place('Graz'),
        isSemantics(hasToggledState: true, isToggled: false),
      );
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(box).height, 242);
    });

    testWidgets('a pin opens its popup from the keyboard and picks nothing', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        [
          _map({
            'markers': [_vienna],
            'selected': {'@path': '/city'},
          }),
        ],
        data: {'city': ''},
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(_popup('Vienna'), findsOneWidget);
      expect(surfaces.surface.dataModel.get('/city'), '');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_popups, findsNothing);
    });

    testWidgets('takes the map`s place for a latitude no map has', (
      tester,
    ) async {
      await pumpComponents(tester, [
        _map({
          'markers': [
            _vienna,
            {'label': 'Nowhere', 'lat': 95, 'lng': 0},
          ],
        }),
      ]);
      expect(_canvas, findsNothing);
      expect(find.text('Nowhere').hitTestable(), findsOneWidget);
      expect(find.text('95.0000, 0.0000'), findsOneWidget);
    });
  });

  testWidgets('the credit links to its sources, or is the host`s own', (
    tester,
  ) async {
    final launcher = fakeUrlLauncher();
    await pumpComponents(tester, [_map({})]);
    await tester.tap(find.text('OpenStreetMap'));
    await tester.pump();
    expect(launcher.opened, [
      openedInNewTab('https://www.openstreetmap.org/copyright'),
    ]);
    await pumpComponents(
      tester,
      catalog: a2uiKitCatalog(
        options: const A2uiKitOptions(
          mapTiles: A2uiMapTiles(offline: true, attribution: 'My maps'),
        ),
      ),
      [_map({})],
    );
    expect(find.text('My maps'), findsOneWidget);
    expect(find.text('OpenStreetMap'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the basemap of a ${brightness.name} theme', (tester) async {
      final style = brightness == Brightness.dark ? 'dark' : 'positron';
      await pumpComponents(tester, brightness: brightness, [_map({})]);
      expect(
        tester.widget<CooperativeMap>(_canvas).styleUri,
        'https://tiles.openfreemap.org/styles/$style',
      );
      expect(find.byType(OpenFreeMapLayer), findsNothing);
    });

    for (final look in ['standard', 'playground']) {
      testWidgets('fits 320px at text scale 2 ($look, ${brightness.name})', (
        tester,
      ) async {
        await pumpComponents(
          tester,
          width: 320,
          textScale: 2,
          brightness: brightness,
          theme: look == 'standard' ? A2uiKitTheme.standard(brightness) : null,
          [
            {
              'id': 'root',
              'component': 'Row',
              'children': ['m'],
            },
            {
              ..._map({
                'markers': [
                  {..._vienna, 'label': 'A long name of a place that wraps'},
                  _graz,
                ],
                'route': true,
              }),
              'id': 'm',
            },
          ],
        );
        await tester.tap(_pins.at(0));
        await tester.pump();
        // The click left the focus on the first pin: the other, three links,
        // the list.
        for (var i = 0; i < 5; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(
          find.text('A long name of a place that wraps').hitTestable(),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_canvas).width, 318);
      });
    }
  }
}

/// The camera of the first of two maps.
MapCamera _camera0(WidgetTester tester) => tester
    .widget<FlutterMap>(find.byType(FlutterMap).first)
    .mapController!
    .camera;
