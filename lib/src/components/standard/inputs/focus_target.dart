import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Builds a [FocusTarget]'s box; [focusVisible] is whether its focus
/// matches `:focus-visible`, for the box to draw its ring.
typedef FocusTargetBuilder =
    Widget Function(BuildContext context, {required bool focusVisible});

/// One focusable, clickable element of an input, as CopilotKit's inputs have
/// them: a `<button>`, a native radio or checkbox with its `<label>`, or a
/// Pressable's `<div role="button">`.
///
/// A click or a tap runs [onPressed] and, as a browser's press does, focuses
/// the element ([FocusVisibility]). Space runs [onPressed] too, and Enter
/// runs [onEnter], else [onPressed]. A key counts only while the element
/// itself has the focus (`event.target === event.currentTarget`,
/// inputs.tsx:423), so a key on a control inside it belongs to that control.
/// Unlike `Activatable` it can be disabled, can leave the tab order (a
/// roving tab stop) and can take keys of its own ([onKey]).
class FocusTarget extends StatefulWidget {
  /// An element drawn by [builder].
  const FocusTarget({
    required this.onPressed,
    required this.builder,
    this.node,
    this.enabled = true,
    this.tabStop = true,
    this.holdsFocusables = false,
    this.onEnter,
    this.onKey,
    this.onFocus,
    this.onBlur,
    this.onHover,
    super.key,
  });

  /// Runs on a click, a tap, Space, and Enter without an [onEnter].
  final VoidCallback onPressed;

  /// Draws the element.
  final FocusTargetBuilder builder;

  /// The element's focus node, when its parent moves the focus; the element
  /// makes its own otherwise.
  final FocusNode? node;

  /// Whether it can be used. A disabled element takes no focus and swallows
  /// a click, so nothing around it is pressed.
  final bool enabled;

  /// Whether Tab reaches it (`tabIndex` 0, not −1).
  final bool tabStop;

  /// Whether other focusable elements can be inside it: a press on one of
  /// them then leaves it the focus.
  final bool holdsFocusables;

  /// Runs on Enter in place of [onPressed]: a native radio or checkbox does
  /// not change on Enter, which submits the form around it.
  final VoidCallback? onEnter;

  /// Takes a key first; true when it used it.
  final bool Function(LogicalKeyboardKey key)? onKey;

  /// Runs when the element gets the focus.
  final VoidCallback? onFocus;

  /// Runs when the element loses the focus.
  final VoidCallback? onBlur;

  /// Runs with true when a pointer enters the element, false when it leaves.
  final ValueChanged<bool>? onHover;

  @override
  State<FocusTarget> createState() => _FocusTargetState();
}

class _FocusTargetState extends State<FocusTarget> {
  FocusNode? _own;
  late FocusNode _node;
  late FocusVisibility _visibility;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _node = widget.node ?? (_own ??= FocusNode(debugLabel: 'a2ui FocusTarget'));
    _visibility = FocusVisibility(_node)..addListener(_changed);
  }

  void _detach() => _visibility
    ..removeListener(_changed)
    ..dispose();

  void _changed() => setState(() {});

  @override
  void didUpdateWidget(FocusTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.node == oldWidget.node) return;
    _detach();
    _attach();
  }

  @override
  void dispose() {
    _detach();
    _own?.dispose();
    super.dispose();
  }

  /// A click: a PopoverTrigger's or a Modal trigger's too, when the element
  /// is in one.
  void _press() {
    ClickCapture.notify(context);
    widget.onPressed();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !widget.enabled || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (widget.onKey?.call(key) ?? false) return KeyEventResult.handled;
    if (key == LogicalKeyboardKey.space) {
      _press();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      (widget.onEnter ?? _press)();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final cursor = widget.enabled
        ? SystemMouseCursors.click
        : SystemMouseCursors.forbidden;
    // `cursor` is inherited in CSS: selectable text inside the element shows
    // the element's cursor, not the I-beam.
    return DefaultSelectionStyle.merge(
      mouseCursor: cursor,
      child: MouseRegion(
        cursor: cursor,
        onEnter: (_) => widget.onHover?.call(true),
        onExit: (_) => widget.onHover?.call(false),
        child: Focus(
          focusNode: _node,
          canRequestFocus: widget.enabled,
          skipTraversal: !widget.tabStop,
          onKeyEvent: _key,
          onFocusChange: (focused) =>
              (focused ? widget.onFocus : widget.onBlur)?.call(),
          child: _visibility.listen(
            holdsFocusables: widget.holdsFocusables,
            // The tap action is a node of its own, always there: a detector's
            // own (`excludeFromSemantics`) comes and goes with `enabled` and
            // would remount what is inside.
            child: Semantics(
              onTap: widget.enabled ? _press : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: widget.enabled ? _press : () {},
                child: widget.builder(
                  context,
                  focusVisible: _visibility.visible,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/inputs.tsx
