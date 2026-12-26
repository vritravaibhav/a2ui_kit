// An absolutely placed box over the page (CSS `position: absolute` with a
// `z-index` in a `position: relative` root), as CopilotKit's Popover and
// Tooltip draw one (react-core standard/feedback.tsx:313-397, text.tsx:
// 504-546).
//
// In the DOM the box is a child of its root: hovering or pressing it is
// hovering or pressing the root. In Flutter a box outside its parent's box
// takes no hit and a scroll view clips it, so it is drawn in the nearest
// Overlay instead (as the Citation's card is, inventory INV-360), and the
// root's pointer rules are put on it by hand ([OverlayRoot]).

import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:flutter/material.dart' show SelectionArea;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The root element of an anchored box: what a press is outside of, and
/// what the mouse enters and leaves, boxes drawn in the Overlay included.
class OverlayRoot extends InheritedWidget {
  /// A root with the tap region group [tapGroup] and the [hover] of the
  /// mouse over it, inside [outer].
  const OverlayRoot({
    required this.tapGroup,
    required this.outer,
    required super.child,
    this.hover,
    super.key,
  });

  /// [child] outside every root around it: a dialog in a portal of its own.
  const OverlayRoot.portal({required super.child, super.key})
    : tapGroup = null,
      outer = null,
      hover = null;

  /// The [TapRegion.groupId] of the root and its boxes; null for a portal,
  /// which is no root.
  final Object? tapGroup;

  /// The mouse over the root and its boxes, when the root listens to it.
  final HoverGroup? hover;

  /// The root around this one.
  final OverlayRoot? outer;

  /// The nearest root around [context].
  static OverlayRoot? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OverlayRoot>();

  /// [child], a box drawn in the Overlay from [context], as the DOM has it:
  /// a descendant of every root around [context]. A press on it is a press
  /// inside them, and the mouse over it is over them.
  static Widget within(BuildContext context, Widget child) {
    var box = child;
    for (var root = of(context); root != null; root = root.outer) {
      if (root.tapGroup case final group?) {
        box = TapRegion(groupId: group, child: box);
      }
      if (root.hover case final hover?) box = hover.region(box);
    }
    return box;
  }

  /// Whether [event] pressed an open menu, a Select's: a browser's
  /// `<select>` popup is no part of the document, so a press on it is no
  /// `pointerdown` outside a root.
  static bool pressedMenu(PointerDownEvent event) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    return result.path.any(
      (entry) => switch (entry.target) {
        RenderTapRegion(:final groupId) => groupId is MenuController,
        _ => false,
      },
    );
  }

  @override
  bool updateShouldNotify(OverlayRoot oldWidget) => false;
}

/// The mouse over a root element, the boxes it draws in the Overlay
/// included: `mouseenter` and `mouseleave` (a touch gives neither here).
class HoverGroup {
  /// Calls [onEnter] as the mouse comes over any region from outside them
  /// all, and [onLeave] as it leaves them all.
  HoverGroup({required this.onEnter, required this.onLeave});

  /// `mouseenter`.
  final VoidCallback onEnter;

  /// `mouseleave`.
  final VoidCallback onLeave;

  int _regions = 0;
  bool _over = false;

  /// [child] as a part of the root.
  Widget region(Widget child) => _HoverRegion(group: this, child: child);

  void _enter() {
    _regions++;
    if (_over) return;
    _over = true;
    onEnter();
  }

  void _exit() {
    _regions--;
    // From one part straight onto another: Flutter tells the exit first,
    // and the root was never left.
    scheduleMicrotask(() {
      if (_regions > 0 || !_over) return;
      _over = false;
      onLeave();
    });
  }
}

class _HoverRegion extends StatefulWidget {
  const _HoverRegion({required this.group, required this.child});

  final HoverGroup group;
  final Widget child;

  @override
  State<_HoverRegion> createState() => _HoverRegionState();
}

class _HoverRegionState extends State<_HoverRegion> {
  bool _over = false;

  void _exit() {
    if (!_over) return;
    _over = false;
    widget.group._exit();
  }

  @override
  void dispose() {
    // A region that goes away under the mouse tells no exit.
    _exit();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      if (_over) return;
      _over = true;
      widget.group._enter();
    },
    onExit: (_) => _exit(),
    child: widget.child,
  );
}

