import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show isDrawnChild;
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/anchored_overlay.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `Popover`: a non-modal panel over the page
/// (feedback.tsx:213-272). Its `children` are a [buildPopoverTrigger] and a
/// [buildPopoverContent].
///
/// `open` says whether the content shows (false unless set); bound to a
/// path, the open state is written back to it. A click, a tap, Enter or
/// Space on the trigger toggles it, a press outside closes it, and Escape
/// closes it and focuses the trigger. With `showOnHover` the mouse opens it
/// (after `hoverOpenDelay` milliseconds) and closes it as it leaves.
///
/// Deliberate difference: with `showOnHover` a tap opens the content too;
/// in a browser the tap's own `mouseenter` opens it and its click closes it
/// again. Flutter gives a touch no hover.
Widget buildPopover(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = PopoverProps(props);
  return _Popover(
    open: view.open,
    write: valueWriter(node, props, 'open'),
    showOnHover: view.showOnHover ?? false,
    hoverOpenDelay: view.hoverOpenDelay,
    // `position: relative; display: inline-flex` (feedback.tsx:267).
    child: flexContainer(
      context,
      props: const ComponentProps({}),
      css: _css(context)..inline = true,
      children: view.children,
      buildChild: buildChild,
      childPosition: CardScope.of(context),
      wired: false,
    ),
  );
}

/// The standard `PopoverTrigger`: the button that toggles the Popover
/// around it (feedback.tsx:275-309), at least 24px each way, as wide as its
/// container with `block`. A Button inside still does its own work on a
/// click. Outside a Popover it is just its `children`.
Widget buildPopoverTrigger(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = PopoverTriggerProps(props);
  final popover = _PopoverScope.maybeOf(context);
  final css = _css(context);
  if (popover == null) {
    final children = view.children.where(isDrawnChild).toList();
    if (children.length == 1) return buildChild(children.single);
    // TODO(port): `<>{children}</>` (feedback.tsx:279): several children lie
    // in the parent's own flow. A builder returns one widget, and it does
    // not know that flow: they are stacked, as in a block container.
    return flexContainer(
      context,
      props: const ComponentProps({}),
      css: css..direction = Axis.vertical,
      children: children,
      buildChild: buildChild,
      childPosition: CardScope.of(context),
      wired: false,
    );
  }
  final block = view.block ?? false;
  return _Trigger(
    popover: popover,
    envelope: KitEnvelope.of(props),
    child: flexContainer(
      context,
      props: const ComponentProps({}),
      css: css
        ..inline = !block
        ..align = A2uiAlign.center
        ..minWidth = const A2uiLength.px(24)
        ..minHeight = const A2uiLength.px(24)
        ..maxWidth = null,
      children: view.children,
      buildChild: buildChild,
      childPosition: CardScope.of(context),
      wired: false,
    ),
  );
}

/// The standard `PopoverContent`: the panel of the Popover around it, shown
/// while it is open (feedback.tsx:361-397).
///
/// `side` (bottom) and `align` (center) place it `sideOffset` pixels (6)
/// from the Popover's box; `width` (4px steps, or CSS) sizes it, else it
/// shrinks to fit, 160px at least. Outside a Popover it is a plain panel
/// that always shows.
///
/// Deliberate difference: the panel goes in the nearest Overlay, above every
/// clip and scroll box. Where the Overlay's edge or the on-screen keyboard
/// would cut it, it moves to the other side of the trigger or along the edge,
/// and scrolls when it is taller than the Overlay; a browser lets the page
/// scroll to it.
Widget buildPopoverContent(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = PopoverContentProps(props);
  final popover = _PopoverScope.maybeOf(context);
  final theme = A2uiKitScope.themeOf(context);
  final css = _css(context)
    ..direction = Axis.vertical
    ..gap = A2uiLength.px(theme.space(2))
    ..padding = EdgeInsets.all(theme.space(3));
  Widget body() => flexContainer(
    context,
    props: const ComponentProps({}),
    css: css,
    children: view.children,
    buildChild: buildChild,
    childPosition: CardScope.of(context),
    wired: false,
  );
  final box = _css(context)
    ..direction = Axis.vertical
    ..background = theme.color(A2uiColorToken.surfaceElevated)
    ..borderColor = theme.color(A2uiColorToken.borderDefault)
    ..radius = BorderRadius.circular(theme.radius('lg') ?? 12)
    ..shadow = theme.shadow(A2uiShadowToken.md)
    ..minWidth = const A2uiLength.px(160)
    ..maxWidth = null;
  final width = box.steps(view.width);
  if (popover == null) {
    box.width = width;
    return CssFlex(flex: box.toFlex(), box: box.toBox(), children: [body()]);
  }
  if (!popover.open) return const SizedBox.shrink();
  return _Content(
    popover: popover,
    envelope: KitEnvelope.of(props),
    side: switch (view.side) {
      PopoverContentSide.top => AnchorSide.top,
      PopoverContentSide.right => AnchorSide.right,
      PopoverContentSide.bottom => AnchorSide.bottom,
      PopoverContentSide.left => AnchorSide.left,
    },
    align: switch (view.align) {
      A2uiTextAlign.start => AnchorAlign.start,
      A2uiTextAlign.center => AnchorAlign.center,
      A2uiTextAlign.end => AnchorAlign.end,
    },
    offset: view.sideOffset,
    width: width,
    fontSize: box.fontSize,
    decoration: box.toBox().decoration!,
    child: body(),
  );
}

