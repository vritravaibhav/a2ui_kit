import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/map/cooperative_map.dart';
import 'package:a2ui_kit/src/foundation/map/map_tiles.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/text_styles.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One marker of a Map: its place and its `category`.
typedef _Marker = ({MapPlace place, String? category});

/// Whether a marker at [lat], [lng] can be placed: CopilotKit's
/// `isValidMarker` (Map.tsx:146-147), finite coordinates.
bool isValidMarker({required double? lat, required double? lng}) =>
    lat != null && lng != null && lat.isFinite && lng.isFinite;

/// The standard `Map` (Map.tsx:177-386): a street map, `height` pixels (240)
/// high, with a pin for each of its `markers`.
///
/// A click on a pin shows its label and writes it to `selected`. With two or
/// more markers the map shows them all, no nearer than `zoom` (14); with
/// fewer it looks at `center`, or the marker, from `zoom` (10 for one marker,
/// 1 for none). `route` joins the markers in order. The map is in a page
/// that scrolls: the wheel alone and one finger move the page, and Ctrl (⌘
/// on a Mac) with the wheel, a pinch, two fingers, a drag of the mouse, a
/// double click and the keyboard move the map.
///
/// The places are also a list of buttons, which a screen reader reads in the
/// map's stead and which shows under the map while the keyboard is in it. A
/// marker without finite coordinates is left out; a latitude past 90°, which
/// MapLibre refuses, shows the list in the map's place.
///
/// The basemap is `A2uiMapTiles.standardStyleUri` (OpenFreeMap Positron), or
/// `standardDarkStyleUri` in a dark theme. Documented difference (README):
/// the map does not turn or tilt.
Widget buildMap(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = MapProps(props);
  final center = view.center;
  final lat = ComponentProps.asNumber(center?['lat']);
  final lng = ComponentProps.asNumber(center?['lng']);
  return _MapView(
    markers: [for (final item in view.markers) ?_markerOf(item)],
    selected: view.selected,
    route: view.route ?? false,
    zoom: view.zoom,
    center: isValidMarker(lat: lat, lng: lng) ? (lat: lat!, lng: lng!) : null,
    height: view.height.isFinite ? math.max(0, view.height) : 240,
    write: valueWriter(node, props, 'selected'),
  );
}

_Marker? _markerOf(Object? item) {
  final marker = ComponentProps.unwrap(item);
  if (marker is! Map) return null;
  final lat = ComponentProps.asNumber(marker['lat']);
  final lng = ComponentProps.asNumber(marker['lng']);
  if (!isValidMarker(lat: lat, lng: lng)) return null;
  return (
    place: MapPlace(
      label: ComponentProps.asString(marker['label']) ?? '',
      lat: lat!,
      lng: lng!,
    ),
    category: ComponentProps.asString(marker['category']),
  );
}

class _MapView extends StatefulWidget {
  const _MapView({
    required this.markers,
    required this.selected,
    required this.route,
    required this.zoom,
    required this.center,
    required this.height,
    required this.write,
  });

  final List<_Marker> markers;
  final String? selected;
  final bool route;
  final double? zoom;
  final ({double lat, double lng})? center;
  final double height;
  final bool Function(Object? value)? write;

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  late String? _selected = widget.selected;

  /// Whether the user picked on a Map whose `selected` is a literal or
  /// unset: the pick then wins over it, as CopilotKit's local overrides do.
  bool _edited = false;

  /// Whether the focus is in the list of places.
  bool _isInList = false;