/// Shows [builder]'s widget in the Overlay for as long as it is mounted;
/// it takes no space where it stands. It goes on top of what the Overlay
/// showed before, as the newest box.
class OverlayBox extends StatefulWidget {
  /// Shows [builder]'s widget in the nearest Overlay, or as a [modal] one.
  const OverlayBox({required this.builder, this.modal = false, super.key});

  /// Builds the box, laid out over the whole Overlay.
  final OverlayChildLayoutBuilder builder;

  /// Whether the box goes into the root Overlay, over every route's page,
  /// and takes everything below it from screen readers (`aria-modal`).
  final bool modal;

  @override
  State<OverlayBox> createState() => _OverlayBoxState();
}

class _OverlayBoxState extends State<OverlayBox> {
  final OverlayPortalController _controller = OverlayPortalController();
  final GlobalKey<State<OverlayPortal>> _portal = GlobalKey(
    debugLabel: 'a2ui overlay portal',
  );

  /// Holds a [OverlayBox.modal] box's place in the reading order.
  ///
  /// Flutter reads an overlay box where its portal is, and drops it with the
  /// portal: a box that hides the page would hide itself. The portal names
  /// that place by its State (`traversalParentIdentifier`), so a node of the
  /// same name above the box stands in for it.
  OverlayEntry? _place;

