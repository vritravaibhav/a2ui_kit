// What the playground's own inputs share (renderers/inputs.tsx and the shadcn
// parts under src/components/ui): the `Field`, `useBound`, `cleanOptions`,
// a shadcn button's box with its focus halo, Radix's roving focus and its
// popover.

import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/anchored_overlay.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:a2ui_kit/src/theme/shadows.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// `cleanOptions` (inputs.tsx:42-50): the entries that are objects with a
/// string `value`; the label is the `label` when it is a string that isn't
/// empty, else the value.
List<InputOption> cleanOptions(List<Object?> options) => [
  for (final raw in options)
    if (ComponentProps.unwrap(raw) case final Map<Object?, Object?> map)
      if (ComponentProps.unwrap(map['value']) case final String value)
        InputOption(
          value: value,
          label: switch (ComponentProps.unwrap(map['label'])) {
            final String label when label.isNotEmpty => label,
            _ => value,
          },
        ),
];

/// `useBound` (use-bound.ts): the value a control shows. It starts as the
/// prop, follows the prop when that changes, and takes what the user enters
/// at once, whether the prop is bound to the data model or a literal.
///
/// The user's edit of a literal wins over a newer literal the agent sends
/// (`overrides`, SurfaceView.tsx:445-461).
class BoundValue<T> {
  /// The value of a prop that is [value] at first.
  BoundValue(T value) : _value = value, _last = value;

  T _value;
  T _last;
  bool _edited = false;

  /// The value shown.
  T get value => _value;

  /// The prop is [next] now, with [write] when it is bound to a path: a
  /// changed one replaces the value shown.
  void follow(
    T next,
    ValueChanged<T>? write, {
    bool Function(T a, T b)? equals,
  }) {
    if (write == null && _edited) return;
    if (equals?.call(next, _last) ?? next == _last) return;
    _last = next;
    _value = next;
  }

  /// The user entered [next], which goes to the path through [write].
  void edit(T next, ValueChanged<T>? write) {
    _value = next;
    if (write == null) {
      _edited = true;
      _last = next;
    } else {
      write(next);
    }
  }
}

/// `Field` (inputs.tsx:52-88): a [label] over a [control], 6px apart, with
/// [right] at the end of the label's line.
class PlaygroundField extends StatelessWidget {
  /// Labels [control].
  const PlaygroundField({
    required this.control,
    this.label,
    this.right,
    this.onLabelTap,
    super.key,
  });

  /// The label, or null.
  final String? label;

  /// A note on the label's line.
  final String? right;

  /// What a click on the label does (a `<label>` clicks its control); null
  /// where it names no control, and is then read as text of its own.
  final VoidCallback? onLabelTap;

  /// The control.
  final Widget control;

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final label = this.label;
    final right = this.right;
    final hasLabel = label != null && label.isNotEmpty;
    Widget? labelText;
    if (hasLabel) {
      // `truncate` on a flex box cuts its text with no ellipsis:
      // `text-overflow` is for a block container (CSS Overflow 3, 5.1).
      labelText = Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: playgroundText(
          12.5,
          weight: FontWeight.w500,
          color: tokens.foreground.withValues(alpha: tokens.foreground.a * .9),
        ),
      );
      if (onLabelTap != null) {
        // The control takes the label as its name.
        labelText = ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onLabelTap,
            child: labelText,
          ),
        );
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        if (hasLabel || right != null)
          CssFlex(
            flex: const A2uiFlexStyle(
              direction: Axis.horizontal,
              justify: A2uiJustify.spaceBetween,
              align: A2uiAlign.baseline,
              columnGap: 12,
            ),
            children: [
              CssFlexItem(
                style: const A2uiFlexItemStyle(minWidth: A2uiLength.zero),
                child: labelText ?? const SizedBox.shrink(),
              ),
              if (right != null)
                CssFlexItem(
                  style: A2uiFlexItemStyle.normal,
                  child: Text(
                    right,
                    style: playgroundText(
                      11,
                      tabular: true,
                      color: tokens.mutedForeground,
                    ),
                  ),
                ),
            ],
          ),
        control,
      ],
    );
  }
}

