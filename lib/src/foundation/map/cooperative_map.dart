// The map of the standard Map component: what maplibre-gl 5.24.0 (BSD-3-
// Clause, (c) 2023 MapLibre contributors) draws and does with the options
// CopilotKit gives it (react-core standard/Map.tsx:205-283,
// `cooperativeGestures: true`), over flutter_map for the tiles. Its pin
// (src/ui/marker.ts:195-291), its popup's place (src/ui/popup.ts:650-686,
// `normalizeOffset`) and its gestures' numbers (src/ui/handler/*.ts,
// handler_inertia.ts) are read from its source.
//
// Not here (documented difference, README): turning and tilting the map (a
// right drag, two turning fingers, Shift and an arrow key), the two-finger
// tap, the zoom box of Shift and a drag, the one-finger zoom of a double tap
// held and dragged, and the inertia of a two-finger pan or pinch.

import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/map/map_tiles.dart';
import 'package:a2ui_kit/src/foundation/map/mercator_camera.dart';
import 'package:a2ui_kit/src/foundation/map/open_free_map_layer.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/svg/svg_path.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// A place on a [CooperativeMap].
@immutable
class MapPlace {
  /// [label] at [lat], [lng].
  const MapPlace({required this.label, required this.lat, required this.lng});

  /// The popup's text.
  final String label;

  /// The latitude in degrees.
  final double lat;

  /// The longitude in degrees.
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is MapPlace &&
      other.label == label &&
      other.lat == lat &&
      other.lng == lng;

  @override
  int get hashCode => Object.hash(label, lat, lng);
}

/// A map in a page that scrolls: a plain wheel and one finger scroll the
/// page and say how to move the map; Ctrl (⌘ on a Mac) and the wheel, a
/// pinch, two fingers, a mouse drag, a double click and the keyboard (the
/// arrow keys, + and −) move it.
///
/// Fills its box. With two or more [places] it shows them all, again on each
/// change of its size, until the user moves it.
class CooperativeMap extends StatefulWidget {
  /// The map of [places].
  const CooperativeMap({
    required this.places,
    required this.onPick,
    required this.tiles,
    required this.styleUri,
    this.center,
    this.zoom,
    this.route = false,
    super.key,
  });

  /// The markers.
  final List<MapPlace> places;

  /// A click on a marker.
  final ValueChanged<MapPlace> onPick;

  /// The catalog's basemap settings.
  final A2uiMapTiles tiles;

  /// The basemap's MapLibre style. Upstream makes the map anew for another
  /// one (Map.tsx:302).
  final String styleUri;

  /// The middle, or null for the first place's.
  final ({double lat, double lng})? center;

  /// The zoom; with two or more places, only the fit's highest.
  final double? zoom;

  /// Whether a line joins the places in order.
  final bool route;

  @override
  State<CooperativeMap> createState() => _CooperativeMapState();
}

