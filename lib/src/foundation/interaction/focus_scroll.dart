// `element.focus()`: what code focuses scrolls into view, as Chromium
// 159.0.8154.13 does it (BSD, read, never ported as code): third_party/blink/
// renderer/core/dom/element.cc:9034-9056 (`UpdateSelectionOnFocus`), core/
// scroll/scroll_alignment.cc:51-58 (`CenterIfNeeded`) and core/scroll/
// scroll_into_view_util.cc:536-557, :818-938. The one home of the rule: every
// focus that code moves goes through it.

import 'dart:async';

import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// `element.focus()`: [node] takes the focus, and the scroll boxes around it
/// bring it into view, at once.
///
/// A box out of sight goes to the middle, one cut at the top or bottom to the
/// nearer edge; one cut at a side, or wholly in sight, stays.
void focusAndShow(FocusNode node) {
  node.requestFocus();
  final context = node.context;
  if (context == null || !context.mounted) return;
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return;
  var target = box;
  var rect = Offset.zero & box.size;
  for (
    var scrollable = Scrollable.maybeOf(context);
    scrollable != null;
    scrollable = Scrollable.maybeOf(scrollable.context)
  ) {
    final viewport = RenderAbstractViewport.maybeOf(target.parent);
    final position = scrollable.position;
    if (viewport is! RenderBox ||
        !position.hasPixels ||
        !position.hasViewportDimension) {
      return;
    }
    final view = position.viewportDimension;
    // Where the scroll brings the box's start to the start of the view, and
    // its end to the view's end.
    final toStart = viewport!.getOffsetToReveal(target, 0, rect: rect).offset;
    final toEnd = viewport.getOffsetToReveal(target, 1, rect: rect).offset;
    final extent = view - (toStart - toEnd);
    final at = position.pixels;
    final vertical = position.axis == Axis.vertical;
    final double wanted;
    if ((at <= toStart && at >= toEnd) || (at >= toStart && at <= toEnd)) {
      wanted = at;
    } else if (at >= toStart + extent || at + view <= toStart) {
      wanted = (toStart + toEnd) / 2;
    } else if (vertical) {
      wanted = (at < toStart) == (extent < view) ? toEnd : toStart;
    } else {
      wanted = at;
    }
    final offset = wanted.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    // The box as the view will show it: the boxes around scroll to that.
    final inView = MatrixUtils.transformRect(
      target.getTransformTo(viewport),
      rect,
    );
    final moved = axisDirectionIsReversed(position.axisDirection)
        ? offset - at
        : at - offset;
    rect = inView.shift(vertical ? Offset(0, moved) : Offset(moved, 0));
    if (offset != at) position.jumpTo(offset);
    target = viewport as RenderBox;
  }
}

/// What a press outside the text field of [node] does to its focus: takes it
/// away, unless the press gave it to the control under it. A field's
/// `onTapOutside`.
///
/// Flutter's own (3.47.9, widgets/editable_text.dart:6876-6907, whose rule
/// for a touch in a native mobile app is kept: the field and its keyboard
/// stay) drops the focus at once, and with it the pressed control's request.
void blurAfterPress(FocusNode node, PointerDownEvent event) {
  final mobile = switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => true,
    _ => false,
  };
  if (mobile && !kitIsWeb && event.kind == PointerDeviceKind.touch) return;
  scheduleMicrotask(() {
    if (node.hasPrimaryFocus) node.unfocus();
  });
}

// PORT STATUS: confidence=medium todos=0 upstream=chromium@159.0.8154.13 third_party/blink/renderer/core/dom/element.cc, core/scroll/scroll_alignment.cc, core/scroll/scroll_into_view_util.cc