/// How a [ShadcnPressable] is now: `:hover`, and focused with
/// `:focus-visible`.
typedef PressableState = ({bool hovered, bool focusVisible});

/// The box of a shadcn button: a click, a tap, Enter or Space runs
/// [onPressed]; hovering and `:focus-visible` rebuild it through [builder];
/// a visible focus is `ring-3 ring-ring/50`, a 3px halo round the border
/// box.
class ShadcnPressable extends StatefulWidget {
  /// Presses through [builder]'s box.
  const ShadcnPressable({
    required this.onPressed,
    required this.builder,
    required this.borderRadius,
    this.focusNode,
    this.onKeyEvent,
    this.onHover,
    this.hitSlop = EdgeInsets.zero,
    this.pressShift = false,
    this.ring,
    super.key,
  });

  /// Runs on a click, a tap, Enter or Space.
  final VoidCallback onPressed;

  /// The box.
  final Widget Function(BuildContext context, PressableState state) builder;

  /// The corners of the box, which the halo follows.
  final BorderRadius borderRadius;

  /// The focus node; one of its own when null.
  final FocusNode? focusNode;

  /// Keys the control handles before Enter and Space.
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;

  /// Called as the pointer enters.
  final VoidCallback? onHover;

  /// Room round the box that also presses it.
  final EdgeInsetsGeometry hitSlop;

  /// Whether the box moves 1px down while it is pressed (shadcn's Button,
  /// `active:not-aria-[haspopup]:translate-y-px`).
  final bool pressShift;

  /// Whether the halo shows; while the focus is visible when null.
  final bool? ring;

  @override
  State<ShadcnPressable> createState() => _ShadcnPressableState();
}

class _ShadcnPressableState extends State<ShadcnPressable> {
  FocusNode? _ownNode;
  late FocusNode _node;
  late FocusVisibility _focus;
  bool _hovered = false;
  bool _pressed = false;

  void _press(bool pressed) {
    if (widget.pressShift && mounted && pressed != _pressed) {
      setState(() => _pressed = pressed);
    }
  }

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _node =
        widget.focusNode ??
        (_ownNode ??= FocusNode(debugLabel: 'a2ui playground control'));
    _focus = FocusVisibility(_node)..addListener(_changed);
  }

  void _detach() => _focus
    ..removeListener(_changed)
    ..dispose();

  @override
  void didUpdateWidget(ShadcnPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _detach();
      _attach();
    }
  }

  @override
  void dispose() {
    _detach();
    _ownNode?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final own = widget.onKeyEvent?.call(event);
    if (own == KeyEventResult.handled) return KeyEventResult.handled;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      ClickCapture.notify(context);
      widget.onPressed();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = ShadcnColors.of(A2uiKitScope.themeOf(context));
    final visible = _focus.visible;
    return Focus(
      focusNode: _node,
      onKeyEvent: _key,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onHover?.call();
        },
        onExit: (_) => setState(() => _hovered = false),
        child: _focus.listen(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              ClickCapture.notify(context);
              widget.onPressed();
            },
            onTapDown: (_) => _press(true),
            onTapUp: (_) => _press(false),
            onTapCancel: () => _press(false),
            child: Padding(
              padding: widget.hitSlop,
              child: Transform.translate(
                offset: Offset(0, _pressed ? 1 : 0),
                // One tree shape, focused or not (RULEBOOK section 2).
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: widget.ring ?? visible
                      ? BoxDecoration(
                          borderRadius: widget.borderRadius,
                          border: Border.all(
                            width: 3,
                            color: colors.halo,
                            strokeAlign: BorderSide.strokeAlignOutside,
                          ),
                        )
                      : const BoxDecoration(),
                  // `select-none`: a chat's SelectionArea leaves it alone.
                  child: SelectionContainer.disabled(
                    child: widget.builder(context, (
                      hovered: _hovered,
                      focusVisible: visible,
                    )),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The box of the playground's popover triggers (`control`,
/// inputs.tsx:91-92, over shadcn's outline Button): at least 34px tall, a
/// 1px border, 10px corners and side padding; filled while hovered or
/// [open].
class ControlBox extends StatelessWidget {
  /// A box round [child].
  const ControlBox({
    required this.state,
    required this.open,
    required this.child,
    super.key,
  });

  /// The control's state.
  final PressableState state;

  /// Whether its popover is open (`aria-expanded`).
  final bool open;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final colors = ShadcnColors.of(theme);
    final dark = theme.brightness == Brightness.dark;
    // In the dark `dark:bg-white/[0.025]` outranks `aria-expanded:bg-muted`
    // (it comes later at the same specificity), and `dark:hover:bg-input/50`
    // outranks it.
    final fill = dark
        ? (state.hovered
              ? colors.input.withValues(alpha: colors.input.a * .5)
              : colors.control)
        : (state.hovered || open ? colors.muted : colors.control);
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: state.focusVisible ? colors.ring : colors.controlBorder,
        ),
      ),
      child: Center(heightFactor: 1, child: child),
    );
  }
}

