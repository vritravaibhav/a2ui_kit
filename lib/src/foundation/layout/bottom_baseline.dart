import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A box whose baseline on a line is its bottom edge, whatever it holds: one
/// whose `overflow` is not `visible` has its bottom margin edge for its
/// baseline (CSS 2.1 section 10.8.1, `vertical-align: baseline`), and so has
/// one without text, such as a checkbox. Measured or laid out alike, where
/// a scroll view or a [CustomPaint] inside answers no dry baseline and would
/// throw in a parent's measuring (a Text's line in a Row or a table cell).
class BottomBaseline extends SingleChildRenderObjectWidget {
  /// Gives [child]'s box its bottom edge for its baseline.
  const BottomBaseline({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderOwnBaseline(null);
}

/// Gives a box a baseline [distance] pixels under its top edge, which may be
/// one below its bottom edge. Flutter's own `Baseline` moves its child's
/// baseline there instead, and a child with none counts from its bottom edge.
class OwnBaseline extends SingleChildRenderObjectWidget {
  /// Gives [child]'s box a baseline [distance] pixels under its top.
  const OwnBaseline({required this.distance, required super.child, super.key});

  /// How far the baseline is under the top edge.
  final double distance;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderOwnBaseline(distance);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderOwnBaseline renderObject,
  ) => renderObject.distance = distance;
}

/// The render object of [BottomBaseline] and [OwnBaseline].
class RenderOwnBaseline extends RenderProxyBox {
  /// A box with its baseline [distance] pixels under its top.
  RenderOwnBaseline(this._distance);

  double? _distance;

  /// How far the baseline is under the top edge; null is the bottom edge.
  double? get distance => _distance;
  set distance(double? value) {
    if (value == _distance) return;
    _distance = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _distance ?? size.height;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline _) =>
      _distance ?? getDryLayout(constraints).height;
}

// PORT STATUS: confidence=high todos=0 upstream=none