class _CooperativeMapState extends State<CooperativeMap>
    with TickerProviderStateMixin {
  /// `padding: 48`, `maxZoom: zoom ?? 14` (Map.tsx:252-256).
  static const double _fitPadding = 48;
  static const double _fitMaxZoom = 14;

  final MapController _tiles = MapController();
  bool _hasTiles = false;

  late MercatorCamera _camera;
  Size _size = Size.zero;

  /// Whether the user moved the map: it is then no longer fit.
  bool _hasUserMoved = false;

  /// The places whose popup is open, by index.
  final Set<int> _open = {};

  late final AnimationController _ease = AnimationController(vsync: this)
    ..addListener(_easeTick);
  MercatorCamera Function(double t)? _easing;
  Curve _easeCurve = Curves.ease;

  /// Where a running wheel zoom ends.
  double? _wheelZoom;

  late final AnimationController _hint = AnimationController(vsync: this);
  Timer? _hintTimer;

  late final FocusNode _node = FocusNode(debugLabel: 'a2ui map');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);

  /// The last click, for a double click.
  Offset? _lastClick;
  Timer? _clickTimer;

  MercatorCamera? _gestureStart;
  Offset _gestureFocal = Offset.zero;
  final Map<int, Offset> _touches = {};

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    _camera = _start();
  }

  @override
  void didUpdateWidget(CooperativeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Map.tsx:302 makes the map anew.
    if (listEquals(oldWidget.places, widget.places) &&
        oldWidget.center == widget.center &&
        oldWidget.zoom == widget.zoom &&
        oldWidget.route == widget.route &&
        oldWidget.styleUri == widget.styleUri) {
      return;
    }
    _stop();
    _hasUserMoved = false;
    _open.clear();
    _camera = _fitted() ?? _start().constrain(_size);
    _syncTilesLater();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _clickTimer?.cancel();
    _ease.dispose();
    _hint.dispose();
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    _tiles.dispose();
    super.dispose();
  }

  // ---- Camera ----

  /// `center ?? markers[0]`, or the whole world from 20°N (Map.tsx:203-208).
  MercatorCamera _start() {
    final places = widget.places;
    final center = widget.center;
    final middle = center != null
        ? mercatorOf(center.lat, center.lng)
        : places.isNotEmpty
        ? mercatorOf(places.first.lat, places.first.lng)
        : mercatorOf(20, 0);
    return MercatorCamera(middle, widget.zoom ?? (places.length == 1 ? 10 : 1));
  }

  /// `fitMarkers` (Map.tsx:246-257), or null where it does nothing.
  MercatorCamera? _fitted() {
    if (widget.places.length < 2 ||
        _hasUserMoved ||
        _size.width < 10 ||
        _size.height < 10) {
      return null;
    }
    return MercatorCamera.fit(
      [for (final place in widget.places) mercatorOf(place.lat, place.lng)],
      _size,
      padding: _fitPadding,
      maxZoom: widget.zoom ?? _fitMaxZoom,
    )?.constrain(_size);
  }

  /// Follows the box's size, during layout.
  void _resize(Size size) {
    if (size == _size) return;
    _size = size;
    _camera = _fitted() ?? _camera.constrain(size);
    _syncTilesLater();
  }

  void _moveTo(MercatorCamera camera) {
    setState(() => _camera = camera.constrain(_size));
    _syncTiles();
  }

  void _syncTiles() {
    if (!_hasTiles || !mounted) return;
    // flutter_map's world is 256px wide at zoom 0, MapLibre's 512px.
    _tiles.move(
      LatLng(_camera.latitude, _camera.longitude.clamp(-180, 180)),
      _camera.zoom + 1,
    );
  }

  void _syncTilesLater() =>
      SchedulerBinding.instance.addPostFrameCallback((_) => _syncTiles());

  void _stop() {
    _ease.stop();
    _easing = null;
    _wheelZoom = null;
  }

  void _easeTick() {
    final easing = _easing;
    if (easing != null) _moveTo(easing(_easeCurve.transform(_ease.value)));
  }

  /// `easeTo`: at once where the user asked for less motion.
  void _easeTo(
    MercatorCamera Function(double t) easing, {
    required Duration duration,
    Curve curve = Curves.ease,
  }) {
    _stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      _moveTo(easing(1));
      return;
    }
    _easing = easing;
    _easeCurve = curve;
    _ease
      ..duration = duration
      ..value = 0;
    unawaited(
      _ease.forward().whenComplete(() {
        if (!mounted) return;
        _easing = null;
        _wheelZoom = null;
      }),
    );
  }

  void _zoomTo(double zoom, Offset focal, Duration duration, {Curve? curve}) {
    _hasUserMoved = true;
    final from = _camera;
    _easeTo(
      (t) => from.zoomAround(from.zoom + (zoom - from.zoom) * t, focal, _size),
      duration: duration,
      curve: curve ?? Curves.ease,
    );
  }

  // ---- Gestures ----

  /// Tells how to move the map: `notifyGestureBlocked`. The hint shows at
  /// once and, 100ms later, waits a second and fades for one
  /// (Map.tsx:100-101, cooperative_gestures.ts:99-105).
  void _blocked() {
    // A finger that went down on the map outlives it.
    if (!mounted) return;
    _hintTimer?.cancel();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _hint.value = 1;
    } else {
      _hint.animateTo(1, duration: const Duration(milliseconds: 50));
    }
    _hintTimer = Timer(const Duration(milliseconds: 1100), () {
      if (still) {
        _hint.value = 0;
      } else {
        _hint.animateTo(
          0,
          duration: const Duration(seconds: 1),
          curve: Curves.ease,
        );
      }
    });
  }

  static bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

  static bool get _isTouch =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.fuchsia;

  void _signal(PointerSignalEvent event) {
    final resolver = GestureBinding.instance.pointerSignalResolver;
    if (event is PointerScaleEvent) {
      // A trackpad's pinch in a browser: Ctrl and the wheel.
      resolver.register(event, (event) {
        final scale = (event as PointerScaleEvent).scale;
        if (scale <= 0) return;
        _stop();
        _hasUserMoved = true;
        _moveTo(
          _camera.zoomAround(
            _camera.zoom + math.log(scale) / math.ln2,
            event.localPosition,
            _size,
          ),
        );
      });
      return;
    }
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    final keyboard = HardwareKeyboard.instance;
    // Ctrl zooms on a Mac too (scroll_zoom.ts:165-166).
    if (!keyboard.isControlPressed && !(_isMac && keyboard.isMetaPressed)) {
      // The page scrolls.
      _blocked();
      return;
    }
    resolver.register(event, (event) => _wheel(event as PointerScrollEvent));
  }

  /// scroll_zoom.ts:285-303.
  void _wheel(PointerScrollEvent event) {
    final isTrackpad = event.kind == PointerDeviceKind.trackpad;
    final slow = HardwareKeyboard.instance.isShiftPressed ? .25 : 1.0;
    final delta = -event.scrollDelta.dy * slow;
    final rate = isTrackpad ? 1 / 100 : 1 / 450;
    var scale = 2 / (1 + math.exp(-(delta * rate).abs()));
    if (delta < 0) scale = 1 / scale;
    final zoom = ((_wheelZoom ?? _camera.zoom) + math.log(scale) / math.ln2)
        .clamp(MercatorCamera.minZoom, MercatorCamera.maxZoom);
    if (isTrackpad) {
      _stop();
      _hasUserMoved = true;
      _moveTo(_camera.zoomAround(zoom, event.localPosition, _size));
      return;
    }
    _zoomTo(
      zoom,
      event.localPosition,
      const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
    _wheelZoom = _ease.isAnimating ? zoom : null;
  }

  // A trackpad off the web sends pan and pinch events of its own: the pinch
  // is the map's, the pan the page's.
  void _trackpadStart(PointerPanZoomStartEvent event) {
    _gestureStart = _camera;
  }

  void _trackpadUpdate(PointerPanZoomUpdateEvent event) {
    final start = _gestureStart;
    if (start == null || event.scale <= 0) return;
    if ((event.scale - 1).abs() < .01) {
      if (event.pan.distance > kTouchSlop) _blocked();
      return;
    }
    _stop();
    _hasUserMoved = true;
    _moveTo(
      start.zoomAround(
        start.zoom + math.log(event.scale) / math.ln2,
        event.localPosition,
        _size,
      ),
    );
  }

  void _dragStart(DragStartDetails details) {
    _stop();
    _hasUserMoved = true;
  }

  void _dragUpdate(DragUpdateDetails details) =>
      _moveTo(_camera.panBy(-details.delta));

  /// `defaultPanInertiaOptions` (handler_inertia.ts:8-16, :155-168).
  void _dragEnd(DragEndDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    const linearity = .3;
    final velocity = details.velocity.pixelsPerSecond;
    if (velocity.distance == 0) return;
    final speed = math.min(velocity.distance * linearity, 1400);
    final seconds = speed / (2500 * linearity);
    final amount = velocity / velocity.distance * (speed * seconds / 2);
    final from = _camera;
    _easeTo(
      (t) => from.panBy(-amount * t),
      duration: Duration(milliseconds: (seconds * 1000).round()),
      curve: const Cubic(0, 0, .3, 1),
    );
  }

  void _fingersStart(ScaleStartDetails details) {
    if (details.pointerCount < 2) return;
    _stop();
    _gestureStart = _camera;
    _gestureFocal = details.localFocalPoint;
  }

  void _fingersUpdate(ScaleUpdateDetails details) {
    final start = _gestureStart;
    if (details.pointerCount < 2 || start == null || details.scale <= 0) {
      return;
    }
    _hasUserMoved = true;
    _moveTo(
      start
          .zoomAround(
            start.zoom + math.log(details.scale) / math.ln2,
            _gestureFocal,
            _size,
          )
          .panBy(_gestureFocal - details.localFocalPoint),
    );
  }

  void _fingersEnd(ScaleEndDetails details) => _gestureStart = null;

  /// One finger on the map moves the page.
  void _pointerMove(PointerMoveEvent event) {
    final down = _touches[event.pointer];
    if (down == null || _touches.length > 1) return;
    if ((event.position - down).distance > kTouchSlop) _blocked();
  }

  void _click(TapUpDetails details) {
    if (_open.isNotEmpty) setState(_open.clear);
    final last = _lastClick;
    _clickTimer?.cancel();
    if (last != null && (last - details.localPosition).distance <= 30) {
      _lastClick = null;
      _zoomTo(
        _camera.zoom + (HardwareKeyboard.instance.isShiftPressed ? -1 : 1),
        details.localPosition,
        const Duration(milliseconds: 300),
      );
      return;
    }
    _lastClick = details.localPosition;
    _clickTimer = Timer(
      const Duration(milliseconds: 500),
      () => _lastClick = null,
    );
  }

  /// keyboard.ts:44-143, less the turning and tilting.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        !node.hasPrimaryFocus ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    const step = 100.0;
    final shift = keyboard.isShiftPressed;
    final (Offset pan, int zoom) = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft when !shift => (const Offset(-step, 0), 0),
      LogicalKeyboardKey.arrowRight when !shift => (const Offset(step, 0), 0),
      LogicalKeyboardKey.arrowUp when !shift => (const Offset(0, -step), 0),
      LogicalKeyboardKey.arrowDown when !shift => (const Offset(0, step), 0),
      LogicalKeyboardKey.equal ||
      LogicalKeyboardKey.add ||
      LogicalKeyboardKey.numpadAdd => (Offset.zero, 1),
      LogicalKeyboardKey.minus ||
      LogicalKeyboardKey.underscore ||
      LogicalKeyboardKey.numpadSubtract => (Offset.zero, -1),
      _ => (Offset.zero, 0),
    };
    const duration = Duration(milliseconds: 300);
    // `easeOut`: t * (2 - t).
    const curve = Curves.easeOutQuad;
    if (zoom != 0) {
      _zoomTo(
        _camera.zoom + zoom * (shift ? 2 : 1),
        _size.center(Offset.zero),
        duration,
        curve: curve,
      );
    } else if (pan != Offset.zero) {
      final from = _camera;
      _easeTo((t) => from.panBy(pan * t), duration: duration, curve: curve);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// `togglePopup`.
  void _toggle(int index) =>
      setState(() => _open.remove(index) || _open.add(index));

  /// A click on a marker: its popup opens or closes, the others close, and
  /// it is picked (Map.tsx:226-230).
  void _pick(int index) {
    final wasOpen = _open.contains(index);
    setState(() {
      _open.clear();
      if (!wasOpen) _open.add(index);
    });
    widget.onPick(widget.places[index]);
  }

  // ---- Widgets ----

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _resize(constraints.biggest);
      return ClipRect(
        child: FocusTraversalGroup(
          // The map, its markers, its credit.
          policy: OrderedTraversalPolicy(),
          child: _map(context),
        ),
      );
    },
  );

  Widget _map(BuildContext context) {
    final places = widget.places;
    final points = [
      for (final place in places)
        _camera.toScreen(mercatorOf(place.lat, place.lng), _size),
    ];
    // `aria-hidden` (Map.tsx:320): the list of places is the map for a
    // screen reader.
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _gestures(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _focus.listen(
                  child: _ordered(
                    0,
                    Focus(
                      focusNode: _node,
                      onKeyEvent: _key,
                      // The browser's own outline, which the map's edge would
                      // cut off, drawn just inside it.
                      child: FocusRing(
                        visible: _focus.visible,
                        color: A2uiColorToken.outlineRing,
                        offset: -3,
                        // A box that is hit, for the tiles that are not.
                        child: ColoredBox(
                          color: const Color(0x00000000),
                          child: _basemap(context),
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.route && places.length > 1)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _RoutePainter(
                        camera: _camera,
                        points: [
                          for (final place in places)
                            mercatorOf(place.lat, place.lng),
                        ],
                      ),
                    ),
                  ),
                for (var i = 0; i < places.length; i++)
                  Positioned(
                    key: ValueKey(('marker', i)),
                    // The pin's tip, 14px under its middle, on the place.
                    left: (points[i].dx - _Pin.size.width / 2).roundToDouble(),
                    top: (points[i].dy - 14 - _Pin.size.height / 2)
                        .roundToDouble(),
                    child: _ordered(
                      1 + i,
                      _Pin(
                        isInView: (Offset.zero & _size).contains(points[i]),
                        onClick: () => _pick(i),
                        onKey: () => _toggle(i),
                      ),
                    ),
                  ),
                IgnorePointer(child: _hintScreen(context)),
              ],
            ),
          ),
          for (final i in _open)
            Positioned.fill(
              key: ValueKey(('popup', i)),
              child: CustomSingleChildLayout(
                delegate: _PopupPlace(points[i]),
                child: _Popup(label: places[i].label),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _ordered(
              1 + places.length,
              _Credit(widget.tiles.standardCredit),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _ordered(int order, Widget child) => FocusTraversalOrder(
    order: NumericFocusOrder(order.toDouble()),
    child: child,
  );

  Widget _gestures({required Widget child}) => Listener(
    onPointerSignal: _signal,
    onPointerPanZoomStart: _trackpadStart,
    onPointerPanZoomUpdate: _trackpadUpdate,
    onPointerPanZoomEnd: (_) => _gestureStart = null,
    onPointerDown: (event) {
      _stop();
      if (event.kind == PointerDeviceKind.touch) {
        _touches[event.pointer] = event.position;
      }
    },
    onPointerMove: _pointerMove,
    onPointerUp: (event) => _touches.remove(event.pointer),
    onPointerCancel: (event) => _touches.remove(event.pointer),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              () => PanGestureRecognizer(
                supportedDevices: {
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.invertedStylus,
                },
              ),
              (recognizer) => recognizer
                ..onStart = _dragStart
                ..onUpdate = _dragUpdate
                ..onEnd = _dragEnd,
            ),
        _TwoFingers: GestureRecognizerFactoryWithHandlers<_TwoFingers>(
          _TwoFingers.new,
          (recognizer) => recognizer
            ..onStart = _fingersStart
            ..onUpdate = _fingersUpdate
            ..onEnd = _fingersEnd,
        ),
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (recognizer) => recognizer.onTapUp = _click,
            ),
      },
      child: child,
    ),
  );

  Widget _basemap(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final tiles = widget.tiles;
    return ExcludeFocus(
      child: IgnorePointer(
        child: FlutterMap(
          mapController: _tiles,
          options: MapOptions(
            initialCenter: LatLng(
              _camera.latitude,
              _camera.longitude.clamp(-180, 180),
            ),
            initialZoom: _camera.zoom + 1,
            backgroundColor: const Color(0x00000000),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
              keyboardOptions: KeyboardOptions.disabled(),
            ),
            onMapReady: () {
              _hasTiles = true;
              _syncTilesLater();
            },
          ),
          children: [
            if (tiles.offline)
              ColoredBox(color: tiles.placeholderColor)
            else
              OpenFreeMapLayer(
                styleUri: widget.styleUri,
                // The container's own colour, until the style draws.
                placeholderColor: theme.color(A2uiColorToken.surfaceSecondary),
                apiKey: tiles.apiKey,
              ),
          ],
        ),
      ),
    );
  }

  /// `.maplibregl-cooperative-gesture-screen` (Map.tsx:100-103).
  Widget _hintScreen(BuildContext context) => FadeTransition(
    opacity: _hint,
    child: Container(
      color: const Color(0x66000000),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.center,
      child: Text(
        _isTouch
            ? 'Use two fingers to move the map'
            : _isMac
            ? 'Use ⌘ + scroll to zoom the map'
            : 'Use Ctrl + scroll to zoom the map',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xffffffff),
          fontSize: 14,
          height: 1.3,
        ),
      ),
    ),
  );
}

