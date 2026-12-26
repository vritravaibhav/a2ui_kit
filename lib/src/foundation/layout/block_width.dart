// The width of a block in its containing block (CSS 2.1, section 10.3.3 and
// 10.4): what a component's own `width`, `min-width` and `max-width` leave
// of the width its place offers.

import 'dart:math' as math;

import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Gives [child] its own CSS width where its place (a List's row, a Grid's
/// cell, the surface) would stretch it: at the start of that place, which it
/// still fills.
///
/// A percentage is of the place's width. A child without a width of its own,
/// and one in a place that leaves its width open, stays as it is. So does one
/// that asks for more than there is: it takes the place's width, as nothing
/// scrolls to what a browser would let run over the edge.
class CssBlockWidth extends SingleChildRenderObjectWidget {
  /// Lays [child] out at [width], within [minWidth] and [maxWidth].
  const CssBlockWidth({
    required Widget super.child,
    this.width,
    this.minWidth,
    this.maxWidth,
    super.key,
  });

  /// `width`; null is `auto`: the whole place.
  final A2uiLength? width;

  /// `min-width`.
  final A2uiLength? minWidth;

  /// `max-width`; null is `none`.
  final A2uiLength? maxWidth;

  @override
  RenderCssBlockWidth createRenderObject(BuildContext context) =>
      RenderCssBlockWidth(
        width: width,
        minWidth: minWidth,
        maxWidth: maxWidth,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCssBlockWidth renderObject,
  ) => renderObject
    ..width = width
    ..minWidth = minWidth
    ..maxWidth = maxWidth
    ..textDirection = Directionality.of(context);
}

/// The render object of [CssBlockWidth].
class RenderCssBlockWidth extends RenderShiftedBox {
  /// A block of [width], within [minWidth] and [maxWidth].
  RenderCssBlockWidth({
    required A2uiLength? width,
    required A2uiLength? minWidth,
    required A2uiLength? maxWidth,
    required TextDirection textDirection,
  }) : _width = width,
       _minWidth = minWidth,
       _maxWidth = maxWidth,
       _textDirection = textDirection,
       super(null);

  A2uiLength? _width;

  /// `width`.
  A2uiLength? get width => _width;
  set width(A2uiLength? value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  A2uiLength? _minWidth;

  /// `min-width`.
  A2uiLength? get minWidth => _minWidth;
  set minWidth(A2uiLength? value) {
    if (value == _minWidth) return;
    _minWidth = value;
    markNeedsLayout();
  }

  A2uiLength? _maxWidth;

  /// `max-width`.
  A2uiLength? get maxWidth => _maxWidth;
  set maxWidth(A2uiLength? value) {
    if (value == _maxWidth) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;

  /// The direction whose start the block sits at.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  double _widthIn(double place) {
    if (!place.isFinite) return place;
    double? of(A2uiLength? length) => length?.resolve(percentBase: place);
    final most = math.min(of(_width) ?? place, of(_maxWidth) ?? place);
    return math.min(place, math.max(most, of(_minWidth) ?? 0));
  }

  BoxConstraints _inner(BoxConstraints constraints) {
    if (!constraints.hasTightWidth) return constraints;
    final width = _widthIn(constraints.maxWidth);
    return constraints.copyWith(minWidth: width, maxWidth: width);
  }

  // A percentage adds nothing to what a place measures its width from.
  double _measured(double content) {
    double? of(A2uiLength? length) => length?.resolve();
    final most = math.min(
      of(_width) ?? content,
      of(_maxWidth) ?? double.infinity,
    );
    return math.max(most, of(_minWidth) ?? 0);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _measured(child?.getMinIntrinsicWidth(height) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _measured(child?.getMaxIntrinsicWidth(height) ?? 0);

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(_widthIn(width)) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(_widthIn(width)) ?? 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    child?.getDryLayout(_inner(constraints)) ?? Size.zero,
  );

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_inner(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    (child.parentData! as BoxParentData).offset = Offset(
      _textDirection == TextDirection.rtl ? size.width - child.size.width : 0,
      0,
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=none