/// Radix's roving focus (@radix-ui/react-roving-focus 1.2.1, as
/// ToggleGroup uses it: no orientation, `loop`): the group is one tab stop,
/// the pressed item or else the last focused one or the first; the arrows
/// move the focus and wrap, Home and Page Up go to the first item, End and
/// Page Down to the last. Moving the focus chooses nothing.
class RovingFocus {
  final List<FocusNode> _nodes = [];
  int? _current;
  int _active = -1;

  /// The focus nodes of [count] items; [active] is the first pressed one,
  /// or -1.
  List<FocusNode> nodes(int count, int active) {
    _active = active;
    while (_nodes.length > count) {
      _nodes.removeLast().dispose();
    }
    while (_nodes.length < count) {
      final index = _nodes.length;
      final node = FocusNode(debugLabel: 'a2ui toggle $index');
      node.addListener(() {
        if (node.hasFocus) _current = index;
        // Not while the focus manager tells of the change.
        scheduleMicrotask(_setStop);
      });
      _nodes.add(node);
    }
    _setStop();
    return _nodes;
  }

  /// Makes one item the tab stop: the focused one, and once the focus left
  /// the group the pressed one, whatever the arrows went to.
  void _setStop() {
    final focused = _nodes.indexWhere((node) => node.hasFocus);
    final current = _current;
    final stop = focused >= 0
        ? focused
        : _active >= 0
        ? _active
        : current != null && current < _nodes.length
        ? current
        : 0;
    for (var i = 0; i < _nodes.length; i++) {
      _nodes[i].skipTraversal = i != stop;
    }
  }

  /// Handles a key on the item at [index].
  KeyEventResult onKey(int index, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final count = _nodes.length;
    final key = event.logicalKey;
    final next = switch (key) {
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp => (index - 1 + count) % count,
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown => (index + 1) % count,
      LogicalKeyboardKey.home || LogicalKeyboardKey.pageUp => 0,
      LogicalKeyboardKey.end || LogicalKeyboardKey.pageDown => count - 1,
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    for (var i = 0; i < count; i++) {
      _nodes[i].skipTraversal = i != next;
    }
    focusAndShow(_nodes[next]);
    return KeyEventResult.handled;
  }

  /// Releases the focus nodes.
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    _nodes.clear();
  }
}

/// shadcn's Popover (Radix, not modal) under its trigger: 4px below it (or
/// above, where there is more room), its start at the trigger's, kept on
/// the screen. It closes on Escape, on a press outside it and its trigger,
/// and as the focus goes elsewhere; Tab goes round inside it. Closing gives
/// the focus back to [triggerFocus], unless a press outside closed it.
///
/// Where neither side of the button has room for it, the popover is as tall
/// as the larger side and scrolls: an overlay cannot scroll the page to a
/// part past its edge as a browser does.
class PlaygroundPopover extends StatefulWidget {
  /// Shows [content] by [trigger] while [open].
  const PlaygroundPopover({
    required this.open,
    required this.onClose,
    required this.trigger,
    required this.content,
    required this.triggerFocus,
    this.label,
    this.minWidth = 0,
    this.matchTrigger = false,
    super.key,
  });

  /// Whether the popover shows.
  final bool open;

  /// Asks to close it.
  final VoidCallback onClose;

