import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show isDrawnChild;
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/anchored_overlay.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/layout/fit_content.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/text_styles.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `Tooltip`: shows its `content` above its `trigger` while the
/// mouse is over either, or while the trigger has the focus
/// (text.tsx:465-550).
///
/// The trigger is a tab stop, and a tap focuses it, so a finger opens the
/// tip too; a press elsewhere and Escape hide it. The bubble is at most
/// 240px wide, 6px above the trigger and centred on it. A screen reader
/// reads the content as the trigger's tooltip.
///
/// Deliberate difference: the tip goes in the nearest Overlay, above every
/// clip and scroll box. Where the Overlay's edge would cut it, it moves below
/// the trigger or along the edge; a browser cuts it at the page's edge.
Widget buildTooltip(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = TooltipProps(props);
  Widget slot(KitNode? child) => flexContainer(
    context,
    props: const ComponentProps({}),
    css: ContainerCss.layout(
      const ComponentProps({}),
      theme: A2uiKitScope.themeOf(context),
      fontSize: baseFontSize(context),
    )..inline = true,
    children: [if (child != null && isDrawnChild(child)) child],
    buildChild: buildChild,
    childPosition: CardScope.of(context),
    wired: false,
  );
  return _Tooltip(trigger: slot(view.trigger), content: slot(view.content));
}

class _Tooltip extends StatefulWidget {
  const _Tooltip({required this.trigger, required this.content});

  final Widget trigger;
  final Widget content;

  @override
  State<_Tooltip> createState() => _TooltipState();
}

class _TooltipState extends State<_Tooltip> with AfterEachFrame {
  final FocusNode _node = FocusNode(debugLabel: 'a2ui Tooltip');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);
  late final HoverGroup _hover = HoverGroup(
    onEnter: () => _setOpen(open: true),
    onLeave: () => _setOpen(open: false),
  );
  final OverlayPortalController _portal = OverlayPortalController();
  final Object _group = Object();
  final GlobalKey _tip = GlobalKey(debugLabel: 'a2ui Tooltip content');
  bool _hadFocus = false;
  bool _open = false;
  String _description = '';

  void _changed() => setState(() {});

  void _setOpen({required bool open}) {
    if (mounted && _open != open) setState(() => _open = open);
  }

  /// `focusin` and `focusout` (text.tsx:477-480, :521-522): any focus change
  /// inside the trigger opens the tip, the focus leaving it closes it.
  void _focusChanged() {
    final had = _hadFocus;
    _hadFocus = _node.hasFocus;
    if (_hadFocus) {
      _setOpen(open: true);
    } else if (had) {
      _setOpen(open: false);
    }
  }

  /// A browser takes the focus off the trigger for a press elsewhere, which
  /// hides the tip; Flutter leaves it. A control the press itself focuses
  /// keeps it: its request is in by then.
  void _pressedOutside(PointerDownEvent _) {
    if (!_open) return;
    scheduleMicrotask(() {
      if (mounted && _node.hasFocus) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
    });
    _setOpen(open: false);
  }

  @override
  void afterFrame() {
    final tip = _tip.currentContext;
    if (tip == null) return;
    final description = accessibleTextOf(tip as Element);
    if (description != _description) {
      setState(() => _description = description);
    }
  }

  @override
  void initState() {
    super.initState();
    // Always mounted, hidden until it opens (`hidden`, text.tsx:530): the
    // trigger's description is its text.
    _portal.show();
    FocusManager.instance.addListener(_focusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final base = baseFontSize(context);
    final (em, lineHeight) = textScale(A2uiTextSize.xs);
    // `padding: 4px 8px`, radius sm, the inverted surface, SHADOW_MD
    // (text.tsx:541-554).
    final bubble = Container(
      key: _tip,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.color(A2uiColorToken.surfaceInverted),
        borderRadius: BorderRadius.circular(theme.radius('sm') ?? 6),
        boxShadow: theme.shadow(A2uiShadowToken.md),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: theme.color(A2uiColorToken.onAccent),
          fontSize: base * em,
          height: lineHeight,
        ),
        child: widget.content,
      ),
    );
    // `width: max-content; max-width: 100%` (text.tsx:496-502): the wrapper
    // hugs the trigger, also where the container stretches it.
    return CssFitContent(
      alignment: AlignmentDirectional.topStart.resolve(
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      ),
      child: OverlayRoot(
        tapGroup: _group,
        hover: _hover,
        outer: OverlayRoot.of(context),
        child: TapRegion(
          groupId: _group,
          onTapOutside: _pressedOutside,
          child: _hover.region(
            Builder(
              builder: (context) => OverlayPortal.overlayChildLayoutBuilder(
                controller: _portal,
                overlayChildBuilder: (_, info) => Offstage(
                  offstage: !_open,
                  child: AnchoredBox(
                    anchor: MatrixUtils.transformRect(
                      info.childPaintTransform,
                      Offset.zero & info.childSize,
                    ),
                    side: AnchorSide.top,
                    align: AnchorAlign.center,
                    // `paddingBottom: 6`: the mouse crosses it onto the tip.
                    offset: 6,
                    bridge: true,
                    maxContentWidth: 240,
                    child: OverlayRoot.within(
                      context,
                      // The trigger reads it as its description; as an
                      // element of its own it would be read twice.
                      ExcludeSemantics(
                        child: SelectionContainer.disabled(child: bubble),
                      ),
                    ),
                  ),
                ),
                child: Semantics(
                  container: true,
                  tooltip: _description.isEmpty ? null : _description,
                  child: Focus(
                    focusNode: _node,
                    onKeyEvent: (_, event) {
                      if (event is! KeyUpEvent &&
                          event.logicalKey == LogicalKeyboardKey.escape) {
                        _setOpen(open: false);
                      }
                      // Not stopped: it goes on to a dialog around it.
                      return KeyEventResult.ignored;
                    },
                    child: _focus.listen(
                      holdsFocusables: true,
                      child: FocusRing(
                        visible: _focus.visible,
                        offset: 2,
                        child: widget.trigger,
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

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/text.tsx
