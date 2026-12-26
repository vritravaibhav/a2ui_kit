// The Accordion is shadcn/ui's over Radix's (components/ui/accordion.tsx;
// radix-ui's Accordion and Collapsible, tw-animate-css's `accordion-down`
// and `accordion-up`): the behaviour below is theirs as the playground's
// lockfile resolves them, read and not copied.

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/nested_children.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show isDrawnChild;
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/interaction/click_capture.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The playground `Accordion`: a card of `items`, each a title that opens
/// its `text` and `child` (renderers/layout.tsx:37-68).
///
/// One item is open at a time, the first at the start, and a click on it
/// closes it; with `multiple`, any number is open, none at the start. The
/// panel opens and closes in 200ms, at once with reduced motion. Tab
/// reaches each title, Enter and Space toggle it, and the up and down
/// arrows (round the ends), Home and End move between them.
Widget buildAccordion(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = AccordionProps(props);
  final multiple = view.multiple ?? false;
  final items = [
    for (final raw in view.items)
      if (ComponentProps.unwrap(raw) case final Map<Object?, Object?> item)
        item,
  ];
  return NestedChildren(
    node: node,
    refs: items.map((item) => item['child']),
    builder: (context, childOf) => _Accordion(
      // `multiple` picks between two elements, each with its own state.
      key: ValueKey(multiple),
      multiple: multiple,
      buildChild: buildChild,
      items: [
        for (final item in items)
          (
            title: playgroundString(ComponentProps.unwrap(item['title'])),
            text: playgroundString(ComponentProps.unwrap(item['text'])),
            child: switch (childOf(item['child'])) {
              final child? when isDrawnChild(child) => child,
              _ => null,
            },
          ),
      ],
    ),
  );
}

typedef _Item = ({String title, String text, KitNode? child});

class _Accordion extends StatefulWidget {
  const _Accordion({
    required this.multiple,
    required this.items,
    required this.buildChild,
    super.key,
  });

  final bool multiple;
  final List<_Item> items;
  final ChildWidgetBuilder buildChild;

  @override
  State<_Accordion> createState() => _AccordionState();
}

class _AccordionState extends State<_Accordion> {
  /// The open items; `defaultValue="0"` without `multiple`.
  late final Set<int> _open = {if (!widget.multiple) 0};
  final List<FocusNode> _triggers = [];

  void _toggle(int index) => setState(() {
    if (_open.remove(index)) return;
    if (!widget.multiple) _open.clear();
    _open.add(index);
  });