ContainerCss _css(BuildContext context) => ContainerCss.layout(
  const ComponentProps({}),
  theme: A2uiKitScope.themeOf(context),
  fontSize: baseFontSize(context),
);

class _Popover extends StatefulWidget {
  const _Popover({
    required this.open,
    required this.write,
    required this.showOnHover,
    required this.hoverOpenDelay,
    required this.child,
  });

  final bool open;
  final bool Function(Object? value)? write;
  final bool showOnHover;
  final double hoverOpenDelay;
  final Widget child;

  @override
  State<_Popover> createState() => _PopoverState();
}

class _PopoverState extends State<_Popover> {
  static int _count = 0;

  /// The id of the content's element (`useId`, feedback.tsx:216).
  final String contentId = 'a2ui-popover-${_count++}-content';

  /// A press on another Popover is outside this one.
  final Object _group = Object();
  late final HoverGroup _hover = HoverGroup(
    onEnter: _openOnHover,
    onLeave: _closeOnLeave,
  );

  /// The trigger's button, which Escape gives the focus back to.
  final FocusNode trigger = FocusNode(debugLabel: 'a2ui PopoverTrigger');

  /// The name of the trigger's button, which names the content: read once
  /// the trigger is drawn, so the content of a Popover that starts open
  /// takes it a frame later.
  final ValueNotifier<String> triggerName = ValueNotifier('');
  Timer? _hoverTimer;
  late bool _open = widget.open;
  bool _edited = false;

  void setOpen({required bool open}) {
    final write = widget.write;
    if (write == null) {
      _edited = true;
    } else if (!write(open)) {
      return;
    }
    if (mounted) setState(() => _open = open);
  }

  void toggle() => setOpen(open: !_open);

  void _openOnHover() {
    if (!mounted || !widget.showOnHover) return;
    _hoverTimer?.cancel();
    final delay = widget.hoverOpenDelay;
    if (delay > 0) {
      _hoverTimer = Timer(
        Duration(microseconds: (delay * 1000).round()),
        () => setOpen(open: true),
      );
    } else {
      setOpen(open: true);
    }
  }

