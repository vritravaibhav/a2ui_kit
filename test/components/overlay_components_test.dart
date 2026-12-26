import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/interaction/anchored_overlay.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';

final A2uiKitTheme _standard = A2uiKitTheme.standard(Brightness.light);

/// Both looks, in both brightnesses.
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

Map<String, Object?> _button(String id, String label) => {
  'id': id,
  'component': 'Button',
  'label': label,
  'onClick': {
    'event': {'name': id},
  },
};

/// A Popover: its trigger holds `tt`, its content `cc`.
List<Map<String, Object?>> _popover({
  String id = 'root',
  Map<String, Object?> props = const {},
  Map<String, Object?> trigger = const {},
  Map<String, Object?> content = const {},
  Map<String, Object?>? triggerChild,
  Map<String, Object?>? contentChild,
}) => [
  {
    'id': id,
    'component': 'Popover',
    'children': ['${id}_t', '${id}_c'],
    ...props,
  },
  {
    'id': '${id}_t',
    'component': 'PopoverTrigger',
    'children': [triggerChild?['id'] ?? 'tt'],
    ...trigger,
  },
  triggerChild ?? _text('tt', 'Open'),
  {
    'id': '${id}_c',
    'component': 'PopoverContent',
    'children': [contentChild?['id'] ?? 'cc'],
    ...content,
  },
  contentChild ?? _text('cc', 'Body'),
];

List<Map<String, Object?>> _modal({
  Map<String, Object?> props = const {},
  Map<String, Object?>? trigger,
  Map<String, Object?>? content,
}) => [
  {
    'id': 'root',
    'component': 'Modal',
    'title': 'Details',
    'trigger': trigger?['id'] ?? 'mt',
    'content': content?['id'] ?? 'mc',
    ...props,
  },
  trigger ?? _button('mt', 'Show'),
  content ?? _text('mc', 'Modal body'),
];

final SemanticsFinder _dialogs = find.semantics.byPredicate(
  (node) => node.role == SemanticsRole.dialog,
);

/// The rings drawn now.
Iterable<FocusRing> _rings(WidgetTester tester) => tester
    .widgetList<FocusRing>(find.byType(FocusRing))
    .where((ring) => ring.visible);

/// The panel of the open Popover, or the bubble of the Tooltip.
Rect _panel(WidgetTester tester) {
  final box = tester.renderObject<RenderAnchoredBox>(
    find.byType(AnchoredBox).last,
  );
  final child = box.child!;
  return child.localToGlobal(Offset.zero) & child.size;
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: const Offset(790, 590));
  await tester.pump();
  return mouse;
}

