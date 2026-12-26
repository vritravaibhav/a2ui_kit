// Chromium 159.0.8154.13's rule for what `element.focus()` scrolls into view
// (core/scroll/scroll_alignment.cc:51-58, scroll_into_view_util.cc:536-612).

import 'package:a2ui_kit/src/foundation/interaction/focus_scroll.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A 100px box from 500 to 600 of a 1200px page, in a 300px window.
  Future<(ScrollController, FocusNode)> pump(
    WidgetTester tester, {
    Axis axis = Axis.vertical,
    double before = 500,
    double extent = 100,
    bool reverse = false,
  }) async {
    final scroll = ScrollController();
    final node = FocusNode();
    addTearDown(scroll.dispose);
    addTearDown(node.dispose);
    Widget space(double size) =>
        axis == Axis.vertical ? SizedBox(height: size) : SizedBox(width: size);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.square(
            dimension: 300,
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: axis,
              reverse: reverse,
              child: Flex(
                direction: axis,
                children: [
                  space(before),
                  Focus(focusNode: node, child: space(extent)),
                  space(1200 - before - extent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return (scroll, node);
  }

  Future<double> focusFrom(
    WidgetTester tester,
    (ScrollController, FocusNode) page,
    double from,
  ) async {
    final (scroll, node) = page;
    scroll.jumpTo(from);
    await tester.pump();
    focusAndShow(node);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    return scroll.offset;
  }

  testWidgets('a box out of sight goes to the middle', (tester) async {
    final page = await pump(tester);
    expect(await focusFrom(tester, page, 0), 400);
    expect(await focusFrom(tester, page, 900), 400);
    // Edge to edge is out of sight.
    expect(await focusFrom(tester, page, 200), 400);
    expect(await focusFrom(tester, page, 600), 400);
  });

  testWidgets('a box near the end goes as far as the page does', (
    tester,
  ) async {
    final page = await pump(tester, before: 1100);
    expect(await focusFrom(tester, page, 0), 900);
  });

  testWidgets('a box cut at the top or bottom goes to that edge', (
    tester,
  ) async {
    final page = await pump(tester);
    expect(await focusFrom(tester, page, 250), 300);
    expect(await focusFrom(tester, page, 550), 500);
  });

  testWidgets('a box in sight stays, and one larger than the window', (
    tester,
  ) async {
    final page = await pump(tester);
    expect(await focusFrom(tester, page, 300), 300);
    expect(await focusFrom(tester, page, 420), 420);
    expect(await focusFrom(tester, page, 500), 500);
    final large = await pump(tester, extent: 400);
    expect(await focusFrom(tester, large, 550), 550);
    // Cut below, it shows its start; cut above, its end.
    expect(await focusFrom(tester, large, 450), 500);
    expect(await focusFrom(tester, large, 650), 600);
  });

  testWidgets(
    'a box cut at a side stays, one out of sight goes to the middle',
    (tester) async {
      final page = await pump(tester, axis: Axis.horizontal);
      expect(await focusFrom(tester, page, 250), 250);
      expect(await focusFrom(tester, page, 550), 550);
      expect(await focusFrom(tester, page, 0), 400);
    },
  );

  for (final reverse in [false, true]) {
    testWidgets('the page scrolls too, to where the inner box then shows it'
        '${reverse ? ', reversed' : ''}', (tester) async {
      final outer = ScrollController();
      final inner = ScrollController();
      final node = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);
      addTearDown(node.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            controller: outer,
            child: Column(
              children: [
                const SizedBox(height: 1000),
                SizedBox(
                  height: 200,
                  width: 100,
                  child: ListView(
                    controller: inner,
                    reverse: reverse,
                    padding: EdgeInsets.zero,
                    children: [
                      const SizedBox(height: 240),
                      Focus(focusNode: node, child: const SizedBox(height: 20)),
                      const SizedBox(height: 600),
                    ],
                  ),
                ),
                const SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      );
      focusAndShow(node);
      await tester.pump();
      // 240 to 260 of the inner box, in the middle of its 200px.
      expect(inner.offset, 150);
      // Then 1090 to 1110 of the page, in the middle of the 600px screen.
      expect(outer.offset, 800);
      expect(
        tester
            .getRect(
              find.byWidgetPredicate((w) => w is Focus && w.focusNode == node),
            )
            .center
            .dy,
        300,
      );
    });
  }

  testWidgets('outside a scroll box it only takes the focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    // Not in the tree yet: nothing to show.
    focusAndShow(node);
    await tester.pumpWidget(Focus(focusNode: node, child: const SizedBox()));
    focusAndShow(node);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  });
}
