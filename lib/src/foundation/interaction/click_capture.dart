// A click anywhere inside an element, heard before the control it lands on:
// React's `onClickCapture`, which CopilotKit's PopoverTrigger and Modal
// trigger use (react-core standard/feedback.tsx:293, :527-538). The control
// still does what it does on a click.
//
// Flutter has no click event. A pointer's click is a press and a release
// inside the element (a touch that did not move past the touch slop), seen
// by a Listener, which no gesture recogniser can take it from. The click a
// browser makes of Enter or Space on a button, or of a screen reader's
// press, has no pointer: the control tells the elements around it itself
// (ClickCapture.notify).

import 'dart:async';

import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart'
    show FocusVisibility;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Calls [onClick] for a click on anything inside [child], before the
/// control clicked acts, and lets the control act.
class ClickCapture extends StatefulWidget {
  /// Hears the clicks inside [child].
  const ClickCapture({required this.onClick, required this.child, super.key});

  /// Runs on a click, with the place the pointer clicked, in global
  /// coordinates, or null for a click that no pointer made.
  final void Function(Offset? position) onClick;

  /// The element.
  final Widget child;

  /// Tells every [ClickCapture] around [context] of a click no pointer made
  /// (Enter, Space, a screen reader's press), the outermost first, as the
  /// capture phase runs. A control calls it as it starts to act; for a
  /// pointer's click, which they have heard already, it does nothing.
  static void notify(BuildContext context) {
    final around = <_ClickCaptureState>[];
    var scope = context.getInheritedWidgetOfExactType<_ClickCaptureScope>();
    for (; scope != null; scope = scope.outer) {
      if (scope.state case final state?) around.add(state);
    }
    for (final state in around.reversed) {
      state._click(null);
    }
  }

  /// [child] outside every [ClickCapture] around it: the content of a
  /// dialog, which no click inside the dialog's trigger can be.
  static Widget outside({required Widget child}) =>
      _ClickCaptureScope(state: null, outer: null, child: child);

  @override
  State<ClickCapture> createState() => _ClickCaptureState();
}

class _ClickCaptureScope extends InheritedWidget {
  const _ClickCaptureScope({
    required this.state,
    required this.outer,
    required super.child,
  });

  final _ClickCaptureState? state;
  final _ClickCaptureScope? outer;

  @override
  bool updateShouldNotify(_ClickCaptureScope oldWidget) => false;
}

class _ClickCaptureState extends State<ClickCapture> {
  ({int pointer, Offset down, bool touch})? _press;

  /// Whether the click under way was heard: a control's tap runs in the
  /// same event as the release that made it.
  bool _heard = false;

  void _click(Offset? position) {
    if (_heard || !mounted) return;
    _heard = true;
    scheduleMicrotask(() => _heard = false);
    widget.onClick(position);
  }

  @override
  Widget build(BuildContext context) => _ClickCaptureScope(
    state: this,
    outer: context.getInheritedWidgetOfExactType<_ClickCaptureScope>(),
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        final touch = event.kind == PointerDeviceKind.touch;
        if (!touch && event.buttons != kPrimaryButton) return;
        _press = (pointer: event.pointer, down: event.position, touch: touch);
      },
      onPointerMove: (event) {
        final press = _press;
        if (press == null || press.pointer != event.pointer || !press.touch) {
          return;
        }
        // A finger that moves on scrolls the page: no click.
        if ((event.position - press.down).distance >
            FocusVisibility.touchTapSlop) {
          _press = null;
        }
      },
      onPointerUp: (event) {
        final press = _press;
        if (press == null || press.pointer != event.pointer) return;
        _press = null;
        // An element that went away under the pointer gets no click.
        if (!mounted) return;
        final box = context.findRenderObject();
        if (box is! RenderBox || !box.hasSize) return;
        if ((Offset.zero & box.size).contains(
          box.globalToLocal(event.position),
        )) {
          _click(event.position);
        }
      },
      onPointerCancel: (event) {
        if (_press?.pointer == event.pointer) _press = null;
      },
      child: widget.child,
    ),
  );
}

/// Enter and Space press a focused `<button>`, whatever the app's shortcuts
/// (Flutter's web ones give Enter to Material's buttons only) and whatever
/// scroll box it is in.
const Map<ShortcutActivator, Intent> buttonShortcuts = {
  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
};

/// The press of Enter or Space on an element that may hold other focusable
/// ones: it runs only while [node], the element's own, has the focus (a
/// field inside it types its spaces).
class OwnActivateAction extends CallbackAction<ActivateIntent> {
  /// Runs [activate] for the element of [node].
  OwnActivateAction(this.node, VoidCallback activate)
    : super(
        onInvoke: (_) {
          activate();
          return null;
        },
      );

  /// The element's focus node.
  final FocusNode node;

  @override
  bool isEnabled(ActivateIntent intent) => node.hasPrimaryFocus;
}

/// The controls inside an element, read from the semantics their widgets
/// declare: what `trigger.querySelector(CONTROL)` and
/// `target.closest(CONTROL)` find in the DOM (feedback.tsx:406-415).
abstract final class ControlsInside {
  static bool _isControl(SemanticsProperties properties) =>
      (properties.button ?? false) ||
      (properties.link ?? false) ||
      (properties.textField ?? false) ||
      (properties.slider ?? false) ||
      properties.checked != null ||
      properties.toggled != null ||
      properties.enabled != null;

  /// Whether an element below [root] is a control, enabled or not, or takes
  /// the keyboard focus.
  static bool any(Element root) {
    var found = false;
    void visit(Element element) {
      if (found) return;
      final widget = element.widget;
      if (widget is Semantics && _isControl(widget.properties)) {
        found = true;
      } else if (widget is Focus) {
        // A FocusScope or a traversal group is no element of the DOM.
        final node = Focus.maybeOf(
          _firstChild(element) ?? element,
          scopeOk: true,
          createDependency: false,
        );
        found =
            widget is! FocusScope &&
            node != null &&
            node.canRequestFocus &&
            !node.skipTraversal;
      }
      if (!found) element.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  static Element? _firstChild(Element element) {
    Element? first;
    element.visitChildren((child) => first ??= child);
    return first;
  }

  /// Whether the innermost control below [root] at the global [position] is
  /// disabled.
  static bool disabledAt(Element root, Offset position) {
    var disabled = false;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is Semantics && _isControl(widget.properties)) {
        final box = element.findRenderObject();
        if (box is RenderBox &&
            box.hasSize &&
            (Offset.zero & box.size).contains(box.globalToLocal(position))) {
          disabled = widget.properties.enabled == false;
        }
      }
      element.visitChildren(visit);
    }

    root.visitChildren(visit);
    return disabled;
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/feedback.tsx
