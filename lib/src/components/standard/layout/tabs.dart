import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/nested_children.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show isDrawnChild;
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/inline_markdown.dart';
import 'package:a2ui_kit/src/foundation/text/inline_text.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The standard `Tabs`: a row of titles over the panel of the selected one
/// (layout.tsx:811-944).
///
/// Each of `tabs` has a `title` and a `child`; only the selected panel is
/// built. `selectedIndex` (0 unless set) opens a tab, and one bound to a
/// path is written as the user changes it. The row is one tab stop: a
/// click, a tap, the left and right arrows (round the ends), Home and End
/// select a tab. A row wider than the box scrolls sideways.
Widget buildTabs(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final tabs = [
    for (final raw in props.list('tabs'))
      if (ComponentProps.unwrap(raw) case final Map<Object?, Object?> tab) tab,
  ];
  if (tabs.isEmpty) return const SizedBox.shrink();
  return NestedChildren(
    node: node,
    refs: tabs.map((tab) => tab['child']),
    builder: (context, childOf) => _Tabs(
      tabs: [
        for (final tab in tabs)
          (
            title: ComponentProps.asString(tab['title']) ?? '',
            child: switch (childOf(tab['child'])) {
              final child? when isDrawnChild(child) => child,
              _ => null,
            },
          ),
      ],
      selectedIndex: props.number('selectedIndex'),
      write: valueWriter(node, props, 'selectedIndex'),
      buildChild: buildChild,
    ),
  );
}

typedef _Tab = ({String title, KitNode? child});

class _Tabs extends StatefulWidget {
  const _Tabs({
    required this.tabs,
    required this.selectedIndex,
    required this.write,
    required this.buildChild,
  });

  final List<_Tab> tabs;
  final double? selectedIndex;
  final bool Function(Object? value)? write;
  final ChildWidgetBuilder buildChild;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  /// The Tabs' own state, for a `selectedIndex` that is not set.
  double _ownIndex = 0;

  /// What the user made of a literal `selectedIndex`, which has no path to
  /// write to: it wins over a newer literal too.
  double? _edited;
  final Map<int, GlobalKey<_TabButtonState>> _keys = {};

  /// `Math.min(Math.max(0, selectedIndex ?? ownIndex), count - 1)`
  /// (layout.tsx:836-839): an index between two tabs selects none.
  double get _selected {
    final given =
        (widget.write == null ? _edited : null) ?? widget.selectedIndex;
    final last = widget.tabs.length - 1.0;
    final index = given ?? _ownIndex;
    return index < 0 ? 0 : (index > last ? last : index);
  }

  void _select(double index, {bool focus = false}) {
    final write = widget.write;
    setState(() {
      _ownIndex = index;
      if (write == null) _edited = index;
    });
    write?.call(index);
    if (focus) _keys[index]?.currentState?.focus();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final count = widget.tabs.length;
    final double next;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        next = (_selected + 1) % count;
      case LogicalKeyboardKey.arrowLeft:
        next = (_selected - 1 + count) % count;
      case LogicalKeyboardKey.home:
        next = 0;
      case LogicalKeyboardKey.end:
        next = count - 1;
      default:
        return KeyEventResult.ignored;
    }
    _select(next, focus: true);
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(_Tabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    _keys.removeWhere((index, _) => index >= widget.tabs.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final selected = _selected;
    final list = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.color(A2uiColorToken.borderDefault)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 1),
        // `overflow-x: auto` clips at the padding box both ways: a tab's
        // focus ring shows only beside it.
        child: ClipRect(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            primary: false,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.tabBar,
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                includeSemantics: false,
                onKeyEvent: _key,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: theme.space(1),
                  children: [
                    for (final (index, tab) in widget.tabs.indexed)
                      _TabButton(
                        key: _keys[index] ??= GlobalKey(
                          debugLabel: 'a2ui tab $index',
                        ),
                        title: tab.title,
                        selected: index == selected,
                        onPressed: () => _select(index.toDouble()),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final panel = widget.tabs.indexed
        .where((entry) => entry.$1 == selected)
        .firstOrNull;
    return CssFlex(
      flex: A2uiFlexStyle(rowGap: theme.space(3)),
      box: const A2uiBoxStyle(
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      ),
      children: [
        list,
        if (panel case (final index, final tab))
          // `key={index}` (layout.tsx:924): another tab is another panel.
          KeyedSubtree(
            key: ValueKey(index),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.tabPanel,
              label: tab.title.isEmpty ? null : tab.title,
              child: flexContainer(
                context,
                props: const ComponentProps({}),
                css:
                    ContainerCss.layout(
                        const ComponentProps({}),
                        theme: theme,
                        fontSize: baseFontSize(context),
                      )
                      ..direction = Axis.vertical
                      ..gap = A2uiLength.px(theme.space(3)),
                children: [?tab.child],
                buildChild: widget.buildChild,
                childPosition: CardScope.of(context),
                wired: false,
              ),
            ),
          ),
      ],
    );
  }
}

/// One `<button role="tab">` (layout.tsx:890-920).
class _TabButton extends StatefulWidget {
  const _TabButton({
    required this.title,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String title;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton> {
  // Roving `tabIndex`: Tab reaches the selected one only; a press focuses
  // any.
  late final FocusNode _node = FocusNode(
    debugLabel: 'a2ui tab',
    skipTraversal: !widget.selected,
  );
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);

  void _changed() => setState(() {});

  void focus() => focusAndShow(_node);

  void _press() {
    ClickCapture.notify(context);
    widget.onPressed();
  }

  @override
  void didUpdateWidget(_TabButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _node.skipTraversal = !widget.selected;
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final color = theme.color(
      widget.selected
          ? A2uiColorToken.textDefault
          : A2uiColorToken.textSecondary,
    );
    return Semantics(
      container: true,
      role: SemanticsRole.tab,
      selected: widget.selected,
      label: widget.title,
      onTap: _press,
      child: FocusableActionDetector(
        focusNode: _node,
        mouseCursor: SystemMouseCursors.click,
        shortcuts: buttonShortcuts,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _press();
              return null;
            },
          ),
        },
        child: _focus.listen(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _press,
            child: ExcludeSemantics(
              child: FocusRing(
                visible: _focus.visible,
                child: DecoratedBox(
                  // `border-bottom: 2px` and `margin-bottom: -1px`: the
                  // lower pixel lies on the list's border, outside its
                  // padding box, where `overflow` cuts it off.
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: widget.selected
                            ? theme.color(A2uiColorToken.textDefault)
                            : const Color(0x00000000),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      theme.space(3),
                      theme.space(2),
                      theme.space(3),
                      theme.space(2) + 1,
                    ),
                    child: InlineText(
                      segments: collapseCssWhitespace([
                        InlinePlain(widget.title),
                      ]),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w500,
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

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/layout.tsx