  /// The trigger.
  final Widget trigger;

  /// Builds what the popover holds.
  final WidgetBuilder content;

  /// The trigger's focus, which gets it back.
  final FocusNode triggerFocus;

  /// The dialog's name.
  final String? label;

  /// The least width.
  final double minWidth;

  /// Whether the popover is as wide as its trigger
  /// (`w-(--radix-popover-trigger-width)`), and no less than [minWidth].
  final bool matchTrigger;

  @override
  State<PlaygroundPopover> createState() => _PlaygroundPopoverState();
}

class _PlaygroundPopoverState extends State<PlaygroundPopover>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'a2ui popover');
  final Object _group = Object();

  /// Whether a press outside, or the focus going elsewhere, closes it
  /// (Radix's `hasInteractedOutside`): the focus then stays where it went.
  bool _outside = false;

  /// Whether the last layout put it below its trigger.
  bool _below = true;

  /// `duration-100 animate-in fade-in-0 zoom-in-95`, and back out, in
  /// tw-animate-css's default `ease`.
  late final AnimationController _motion;
  late final CurvedAnimation _eased;

  void _settled(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.open) {
      if (_portal.isShowing) _portal.hide();
    }
  }

  @override
  void initState() {
    super.initState();
    // Made here, not when first used: that may be `dispose`, where a ticker
    // can't be made.
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    )..addStatusListener(_settled);
    _eased = CurvedAnimation(parent: _motion, curve: Curves.ease);
    _scope.addListener(_focusMoved);
    if (widget.open) scheduleMicrotask(_show);
  }

  /// Radix's `onFocusOutside`: the focus went to something outside that is
  /// not the trigger. An app that loses the focus as a whole (its window, a
  /// route above it) leaves the popover open, as a blurred page does.
  void _focusMoved() {
    if (_scope.hasFocus || !widget.open) return;
    scheduleMicrotask(() {
      if (!mounted || !widget.open || _scope.hasFocus) return;
      final focus = FocusManager.instance.primaryFocus;
      if (focus == null ||
          focus is FocusScopeNode ||
          widget.triggerFocus.hasFocus) {
        return;
      }
      _outside = true;
      widget.onClose();
    });
  }

  @override
  void didUpdateWidget(PlaygroundPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    // The portal can't change while the tree builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.open ? _show() : _hide();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _show() {
    if (!mounted) return;
    _outside = false;
    _portal.show();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _motion.value = 1;
    } else {
      _motion.forward();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.open || _scope.hasFocus) return;
      // Radix focuses the first tabbable element of the content.
      _scope.requestFocus();
      if (_scope.focusedChild == null) _scope.nextFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _hide() {
    if (_scope.hasFocus) {
      _outside ? _scope.unfocus() : widget.triggerFocus.requestFocus();
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _motion.value = 0;
      if (_portal.isShowing) _portal.hide();
    } else {
      _motion.reverse();
    }
  }

  @override
  void dispose() {
    _eased.dispose();
    _motion.dispose();
    _scope
      ..removeListener(_focusMoved)
      ..dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) => OverlayInsets(
        builder: (context, insets) => _overlay(context, info, insets),
      ),
      child: TapRegion(
        groupId: _group,
        onTapOutside: (_) {
          if (!widget.open) return;
          _outside = true;
          widget.onClose();
        },
        child: widget.trigger,
      ),
    );
  }

  Widget _overlay(
    BuildContext context,
    OverlayChildLayoutInfo info,
    EdgeInsets insets,
  ) {
    final tokens = playgroundTokens(context);
    final colors = ShadcnColors.of(A2uiKitScope.themeOf(context));
    final anchor = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final width = widget.matchTrigger
        ? math.max(anchor.width, widget.minWidth)
        : null;
    final radius = BorderRadius.circular(10);
    return CustomSingleChildLayout(
      delegate: _PopoverPlacement(
        anchor: anchor,
        width: width,
        floor: math.max(0, info.overlaySize.height - insets.bottom),
        slide: _eased,
        opening: widget.open,
        onPlaced: ({required below}) => _below = below,
      ),
      child: IgnorePointer(
        ignoring: !widget.open,
        child: TapRegion(
          groupId: _group,
          child: FadeTransition(
            opacity: _eased,
            child: AnimatedBuilder(
              animation: _eased,
              // `origin-(--radix-popover-content-transform-origin)`: the
              // corner at the trigger. The first frame, before a layout
              // tells the side, is clear.
              builder: (context, child) => Transform.scale(
                scale: .95 + .05 * _eased.value,
                alignment: _below ? Alignment.topLeft : Alignment.bottomLeft,
                child: child,
              ),
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                role: SemanticsRole.dialog,
                label: widget.label,
                child: FocusScope(
                  node: _scope,
                  onKeyEvent: _key,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.popover,
                      borderRadius: radius,
                      // `ring-1 ring-foreground/10`, a 1px spread, and
                      // Tailwind's `shadow-md`.
                      boxShadow: [
                        BoxShadow(
                          color: tokens.foreground.withValues(
                            alpha: tokens.foreground.a * .1,
                          ),
                          spreadRadius: 1,
                        ),
                        for (final (y, blur, spread) in const [
                          (4.0, 6.0, -1.0),
                          (2.0, 4.0, -2.0),
                        ])
                          _spread(
                            cssShadow(0, y, blur, const Color(0x1a000000)),
                            spread,
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
                      child: withMaterialLocalizations(
                        context,
                        // `text-sm text-popover-foreground`.
                        DefaultTextStyle.merge(
                          style: playgroundText(
                            14,
                            height: popoverLineHeight,
                            color: tokens.foreground,
                          ),
                          child: Builder(builder: widget.content),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The line height `text-sm` sets, 20px on 14px, which the popover's texts
/// inherit.
const double popoverLineHeight = 20 / 14;

BoxShadow _spread(BoxShadow shadow, double spread) => BoxShadow(
  color: shadow.color,
  offset: shadow.offset,
  blurRadius: shadow.blurRadius,
  spreadRadius: spread,
);

/// Places a popover by its trigger's box [anchor], on the side with room.
class _PopoverPlacement extends SingleChildLayoutDelegate {
  _PopoverPlacement({
    required this.anchor,
    required this.width,
    required this.floor,
    required this.slide,
    required this.opening,
    required this.onPlaced,
  }) : super(relayout: slide);

  /// How far in the popover is: it comes 8px from its trigger's side as it
  /// opens (`slide-in-from-top-2`), and goes with no slide.
  final Animation<double> slide;

  /// Whether it is opening or open.
  final bool opening;

  /// Hears the side of each layout.
  final void Function({required bool below}) onPlaced;

  final Rect anchor;
  final double? width;

  /// Where the room ends at the bottom: the overlay's edge, or the
  /// keyboard's top.
  final double floor;

  /// `sideOffset`.
  static const double gap = 4;

  /// The room above the trigger, whose button may itself be under the
  /// keyboard, and below it.
  double get _above => math.min(anchor.top - gap, floor);
  double get _below => floor - anchor.bottom - gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final most = math.max<double>(0, math.max(_below, _above));
    final width = this.width;
    return BoxConstraints(
      minWidth: width == null ? 0 : math.min(width, size.width),
      maxWidth: width == null ? size.width : math.min(width, size.width),
      maxHeight: most,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final down = childSize.height <= _below || _below >= _above;
    final slid = opening ? 8 * (1 - slide.value) : 0.0;
    onPlaced(below: down);
    return Offset(
      anchor.left.clamp(0, math.max<double>(0, size.width - childSize.width)),
      down ? anchor.bottom + gap - slid : _above - childSize.height + slid,
    );
  }

  @override
  bool shouldRelayout(_PopoverPlacement oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.width != width ||
      oldDelegate.floor != floor ||
      oldDelegate.slide != slide ||
      oldDelegate.opening != opening;
}

// PORT STATUS: confidence=medium todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx, examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/use-bound.ts, examples/showcases/a2ui-playground/src/components/ui/popover.tsx, examples/showcases/a2ui-playground/src/components/ui/button.tsx, examples/showcases/a2ui-playground/src/components/ui/toggle-group.tsx
