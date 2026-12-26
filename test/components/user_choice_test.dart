// What the user made of a literal prop wins over the literals the agent
// sends later, until the component goes away (SurfaceView.tsx:445-452), and
// what code focuses comes into view (`element.focus()`).

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart' show agentComponents;

final A2uiKitTheme _standard = A2uiKitTheme.standard(Brightness.light);

Map<String, Object?> _text(String id, String text) => {
  'id': id,
  'component': 'Text',
  'text': text,
};

/// Whether [finder]'s middle is inside the 600px tall window.
bool _inView(WidgetTester tester, Finder finder) {
  final middle = tester.getCenter(finder).dy;
  return middle > 0 && middle < 600;
}

void main() {
  group('the user wins over a newer literal', () {
    testWidgets('Tabs', (tester) async {
      List<Map<String, Object?>> tabs(int? selected) => [
        {
          'id': 'root',
          'component': 'Tabs',
          'selectedIndex': ?selected,
          'tabs': [
            {'title': 'One', 'child': 'a'},
            {'title': 'Two', 'child': 'b'},
            {'title': 'Three', 'child': 'c'},
          ],
        },
        _text('a', 'First'),
        _text('b', 'Second'),
        _text('c', 'Third'),
      ];
      final surfaces = await pumpComponents(tester, theme: _standard, tabs(1));
      // Before the user chose, the agent's takes effect.
      surfaces.apply([agentComponents(tabs(0))]);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      await tester.tap(find.text('Three'));
      await tester.pumpAndSettle();
      surfaces.apply([agentComponents(tabs(1))]);
      await tester.pumpAndSettle();
      expect(find.text('Third'), findsOneWidget);
    });

    testWidgets('Modal', (tester) async {
      List<Map<String, Object?>> modal({required bool open}) => [
        {
          'id': 'root',
          'component': 'Modal',
          'title': 'Details',
          'trigger': 't',
          'content': 'c',
          'open': open,
        },
        {'id': 't', 'component': 'Button', 'label': 'Show'},
        _text('c', 'Body'),
      ];
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        modal(open: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      for (final open in [false, true]) {
        surfaces.apply([agentComponents(modal(open: open))]);
        await tester.pumpAndSettle();
        expect(find.text('Body'), findsNothing);
      }
    });

    testWidgets('Popover', (tester) async {
      List<Map<String, Object?>> popover({required bool open}) => [
        {
          'id': 'root',
          'component': 'Popover',
          'children': ['t', 'c'],
          'open': open,
        },
        {
          'id': 't',
          'component': 'PopoverTrigger',
          'children': ['tt'],
        },
        _text('tt', 'Show'),
        {
          'id': 'c',
          'component': 'PopoverContent',
          'children': ['cc'],
        },
        _text('cc', 'Body'),
      ];
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        popover(open: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      for (final open in [false, true]) {
        surfaces.apply([agentComponents(popover(open: open))]);
        await tester.pumpAndSettle();
        expect(find.text('Body'), findsNothing);
      }
    });

    testWidgets('Carousel', (tester) async {
      List<Map<String, Object?>> carousel(int active) => [
        {
          'id': 'root',
          'component': 'Carousel',
          'activeIndex': active,
          'children': ['a', 'b', 'c', 'd'],
        },
        for (final (index, id) in ['a', 'b', 'c', 'd'].indexed) ...[
          {
            'id': id,
            'component': 'CarouselItem',
            'width': 40,
            'children': ['${id}t'],
          },
          _text('${id}t', 'Slide $index'),
        ],
      ];
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        width: 200,
        carousel(1),
      );
      await tester.pumpAndSettle();
      double left(int slide) => tester.getTopLeft(find.text('Slide $slide')).dx;
      expect(left(1), moreOrLessEquals(0, epsilon: 1));
      await tester.tap(find.bySemanticsLabel('Next'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(left(2), moreOrLessEquals(0, epsilon: 1));
      surfaces.apply([agentComponents(carousel(0))]);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(left(2), moreOrLessEquals(0, epsilon: 1));
    });
  });

  testWidgets('a mouse press on another control keeps the focus it gives, and '
      'closes the Tooltip', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      {
        'id': 'root',
        'component': 'Column',
        'gap': 20,
        'children': ['tip', 'tabs'],
      },
      {'id': 'tip', 'component': 'Tooltip', 'trigger': 't', 'content': 'c'},
      {'id': 't', 'component': 'Button', 'label': 'Trigger'},
      _text('c', 'Tip text'),
      {
        'id': 'tabs',
        'component': 'Tabs',
        'tabs': [
          {'title': 'One', 'child': 'a'},
          {'title': 'Two', 'child': 'b'},
        ],
      },
      _text('a', 'First'),
      _text('b', 'Second'),
    ]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Tip text'), findsOneWidget);
    await tester.tap(find.text('One'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Tip text'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
  });

  group('what code focuses comes into view', () {
    testWidgets('End in a long Accordion', (tester) async {
      await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Accordion',
          'multiple': true,
          'items': [
            for (var i = 0; i < 30; i++) {'title': 'Item $i', 'text': 'x'},
          ],
        },
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_inView(tester, find.text('Item 29')), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_inView(tester, find.text('Item 29')), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(_inView(tester, find.text('Item 0')), isTrue);
    });

    for (final (component, props) in <(String, Map<String, Object?>)>[
      ('TextField', {}),
      ('TextArea', {}),
      (
        'Select',
        {
          'options': ['a', 'b'],
        },
      ),
      ('CheckBox', {}),
      (
        'RadioGroup',
        {
          'options': ['a', 'b'],
        },
      ),
      (
        'ChoicePicker',
        {
          'options': [
            {'label': 'a', 'value': 'a'},
          ],
        },
      ),
      ('DateTimeInput', {}),
    ]) {
      testWidgets('a required $component that stops its Form', (tester) async {
        await pumpComponents(tester, theme: _standard, [
          {
            'id': 'root',
            'component': 'Form',
            'onSubmit': {
              'event': {'name': 'submit'},
            },
            'children': ['x', 'gap', 'send'],
          },
          {
            'id': 'x',
            'component': component,
            'label': 'Field',
            'required': true,
            ...props,
          },
          {'id': 'gap', 'component': 'Spacer', 'minSize': 300},
          {
            'id': 'send',
            'component': 'Button',
            'label': 'Send',
            'submit': true,
          },
        ]);
        final send = find.text('Send');
        await tester.ensureVisible(send);
        await tester.pumpAndSettle();
        final field = find.textContaining('Field', findRichText: true).first;
        expect(_inView(tester, field), isFalse);
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(_inView(tester, field), isTrue);
      });
    }
  });
}