  @override
  void initState() {
    super.initState();
    _controller.show();
    if (!widget.modal) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final place = _place = OverlayEntry(
        builder: (context) => Align(
          alignment: Alignment.topLeft,
          child: Semantics(
            container: true,
            traversalParentIdentifier: _portal.currentState,
            child: const SizedBox.square(dimension: 1),
          ),
        ),
      );
      Overlay.of(context, rootOverlay: true).insert(place);
    });
  }

  @override
  void dispose() {
    _place
      ?..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: widget.modal,
    child: SizedBox.shrink(
      // The box is read where its portal is, and not at all with an empty
      // one: a pixel, which takes no room.
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 1,
        maxWidth: 1,
        minHeight: 1,
        maxHeight: 1,
        child: OverlayPortal.overlayChildLayoutBuilder(
          key: _portal,
          controller: _controller,
          overlayLocation: widget.modal
              ? OverlayChildLocation.rootOverlay
              : OverlayChildLocation.nearestOverlay,
          overlayChildBuilder: (context, info) {
            final box = widget.builder(context, info);
            return widget.modal ? BlockSemantics(child: box) : box;
          },
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

/// The side of its anchor an [AnchoredBox] sits on.
enum AnchorSide {
  /// Above it.
  top,

  /// To its right.
  right,

  /// Below it.
  bottom,

  /// To its left.
  left;

  /// Whether the box sits above or below its anchor.
  bool get isVertical => this == top || this == bottom;

  /// The other side of the anchor.
  AnchorSide get opposite => switch (this) {
    top => bottom,
    right => left,
    bottom => top,
    left => right,
  };
}

/// Where along the side of its anchor an [AnchoredBox] sits.
enum AnchorAlign {
  /// At its left or top edge.
  start,

  /// In its middle.
  center,

  /// At its right or bottom edge.
  end,
}

/// Places [child] in an Overlay beside [anchor], its root's box in the
/// Overlay's coordinates, as CSS places an absolutely positioned box in its
/// containing block.
///
/// Where the Overlay would cut it, the box moves to the other side when it
/// fits there, then along the Overlay's edge, and it is at most as large as
/// the Overlay: a browser lets the page scroll to it instead, which an
/// Overlay cannot (inventory INV-360).
class AnchoredBox extends SingleChildRenderObjectWidget {
  /// Places [child] [offset] pixels off [side] of [anchor].
  const AnchoredBox({
    required this.anchor,
    required this.side,
    required this.align,
    required Widget super.child,
    this.offset = 0,
    this.bridge = false,
    this.width,
    this.minWidth = 0,
    this.maxContentWidth,
    this.fontSize = 16,
    super.key,
  });

  /// The root's box.
  final Rect anchor;

  /// The side the box sits on.
  final AnchorSide side;

  /// Where along the side it sits.
  final AnchorAlign align;

  /// The gap between the root and the box.
  final double offset;

  /// Whether the pointer over the gap is over the box: the gap is the box's
  /// padding, not its margin.
  final bool bridge;

  /// `width`, a percentage of the root's; null is `auto`.
  final A2uiLength? width;

  /// `min-width`.
  final double minWidth;

  /// With a value, `width: max-content` and this `max-width`; else an `auto`
  /// width shrinks to fit the space the root leaves (CSS 2.1 section
  /// 10.3.7).
  final double? maxContentWidth;

  /// The font size `em` widths resolve against.
  final double fontSize;

  @override
  RenderAnchoredBox createRenderObject(BuildContext context) =>
      RenderAnchoredBox(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderAnchoredBox renderObject,
  ) => renderObject.style = this;
}

/// The render object of [AnchoredBox].
class RenderAnchoredBox extends RenderShiftedBox {
  /// Lays its child out by [style].
  RenderAnchoredBox(this._style) : super(null);

  AnchoredBox _style;

  /// How the box is placed.
  AnchoredBox get style => _style;
  set style(AnchoredBox value) {
    final old = _style;
    _style = value;
    if (old.anchor != value.anchor ||
        old.side != value.side ||
        old.align != value.align ||
        old.offset != value.offset ||
        old.width != value.width ||
        old.minWidth != value.minWidth ||
        old.maxContentWidth != value.maxContentWidth ||
        old.fontSize != value.fontSize) {
      markNeedsLayout();
    }
  }

  /// The side the box was put on.
  late AnchorSide _side;

  double _width(RenderBox child) {
    final anchor = _style.anchor;
    final given = _style.width?.resolve(
      percentBase: anchor.width,
      fontSize: _style.fontSize,
    );
    if (given != null) return math.max(given, _style.minWidth);
    final content = child.getMaxIntrinsicWidth(double.infinity);
    final limit = _style.maxContentWidth;
    if (limit != null) return math.min(content, limit);
    // The space `left: 0`, `left: 50%` or `right: 0` leaves in the root;
    // beside the root (`left: 100%`, `right: 100%`) there is none.
    final available = !_style.side.isVertical
        ? 0.0
        : _style.align == AnchorAlign.center
        ? anchor.width / 2
        : anchor.width;
    final fits = math.min(
      math.max(child.getMinIntrinsicWidth(double.infinity), available),
      content,
    );
    return math.max(fits, _style.minWidth);
  }

  double _start(AnchorSide side, Size box) {
    final Rect(:left, :top, :right, :bottom) = _style.anchor;
    return switch (side) {
      AnchorSide.bottom => bottom + _style.offset,
      AnchorSide.top => top - _style.offset - box.height,
      AnchorSide.right => right + _style.offset,
      AnchorSide.left => left - _style.offset - box.width,
    };
  }

  static double _inside(double start, double extent, double limit) =>
      math.max(0, math.min(start, limit - extent));

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    child.layout(
      BoxConstraints(
        maxHeight: size.height,
      ).tighten(width: math.min(_width(child), size.width)),
      parentUsesSize: true,
    );
    final box = child.size;
    final anchor = _style.anchor;
    bool fits(AnchorSide side) {
      final start = _start(side, box);
      final end = start + (side.isVertical ? box.height : box.width);
      return start >= 0 && end <= (side.isVertical ? size.height : size.width);
    }

    _side = !fits(_style.side) && fits(_style.side.opposite)
        ? _style.side.opposite
        : _style.side;
    double along(double from, double to, double extent) =>
        switch (_style.align) {
          AnchorAlign.start => from,
          AnchorAlign.center => (from + to - extent) / 2,
          AnchorAlign.end => to - extent,
        };
    final x = _side.isVertical
        ? along(anchor.left, anchor.right, box.width)
        : _start(_side, box);
    final y = _side.isVertical
        ? _start(_side, box)
        : along(anchor.top, anchor.bottom, box.height);
    (child.parentData! as BoxParentData).offset = Offset(
      _inside(x, box.width, size.width),
      _inside(y, box.height, size.height),
    );
  }

  /// The gap between the root and the box, when it belongs to the box.
  Rect? _gap(Rect box) {
    if (!_style.bridge || _style.offset <= 0) return null;
    final offset = _style.offset;
    return switch (_side) {
      AnchorSide.top => Rect.fromLTWH(box.left, box.bottom, box.width, offset),
      AnchorSide.bottom => Rect.fromLTWH(
        box.left,
        box.top - offset,
        box.width,
        offset,
      ),
      AnchorSide.left => Rect.fromLTWH(box.right, box.top, offset, box.height),
      AnchorSide.right => Rect.fromLTWH(
        box.left - offset,
        box.top,
        offset,
        box.height,
      ),
    };
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    final offset = (child.parentData! as BoxParentData).offset;
    final box = offset & child.size;
    if (!(_gap(box)?.contains(position) ?? false)) {
      return super.hitTestChildren(result, position: position);
    }
    // The gap is the box's padding: over it, the pointer is on the box's
    // near edge.
    return result.addWithPaintOffset(
      offset: offset,
      position: position,
      hitTest: (result, transformed) => child.hitTest(
        result,
        position: Offset(
          transformed.dx.clamp(0, math.max(0, child.size.width - .1)),
          transformed.dy.clamp(0, math.max(0, child.size.height - .1)),
        ),
      ),
    );
  }
}

/// The box in the coordinates of [info]'s Overlay of the element at
/// [root], an ancestor of the portal at [portal]; null while either has no
/// box.
Rect? anchorRectOf(
  BuildContext? root,
  BuildContext portal,
  OverlayChildLayoutInfo info,
) {
  final rootBox = root?.findRenderObject();
  final portalBox = portal.findRenderObject();
  if (rootBox is! RenderBox || portalBox is! RenderBox || !rootBox.hasSize) {
    return null;
  }
  final toRoot = portalBox.getTransformTo(rootBox);
  if (toRoot.invert() == 0) return null;
  return MatrixUtils.transformRect(
    info.childPaintTransform.multiplied(toRoot),
    Offset.zero & rootBox.size,
  );
}

/// Builds an Overlay's content with the edges of that Overlay the on-screen
/// keyboard covers. The page's own `MediaQuery` does not say: a `Scaffold`
/// takes the keyboard out of its body's, which it has shrunk.
class OverlayInsets extends StatefulWidget {
  /// Builds with the insets of the nearest Overlay, or of the [root] one.
  const OverlayInsets({required this.builder, this.root = false, super.key});

  /// Whether the content is in the root Overlay.
  final bool root;

  /// Builds the content.
  final Widget Function(BuildContext context, EdgeInsets insets) builder;

  @override
  State<OverlayInsets> createState() => _OverlayInsetsState();
}

class _OverlayInsetsState extends State<OverlayInsets>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeMetrics() => setState(() {});

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    Overlay.of(context, rootOverlay: widget.root).context
            .getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .viewInsets ??
        EdgeInsets.zero,
  );
}

