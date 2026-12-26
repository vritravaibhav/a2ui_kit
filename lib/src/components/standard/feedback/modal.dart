import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/item_styles.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show isDrawnChild;
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/components/standard/layout/focusable_scroll_box.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/anchored_overlay.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/interaction/overlay_stack.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// The standard `Modal`: a dialog over the whole app, opened by a click on
/// its `trigger` (feedback.tsx:422-640).
///
/// `open`, bound to a path, opens and closes it and is written back; unset,
/// the Modal keeps its own state. A trigger that is no control itself (a
/// Text) becomes a button; a Button keeps its own work and opens the dialog
/// too; a disabled one opens nothing. The dialog shows the `title`, a close
/// button and the `content`, scrolls past 90% of the screen's height and is
/// at most `maxWidth` wide (4px steps, or CSS). The close button, a click on
/// the backdrop, Escape (the newest overlay only) and the system's back
/// gesture close it; Tab stays inside it, and the focus goes back to where
/// it was.
///
/// Deliberate differences: the on-screen keyboard shrinks the space the
/// dialog is centred in; in a browser the keyboard covers the page, which
/// scrolls to the field. Without `maxWidth` the dialog is at most 480px wide;
/// CopilotKit's is at most 1920px, as its default of 480 counts in 4px steps.
Widget buildModal(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ModalProps(props);
  final trigger = view.trigger;
  final content = view.content;
  return _Modal(
    open: props.boolean('open'),
    write: valueWriter(node, props, 'open'),
    envelope: KitEnvelope.of(props),
    title: view.title,
    maxWidth: view.maxWidth,
    trigger: trigger != null && isDrawnChild(trigger) ? trigger : null,
    content: content != null && isDrawnChild(content) ? content : null,
    buildChild: buildChild,
  );
}

class _Modal extends StatefulWidget {
  const _Modal({
    required this.open,
    required this.write,
    required this.envelope,
    required this.title,
    required this.maxWidth,
    required this.trigger,
    required this.content,
    required this.buildChild,
  });

  final bool? open;
  final bool Function(Object? value)? write;
  final KitEnvelope envelope;
  final String? title;
  final Object? maxWidth;
  final KitNode? trigger;
  final KitNode? content;
  final ChildWidgetBuilder buildChild;

  @override
  State<_Modal> createState() => _ModalState();
}