  KeyEventResult _key(int index, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final count = widget.items.length;
    final int next;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.home:
        next = 0;
      case LogicalKeyboardKey.end:
        next = count - 1;
      case LogicalKeyboardKey.arrowDown:
        next = (index + 1) % count;
      case LogicalKeyboardKey.arrowUp:
        next = (index - 1 + count) % count;
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
        // Taken, and they move nothing in a vertical accordion.
        next = index;
      default:
        return KeyEventResult.ignored;
    }
    focusAndShow(_triggers[next]);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    for (final node in _triggers) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final count = widget.items.length;
    while (_triggers.length < count) {
      _triggers.add(FocusNode(debugLabel: 'a2ui accordion trigger'));
    }
    return Container(
      width: double.infinity,
      decoration: playgroundCardDecoration(tokens),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in widget.items.indexed)
            DecoratedBox(
              key: ValueKey(index),
              // `border-[var(--a2-line)] px-4 last:border-b-0`.
              decoration: BoxDecoration(
                border: index == count - 1
                    ? null
                    : Border(bottom: BorderSide(color: tokens.line)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  index == count - 1 ? 0 : 1,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Trigger(
                      node: _triggers[index],
                      title: item.title,
                      open: _open.contains(index),
                      onPressed: () => _toggle(index),
                      onKey: (event) => _key(index, event),
                    ),
                    _Panel(
                      open: _open.contains(index),
                      item: item,
                      buildChild: widget.buildChild,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A `<h3>` with the `<button>` of an item.
class _Trigger extends StatefulWidget {
  const _Trigger({
    required this.node,
    required this.title,
    required this.open,
    required this.onPressed,
    required this.onKey,
  });

  final FocusNode node;
  final String title;
  final bool open;
  final VoidCallback onPressed;
  final KeyEventResult Function(KeyEvent event) onKey;

  @override
  State<_Trigger> createState() => _TriggerState();
}

class _TriggerState extends State<_Trigger> {
  late final FocusVisibility _focus = FocusVisibility(widget.node)
    ..addListener(_changed);

  void _changed() => setState(() {});

  void _press() {
    ClickCapture.notify(context);
    widget.onPressed();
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
    final tokens = playgroundTokens(context);
    final ring = A2uiKitScope.themeOf(
      context,
    ).color(A2uiColorToken.outlineRing);
    return Semantics(
      container: true,
      header: true,
      headingLevel: 3,
      explicitChildNodes: true,
      child: Semantics(
        container: true,
        button: true,
        expanded: widget.open,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: (_, event) => widget.onKey(event),
          child: FocusableActionDetector(
            focusNode: widget.node,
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
                onTap: _press,
                child: CustomPaint(
                  foregroundPainter: _focus.visible ? _RingPainter(ring) : null,
                  child: Padding(
                    // `border border-transparent py-2.5`.
                    padding: const EdgeInsets.symmetric(
                      horizontal: 1,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            widget.title,
                            style: playgroundText(
                              13,
                              weight: FontWeight.w500,
                              color: tokens.foreground,
                            ),
                          ),
                        ),
                        LucideGlyph(
                          lucideImport(
                            widget.open ? 'ChevronUp' : 'ChevronDown',
                            LucideRelease.playground,
                          ),
                          size: 16,
                          color: tokens.mutedForeground,
                        ),
                      ],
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

/// `focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50`
/// on `rounded-lg` (`--radius: 0.625rem`): the 1px border in the ring colour
/// and a 3px ring of half its strength round it.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.ring);

  /// `--ring` at 50%.
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas
      ..drawDRRect(box.inflate(3), box, Paint()..color = ring)
      ..drawDRRect(
        box,
        box.deflate(1),
        Paint()..color = ring.withValues(alpha: (ring.a * 2).clamp(0, 1)),
      );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => ring != oldDelegate.ring;
}

/// The content of an item: mounted while it is open, and while it closes.
class _Panel extends StatefulWidget {
  const _Panel({
    required this.open,
    required this.item,
    required this.buildChild,
  });

  final bool open;
  final _Item item;
  final ChildWidgetBuilder buildChild;

  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> with SingleTickerProviderStateMixin {
  // `accordion-down 0.2s ease-out`, `accordion-up 0.2s ease-out`; an item
  // open at the start does not play it.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: widget.open ? 1 : 0,
  )..addStatusListener((_) => setState(() {}));
  late final CurvedAnimation _height = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeOut.flipped,
  );

  @override
  void didUpdateWidget(_Panel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _controller.forward(from: 0);
    } else {
      _controller.reverse(from: 1);
    }
  }

  @override
  void dispose() {
    _height.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.open && _controller.isDismissed) return const SizedBox.shrink();
    final theme = A2uiKitScope.themeOf(context);
    final item = widget.item;
    final style = playgroundText(
      12.5,
      height: 1.625,
      color: playgroundTokens(context).mutedForeground,
    );
    final child = item.child;
    final scope = A2uiKitScope.maybeOf(context);
    Widget content = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DefaultTextStyle.merge(
        style: style,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          // `[&_p:not(:last-child)]:mb-4`.
          spacing: 16,
          children: [
            if (item.text.isNotEmpty) Text(item.text),
            if (child != null)
              flexContainer(
                context,
                props: const ComponentProps({}),
                css: ContainerCss.layout(
                  const ComponentProps({}),
                  theme: theme,
                  fontSize: 12.5,
                )..direction = Axis.vertical,
                children: [child],
                buildChild: widget.buildChild,
                childPosition: CardScope.of(context),
                wired: false,
              ),
          ],
        ),
      ),
    );
    if (scope != null) {
      // `[&_a]:underline`: the links inside are underlined.
      content = A2uiKitScope(
        options: scope.options,
        theme: theme.copyWith(
          typography: theme.typography.copyWith(linkUnderline: true),
        ),
        child: content,
      );
    }
    // `role="region"` labelled by the title.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.region,
      label: item.title.isEmpty ? null : item.title,
      child: SizeTransition(
        sizeFactor: _height,
        alignment: Alignment.topCenter,
        child: content,
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/layout.tsx, examples/showcases/a2ui-playground/src/components/ui/accordion.tsx