/// [child], drawn in an Overlay, with its text selectable on its own when
/// the page's text is: a [SelectionArea] around the surface cannot select
/// text that is drawn outside it.
class OverlaySelection extends StatefulWidget {
  /// Gives [child] a selection of its own.
  const OverlaySelection({required this.child, super.key});

  /// The overlay's content.
  final Widget child;

  @override
  State<OverlaySelection> createState() => _OverlaySelectionState();
}

class _OverlaySelectionState extends State<OverlaySelection> {
  // No tab stop: a browser's selection takes no focus.
  final FocusNode _node = FocusNode(
    debugLabel: 'a2ui overlay selection',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer.maybeOf(context) == null
      ? widget.child
      : SelectionArea(focusNode: _node, child: widget.child);
}

/// Whether an element around [context] hides its content from assistive
/// technologies: an Overlay's content is no part of its subtree there, as
/// it is in the DOM.
bool hiddenFromSemantics(BuildContext context) {
  var hidden = false;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is ExcludeSemantics && widget.excluding) hidden = true;
    return !hidden;
  });
  return hidden;
}

/// Runs [afterFrame] after every frame while the widget is mounted, as a
/// `MutationObserver` runs after the DOM below it changed; it asks for no
/// frame of its own.
mixin AfterEachFrame<T extends StatefulWidget> on State<T> {
  /// Looks at what the frame built.
  void afterFrame();

  void _next(Duration _) {
    if (!mounted) return;
    afterFrame();
    WidgetsBinding.instance.addPostFrameCallback(_next);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_next);
  }
}

/// The text a screen reader reads of the elements below [root] (what
/// `aria-labelledby` and `aria-describedby` take from the element they
/// name): each element's semantic label, or its text.
String accessibleTextOf(Element root) {
  final parts = <String>[];
  void visit(Element element) {
    final widget = element.widget;
    if (widget is ExcludeSemantics && widget.excluding) return;
    if (widget is Semantics) {
      final label = widget.properties.label;
      if (label != null && label.isNotEmpty) parts.add(label);
    }
    if (widget is RichText) {
      final text = widget.text.toPlainText(includePlaceholders: false).trim();
      if (text.isNotEmpty) parts.add(text);
    }
    element.visitChildren(visit);
  }

  root.visitChildren(visit);
  return parts.join(' ');
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/feedback.tsx, packages/react-core/src/v2/generative-ui/standard/text.tsx