/// Two fingers: taken from the page's scroll as soon as the second is down.
class _TwoFingers extends ScaleGestureRecognizer {
  _TwoFingers() : super(supportedDevices: const {PointerDeviceKind.touch});

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent && pointerCount >= 2) {
      resolve(GestureDisposition.accepted);
    }
  }
}

/// MapLibre's default marker, a tab stop: Enter and Space open and close
/// its popup.
class _Pin extends StatefulWidget {
  const _Pin({
    required this.isInView,
    required this.onClick,
    required this.onKey,
  });

  static const Size size = Size(27, 41);

  /// Whether the map shows it: Tab passes over one it doesn't.
  final bool isInView;
  final VoidCallback onClick;
  final VoidCallback onKey;

  @override
  State<_Pin> createState() => _PinState();
}

class _PinState extends State<_Pin> {
  late final FocusNode _node = FocusNode(debugLabel: 'a2ui map marker');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);

  void _changed() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.space:
        widget.onKey();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    skipTraversal: !widget.isInView,
    onKeyEvent: _key,
    child: _focus.listen(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onClick,
          child: FocusRing(
            visible: _focus.visible,
            color: A2uiColorToken.outlineRing,
            offset: 0,
            child: CustomPaint(
              size: _Pin.size,
              painter: _PinPainter(
                A2uiKitScope.themeOf(
                  context,
                ).color(A2uiColorToken.maplibreMarker),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The drawing of marker.ts:195-291.
class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  static final Path _shape = svgPathOf(
    'M27,13.5 C27,19.074644 20.250001,27.000002 14.75,34.500002 '
    'C14.016665,35.500004 12.983335,35.500004 12.25,34.500002 '
    'C6.7499993,27.000002 0,19.222562 0,13.5 C0,6.0441559 6.0441559,0 '
    '13.5,0 C20.955844,0 27,6.0441559 27,13.5 Z',
  );

  static final Path _edge = svgPathOf(
    'M13.5,0 C6.0441559,0 0,6.0441559 0,13.5 C0,19.222562 6.7499993,27 '
    '12.25,34.5 C13,35.522727 14.016664,35.500004 14.75,34.5 '
    'C20.250001,27 27,19.074644 27,13.5 C27,6.0441559 20.955844,0 13.5,0 Z '
    'M13.5,1 C20.415404,1 26,6.584596 26,13.5 C26,15.898657 '
    '24.495584,19.181431 22.220703,22.738281 C19.945823,26.295132 '
    '16.705119,30.142167 13.943359,33.908203 C13.743445,34.180814 '
    '13.612715,34.322738 13.5,34.441406 C13.387285,34.322738 '
    '13.256555,34.180814 13.056641,33.908203 C10.284481,30.127985 '
    '7.4148684,26.314159 5.015625,22.773438 C2.6163816,19.232715 '
    '1,15.953538 1,13.5 C1,6.584596 6.584596,1 13.5,1 Z',
  );

  static const List<(double, double)> _shadow = [
    (10.5, 5.25002273), (10.5, 5.25002273), (9.5, 4.77275007), //
    (8.5, 4.29549936), (7.5, 3.81822308), (6.5, 3.34094679), //
    (5.5, 2.86367051), (4.5, 2.38636864),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const black = Color(0xff000000);
    for (final (rx, ry) in _shadow) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(13.5, 34.80029008),
          width: 2 * rx,
          height: 2 * ry,
        ),
        Paint()..color = black.withValues(alpha: .04),
      );
    }
    const middle = Offset(13.5, 13.5);
    canvas
      ..drawPath(_shape, Paint()..color = color)
      ..drawPath(_edge, Paint()..color = black.withValues(alpha: .25))
      ..drawCircle(
        middle,
        5.4999962,
        Paint()..color = black.withValues(alpha: .25),
      )
      ..drawCircle(middle, 5.4999962, Paint()..color = const Color(0xffffffff));
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => oldDelegate.color != color;
}

/// `.maplibregl-popup-content` (Map.tsx:94), at most 240px wide
/// (`Popup`'s `maxWidth`).
class _Popup extends StatelessWidget {
  const _Popup({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    // A click on it is not one on the map.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.color(A2uiColorToken.surfaceElevated),
            borderRadius: BorderRadius.circular(6),
            boxShadow: theme.shadow(A2uiShadowToken.sm),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                color: theme.color(A2uiColorToken.textDefault),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a popup of `offset: 24` goes round its [point] (popup.ts:650-686):
/// above it, or on the side the map has room for.
class _PopupPlace extends SingleChildLayoutDelegate {
  const _PopupPlace(this.point);

  final Offset point;

  static const double _offset = 24;

  /// `Math.round(24 / Math.SQRT2)`.
  static const double _corner = 17;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final (width, height) = (childSize.width, childSize.height);
    final isUnder = point.dy - _offset < height;
    final isOver = !isUnder && point.dy > size.height - height;
    final isRight = point.dx < width / 2;
    final isLeft = !isRight && point.dx > size.width - width / 2;
    final isBeside = isRight || isLeft;
    final Offset at;
    if (!isUnder && !isOver && isBeside) {
      // `left` or `right`: beside the place.
      at = Offset(
        isRight ? point.dx + _offset : point.dx - _offset - width,
        point.dy - height / 2,
      );
    } else {
      final gap = isBeside ? _corner : _offset;
      at = Offset(
        isRight
            ? point.dx + _corner
            : isLeft
            ? point.dx - _corner - width
            : point.dx - width / 2,
        isUnder ? point.dy + gap : point.dy - gap - height,
      );
    }
    return Offset(at.dx.roundToDouble(), at.dy.roundToDouble());
  }

  @override
  bool shouldRelayout(_PopupPlace oldDelegate) => oldDelegate.point != point;
}

/// The line through the places (Map.tsx:276-281), in each copy of the world
/// that shows.
class _RoutePainter extends CustomPainter {
  const _RoutePainter({required this.camera, required this.points});

  final MercatorCamera camera;
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Path();
    for (var copy = -1; copy <= 1; copy++) {
      for (var i = 0; i < points.length; i++) {
        final at = size.center(
          (points[i] + Offset(copy.toDouble(), 0) - camera.center) *
              camera.world,
        );
        if (i == 0) {
          line.moveTo(at.dx, at.dy);
        } else {
          line.lineTo(at.dx, at.dy);
        }
      }
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        // `"line-color": "#0285ff", "line-width": 3` (Map.tsx:280).
        ..color = const Color(0xff0285ff)
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      oldDelegate.camera != camera || !listEquals(oldDelegate.points, points);
}

/// `.maplibregl-ctrl-attrib` (Map.tsx:97-98): the basemap's credit over the
/// map's lower right corner.
class _Credit extends StatelessWidget {
  const _Credit(this.parts);

  final List<({String text, String? url})> parts;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final style = TextStyle(
      color: theme.color(A2uiColorToken.textSecondary),
      fontSize: 10,
      height: 1.2,
    );
    return Align(
      alignment: Alignment.bottomRight,
      child: ColoredBox(
        color: theme.color(A2uiColorToken.surface).withValues(alpha: .7),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text.rich(
            TextSpan(
              children: [
                for (final part in parts)
                  if (part.url case final url?)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: Activatable(
                        onActivate: () => unawaited(openSafeUrl(context, url)),
                        ringColor: A2uiColorToken.outlineRing,
                        ringOffset: 0,
                        child: Text(
                          part.text,
                          // The line scales the box it is in.
                          textScaler: TextScaler.noScaling,
                          style: style.copyWith(
                            decoration: TextDecoration.underline,
                            decorationColor: style.color,
                          ),
                        ),
                      ),
                    )
                  else
                    TextSpan(text: part.text),
              ],
            ),
            style: style,
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/Map.tsx
