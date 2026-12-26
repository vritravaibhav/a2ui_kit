// Widget tests of Tabs and Accordion, and of the children their lists name
// (NestedChildren).

import 'dart:ui' show Tristate;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart' show agentWrite, renderStandard;

final A2uiKitTheme _standard = A2uiKitTheme.standard(Brightness.light);

final List<(String, A2uiKitTheme?, Brightness)> _looks = [
  for (final brightness in Brightness.values) ...[
    ('playground, ${brightness.name}', null, brightness),
    (
      'standard, ${brightness.name}',
      A2uiKitTheme.standard(brightness),
      brightness,
    ),
  ],
];

Map<String, Object?> _text(String id, Object text) => {
  'id': id,
  'component': 'Text',
  'text': text,
};

/// Tabs `One`, `Two`, `Three` over texts `First`, `Second`, `Third`.
List<Map<String, Object?>> _tabs([Map<String, Object?> props = const {}]) => [
  {
    'id': 'root',
    'component': 'Tabs',
    'tabs': [
      {'title': 'One', 'child': 'a'},
      {'title': 'Two', 'child': 'b'},
      {'title': 'Three', 'child': 'c'},
    ],
    ...props,
  },
  _text('a', 'First'),
  _text('b', 'Second'),
  _text('c', 'Third'),
];

List<Map<String, Object?>> _accordion([
  Map<String, Object?> props = const {},
]) => [
  {
    'id': 'root',
    'component': 'Accordion',
    'items': [
      {'title': 'Shipping', 'text': 'Two days', 'child': 'a'},
      {'title': 'Returns', 'text': 'Thirty days'},
      {'title': 'Support', 'child': 'b'},
    ],
    ...props,
  },
  _text('a', 'Free over 50'),
  _text('b', 'Write to us'),
];

final SemanticsFinder _selectedTabs = find.semantics.byPredicate(
  (node) =>
      node.role == SemanticsRole.tab &&
      node.getSemanticsData().flagsCollection.isSelected == Tristate.isTrue,
);

Iterable<FocusRing> _rings(WidgetTester tester) => tester
    .widgetList<FocusRing>(find.byType(FocusRing))
    .where((ring) => ring.visible);