class _ModalState extends State<_Modal> with AfterEachFrame {
  final FocusNode _node = FocusNode(debugLabel: 'a2ui Modal trigger');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);
  final GlobalKey _triggerKey = GlobalKey(debugLabel: 'a2ui Modal trigger');

  /// The Modal's own state, for an `open` that is not set.
  bool _ownOpen = false;

  /// What the user made of a literal `open`, which has no path to write to.
  bool? _edited;

  /// Whether the trigger is no control itself (`isPlainTrigger`,
  /// feedback.tsx:449-473).
  bool _plain = false;

  late final OpenOverlay _overlay = OpenOverlay(
    close: () => _setOpen(open: false),
    isCurrent: () => mounted && _routeIsCurrent,
  );
  bool _routeIsCurrent = true;

  /// Whether the dialog is on the stack, and what had the focus before.
  bool _shown = false;
  FocusNode? _previous;

  bool get _open =>
      (widget.write == null ? _edited : null) ?? widget.open ?? _ownOpen;

  void _changed() => setState(() {});

  void _setOpen({required bool open}) {
    if (!mounted) return;
    final write = widget.write;
    setState(() {
      _ownOpen = open;
      if (write == null) _edited = open;
    });
    write?.call(open);
    _sync();
  }

  /// Puts the dialog on the overlay stack as it opens and takes it off as it
  /// closes, with the focus: the effects of `open` (feedback.tsx:446,
  /// :483-515).
  void _sync() {
    final open = _open;
    if (open == _shown) return;
    _shown = open;
    if (open) {
      _overlay.add();
    } else {
      _overlay.remove();
      _restore(_previous);
      _previous = null;
    }
  }

  /// `document.activeElement` as the dialog shows: a tap's focus on the
  /// trigger lands after the tap that opened the dialog.
  void _dialogShown() => _previous = FocusManager.instance.primaryFocus;

  /// `previous.focus()` (feedback.tsx:510). A scope with no focused element
  /// in it is the page's `<body>`, which takes no focus.
  static void _restore(FocusNode? previous) {
    if (previous is! FocusScopeNode && previous?.context != null) {
      focusAndShow(previous!);
    }
  }

  /// A click anywhere on the trigger (`onClickCapture`,
  /// feedback.tsx:520-529): a disabled control keeps the dialog closed.
  void _click(Offset? position) {
    final trigger = _triggerKey.currentContext;
    if (position != null &&
        trigger != null &&
        ControlsInside.disabledAt(trigger as Element, position)) {
      return;
    }
    _setOpen(open: true);
  }

  void _activate() {
    ClickCapture.notify(context);
    _setOpen(open: true);
  }

  @override
  void afterFrame() {
    final trigger = _triggerKey.currentContext;
    if (trigger == null) return;
    final plain = !ControlsInside.any(trigger as Element);
    if (plain != _plain) setState(() => _plain = plain);
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeIsCurrent = ModalRoute.isCurrentOf(context) ?? true;
  }

  @override
  void didUpdateWidget(_Modal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    if (_shown) {
      _overlay.remove();
      final previous = _previous;
      // The dialog goes away with the Modal: the focus goes back once the
      // tree has settled, if what had it is still there.
      WidgetsBinding.instance.addPostFrameCallback((_) => _restore(previous));
    }
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final fontSize = baseFontSize(context);
    final trigger = widget.trigger;
    final open = _open;
    final position = CardScope.of(context);
    final css = ContainerCss.layout(
      const ComponentProps({}),
      theme: theme,
      fontSize: fontSize,
    );
    Widget slot(KitNode child) => ChildPropsBuilder<A2uiFlexItemStyle>(
      children: [child],
      derive: (child) =>
          flexItemStyleOf(child, step: theme.spacingStep, fontSize: fontSize),
      builder: (context, styles) => CssFlex(
        // `display: inline-flex` (feedback.tsx:525).
        flex: const A2uiFlexStyle(direction: Axis.horizontal),
        box: const A2uiBoxStyle(fill: false),
        children: [
          CssFlexItem(
            style: styles.single,
            child: KeyedSubtree(
              key: NodeKey(child.instanceId),
              child: widget.buildChild(child),
            ),
          ),
        ],
      ),
    );
    // The trigger, and the dialog's place in the tree, which has no size.
    final Widget box = CssFlex(
      flex: const A2uiFlexStyle(direction: Axis.horizontal),
      box: const A2uiBoxStyle(fill: false),
      children: [
        CssFlexItem(
          style: const A2uiFlexItemStyle(grow: 1),
          child: Semantics(
            container: _plain,
            button: _plain ? true : null,
            expanded: _plain ? open : null,
            onTap: _plain ? _activate : null,
            child: FocusableActionDetector(
              focusNode: _node,
              enabled: _plain,
              mouseCursor: _plain
                  ? SystemMouseCursors.click
                  : MouseCursor.defer,
              includeFocusSemantics: _plain,
              shortcuts: buttonShortcuts,
              actions: {ActivateIntent: OwnActivateAction(_node, _activate)},
              child: ClickCapture(
                onClick: _click,
                child: _focus.listen(
                  holdsFocusables: true,
                  // The browser's own outline: `FEEDBACK_CSS` gives the
                  // plain trigger none of its own (feedback.tsx:50-55).
                  child: FocusRing(
                    visible: _plain && _focus.visible,
                    color: A2uiColorToken.outlineRing,
                    offset: 0,
                    child: KeyedSubtree(
                      key: _triggerKey,
                      child: trigger == null
                          ? const SizedBox.shrink()
                          : slot(trigger),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (open)
          OverlayBox(
            modal: true,
            builder: (overlay, info) => _Dialog(
              envelope: widget.envelope,
              title: widget.title,
              css: css,
              maxWidth: widget.maxWidth,
              content: widget.content,
              buildChild: widget.buildChild,
              position: position,
              onShown: _dialogShown,
              onClose: () => _setOpen(open: false),
            ),
          ),
      ],
    );
    return PopScope<Object?>(
      canPop: !open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) OpenOverlay.handleBack();
      },
      child: box,
    );
  }
}

/// The dialog on its backdrop (feedback.tsx:557-636), over the whole root
/// Overlay.
class _Dialog extends StatefulWidget {
  const _Dialog({
    required this.envelope,
    required this.title,
    required this.css,
    required this.maxWidth,
    required this.content,
    required this.buildChild,
    required this.position,
    required this.onShown,
    required this.onClose,
  });

  final KitEnvelope envelope;
  final String? title;
  final ContainerCss css;
  final Object? maxWidth;
  final KitNode? content;
  final ChildWidgetBuilder buildChild;
  final CardPosition position;
  final VoidCallback onShown;
  final VoidCallback onClose;

  @override
  State<_Dialog> createState() => _DialogState();
}

class _DialogState extends State<_Dialog> {
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'a2ui Modal');

  @override
  void initState() {
    super.initState();
    widget.onShown();
    // The first focusable element is the close button (feedback.tsx:490).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope.nextFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayInsets(
    root: true,
    builder: (context, insets) => MediaQuery(
      data: MediaQuery.of(context).copyWith(viewInsets: insets),
      child: _build(context, insets),
    ),
  );

  Widget _build(BuildContext context, EdgeInsets insets) {
    final theme = widget.css.theme;
    final fontSize = widget.css.fontSize;
    final envelope = widget.envelope;
    final title = widget.title;
    final titled = title != null && title.isNotEmpty;
    final content = widget.content;
    final textDefault = theme.color(A2uiColorToken.textDefault);
    final radius = BorderRadius.circular(theme.radius('xl') ?? 16);
    final screen = MediaQuery.sizeOf(context);
    final header = CssFlex(
      flex: A2uiFlexStyle(
        direction: Axis.horizontal,
        align: A2uiAlign.center,
        justify: A2uiJustify.spaceBetween,
        columnGap: theme.space(3),
      ),
      children: [
        if (titled)
          CssFlexItem(
            style: A2uiFlexItemStyle.normal,
            child: Semantics(
              container: true,
              header: true,
              headingLevel: 2,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: fontSize * 1.125,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          const SizedBox.shrink(),
        CssFlexItem(
          // `width: 32` is the button's, which text beside it may shrink
          // (`flex-shrink: 1`) down to its × only.
          style: const A2uiFlexItemStyle(width: A2uiLength.px(32)),
          child: _CloseButton(onPressed: widget.onClose),
        ),
      ],
    );
    // `overflow: auto`: the padded content scrolls inside the box.
    // It is no tab stop (`tabIndex={-1}`), but the scroll keys on its buttons
    // scroll it.
    Widget dialog(BuildContext _, BoxConstraints limits) => FocusableScrollBox(
      keyboardScroller: true,
      borderRadius: radius,
      child: CssFlex(
        flex: const A2uiFlexStyle(),
        box: A2uiBoxStyle(
          maxHeight: A2uiLength.px(limits.maxHeight),
          decoration: BoxDecoration(
            color: theme.color(A2uiColorToken.surface),
            borderRadius: radius,
            boxShadow: theme.shadow(A2uiShadowToken.md),
          ),
          clip: true,
        ),
        children: [
          scrollArea(
            direction: Axis.vertical,
            child: CssFlex(
              flex: A2uiFlexStyle(rowGap: theme.space(3)),
              box: A2uiBoxStyle(padding: EdgeInsets.all(theme.space(5))),
              children: [
                header,
                if (content != null)
                  ChildPropsBuilder<A2uiFlexItemStyle>(
                    children: [content],
                    derive: (child) => flexItemStyleOf(
                      child,
                      step: theme.spacingStep,
                      fontSize: fontSize,
                    ),
                    builder: (context, styles) => CssFlex(
                      flex: const A2uiFlexStyle(),
                      children: [
                        CssFlexItem(
                          style: styles.single,
                          child: KeyedSubtree(
                            key: NodeKey(content.instanceId),
                            child: CardScope(
                              position: widget.position,
                              child: widget.buildChild(content),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    // Ours: 480px. `maxWidth: spacing(props.maxWidth ?? 480)`
    // (feedback.tsx:578) reads its own default as 4px steps, 1920px.
    final maxWidth = widget.maxWidth == null
        ? const A2uiPx(480)
        : widget.css.steps(widget.maxWidth);
    final padding = EdgeInsets.all(theme.space(4)) + insets;
    final available = screen.width - padding.horizontal;
    final width = maxWidth?.resolve(percentBase: available, fontSize: fontSize);
    final box = Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: envelope.label ?? (titled ? title : null),
      hint: envelope.description,
      liveRegion: envelope.live ? true : null,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: textDefault),
        child: LayoutBuilder(builder: dialog),
      ),
    );
    // A document of its own: Overlay boxes of its content (a Popover, a
    // Tooltip, a Select's menu) go above it, also when a nested Navigator
    // holds the page.
    return ExcludeSemantics(
      excluding: envelope.hidden,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onClose,
        child: ColoredBox(
          color: theme.color(A2uiColorToken.backdrop),
          child: Overlay.wrap(
            child: Padding(
              padding: padding,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: width == null || width > available
                        ? available
                        : width,
                    maxWidth: width == null || width > available
                        ? available
                        : width,
                    maxHeight: screen.height * .9,
                  ),
                  child: FocusScope(
                    node: _scope,
                    parentNode: FocusScope.of(context),
                    onKeyEvent: (_, event) => OpenOverlay.handleKey(event),
                    child: FocusTraversalGroup(
                      child: OverlayRoot.portal(
                        child: ClickCapture.outside(
                          child: GestureDetector(
                            // `event.stopPropagation()`: a click in the
                            // dialog is none on the backdrop.
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTap: () {},
                            child: OverlaySelection(child: box),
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
      ),
    );
  }
}

/// The dialog's close button: a 32px round `<button>` with a × (feedback.
/// tsx:618-634).
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Close',
    onTap: onPressed,
    child: Activatable(
      excludeSemantics: true,
      onActivate: onPressed,
      shortcuts: buttonShortcuts,
      borderRadius: BorderRadius.circular(9999),
      child: SizedBox(
        height: 32,
        child: Center(
          child: Text(
            '×',
            style: TextStyle(
              fontSize: 20,
              height: 1,
              fontWeight: FontWeight.w400,
              color: A2uiKitScope.themeOf(
                context,
              ).color(A2uiColorToken.textSecondary),
            ),
          ),
        ),
      ),
    ),
  );
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/feedback.tsx