void main() {
  group('Popover', () {
    testWidgets('open bound to data opens it and is written back', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'open': true},
        _popover(
          props: {
            'open': {'@path': '/open'},
          },
        ),
      );
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsNothing);
      expect(surfaces.surface.dataModel.get('/open'), false);
      surfaces.setData('/open', true);
      await tester.pump();
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
    });

    testWidgets('a literal open is where it starts', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(props: {'open': true}),
      );
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsNothing);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
    });

    testWidgets('a Button trigger toggles it once and sends its event', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        _popover(triggerChild: _button('b', 'Open')),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsNothing);
      expect(surfaces.actions, hasLength(2));

      // By keyboard: the trigger's own button, then the Button in it.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
      expect(surfaces.actions, hasLength(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Body'), findsNothing);
      expect(surfaces.actions, hasLength(3));
    });

    testWidgets('Enter and Space work in a scrollable container', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'scrollable': true,
          'children': ['p'],
        },
        ..._popover(id: 'p', contentChild: _button('in', 'Inside')),
      ]);
      // The scroll box, then the trigger.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Inside'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('Inside'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(surfaces.actions, hasLength(2));
    });

    testWidgets('a disabled Button trigger opens nothing', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(triggerChild: {..._button('b', 'Open'), 'disabled': true}),
      );
      await tester.tap(find.text('Open'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('Body'), findsNothing);
    });

    testWidgets('a ring shows on the trigger for the keyboard, not the mouse', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, _popover());
      await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(_rings(tester), isEmpty);
      await tester.tapAt(const Offset(790, 590), kind: PointerDeviceKind.mouse);
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_rings(tester), hasLength(1));
    });

    testWidgets('a press outside closes it, one inside does not', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        _popover(contentChild: _button('in', 'Inside')),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.tap(find.text('Inside'));
      await tester.pump();
      expect(find.text('Inside'), findsOneWidget);
      expect(surfaces.actions.single.name, 'in');
      await tester.tapAt(const Offset(780, 580));
      await tester.pump();
      expect(find.text('Inside'), findsNothing);
    });

    testWidgets('its content follows the data and takes the surface look', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'name': 'Ada'},
        _popover(contentChild: _text('cc', {'@path': '/name'})),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Ada'), findsOneWidget);
      surfaces.setData('/name', 'Grace');
      await tester.pump();
      expect(find.text('Grace'), findsOneWidget);
      TextStyle styleOf(String text) =>
          DefaultTextStyle.of(tester.element(find.text(text))).style;
      expect(styleOf('Grace').fontFamily, styleOf('Open').fontFamily);
      expect(styleOf('Grace').fontSize, styleOf('Open').fontSize);
    });

    testWidgets('a field inside takes text and keeps it open', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'name': ''},
        _popover(
          contentChild: {
            'id': 'f',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/name'},
          },
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'Ada b');
      await tester.pump();
      expect(surfaces.surface.dataModel.get('/name'), 'Ada b');
      expect(find.byType(EditableText), findsOneWidget);
    });

    testWidgets("a press on an open Select's menu is none outside", (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'pick': 'a'},
        _popover(
          contentChild: {
            'id': 's',
            'component': 'Select',
            'label': 'Pick',
            'value': {'@path': '/pick'},
            'options': [
              {'label': 'First', 'value': 'a'},
              {'label': 'Second', 'value': 'b'},
            ],
          },
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.tap(find.text('First').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second').last);
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/pick'), 'b');
      expect(find.text('Second'), findsOneWidget);
    });

    for (final (side, dx, dy) in [
      ('bottom', 0, 1),
      ('top', 0, -1),
      ('left', -1, 0),
      ('right', 1, 0),
    ]) {
      testWidgets('side $side puts the content 6px away, centred', (
        tester,
      ) async {
        await pumpComponents(tester, theme: _standard, width: 800, [
          {
            'id': 'root',
            'component': 'Column',
            'align': 'center',
            'children': ['above', 'p'],
          },
          {'id': 'above', 'component': 'Spacer', 'minSize': 30},
          ..._popover(id: 'p', content: {'side': side}),
        ]);
        await tester.tap(find.text('Open'));
        await tester.pump();
        final trigger = tester.getRect(
          find
              .ancestor(of: find.text('Open'), matching: find.byType(TapRegion))
              .first,
        );
        final panel = _panel(tester);
        expect(panel.width, greaterThanOrEqualTo(160));
        if (dy != 0) {
          expect(panel.center.dx, moreOrLessEquals(trigger.center.dx));
          expect(
            dy > 0 ? panel.top - trigger.bottom : trigger.top - panel.bottom,
            moreOrLessEquals(6),
          );
        } else {
          expect(panel.center.dy, moreOrLessEquals(trigger.center.dy));
          expect(
            dx > 0 ? panel.left - trigger.right : trigger.left - panel.right,
            moreOrLessEquals(6),
          );
        }
      });
    }

    testWidgets('sideOffset, width and a block trigger', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(
          trigger: {'block': true},
          content: {'sideOffset': 12, 'width': 50, 'align': 'start'},
        ),
      );
      final trigger = tester.getRect(find.byType(FocusRing).first);
      expect(trigger.width, 360);
      await tester.tap(find.text('Open'));
      await tester.pump();
      final panel = _panel(tester);
      expect(panel.top - trigger.bottom, moreOrLessEquals(12));
      expect(panel.left, trigger.left);
      expect(panel.width, 200);
    });

    testWidgets('showOnHover opens after hoverOpenDelay and closes on leave', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(props: {'showOnHover': true, 'hoverOpenDelay': 300}),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Open')));
      await tester.pump(const Duration(milliseconds: 299));
      expect(find.text('Body'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Body'), findsOneWidget);
      // Straight onto the panel: still over the Popover.
      await mouse.moveTo(tester.getCenter(find.text('Body')));
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
      await mouse.moveTo(const Offset(790, 590));
      await tester.pump();
      await tester.pump();
      expect(find.text('Body'), findsNothing);
      // Left before the delay is over: it does not open.
      await mouse.moveTo(tester.getCenter(find.text('Open')));
      await tester.pump(const Duration(milliseconds: 100));
      await mouse.moveTo(const Offset(790, 590));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Body'), findsNothing);
    });

    testWidgets('showOnHover opens on a tap', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(props: {'showOnHover': true}),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Body'), findsOneWidget);
    });

    testWidgets('it is over a scroll view that clips its trigger', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'scrollable': true,
          'height': 10,
          'children': ['p'],
        },
        ..._popover(id: 'p', contentChild: _button('in', 'Inside')),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      final inside = tester.getCenter(find.text('Inside'));
      expect(inside.dy, greaterThan(40));
      await tester.tapAt(inside);
      await tester.pump();
      expect(surfaces.actions.single.name, 'in');
    });

    testWidgets('no room below: it opens above; content taller than the '
        'screen scrolls', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['gap', 'p'],
        },
        {'id': 'gap', 'component': 'Spacer', 'minSize': 130},
        ..._popover(id: 'p'),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(
        _panel(tester).bottom,
        lessThan(tester.getRect(find.text('Open')).top),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(
          props: {'open': true},
          contentChild: _text(
            'cc',
            List.generate(200, (i) => 'line $i').join('\n\n'),
          ),
        ),
      );
      await tester.pump();
      final panel = _panel(tester);
      expect(panel.top, greaterThanOrEqualTo(0));
      expect(panel.bottom, lessThanOrEqualTo(600));
      final body = find.textContaining('line 199');
      final before = tester.getTopLeft(body).dy;
      expect(tester.getBottomLeft(body).dy, greaterThan(600));
      await tester.dragFrom(panel.center, const Offset(0, -9000));
      await tester.pump();
      expect(tester.getTopLeft(body).dy, lessThan(before));
      expect(tester.getBottomLeft(body).dy, lessThanOrEqualTo(600));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the on-screen keyboard moves it off its part', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        data: {'name': ''},
        _popover(
          props: {'open': true},
          content: {'sideOffset': 250},
          contentChild: {
            'id': 'f',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/name'},
          },
        ),
      );
      await tester.pump();
      expect(_panel(tester).bottom, greaterThan(300));
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(_panel(tester).bottom, lessThanOrEqualTo(300));
    });

    testWidgets('one Popover in another: Escape closes the inner one first', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        ..._popover(
          contentChild: {'id': 'p2', 'component': 'Popover'},
        ).where((component) => component['id'] != 'p2'),
        ..._popover(
          id: 'p2',
          triggerChild: _text('t2', 'Open inner'),
          contentChild: _button('in', 'Inner body'),
        ),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.tap(find.text('Open inner'));
      await tester.pump();
      // A press in the inner panel is inside both.
      await tester.tap(find.text('Inner body'));
      await tester.pump();
      expect(find.text('Inner body'), findsOneWidget);
      expect(find.text('Open inner'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Inner body'), findsNothing);
      expect(find.text('Open inner'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Open inner'), findsNothing);
    });

    testWidgets('PopoverContent and PopoverTrigger outside a Popover', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['c', 't'],
        },
        {
          'id': 'c',
          'component': 'PopoverContent',
          'children': ['cc'],
        },
        _text('cc', 'Plain panel'),
        {
          'id': 't',
          'component': 'PopoverTrigger',
          'children': ['tt'],
        },
        _text('tt', 'Plain trigger'),
      ]);
      expect(find.text('Plain panel'), findsOneWidget);
      expect(find.text('Plain trigger'), findsOneWidget);
      expect(find.byType(AnchoredBox), findsNothing);
    });

    testWidgets('it goes away open, and with its timer running', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _popover(props: {'showOnHover': true, 'hoverOpenDelay': 500}),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Open')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('Modal', () {
    testWidgets('open bound to data opens it and is written back', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'open': false},
        _modal(
          props: {
            'open': {'@path': '/open'},
          },
        ),
      );
      surfaces.setData('/open', true);
      await tester.pumpAndSettle();
      expect(find.text('Modal body'), findsOneWidget);
      await tester.tap(find.text('×'));
      await tester.pumpAndSettle();
      expect(find.text('Modal body'), findsNothing);
      expect(surfaces.surface.dataModel.get('/open'), false);
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/open'), true);
    });

    testWidgets('a click on the backdrop closes it, one in it does not', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        _modal(props: {'maxWidth': 60}, content: _button('go', 'Go')),
      );
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsOneWidget);
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(surfaces.actions.last.name, 'go');
      expect(find.text('Go'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsNothing);
    });

    testWidgets('is at most 480px wide without maxWidth (ours: 1920px in '
        'CopilotKit), and fills a phone', (tester) async {
      Finder box() => find
          .ancestor(
            of: find.text('Details'),
            matching: find.byType(ConstrainedBox),
          )
          .last;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(1400, 900);
      await pumpComponents(
        tester,
        theme: _standard,
        _modal(props: {'open': true}),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(box()).width, 480);
      expect(tester.getRect(box()).center.dx, 700);
      // 16px of the backdrop stay on each side.
      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpAndSettle();
      expect(tester.getRect(box()).width, 328);
      expect(tester.takeException(), isNull);
    });

    testWidgets('maxWidth is 4px steps, and 90% of the height scrolls', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _modal(
          props: {'open': true, 'maxWidth': 100},
          content: _text(
            'mc',
            List.generate(60, (i) => 'line $i').join('\n\n'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final dialog = tester.getRect(
        find
            .ancestor(
              of: find.text('Details'),
              matching: find.byType(ConstrainedBox),
            )
            .last,
      );
      expect(dialog.width, 400);
      expect(dialog.height, 540);
      expect(dialog.center, const Offset(400, 300));
      await tester.drag(find.text('Details'), const Offset(0, -200));
      await tester.pump();
      expect(tester.getRect(find.text('Details')).bottom, lessThan(30));
    });

    testWidgets('the on-screen keyboard shrinks its space', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _modal(props: {'open': true}),
      );
      await tester.pumpAndSettle();
      final before = tester.getCenter(find.text('Details')).dy;
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(
        tester.getCenter(find.text('Details')).dy,
        moreOrLessEquals(before - 150),
      );
    });

    testWidgets('its scroll keys and its controls keys', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'name': ''},
        [
          ..._modal(
            content: {'id': 'col', 'component': 'Column'},
          ).where((component) => component['id'] != 'col'),
          {
            'id': 'col',
            'component': 'Column',
            'children': ['go', 'f', 'gap'],
          },
          _button('go', 'Go'),
          {
            'id': 'f',
            'component': 'TextField',
            'label': 'Name',
            'value': {'@path': '/name'},
          },
          {'id': 'gap', 'component': 'Spacer', 'minSize': 300},
        ],
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.text('Details')).dy;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Details')).dy, lessThan(top));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Details')).dy, top);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(surfaces.actions.map((action) => action.name), ['mt', 'go', 'go']);
      // The caret's keys are the field's.
      await tester.enterText(find.byType(EditableText), 'ab');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .textEditingValue
            .selection
            .baseOffset,
        1,
      );
      // Space on the close button closes it.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsNothing);
    });

    testWidgets('the focus starts on the close button, stays inside and goes '
        'back', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['m', 'after'],
        },
        ..._modal(content: _button('go', 'Go')).map(
          (component) =>
              component['id'] == 'root' ? {...component, 'id': 'm'} : component,
        ),
        _button('after', 'After'),
      ]);
      FocusNode focused() => FocusManager.instance.primaryFocus!;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      final trigger = focused();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      bool on(String text) => find
          .ancestor(
            of: find.text(text),
            matching: find.byElementPredicate(
              (element) => element == focused().context,
            ),
          )
          .evaluate()
          .isNotEmpty;
      expect(on('×'), isTrue);
      // Opened by the keyboard: the ring shows.
      expect(_rings(tester), hasLength(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(on('Go'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(on('×'), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(on('Go'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(focused(), trigger);
    });

    testWidgets('a screen reader gets the dialog, not the page behind it', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        theme: _standard,
        _modal(content: _button('go', 'Go')),
      );
      expect(find.semantics.byLabel('Show'), findsOne);
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(_dialogs, findsOne);
      final dialog = _dialogs.evaluate().single;
      expect(dialog.label, 'Details');
      expect(dialog.getSemanticsData().flagsCollection.scopesRoute, isTrue);
      expect(find.semantics.byLabel('Show'), findsNothing);
      expect(find.semantics.byLabel('Close'), findsOne);
      expect(find.semantics.byLabel('Go'), findsOne);
      tester.semantics.tap(find.semantics.byLabel('Close'));
      await tester.pumpAndSettle();
      expect(_dialogs, findsNothing);
      expect(find.semantics.byLabel('Show'), findsOne);
    });

    testWidgets('a Modal in a Modal: Escape and back close the newest', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        ..._modal(
          content: {'id': 'm2', 'component': 'Modal'},
        ).where((component) => component['id'] != 'm2'),
        {
          'id': 'm2',
          'component': 'Modal',
          'title': 'Inner',
          'trigger': 't2',
          'content': 'c2',
        },
        _button('t2', 'Show inner'),
        _text('c2', 'Inner body'),
      ]);
      Future<void> openBoth() async {
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show inner'));
        await tester.pumpAndSettle();
        expect(_dialogs.evaluate().single.label, 'Inner');
      }

      await openBoth();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_dialogs.evaluate().single.label, 'Details');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_dialogs, findsNothing);

      await openBoth();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_dialogs.evaluate().single.label, 'Details');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_dialogs, findsNothing);
      expect(find.text('Show'), findsOneWidget);
    });

    testWidgets('a Popover and a Select work inside it', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'pick': 'a'},
        [
          ..._modal(
            content: {'id': 'col', 'component': 'Column'},
          ).where((component) => component['id'] != 'col'),
          {
            'id': 'col',
            'component': 'Column',
            'children': ['p', 's'],
          },
          ..._popover(id: 'p', contentChild: _button('in', 'Inside')),
          {
            'id': 's',
            'component': 'Select',
            'label': 'Pick',
            'value': {'@path': '/pick'},
            'options': [
              {'label': 'First', 'value': 'a'},
              {'label': 'Second', 'value': 'b'},
            ],
          },
        ],
      );
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inside'));
      await tester.pumpAndSettle();
      expect(surfaces.actions.last.name, 'in');
      // Escape closes the Popover, and the dialog stays.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsNothing);
      expect(find.text('Details'), findsOneWidget);
      await tester.tap(find.text('First').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second').last);
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/pick'), 'b');
      expect(find.text('Details'), findsOneWidget);
    });

    testWidgets('it takes the envelope label, and hides with it', (
      tester,
    ) async {
      for (final hidden in [false, true]) {
        await pumpComponents(
          tester,
          theme: _standard,
          _modal(
            props: {
              'open': true,
              'accessibility': {'label': 'Order details', 'hidden': hidden},
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Modal body'), findsOneWidget);
        expect(
          _dialogs.evaluate().map((node) => node.label),
          hidden ? isEmpty : ['Order details'],
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the text in it is selectable where the page is', (
      tester,
    ) async {
      final surfaces = TestSurfaces()..create(_modal(props: {'open': true}));
      addTearDown(surfaces.dispose);
      await tester.pumpWidget(
        surfaceApp(
          surfaces.surface,
          theme: _standard,
          view: SelectionArea(child: A2uiSurface(surface: surfaces.surface)),
        ),
      );
      await tester.pumpAndSettle();
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Modal body'),
          matching: find.byType(RichText),
        ),
      );
      final box = tester.getRect(find.text('Modal body'));
      final mouse = await tester.startGesture(
        box.centerLeft + const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await mouse.moveTo(box.centerRight);
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(text.selections, isNotEmpty);
    });

    testWidgets('it goes away open and gives the focus back', (tester) async {
      final outside = FocusNode();
      addTearDown(outside.dispose);
      final surfaces = TestSurfaces()..create(_modal());
      addTearDown(surfaces.dispose);
      var shown = true;
      late StateSetter rebuild;
      await tester.pumpWidget(
        surfaceApp(
          surfaces.surface,
          theme: _standard,
          view: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(
                children: [
                  Focus(focusNode: outside, child: const Text('Outside')),
                  if (shown) A2uiSurface(surface: surfaces.surface),
                ],
              );
            },
          ),
        ),
      );
      await tester.pump();
      outside.requestFocus();
      await tester.pump();
      tester.semantics.tap(find.semantics.byLabel('Show'));
      await tester.pumpAndSettle();
      expect(outside.hasFocus, isFalse);
      rebuild(() => shown = false);
      await tester.pumpAndSettle();
      expect(find.text('Modal body'), findsNothing);
      expect(outside.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    });
  });

  group('a control opens the dialog around it by the keyboard', () {
    for (final (name, control, focuses)
        in <(String, Map<String, Object?>, int)>[
          ('Button', _button('mt', 'Show'), 1),
          (
            'Pressable',
            {
              'id': 'mt',
              'component': 'Pressable',
              'children': ['label'],
              'onClick': {
                'event': {'name': 'mt'},
              },
            },
            1,
          ),
          (
            'EntityCard',
            {
              'id': 'mt',
              'component': 'EntityCard',
              'title': 'Show',
              'onClick': {
                'event': {'name': 'mt'},
              },
            },
            1,
          ),
        ]) {
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
        testWidgets('$name, ${key.keyLabel}', (tester) async {
          final surfaces = await pumpComponents(tester, theme: _standard, [
            ..._modal(trigger: control),
            _text('label', 'Show'),
          ]);
          for (var i = 0; i < focuses; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          }
          await tester.pump();
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(find.text('Modal body'), findsOneWidget);
          // The control does its own work too, once.
          expect(surfaces.actions.map((action) => action.name), ['mt']);
        });
      }
    }
  });

  group('a list of the playground in it', () {
    for (final (component, props, first, choice, value)
        in <(String, Map<String, Object?>, String, String, String)>[
          (
            'Combobox',
            {
              'options': [
                {'value': 'lon', 'label': 'London'},
                {'value': 'par', 'label': 'Paris'},
              ],
            },
            'Search options',
            'Paris',
            'par',
          ),
          (
            'DatePicker',
            {'placeholder': 'Any day'},
            'Any day',
            '14',
            // It opens on this month.
            '${DateTime.now().toIso8601String().substring(0, 8)}14',
          ),
        ]) {
      testWidgets('a $component opens over the dialog, and Escape closes it '
          'alone', (tester) async {
        final surfaces = await pumpComponents(
          tester,
          theme: A2uiKitTheme.playground(Brightness.light),
          _modal(
            content: {
              'id': 'mc',
              'component': component,
              'value': {'@path': '/v'},
              ...props,
            },
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(first));
        await tester.pumpAndSettle();
        expect(find.text(choice).hitTestable(), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(choice), findsNothing);
        expect(find.text('Details'), findsOneWidget);

        await tester.tap(find.text(first));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice));
        await tester.pumpAndSettle();
        expect(surfaces.surface.dataModel.get('/v'), value);
        expect(find.text('Details'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsNothing);
      });
    }
  });

  // CopilotKit's own: the list is no child of the Popover's root, so a press
  // in it is a press outside (`BUG(port)` in popover.dart).
  group('a press in a list opened inside a Popover closes both, and chooses '
      'nothing', () {
    for (final (component, props, first, choice)
        in <(String, Map<String, Object?>, String, String)>[
          (
            'Combobox',
            {
              'options': [
                {'value': 'par', 'label': 'Paris'},
              ],
            },
            'Search options',
            'Paris',
          ),
          ('DatePicker', {'placeholder': 'Any day'}, 'Any day', '14'),
        ]) {
      testWidgets(component, (tester) async {
        final surfaces = await pumpComponents(
          tester,
          theme: A2uiKitTheme.playground(Brightness.light),
          [
            {
              'id': 'root',
              'component': 'Popover',
              'children': ['pt', 'pc'],
            },
            {
              'id': 'pt',
              'component': 'PopoverTrigger',
              'children': ['show'],
            },
            {'id': 'show', 'component': 'Text', 'text': 'Show'},
            {
              'id': 'pc',
              'component': 'PopoverContent',
              'children': ['x'],
            },
            {
              'id': 'x',
              'component': component,
              'value': {'@path': '/v'},
              ...props,
            },
          ],
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(first));
        await tester.pumpAndSettle();
        // A press of some frames, as a finger's: the content goes on the way
        // down.
        final press = await tester.startGesture(
          tester.getCenter(find.text(choice)),
        );
        await tester.pumpAndSettle();
        await press.up();
        await tester.pumpAndSettle();
        expect(find.text(first), findsNothing);
        expect(find.text(choice), findsNothing);
        expect(surfaces.surface.dataModel.get('/v'), isNull);
      });
    }
  });

  group('Tooltip', () {
    final nodes = [
      {'id': 'root', 'component': 'Tooltip', 'trigger': 't', 'content': 'c'},
      _text('t', 'Trigger'),
      _text('c', 'Tip text'),
    ];

    testWidgets('a tap shows it 6px above its trigger, a tap elsewhere hides '
        'it', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'align': 'center',
          'children': ['gap', 'tip'],
        },
        {'id': 'gap', 'component': 'Spacer', 'minSize': 25},
        {'id': 'tip', 'component': 'Tooltip', 'trigger': 't', 'content': 'c'},
        ...nodes.skip(1),
      ]);
      expect(find.text('Tip text'), findsNothing);
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      final trigger = tester.getRect(find.text('Trigger'));
      final tip = tester.getRect(find.text('Tip text'));
      expect(tip.center.dx, moreOrLessEquals(trigger.center.dx, epsilon: 1));
      // The bubble's own padding is 4px.
      expect(trigger.top - tip.bottom, moreOrLessEquals(6 + 4));
      // Never focused by the mouse or a finger: no ring.
      expect(_rings(tester), isEmpty);
      await tester.tapAt(const Offset(780, 580));
      await tester.pump();
      expect(find.text('Tip text'), findsNothing);
    });

    testWidgets('at the top of the page it goes below', (tester) async {
      await pumpComponents(tester, theme: _standard, nodes);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_rings(tester), hasLength(1));
      expect(
        tester.getRect(find.text('Tip text')).top,
        greaterThan(tester.getRect(find.text('Trigger')).bottom),
      );
    });

    testWidgets('the mouse may cross onto the tip, which is at most 240px', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['gap', 'tip'],
        },
        {'id': 'gap', 'component': 'Spacer', 'minSize': 50},
        {'id': 'tip', 'component': 'Tooltip', 'trigger': 't', 'content': 'c'},
        _text('t', 'Trigger'),
        _text('c', 'word ' * 12),
      ]);
      final tip = find.textContaining('word');
      final mouse = await _mouse(tester);
      final trigger = tester.getRect(find.text('Trigger'));
      await mouse.moveTo(trigger.center);
      await tester.pump();
      expect(tip, findsOneWidget);
      // Over the 6px between them, then onto the tip.
      await mouse.moveTo(trigger.topCenter - const Offset(0, 4));
      await tester.pump();
      expect(tip, findsOneWidget);
      await mouse.moveTo(tester.getCenter(tip));
      await tester.pump();
      expect(tip, findsOneWidget);
      expect(tester.getSize(tip).width, lessThanOrEqualTo(224));
      await mouse.moveTo(const Offset(790, 590));
      await tester.pump();
      await tester.pump();
      expect(tip, findsNothing);
    });

    testWidgets('its content follows the data; a Button trigger still works', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'tip': 'One'},
        [
          {
            'id': 'root',
            'component': 'Tooltip',
            'trigger': 'b',
            'content': 'c',
          },
          _button('b', 'Save'),
          _text('c', {'@path': '/tip'}),
        ],
      );
      await tester.pump();
      SemanticsFinder described(String tip) =>
          find.semantics.byPredicate((node) => node.tooltip == tip);
      expect(described('One'), findsOne);
      surfaces.setData('/tip', 'Two');
      await tester.pump();
      await tester.pump();
      expect(described('Two'), findsOne);
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(surfaces.actions.single.name, 'b');
      expect(find.text('Two'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('at 320px and text scale 2', () {
    for (final (name, theme, brightness) in _looks) {
      testWidgets('Popover ($name)', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          _popover(
            triggerChild: _button('b', 'Open the details'),
            contentChild: _text('cc', 'A sentence that needs several lines'),
            content: {'width': 200},
          ),
        );
        await tester.tap(find.text('Open the details'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final panel = _panel(tester);
        expect(panel.left, greaterThanOrEqualTo(0));
        expect(panel.right, lessThanOrEqualTo(320));
      });

      testWidgets('Modal ($name)', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          _modal(
            props: {'title': 'A title that needs more than one line'},
            content: _text('mc', 'A sentence that needs several lines'),
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.text('×')).right, lessThanOrEqualTo(304));
        await tester.tap(find.text('×'));
        await tester.pumpAndSettle();
        expect(find.text('×'), findsNothing);
      });

      testWidgets('Tooltip ($name)', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          [
            {
              'id': 'root',
              'component': 'Tooltip',
              'trigger': 't',
              'content': 'c',
            },
            _text('t', 'A trigger that is wider than the page allows'),
            _text('c', 'A tip that needs several lines'),
          ],
        );
        await tester.tap(find.textContaining('A trigger'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final tip = tester.getRect(find.textContaining('A tip'));
        expect(tip.left, greaterThanOrEqualTo(0));
        expect(tip.right, lessThanOrEqualTo(320));
      });
    }
  });
}