void main() {
  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  group('Tabs', () {
    testWidgets('shows the first panel; a tap shows another', (tester) async {
      await pumpComponents(tester, theme: _standard, _tabs());
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      expect(_selectedTabs.evaluate().single.label, 'Two');
    });

    testWidgets('a bound selectedIndex moves it and is written back', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'tab': 2},
        _tabs({
          'selectedIndex': {'@path': '/tab'},
        }),
      );
      expect(find.text('Third'), findsOneWidget);
      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(surfaces.surface.dataModel.get('/tab'), 1);
      surfaces.setData('/tab', 0);
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
      // Past the ends: the nearest tab.
      surfaces.setData('/tab', 9);
      await tester.pump();
      expect(find.text('Third'), findsOneWidget);
      surfaces.setData('/tab', -4);
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
    });

    testWidgets('a literal selectedIndex is where it starts', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _tabs({'selectedIndex': 1}),
      );
      expect(find.text('Second'), findsOneWidget);
      await tester.tap(find.text('Three'));
      await tester.pump();
      expect(find.text('Third'), findsOneWidget);
    });

    testWidgets('one tab stop; arrows, Home and End select and focus', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['tabs', 'after'],
        },
        {..._tabs().first, 'id': 'tabs'},
        ..._tabs().skip(1),
        {
          'id': 'after',
          'component': 'Button',
          'label': 'After',
          'onClick': {
            'event': {'name': 'after'},
          },
        },
      ]);
      await key(tester, LogicalKeyboardKey.tab);
      expect(_rings(tester), hasLength(1));
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Second'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.end);
      expect(find.text('Third'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('First'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(find.text('Third'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.home);
      expect(find.text('First'), findsOneWidget);
      expect(_rings(tester), hasLength(1));
      // Out of the row with one Tab, back into the selected tab with one.
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.tab);
      final button = FocusManager.instance.primaryFocus;
      expect(button!.debugLabel, isNot('a2ui tab'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'a2ui tab');
      expect(find.text('Second'), findsOneWidget);
      // Enter and Space on the tab that is selected keep it.
      await key(tester, LogicalKeyboardKey.enter);
      await key(tester, LogicalKeyboardKey.space);
      expect(find.text('Second'), findsOneWidget);
    });

    testWidgets('no ring after a mouse press', (tester) async {
      await pumpComponents(tester, theme: _standard, _tabs());
      await tester.tap(find.text('Two'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'a2ui tab');
      expect(_rings(tester), isEmpty);
    });

    testWidgets('a screen reader gets a tab bar, tabs and the panel', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, _tabs());
      SemanticsFinder role(SemanticsRole role) =>
          find.semantics.byPredicate((node) => node.role == role);
      expect(role(SemanticsRole.tabBar), findsOne);
      expect(role(SemanticsRole.tab), findsExactly(3));
      expect(role(SemanticsRole.tabPanel).evaluate().single.label, 'One');
      tester.semantics.tap(find.semantics.byLabel('Three'));
      await tester.pump();
      expect(role(SemanticsRole.tabPanel).evaluate().single.label, 'Three');
      expect(find.text('Third'), findsOneWidget);
    });

    testWidgets('a row wider than the box scrolls to the tab the keys select', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, width: 240, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            for (var i = 0; i < 8; i++) {'title': 'Section $i', 'child': 'c$i'},
          ],
        },
        for (var i = 0; i < 8; i++) _text('c$i', 'Panel $i'),
      ]);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text('Section 7')).left, greaterThan(240));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.end);
      expect(find.text('Panel 7'), findsOneWidget);
      expect(
        tester.getRect(find.text('Section 7')).right,
        lessThanOrEqualTo(240),
      );
      await key(tester, LogicalKeyboardKey.home);
      expect(
        tester.getRect(find.text('Section 0')).left,
        greaterThanOrEqualTo(0),
      );
    });

    testWidgets('no tabs draw nothing', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {'id': 'root', 'component': 'Tabs', 'tabs': <Object?>[]},
      ]);
      expect(find.byType(FocusRing), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Accordion', () {
    testWidgets('one item is open, the first at the start', (tester) async {
      await pumpComponents(tester, _accordion());
      expect(find.text('Two days'), findsOneWidget);
      expect(find.text('Free over 50'), findsOneWidget);
      expect(find.text('Thirty days'), findsNothing);
      await tester.tap(find.text('Returns'));
      await tester.pumpAndSettle();
      expect(find.text('Two days'), findsNothing);
      expect(find.text('Thirty days'), findsOneWidget);
      // `collapsible`: a click on the open one closes it.
      await tester.tap(find.text('Returns'));
      await tester.pumpAndSettle();
      expect(find.text('Thirty days'), findsNothing);
      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();
      expect(find.text('Write to us'), findsOneWidget);
    });

    testWidgets('multiple: any number, none at the start', (tester) async {
      await pumpComponents(tester, _accordion({'multiple': true}));
      expect(find.text('Two days'), findsNothing);
      await tester.tap(find.text('Shipping'));
      await tester.tap(find.text('Returns'));
      await tester.pumpAndSettle();
      expect(find.text('Two days'), findsOneWidget);
      expect(find.text('Thirty days'), findsOneWidget);
      await tester.tap(find.text('Shipping'));
      await tester.pumpAndSettle();
      expect(find.text('Two days'), findsNothing);
      expect(find.text('Thirty days'), findsOneWidget);
    });

    testWidgets('it opens and closes in 200ms, ease-out', (tester) async {
      await pumpComponents(tester, _accordion({'multiple': true}));
      double bottom() => tester.getRect(find.text('Returns')).top;
      final closed = bottom();
      await tester.tap(find.text('Shipping'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final half = bottom();
      await tester.pump(const Duration(milliseconds: 101));
      final open = bottom();
      expect(open, greaterThan(closed + 40));
      // `ease-out` is past the middle at half time.
      expect(half, greaterThan((closed + open) / 2));
      expect(half, lessThan(open));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.tap(find.text('Shipping'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(bottom(), lessThan((closed + open) / 2));
      expect(find.text('Two days'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 101));
      await tester.pump();
      expect(bottom(), closed);
      expect(find.text('Two days'), findsNothing);
    });

    testWidgets('with reduced motion it opens at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpComponents(tester, _accordion({'multiple': true}));
      await tester.tap(find.text('Returns'));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      final open = tester.getRect(find.text('Support')).top;
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Support')).top, open);
      await tester.tap(find.text('Returns'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Thirty days'), findsNothing);
    });

    testWidgets('Tab reaches each title; the arrows, Home and End move', (
      tester,
    ) async {
      await pumpComponents(tester, _accordion());
      bool on(String title) => find
          .ancestor(
            of: find.text(title),
            matching: find.byElementPredicate(
              (element) =>
                  element == FocusManager.instance.primaryFocus!.context,
            ),
          )
          .evaluate()
          .isNotEmpty;
      await key(tester, LogicalKeyboardKey.tab);
      expect(on('Shipping'), isTrue);
      await key(tester, LogicalKeyboardKey.tab);
      expect(on('Returns'), isTrue);
      await key(tester, LogicalKeyboardKey.enter);
      expect(find.text('Thirty days'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.space);
      expect(find.text('Thirty days'), findsNothing);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(on('Support'), isTrue);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(on('Shipping'), isTrue);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(on('Support'), isTrue);
      await key(tester, LogicalKeyboardKey.home);
      expect(on('Shipping'), isTrue);
      await key(tester, LogicalKeyboardKey.end);
      expect(on('Support'), isTrue);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(on('Support'), isTrue);
    });

    testWidgets('a screen reader gets headings with expandable buttons', (
      tester,
    ) async {
      await pumpComponents(tester, _accordion());
      SemanticsFinder button(String label) => find.semantics.byPredicate(
        (node) =>
            node.label == label &&
            node.getSemanticsData().flagsCollection.isButton,
      );
      SemanticsNode node(String label) => button(label).evaluate().single;
      final panel = find.semantics
          .byPredicate((node) => node.role == SemanticsRole.region)
          .evaluate()
          .single;
      expect(panel.label, 'Shipping');
      expect(
        node('Shipping'),
        isSemantics(
          isButton: true,
          hasExpandedState: true,
          isExpanded: true,
          hasTapAction: true,
        ),
      );
      expect(
        node('Returns'),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      tester.semantics.tap(button('Returns'));
      await tester.pumpAndSettle();
      expect(find.text('Thirty days'), findsOneWidget);
      expect(
        node('Shipping'),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
    });

    testWidgets('it goes away while it opens', (tester) async {
      await pumpComponents(tester, _accordion());
      await tester.tap(find.text('Returns'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('its chevron points up while it is open', (tester) async {
      await pumpComponents(tester, _accordion());
      final icons = tester
          .widgetList<LucideGlyph>(find.byType(LucideGlyph))
          .toList();
      expect(icons, hasLength(3));
      expect(icons[0].icon, isNot(icons[1].icon));
      expect(icons[1].icon, icons[2].icon);
    });
  });

  group('the children their lists name', () {
    testWidgets('they read data, write it and send events, each once', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {
          'user': {'name': 'Ada'},
        },
        [
          {
            'id': 'root',
            'component': 'Tabs',
            'tabs': [
              {'title': 'Form', 'child': 'col'},
            ],
          },
          {
            'id': 'col',
            'component': 'Column',
            'children': ['name', 'field', 'send'],
          },
          _text('name', {'@path': '/user/name'}),
          {
            'id': 'field',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/user/name'},
          },
          {
            'id': 'send',
            'component': 'Button',
            'label': 'Send',
            'onClick': {
              'event': {
                'name': 'send',
                'context': {
                  'name': {'@path': '/user/name'},
                },
              },
            },
          },
        ],
      );
      expect(find.text('Ada'), findsNWidgets(2));
      await tester.enterText(find.byType(EditableText), 'Grace');
      await tester.pump();
      expect(find.text('Grace'), findsNWidgets(2));
      await tester.tap(find.text('Send'));
      await tester.pump();
      final action = surfaces.actions.single;
      expect(action.name, 'send');
      expect(action.surfaceId, testSurfaceId);
      expect(action.sourceComponentId, 'send');
      expect(action.context, {'name': 'Grace'});
      expect(surfaces.errors, isEmpty);
    });

    testWidgets('what the user wrote in one is theirs', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        data: {'name': 'Ada'},
        [
          {
            'id': 'root',
            'component': 'Accordion',
            'items': [
              {'title': 'Form', 'child': 'field'},
            ],
          },
          {
            'id': 'field',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/name'},
          },
        ],
      );
      await tester.enterText(find.byType(EditableText), 'Grace');
      await tester.pump();
      expect(A2uiUserOwnedData.ownedValuesOf(surfaces.surface), {
        '/name': 'Grace',
      });
    });

    testWidgets('a child that comes later is drawn as it comes', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        _tabs().take(1).toList(),
      );
      expect(find.text('First'), findsNothing);
      surfaces.apply([
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': testSurfaceId,
            'components': [_text('a', 'First')],
          },
        },
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
      surfaces.apply([
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': testSurfaceId,
            'components': [_text('a', 'First again')],
          },
        },
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('First again'), findsOneWidget);
    });

    testWidgets('a list bound to data names them, and follows it', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        data: {
          'tabs': [
            {'title': 'One', 'child': 'a'},
            // An id the engine rejects: the normalizer renames the
            // component's, and leaves the data as it is.
            {'title': 'Two', 'child': 'tab-2'},
          ],
        },
        [
          {
            'id': 'root',
            'component': 'Tabs',
            'tabs': {'@path': '/tabs'},
          },
          _text('a', 'First'),
          _text('tab-2', 'Second'),
          _text('c', 'Third'),
        ],
      );
      expect(find.text('First'), findsOneWidget);
      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(find.text('Second'), findsOneWidget);
      await view.update([
        agentWrite('/tabs', [
          {'title': 'New', 'child': 'c'},
        ]),
      ]);
      await tester.pump();
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Two'), findsNothing);
      expect(find.text('Third'), findsOneWidget);
      expect(view.errors, isEmpty);
    });

    testWidgets('a title bound inside the list follows the data', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'count': '3 left'},
        [
          {
            'id': 'root',
            'component': 'Tabs',
            'tabs': [
              {
                'title': {'@path': '/count'},
                'child': 'a',
              },
            ],
          },
          _text('a', 'First'),
        ],
      );
      expect(find.text('3 left'), findsOneWidget);
      surfaces.setData('/count', '2 left');
      await tester.pump();
      expect(find.text('2 left'), findsOneWidget);
      expect(find.text('First'), findsOneWidget);
    });

    testWidgets('in a template they read their item', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {
          'people': [
            {'name': 'Ada'},
            {'name': 'Grace'},
          ],
        },
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': {'componentId': 'person', 'path': '/people'},
          },
          {
            'id': 'person',
            'component': 'Tabs',
            'tabs': [
              {'title': 'Who', 'child': 'who'},
            ],
          },
          {
            'id': 'who',
            'component': 'Button',
            'label': {'@path': 'name'},
            'onClick': {
              'event': {
                'name': 'pick',
                'context': {
                  'name': {'@path': 'name'},
                },
              },
            },
          },
        ],
      );
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Grace'), findsOneWidget);
      await tester.tap(find.text('Grace'));
      await tester.pump();
      expect(surfaces.actions.single.context, {'name': 'Grace'});
      surfaces.setData('/people/1/name', 'Edsger');
      await tester.pump();
      expect(find.text('Edsger'), findsOneWidget);
    });

    testWidgets('a tab that holds its own Tabs is cut, and told once', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            {'title': 'Loop', 'child': 'col'},
          ],
        },
        {
          'id': 'col',
          'component': 'Column',
          'children': ['a', 'inner'],
        },
        _text('a', 'Around'),
        {
          'id': 'inner',
          'component': 'Tabs',
          'tabs': [
            {'title': 'Back', 'child': 'root'},
          ],
        },
      ]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Around'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Loop'), findsOneWidget);
      expect(
        // The harness hears each error of a surface from its group too.
        surfaces.errors.toSet().where(
          (error) => error.code == 'CYCLIC_REFERENCE',
        ),
        hasLength(1),
      );
    });

    testWidgets('one component in two tabs shows in both', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            {'title': 'One', 'child': 'a'},
            {'title': 'Two', 'child': 'a'},
          ],
        },
        _text('a', 'Shared'),
      ]);
      expect(find.text('Shared'), findsOneWidget);
      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(find.text('Shared'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tabs in Tabs, an Accordion in a tab', (tester) async {
      await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Tabs',
          'tabs': [
            {'title': 'Outer', 'child': 'inner'},
            {'title': 'Other', 'child': 'acc'},
          ],
        },
        {
          'id': 'inner',
          'component': 'Tabs',
          'tabs': [
            {'title': 'In one', 'child': 'a'},
            {'title': 'In two', 'child': 'b'},
          ],
        },
        _text('a', 'First'),
        _text('b', 'Second'),
        {
          'id': 'acc',
          'component': 'Accordion',
          'items': [
            {'title': 'Item', 'child': 'c'},
          ],
        },
        _text('c', 'Third'),
      ]);
      await tester.tap(find.text('In two'));
      await tester.pump();
      expect(find.text('Second'), findsOneWidget);
      await tester.tap(find.text('Other'));
      await tester.pump();
      expect(find.text('Third'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a surface that is deleted while they show', (tester) async {
      final surfaces = await pumpComponents(tester, theme: _standard, _tabs());
      surfaces.apply([
        {
          'version': '1.0',
          'deleteSurface': {'surfaceId': testSurfaceId},
        },
      ]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('at 320px and text scale 2', () {
    for (final (name, theme, brightness) in _looks) {
      testWidgets('Tabs ($name)', (tester) async {
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          _tabs(),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('First'), findsOneWidget);
        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.end);
        expect(find.text('Third'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Accordion ($name)', (tester) async {
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          [
            {
              'id': 'root',
              'component': 'Accordion',
              'items': [
                {
                  'title': 'A long question that needs more than one line',
                  'text': 'An answer that needs more than one line too',
                },
                {'title': 'Second', 'text': 'Another'},
              ],
            },
          ],
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Second'));
        await tester.pumpAndSettle();
        expect(find.text('Another'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
