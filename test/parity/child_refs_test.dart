// Parity tests of typed child references inside props, ported from
// packages/react-core/src/v2/generative-ui/__tests__/child-refs.test.tsx
// (MIT, (c) Atai Barkai). Each test names its upstream line.
//
// Parity for: Tabs, (engine)
//
// Upstream declares a test catalog with a Tabs of its own (a list of
// `{title, child}`) that shows every panel. Here it is an override of the
// standard Tabs, whose schema has the same `tabs`, over what mounts the
// kit's own nested children (NestedChildren). `data-testid` is a key.
//
// Not ported (no subject here):
// - child-refs.test.tsx:89 "renders a childList() inside a list prop, with
//   ids and with a template": no component of the catalog declares a list
//   of children inside a list prop.
// - child-refs.test.tsx:123 "shows the prop as componentId in the compact
//   schema and keeps the manifest serializable": CopilotKit's compact
//   prompt schema and its zod manifest. An agent of this package gets the
//   exported catalog document, where a child is a `ComponentId`.
// - child-refs.test.tsx:164 and :185, the `childRefs` that
//   `createGenerativeUI` collects from a zod union: a2ui_core finds the
//   references in the JSON Schema itself.

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/nested_children.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/parity.dart';

/// A standard Text.
Map<String, Object?> _text(String id, Object text) => {
  'id': id,
  'component': 'Text',
  'text': text,
};

/// The texts drawn in the section with the test id [id], joined: upstream's
/// `getByTestId(id).textContent`.
String _textContent(WidgetTester tester, String id) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byType(RichText),
      ),
    )
    .map((text) => text.text.toPlainText())
    .join();

/// Upstream's test Tabs: a section per tab, each holding its child.
Widget _buildTestTabs(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final tabs = props.list('tabs').cast<Map<Object?, Object?>>();
  return NestedChildren(
    node: node,
    refs: tabs.map((tab) => tab['child']),
    builder: (context, childOf) => Column(
      children: [
        for (final tab in tabs)
          KeyedSubtree(
            key: ValueKey('tab-${tab['title']}'),
            child: buildChild(childOf(tab['child'])!),
          ),
      ],
    ),
  );
}

/// Renders [components] in upstream's test catalog.
Future<ParitySurface> _render(
  WidgetTester tester,
  List<Map<String, Object?>> components, {
  Map<String, Object?>? data,
}) => renderStandard(
  tester,
  components,
  data: data,
  options: const A2uiKitOptions(
    look: A2uiKitLook.standard,
    overrides: {'Tabs': _buildTestTabs},
  ),
);

void main() {
  group('typed child references', () {
    // child-refs.test.tsx:71
    testWidgets('renders a child() inside a list prop, in place of the id', (
      tester,
    ) async {
      final app = await _render(tester, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            {'title': 'A', 'child': 'a'},
            {'title': 'B', 'child': 'b'},
          ],
        },
        _text('a', 'panel a'),
        _text('b', 'panel b'),
      ]);
      expect(_textContent(tester, 'tab-A'), 'panel a');
      expect(_textContent(tester, 'tab-B'), 'panel b');
      expect(app.errors, isEmpty);
    });

    // child-refs.test.tsx:111
    testWidgets('resolves a bound list of tabs from the data model before '
        'rendering its children', (tester) async {
      await _render(
        tester,
        [
          {
            'id': 'root',
            'component': 'Tabs',
            'tabs': {'@path': '/tabs'},
          },
          _text('a', 'from data'),
        ],
        data: {
          'tabs': [
            {'title': 'A', 'child': 'a'},
          ],
        },
      );
      expect(_textContent(tester, 'tab-A'), 'from data');
    });
  });

  group('standard Tabs', () {
    // child-refs.test.tsx:216
    testWidgets('renders Tabs from typed child references', (tester) async {
      final view = await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            {'title': 'One', 'child': 'a'},
            {'title': 'Two', 'child': 'b'},
          ],
        },
        _text('a', 'panel one'),
        _text('b', 'panel two'),
      ]);
      // findByRole("tabpanel").textContent.
      final panel = find.semantics.byPredicate(
        (node) => node.role == SemanticsRole.tabPanel,
      );
      List<String> texts() {
        final labels = <String>[];
        panel.evaluate().single.visitChildren((node) {
          labels.add(node.label);
          return true;
        });
        return labels;
      }

      expect(texts(), ['panel one']);
      // getByRole("tab", {name: "Two"}).
      final two = find.semantics.byPredicate(
        (node) => node.role == SemanticsRole.tab && node.label == 'Two',
      );
      expect(two, findsOne);
      await tester.tap(find.text('Two', findRichText: true));
      await tester.pump();
      expect(texts(), ['panel two']);
      expect(view.errors, isEmpty);
    });
  });
}