  void _closeOnLeave() {
    if (!mounted || !widget.showOnHover) return;
    _hoverTimer?.cancel();
    // BUG(port): the gap of `sideOffset` pixels is the panel's margin, no
    // part of the root (feedback.tsx:317-326): a slow mouse from the trigger
    // to the panel leaves the root in the gap, and the panel closes under it
    // (feedback.tsx:229-232, no delay). Hover the trigger of a Popover with
    // `showOnHover`, then move 3px below it.
    setOpen(open: false);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !_open) {
      return KeyEventResult.ignored;
    }
    // Escape closes only this overlay (feedback.tsx:250-256).
    setOpen(open: false);
    focusAndShow(trigger);
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(_Popover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.write != null || (!_edited && widget.open != oldWidget.open)) {
      _open = widget.open;
    }
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    trigger.dispose();
    triggerName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PopoverScope(
    popover: this,
    open: _open,
    child: OverlayRoot(
      tapGroup: _group,
      hover: _hover,
      outer: OverlayRoot.of(context),
      child: TapRegion(
        groupId: _group,
        onTapOutside: (event) {
          // BUG(port): the list of a playground Combobox or DatePicker is
          // drawn in a portal, no child of the root (feedback.tsx:233-245):
          // a press in it closes the content, and the list with it, before
          // its click. Choose an option of a Combobox in a PopoverContent.
          if (_open && !OverlayRoot.pressedMenu(event)) setOpen(open: false);
        },
        child: _hover.region(
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent: _key,
            // The tab order is the DOM's: the content is a child of the
            // root, after the trigger wherever it is drawn.
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(0),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PopoverScope extends InheritedWidget {
  const _PopoverScope({
    required this.popover,
    required this.open,
    required super.child,
  });

  final _PopoverState popover;
  final bool open;

  static ({_PopoverState state, bool open})? maybeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PopoverScope>();
    return scope == null ? null : (state: scope.popover, open: scope.open);
  }

  @override
  bool updateShouldNotify(_PopoverScope oldWidget) => open != oldWidget.open;
}

class _Trigger extends StatefulWidget {
  const _Trigger({
    required this.popover,
    required this.envelope,
    required this.child,
  });

  final ({_PopoverState state, bool open}) popover;
  final KitEnvelope envelope;
  final Widget child;

  @override
  State<_Trigger> createState() => _TriggerState();
}

class _TriggerState extends State<_Trigger> with AfterEachFrame {
  late final FocusVisibility _focus = FocusVisibility(_popover.trigger)
    ..addListener(_changed);

  _PopoverState get _popover => widget.popover.state;

  void _changed() => setState(() {});

  /// A click no pointer made: on the button itself, whose own capture hears
  /// it first, then the elements around it.
  void _activate() {
    ClickCapture.notify(context);
    _popover.toggle();
  }

  /// `onClickCapture` (feedback.tsx:296). A browser sends no click for a
  /// press on a disabled `<button>`, nor to the elements around it.
  void _click(Offset? position) {
    if (position != null &&
        ControlsInside.disabledAt(context as Element, position)) {
      return;
    }
    _popover.toggle();
  }

  @override
  void afterFrame() {
    _popover.triggerName.value =
        widget.envelope.label ?? accessibleTextOf(context as Element);
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final envelope = widget.envelope;
    final radius = A2uiKitScope.themeOf(context).radius('xs') ?? 4;
    // `aria-haspopup="dialog"` has no word in Flutter's semantics; the
    // expanded state says that it opens something.
    return Semantics(
      container: !envelope.wrapped,
      button: true,
      expanded: widget.popover.open,
      controlsNodes: widget.popover.open ? {_popover.contentId} : null,
      onTap: _activate,
      child: FocusableActionDetector(
        focusNode: _popover.trigger,
        mouseCursor: SystemMouseCursors.click,
        shortcuts: buttonShortcuts,
        actions: {ActivateIntent: OwnActivateAction(_focus.node, _activate)},
        child: ClickCapture(
          onClick: _click,
          child: _focus.listen(
            holdsFocusables: true,
            child: FocusRing(
              visible: _focus.visible,
              borderRadius: BorderRadius.circular(radius),
              offset: 2,
              child: ExcludeSemantics(
                excluding: envelope.label != null,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.popover,
    required this.envelope,
    required this.side,
    required this.align,
    required this.offset,
    required this.width,
    required this.fontSize,
    required this.decoration,
    required this.child,
  });

  final ({_PopoverState state, bool open}) popover;
  final KitEnvelope envelope;
  final AnchorSide side;
  final AnchorAlign align;
  final double offset;
  final A2uiLength? width;
  final double fontSize;
  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final state = popover.state;
    final panel = ValueListenableBuilder<String>(
      valueListenable: state.triggerName,
      builder: (context, name, child) => Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.dialog,
        identifier: state.contentId,
        label: name.isEmpty ? null : name,
        liveRegion: envelope.live ? true : null,
        child: child,
      ),
      child: DecoratedBox(
        decoration: decoration,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: SingleChildScrollView(primary: false, child: child),
        ),
      ),
    );
    return OverlayBox(
      builder: (overlay, info) {
        final anchor = anchorRectOf(state.context, context, info);
        if (anchor == null) return const SizedBox.shrink();
        return OverlayInsets(
          builder: (_, insets) => Padding(
            padding: EdgeInsets.only(bottom: insets.bottom),
            child: AnchoredBox(
              anchor: anchor,
              side: side,
              align: align,
              offset: offset,
              width: width,
              minWidth: 160,
              fontSize: fontSize,
              child: OverlayRoot.within(
                context,
                ClickCapture.outside(
                  child: ExcludeSemantics(
                    excluding: hiddenFromSemantics(context),
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(1),
                      child: OverlaySelection(child: panel),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// PORT STATUS: confidence=medium todos=1 upstream=packages/react-core/src/v2/generative-ui/standard/feedback.tsx