  @override
  void didUpdateWidget(_MapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.write != null ||
        (!_edited && widget.selected != oldWidget.selected)) {
      _selected = widget.selected;
    }
  }

  void _select(String label) {
    final write = widget.write;
    if (write == null) {
      _edited = true;
    } else if (!write(label)) {
      return;
    }
    setState(() => _selected = label);
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final radius = theme.radius('lg') ?? 12;
    final tiles =
        A2uiKitScope.maybeOf(context)?.options.mapTiles ??
        A2uiMapTiles.openFreeMap;
    // `new LngLat` throws for these (maplibre-gl 5.24.0 src/geo/lng_lat.ts),
    // so Map.tsx:287-292 falls back on the list.
    final center = widget.center;
    final isFallback = [
      if (center != null) center.lat,
      for (final marker in widget.markers) marker.place.lat,
    ].any((lat) => lat.abs() > 90);
    // A block box, `overflow: hidden`: the map, then the list.
    return Container(
      decoration: BoxDecoration(
        color: theme.color(A2uiColorToken.surfaceSecondary),
        border: Border.all(color: theme.color(A2uiColorToken.borderDefault)),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(math.max(0, radius - 1)),
        child: FocusTraversalGroup(
          // The document's order: the map, then the list.
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isFallback)
                ReplacedBox(
                  sizing: ReplacedSizing(
                    width: const A2uiLength.percent(1),
                    height: A2uiLength.px(widget.height),
                  ),
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(0),
                    child: CooperativeMap(
                      places: [
                        for (final marker in widget.markers) marker.place,
                      ],
                      center: center,
                      zoom: widget.zoom,
                      route: widget.route,
                      tiles: tiles,
                      styleUri: theme.brightness == Brightness.dark
                          ? tiles.standardDarkStyleUri
                          : tiles.standardStyleUri,
                      onPick: (place) => _select(place.label),
                    ),
                  ),
                ),
              _Collapsed(
                key: const ValueKey('places'),
                collapsed: !isFallback && !_isInList,
                lift: widget.height,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: FocusTraversalGroup(
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      includeSemantics: false,
                      onFocusChange: (value) =>
                          setState(() => _isInList = value),
                      child: _places(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `<ul aria-label="Map places">` (Map.tsx:327-383).
  Widget _places(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final gap = theme.space(2);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.height),
      child: SingleChildScrollView(
        primary: false,
        padding: EdgeInsets.all(theme.space(3)),
        // Inside the scroll view, whose own node would come between the
        // list and its items.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.list,
          label: 'Map places',
          child: CssFlex(
            flex: A2uiFlexStyle(rowGap: gap, columnGap: gap),
            children: [
              for (final marker in widget.markers)
                CssFlexItem(
                  style: A2uiFlexItemStyle.normal,
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    role: SemanticsRole.listItem,
                    child: _place(context, marker),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _place(BuildContext context, _Marker marker) {
    final theme = A2uiKitScope.themeOf(context);
    final (:label, :lat, :lng) = (
      label: marker.place.label,
      lat: marker.place.lat,
      lng: marker.place.lng,
    );
    final category = marker.category;
    final isSelected = _selected == label;
    final radius = BorderRadius.circular(theme.radius('md') ?? 8);
    final (em, lineHeight) = textScale(A2uiTextSize.xs);
    return Semantics(
      container: true,
      button: true,
      toggled: isSelected,
      child: Activatable(
        onActivate: () => _select(label),
        borderRadius: radius,
        child: CssFlex(
          flex: A2uiFlexStyle(
            direction: Axis.horizontal,
            align: A2uiAlign.baseline,
            rowGap: theme.space(2),
            columnGap: theme.space(2),
          ),
          box: A2uiBoxStyle(
            minHeight: const A2uiLength.px(24),
            padding: EdgeInsets.symmetric(
              horizontal: theme.space(2),
              vertical: theme.space(1),
            ),
            decoration: BoxDecoration(
              color: isSelected ? theme.backgroundColor('info') : null,
              borderRadius: radius,
            ),
          ),
          children: [
            CssFlexItem(
              style: A2uiFlexItemStyle.normal,
              child: Text(
                label,
                style: TextStyle(
                  color: theme.color(A2uiColorToken.textDefault),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            CssFlexItem(
              style: A2uiFlexItemStyle.normal,
              child: Text(
                // `+ 0`: JavaScript writes -0 as 0.
                '${(lat + 0).toStringAsFixed(4)}, '
                '${(lng + 0).toStringAsFixed(4)}'
                '${category == null || category.isEmpty ? '' : ' · $category'}',
                style: TextStyle(
                  color: theme.color(A2uiColorToken.textSecondary),
                  fontSize: baseFontSize(context) * em,
                  height: lineHeight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.a2ui-std-map-places[data-collapsed]:not(:focus-within)` (Map.tsx:104):
/// while [collapsed], [child] takes no room, is not drawn and not hit, but
/// stays there for the keyboard and for a screen reader, which finds it
/// [lift] pixels up, over the map.
class _Collapsed extends SingleChildRenderObjectWidget {
  const _Collapsed({
    required this.collapsed,
    required this.lift,
    required super.child,
    super.key,
  });

  final bool collapsed;
  final double lift;

  @override
  _RenderCollapsed createRenderObject(BuildContext context) =>
      _RenderCollapsed(collapsed: collapsed, lift: lift);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCollapsed renderObject,
  ) => renderObject
    ..collapsed = collapsed
    ..lift = lift;
}

class _RenderCollapsed extends RenderProxyBox {
  _RenderCollapsed({required bool collapsed, required double lift})
    : _collapsed = collapsed,
      _lift = lift;

  bool _collapsed;
  bool get collapsed => _collapsed;
  set collapsed(bool value) {
    if (value == _collapsed) return;
    _collapsed = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  double _lift;
  double get lift => _lift;
  set lift(double value) {
    if (value == _lift) return;
    _lift = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _collapsed ? 0 : super.computeMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _collapsed ? 0 : super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _collapsed ? 0 : super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _collapsed ? 0 : super.computeMaxIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _collapsed ? null : super.computeDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => _collapsed ? null : super.computeDryBaseline(constraints, baseline);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _collapsed
      ? constraints.constrain(Size(constraints.minWidth, 0))
      : super.computeDryLayout(constraints);

  @override
  void performLayout() {
    if (!_collapsed) {
      super.performLayout();
      return;
    }
    child?.layout(constraints);
    size = constraints.constrain(Size(constraints.minWidth, 0));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_collapsed) super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !_collapsed && super.hitTestChildren(result, position: position);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    if (_collapsed) transform.translateByDouble(0, -_lift, 0, 1);
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/Map.tsx, packages/shared/src/generative-ui/standard/map-helpers.ts
