// Widget tests of the running review of the inputs, states and overlays:
// what a careless edit would break and no other test holds. Each names what
// a user would see; expected values are upstream's.

import 'dart:ui' show CheckedState, SemanticsAction, SemanticsRole;

import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/input_controls.dart';
import '../helpers/parity.dart' show agentComponents, alerts;

final _standard = A2uiKitTheme.standard(Brightness.light);
final _light = A2uiKitTheme.playground(Brightness.light);

const Map<String, Object?> _bound = {'@path': '/v'};

Map<String, Object?> _root(String component, Map<String, Object?> props) => {
  'id': 'root',
  'component': component,
  ...props,
};

Map<String, Object?> _text(String id, Object text) => {
  'id': id,
  'component': 'Text',
  'text': text,
};

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// [key] pressed and held until it repeats once.
Future<void> _hold(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.pump();
  await tester.pump();
  await tester.sendKeyRepeatEvent(key);
  await tester.pump();
  await tester.sendKeyUpEvent(key);
  await tester.pump();
}

/// Tab until the focus is on [label], and no further than ten.
Future<void> _tabTo(WidgetTester tester, String label) async {
  for (var i = 0; i < 10 && _focused() != label; i++) {
    await _key(tester, LogicalKeyboardKey.tab);
  }
  expect(_focused(), label);
}

/// The box of the playground's popover round [text].
Rect _popoverRound(WidgetTester tester, String text) => tester.getRect(
  find
      .ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate(
          (widget) => switch (widget) {
            DecoratedBox(decoration: BoxDecoration(boxShadow: [_, ...])) =>
              true,
            _ => false,
          },
        ),
      )
      .first,
);

/// What is checked, by name.
List<String> _checked() => [
  for (final node
      in find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isChecked == CheckedState.isTrue,
          )
          .evaluate())
    node.label,
];

/// The messages a screen reader is alerted to.
List<String> _alerts() => [for (final node in alerts().evaluate()) node.label];

String? _focused() => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  group('the user wins over a newer literal', () {
    for (final component in ['ChoicePicker', 'SegmentedControl']) {
      testWidgets(component, (tester) async {
        Map<String, Object?> picker(String value) => _root(component, {
          'options': ['a', 'b', 'c'],
          'value': component == 'ChoicePicker' ? [value] : value,
        });
        final surfaces = await pumpComponents(tester, theme: _standard, [
          picker('a'),
        ]);
        await tester.tap(find.text('b'));
        await tester.pump();
        surfaces.apply([
          agentComponents([picker('c')]),
        ]);
        await tester.pump();
        await tester.pump();
        expect(_checked(), ['b']);
      });
    }

    testWidgets('Slider', (tester) async {
      final surfaces = await pumpComponents(tester, theme: _standard, [
        _root('Slider', {'label': 'Volume', 'value': 10}),
      ]);
      await tester.tapAt(
        thumbCentre(tester, singleNode(rangeInput('Volume')), 50),
      );
      await tester.pump();
      surfaces.apply([
        agentComponents([
          _root('Slider', {'label': 'Volume', 'value': 90}),
        ]),
      ]);
      await tester.pump();
      await tester.pump();
      expect(singleNode(rangeInput('Volume')).value, '50');
    });

    testWidgets('DateTimeInput', (tester) async {
      Map<String, Object?> field(String value) =>
          _root('DateTimeInput', {'label': 'Pick-up', 'value': value});
      final surfaces = await pumpComponents(tester, theme: _standard, [
        field('2026-10-23'),
      ]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.delete);
      surfaces.apply([
        agentComponents([field('2026-11-01')]),
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('11/01/2026'), findsNothing);
    });
  });

  group('a held arrow key goes on', () {
    testWidgets('Tabs', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('Tabs', {
          'tabs': [
            for (final n in ['1', '2', '3']) {'title': 'T$n', 'child': 'p$n'},
          ],
        }),
        for (final n in ['1', '2', '3']) _text('p$n', 'Panel $n'),
      ]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _hold(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Panel 3'), findsOneWidget);
    });

    testWidgets('ButtonGroup', (tester) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('ButtonGroup', {
          'value': _bound,
          'options': [
            {'value': 'a', 'label': 'A'},
            {'value': 'b', 'label': 'B'},
            {'value': 'c', 'label': 'C'},
          ],
        }),
      ]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _hold(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), 'c');
    });

    testWidgets('Slider', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('Slider', {'label': 'Volume', 'value': 10}),
      ]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _hold(tester, LogicalKeyboardKey.arrowRight);
      expect(singleNode(rangeInput('Volume')).value, '12');
    });

    testWidgets('DatePicker', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        data: {'v': '2026-11-12'},
        [
          _root('DatePicker', {'value': _bound}),
        ],
      );
      await tester.tap(find.text('Thu, Nov 12, 2026'));
      await tester.pumpAndSettle();
      await _tabTo(tester, 'a2ui calendar day');
      await _hold(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), '2026-11-14');
    });
  });

  group('an empty text takes no room', () {
    for (final (component, props, optional) in [
      ('Switch', <String, Object?>{'label': 'Alerts'}, 'description'),
      ('EmptyState', <String, Object?>{'title': 'None'}, 'description'),
      (
        'Kbd',
        <String, Object?>{
          'keys': ['K'],
        },
        'label',
      ),
    ]) {
      testWidgets('$component, $optional', (tester) async {
        // Where what follows it starts.
        Future<Offset> after(Map<String, Object?> more) async {
          await pumpComponents(tester, theme: _light, [
            {
              'id': 'root',
              'component': component == 'Kbd' ? 'Row' : 'Column',
              'children': ['c', 'after'],
            },
            {...props, ...more, 'id': 'c', 'component': component},
            _text('after', 'After'),
          ]);
          final at = tester.getTopLeft(find.text('After'));
          await tester.pumpWidget(const SizedBox());
          return at;
        }

        expect(await after({optional: ''}), await after({}));
      });
    }
  });

  group('ChoicePicker', () {
    testWidgets('of two values, one choice shows the last', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('ChoicePicker', {
          'options': ['a', 'b', 'c'],
          'value': ['a', 'b'],
        }),
      ]);
      expect(_checked(), ['b']);
    });

    testWidgets('chips show a check once they were left', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('ChoicePicker', {
          'options': ['a', 'b'],
          'displayStyle': 'chips',
          'checks': [
            {'condition': false, 'message': 'Choose b'},
          ],
        }),
      ]);
      expect(_alerts(), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alerts(), ['Choose b']);
    });

    testWidgets('a check shows at once with a value', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('ChoicePicker', {
          'options': ['a', 'b'],
          'value': ['a'],
          'checks': [
            {'condition': false, 'message': 'Choose b'},
          ],
        }),
      ]);
      expect(_alerts(), ['Choose b']);
    });
  });

  testWidgets('ChoicePicker: the right arrow goes back, right to left', (
    tester,
  ) async {
    final surfaces = TestSurfaces()
      ..create([
        _root('ChoicePicker', {
          'options': ['a', 'b', 'c'],
          'value': ['b'],
        }),
      ]);
    addTearDown(surfaces.dispose);
    await tester.pumpWidget(
      surfaceApp(
        surfaces.surface,
        theme: _standard,
        view: Directionality(
          textDirection: TextDirection.rtl,
          child: A2uiSurface(surface: surfaces.surface),
        ),
      ),
    );
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_checked(), ['a']);
  });

  testWidgets('SegmentedControl has room beside its words', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('SegmentedControl', {
        'options': ['Day', 'Week'],
      }),
    ]);
    final gap =
        tester.getRect(find.text('Week')).left -
        tester.getRect(find.text('Day')).right;
    // 12px inside each segment, 2px between them.
    expect(gap, 26);
  });

  group('DateTimeInput', () {
    testWidgets('a maximum time applies on its own day only', (tester) async {
      for (final (day, four) in [
        ('2026-10-20', findsNothing),
        ('2026-10-21', findsOneWidget),
      ]) {
        await pumpComponents(tester, theme: _standard, [
          _root('DateTimeInput', {
            'label': 'Pick-up',
            'enableDate': true,
            'enableTime': true,
            'timeStep': 60,
            'max': '2026-10-20T15:00',
            'value': '${day}T14:00',
          }),
        ]);
        await tester.tap(find.text('2:00 PM').first);
        await tester.pumpAndSettle();
        expect(find.text('3:00 PM'), findsOneWidget);
        expect(find.text('4:00 PM'), four);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    });

    testWidgets('a maximum before the minimum opens on the minimum', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, [
        _root('DateTimeInput', {
          'label': 'Pick-up',
          'min': '2026-10-20',
          'max': '2026-10-10',
        }),
      ]);
      await openDateTimeField(tester, 'Pick-up');
      expect(tester.takeException(), isNull);
      expect(find.text('October 2026'), findsOneWidget);
    });

    testWidgets('its picker is titled with its label', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        _root('DateTimeInput', {'label': 'Pick-up'}),
      ]);
      await openDateTimeField(tester, 'Pick-up');
      expect(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.text('Pick-up'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('one that is gone no longer holds its Form back', (
      tester,
    ) async {
      Map<String, Object?> form(List<String> children) =>
          _root('Form', {'children': children});
      final surfaces = await pumpComponents(tester, theme: _standard, [
        form(['d', 't']),
        {
          'id': 'd',
          'component': 'DateTimeInput',
          'label': 'Pick-up',
          'required': true,
        },
        _text('t', 'After'),
      ]);
      expect(checkValidity(tester), isFalse);
      surfaces.apply([
        agentComponents([
          form(['t']),
        ]),
      ]);
      await tester.pump();
      await tester.pump();
      expect(formController(tester).fields, isEmpty);
    });

    testWidgets("it writes the time in the phone's 24 hours", (tester) async {
      final surfaces = TestSurfaces()
        ..create([
          _root('DateTimeInput', {
            'label': 'Pick-up',
            'enableDate': false,
            'enableTime': true,
            'value': '14:30',
          }),
        ]);
      addTearDown(surfaces.dispose);
      await tester.pumpWidget(
        surfaceApp(
          surfaces.surface,
          theme: _standard,
          view: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(alwaysUse24HourFormat: true),
              child: A2uiSurface(surface: surfaces.surface),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(dateTimeValue('Pick-up'), '14:30');
    });
  });

  testWidgets('Enter on a radio of a ChoicePicker submits its Form', (
    tester,
  ) async {
    final surfaces = await pumpComponents(tester, theme: _standard, [
      _root('Form', {
        'onSubmit': {
          'event': {'name': 'submit'},
        },
        'children': ['c', 'send'],
      }),
      {'id': 'send', 'component': 'Button', 'label': 'Send', 'submit': true},
      {
        'id': 'c',
        'component': 'ChoicePicker',
        'options': ['a', 'b'],
        'value': ['a'],
      },
    ]);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.enter);
    expect([for (final action in surfaces.actions) action.name], ['submit']);
    expect(_checked(), ['a']);
  });

  testWidgets('Slider: the right mouse button does not move it', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Slider', {'label': 'Volume', 'value': 10}),
    ]);
    await tester.tapAt(
      thumbCentre(tester, singleNode(rangeInput('Volume')), 60),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pump();
    expect(singleNode(rangeInput('Volume')).value, '10');
  });

  testWidgets('Pressable with an empty href sends onClick', (tester) async {
    final surfaces = await pumpComponents(tester, theme: _standard, [
      _root('Pressable', {
        'href': '',
        'onClick': {
          'event': {'name': 'open'},
        },
        'children': ['t'],
      }),
      _text('t', 'Card'),
    ]);
    await tester.tap(find.text('Card'));
    await tester.pump();
    expect([for (final action in surfaces.actions) action.name], ['open']);
  });

  testWidgets('a Pressable leaves a TextField in it its Space', (tester) async {
    final surfaces = await pumpComponents(tester, theme: _standard, [
      _root('Pressable', {
        'onClick': {
          'event': {'name': 'card'},
        },
        'children': ['f'],
      }),
      {'id': 'f', 'component': 'TextField', 'label': 'Note'},
    ]);
    await _tabTo(tester, 'a2ui TextField');
    await _key(tester, LogicalKeyboardKey.space);
    expect(surfaces.actions, isEmpty);
  });

  testWidgets('a mouse press on a Button in a Pressable focuses the Button', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Pressable', {
        'children': ['b'],
      }),
      {'id': 'b', 'component': 'Button', 'label': 'More'},
    ]);
    await tester.tap(find.text('More'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(_focused(), 'a2ui Button');
  });

  testWidgets('ChipSelect: Tab reaches the first chosen chip', (tester) async {
    final surfaces = await pumpComponents(
      tester,
      theme: _light,
      data: {
        'v': ['b'],
      },
      [
        _root('ChipSelect', {
          'value': _bound,
          'options': [
            {'value': 'a', 'label': 'A'},
            {'value': 'b', 'label': 'B'},
          ],
        }),
      ],
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(surfaces.surface.dataModel.get('/v'), isEmpty);
  });

  group('Combobox and DatePicker', () {
    for (final (component, trigger, props, shut, open) in [
      (
        'Combobox',
        'a2ui combobox',
        <String, Object?>{
          'options': [
            {'value': 'lon', 'label': 'London'},
          ],
        },
        'Search options',
        'London',
      ),
      (
        'DatePicker',
        'a2ui date picker',
        <String, Object?>{'value': '2026-11-12'},
        'Thu, Nov 12, 2026',
        'November 2026',
      ),
    ]) {
      Future<void> pump(WidgetTester tester) =>
          pumpComponents(tester, theme: _light, [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['c', 'f'],
            },
            {...props, 'id': 'c', 'component': component, 'label': 'Where'},
            {'id': 'f', 'component': 'TextField', 'label': 'Name'},
          ]);

      testWidgets('$component: a press on the label opens it', (tester) async {
        await pump(tester);
        await tester.tap(find.text('Where'));
        await tester.pumpAndSettle();
        expect(find.text(open), findsOneWidget);
      });

      testWidgets('$component: closed by a press outside, it does not take '
          'the focus back', (tester) async {
        await pump(tester);
        await tester.tap(find.text(shut));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(700, 580));
        await tester.pumpAndSettle();
        expect(find.text(open), findsNothing);
        expect(_focused(), isNot(trigger));
      });

      testWidgets('$component: a mouse press on its open button closes it', (
        tester,
      ) async {
        await pump(tester);
        for (final opens in [true, false]) {
          final mouse = await tester.startGesture(
            tester.getCenter(find.text(shut)),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(const Duration(milliseconds: 100));
          await mouse.up();
          await tester.pumpAndSettle();
          expect(find.text(open), opens ? findsOneWidget : findsNothing);
        }
      });

      testWidgets('$component: it closes as the focus goes elsewhere', (
        tester,
      ) async {
        await pump(tester);
        await tester.tap(find.text(shut));
        await tester.pumpAndSettle();
        expect(find.text(open), findsOneWidget);
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .map((field) => field.focusNode)
            .firstWhere((node) => node.debugLabel == 'a2ui TextField')
            .requestFocus();
        await tester.pumpAndSettle();
        expect(find.text(open), findsNothing);
        expect(_focused(), 'a2ui TextField');
      });
    }

    testWidgets(
      'a mouse press on "No match found" leaves the field its focus',
      (tester) async {
        await pumpComponents(tester, theme: _light, [
          _root('Combobox', {
            'options': [
              {'value': 'lon', 'label': 'London'},
            ],
          }),
        ]);
        await tester.tap(find.text('Search options'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), 'zzz');
        await tester.pump();
        await tester.tap(
          find.text('No match found'),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        final field = tester.widget<EditableText>(find.byType(EditableText));
        expect(field.focusNode.hasPrimaryFocus, isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets('Enter that ends a composed word chooses nothing', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('Combobox', {
          'value': _bound,
          'options': [
            {'value': 'kyo', 'label': 'Kyoto'},
          ],
        }),
      ]);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'ky',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), isNull);
      expect(find.text('Kyoto'), findsOneWidget);
    });

    testWidgets("the phone keyboard's Done chooses the first match", (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('Combobox', {
          'value': _bound,
          'options': [
            {'value': 'lon', 'label': 'London'},
            {'value': 'rom', 'label': 'Rome'},
          ],
        }),
      ]);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'ro');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/v'), 'rom');
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('the list of one at the right edge stays on the screen', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _light, width: 800, [
        {
          'id': 'root',
          'component': 'Row',
          'justify': 'end',
          'children': ['b'],
        },
        {
          'id': 'b',
          'component': 'Box',
          'width': 30,
          'children': ['c'],
        },
        {
          'id': 'c',
          'component': 'Combobox',
          'options': [
            {'value': 'lon', 'label': 'London'},
          ],
        },
      ]);
      expect(
        tester.getRect(find.text('Search options')).left,
        greaterThan(680),
      );
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      expect(_popoverRound(tester, 'London').right, lessThanOrEqualTo(800));
    });

    testWidgets('the list of a narrow Combobox is 208px wide', (tester) async {
      await pumpComponents(tester, theme: _light, [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['b'],
        },
        {
          'id': 'b',
          'component': 'Box',
          'width': 30,
          'children': ['c'],
        },
        {
          'id': 'c',
          'component': 'Combobox',
          'options': [
            {'value': 'lon', 'label': 'London'},
          ],
        },
      ]);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      expect(_popoverRound(tester, 'London').width, 208);
    });
  });

  testWidgets('a list that fades out takes no more presses', (tester) async {
    final surfaces = await pumpComponents(tester, theme: _light, [
      _root('Combobox', {
        'value': _bound,
        'options': [
          {'value': 'lon', 'label': 'London'},
          {'value': 'rom', 'label': 'Rome'},
        ],
      }),
    ]);
    await tester.tap(find.text('Search options'));
    await tester.pumpAndSettle();
    final rome = tester.getCenter(find.text('Rome'));
    await tester.tap(find.text('London'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tapAt(rome);
    await tester.pumpAndSettle();
    expect(surfaces.surface.dataModel.get('/v'), 'lon');
  });

  group('DatePicker', () {
    Future<TestSurfaces> open(WidgetTester tester, String date) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        data: {'v': date},
        [
          _root('DatePicker', {'value': _bound}),
        ],
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      return surfaces;
    }

    testWidgets('a month of six weeks shows its last day', (tester) async {
      final surfaces = await open(tester, '2026-08-01');
      await tester.tap(find.text('31').last);
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/v'), '2026-08-31');
    });

    testWidgets('its days read 11th, 12th, 13th, 21st, 22nd and 23rd', (
      tester,
    ) async {
      await open(tester, '2026-11-02');
      for (final day in ['11th', '12th', '13th', '21st', '22nd', '23rd']) {
        expect(find.bySemanticsLabel(RegExp('November $day,')), findsOneWidget);
      }
    });

    testWidgets('today has a ground of its own', (tester) async {
      await open(tester, '');
      Color? ground(Finder day) {
        for (final box in tester.widgetList<DecoratedBox>(
          find.ancestor(of: day, matching: find.byType(DecoratedBox)),
        )) {
          final decoration = box.decoration;
          if (decoration is BoxDecoration && decoration.color != null) {
            return decoration.color;
          }
        }
        return null;
      }

      final today = find.bySemanticsLabel(RegExp('^Today, '));
      expect(today, findsOneWidget);
      expect(
        ground(find.descendant(of: today, matching: find.byType(Text))),
        isNot(ground(find.text('15').first)),
      );
    });

    testWidgets('Tab comes back to the day the arrows left', (tester) async {
      final surfaces = await open(tester, '2026-11-12');
      await _tabTo(tester, 'a2ui calendar day');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(), isNot('a2ui calendar day'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), '2026-11-13');
    });

    testWidgets('the days of the months beside it are muted', (tester) async {
      await open(tester, '2026-11-12');
      Color? ink(Finder day) => tester.widget<Text>(day).style?.color;
      // The 30th ends November; the 1st to 5th of December fill its week.
      expect(ink(find.text('5').last), isNot(ink(find.text('30'))));
      expect(ink(find.text('5').first), ink(find.text('30')));
    });
  });

  testWidgets('Switch: a press beside its track turns it', (tester) async {
    final surfaces = await pumpComponents(tester, theme: _light, [
      _root('Switch', {'label': 'Alerts', 'value': _bound}),
    ]);
    final track = tester.getRect(find.byType(AnimatedContainer).first);
    await tester.tapAt(track.topRight + const Offset(8, -5));
    await tester.pump();
    expect(surfaces.surface.dataModel.get('/v'), true);
  });

  testWidgets('Switch turns at once with reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpComponents(tester, theme: _light, [
      _root('Switch', {'label': 'Alerts', 'value': _bound}),
    ]);
    final thumb = find.byType(AnimatedContainer).last;
    final off = tester.getCenter(thumb).dx;
    await tester.tap(find.text('Alerts'));
    await tester.pump();
    await tester.pump();
    expect(tester.getCenter(thumb).dx - off, 14);
  });

  testWidgets('ButtonGroup: a row too wide for its box scrolls', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _light, width: 200, [
      _root('ButtonGroup', {
        'options': [
          for (final city in ['London', 'Paris', 'New York', 'Rome'])
            {'value': city, 'label': city},
        ],
      }),
    ]);
    expect(tester.getRect(find.text('Rome')).left, greaterThan(200));
    await tester.drag(find.text('London'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Rome')).right, lessThanOrEqualTo(200));
  });

  testWidgets('CodeBlock shows the code the agent sends next', (tester) async {
    final surfaces = await pumpComponents(tester, theme: _light, [
      _root('CodeBlock', {'code': 'let a = 1;'}),
    ]);
    surfaces.apply([
      agentComponents([
        _root('CodeBlock', {'code': 'let b = 2;'}),
      ]),
    ]);
    await tester.pump();
    await tester.pump();
    expect(
      find.textContaining('let b = 2;', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('CodeBlock: Copy shows a check mark once pressed', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _light, [
      _root('CodeBlock', {'code': 'let a = 1;'}),
    ]);
    LucideIconNode icon() =>
        tester.widget<LucideGlyph>(find.byType(LucideGlyph)).icon;
    final copy = icon();
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(icon(), isNot(copy));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(icon(), copy);
  });

  testWidgets('CodeBlock draws no carriage returns', (tester) async {
    await pumpComponents(tester, theme: _light, [
      _root('CodeBlock', {'code': 'let a = 1;\rlet b = 2;'}),
    ]);
    expect(
      tester
          .widget<RichText>(
            find.textContaining('let a', findRichText: true).last,
          )
          .text
          .toPlainText(),
      'let a = 1;\nlet b = 2;',
    );
  });

  testWidgets('CodeBlock: short code is no tab stop', (tester) async {
    await pumpComponents(tester, theme: _light, [
      _root('CodeBlock', {'code': 'let a = 1;'}),
    ]);
    for (var i = 0; i < 3; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(), isNot('a2ui scroll box'));
    }
  });

  testWidgets('CodeBlock: the arrow keys scroll a long line', (tester) async {
    await pumpComponents(tester, theme: _light, [
      _root('CodeBlock', {'code': 'let a = 1; ' * 20}),
    ]);
    final code = find.textContaining('let a', findRichText: true);
    final left = tester.getRect(code).left;
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.getRect(code).left, lessThan(left));
  });

  testWidgets('ShimmerText takes italic, weight and textAlign', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('ShimmerText', {
        'text': 'Thinking',
        'italic': true,
        'fontWeight': 'bold',
        'textAlign': 'end',
      }),
    ]);
    final text = tester.widget<Text>(find.text('Thinking'));
    expect(text.style?.fontStyle, FontStyle.italic);
    expect(text.style?.fontWeight, FontWeight.w700);
    expect(text.textAlign, TextAlign.end);
  });

  testWidgets('EmptyState with an empty actionLabel has no button', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _light, [
      _root('EmptyState', {
        'title': 'None',
        'actionLabel': '',
        'onAction': {
          'event': {'name': 'add'},
        },
      }),
    ]);
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isButton),
      findsNothing,
    );
  });

  testWidgets('EmptyState breaks a long description at 384px', (tester) async {
    await pumpComponents(tester, theme: _light, width: 800, [
      _root('EmptyState', {
        'title': 'None',
        'description': 'New requests land here as customers send them. ' * 4,
      }),
    ]);
    final text = find.textContaining('New requests');
    expect(tester.getSize(text).width, lessThanOrEqualTo(384));
  });

  testWidgets('Accordion that becomes multiple starts closed', (tester) async {
    List<Map<String, Object?>> accordion({required bool multiple}) => [
      _root('Accordion', {
        'multiple': multiple,
        'items': [
          {'title': 'One', 'text': 'First'},
        ],
      }),
    ];
    final surfaces = await pumpComponents(
      tester,
      theme: _light,
      accordion(multiple: false),
    );
    expect(find.text('First'), findsOneWidget);
    surfaces.apply([agentComponents(accordion(multiple: true))]);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('First'), findsNothing);
  });

  testWidgets('a link in an Accordion is underlined', (tester) async {
    await pumpComponents(tester, theme: _light, [
      _root('Accordion', {
        'items': [
          {'title': 'One', 'child': 'l'},
        ],
      }),
      {
        'id': 'l',
        'component': 'Link',
        'text': 'Terms',
        'href': 'https://example.com',
      },
    ]);
    final text = tester.widget<RichText>(
      find.descendant(
        of: find.text('Terms', findRichText: true),
        matching: find.byType(RichText),
        matchRoot: true,
      ),
    );
    final styles = <TextDecoration?>[];
    text.text.visitChildren((span) {
      styles.add(span.style?.decoration);
      return true;
    });
    expect(styles, contains(TextDecoration.underline));
  });

  testWidgets('Tabs that hold themselves an item deeper are no circle', (
    tester,
  ) async {
    final surfaces = await pumpComponents(
      tester,
      theme: _standard,
      data: {
        'tree': [
          {
            'name': 'A',
            'kids': [
              {
                'name': 'B',
                'kids': [
                  {'name': 'C'},
                ],
              },
            ],
          },
        ],
      },
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'node', 'path': '/tree'},
        },
        {
          'id': 'node',
          'component': 'Tabs',
          'tabs': [
            {
              'title': {'@path': 'name'},
              'child': 'kids',
            },
          ],
        },
        {
          'id': 'kids',
          'component': 'Column',
          'children': {'componentId': 'node', 'path': 'kids'},
        },
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('C'), findsOneWidget);
    expect(surfaces.errors, isEmpty);
  });

  testWidgets('what Tabs in a template hold reads the index', (tester) async {
    await pumpComponents(
      tester,
      theme: _standard,
      data: {
        'items': [1, 1],
      },
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'tabs', 'path': '/items'},
        },
        {
          'id': 'tabs',
          'component': 'Tabs',
          'tabs': [
            {'title': 'Tab', 'child': 'i'},
          ],
        },
        _text('i', {'@call': '@index'}),
      ],
    );
    await tester.pump();
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a slide with an empty href opens large', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('CarouselMediaItem', {
        'url': 'https://example.com/a.png',
        'href': '',
      }),
    ]);
    final slide = find.byType(Image);
    expect(slide, findsOneWidget);
    // Without a description it is no image to a screen reader.
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isImage),
      findsNothing,
    );
    await tester.tapAt(tester.getCenter(slide));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('a slide opened large keeps its description', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('CarouselMediaItem', {
        'url': 'https://example.com/a.png',
        'description': 'A lake',
      }),
    ]);
    await tester.tapAt(tester.getCenter(find.byType(Image).first));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('A lake'), findsOne);
  });

  testWidgets('the hint of a Flashcard is on its front only', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('FlashcardFlip', {
        'front': 'Bonjour',
        'back': 'Hello',
        'hint': 'Tap to flip',
      }),
    ]);
    expect(find.text('Tap to flip'), findsOneWidget);
    await tester.tap(find.text('Bonjour'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to flip'), findsNothing);
  });

  testWidgets('the back of a Flashcard is on the second surface colour', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('FlashcardFlip', {'front': 'Bonjour', 'back': 'Hello'}),
    ]);
    Color? fill(String side) => tester
        .widget<CssFlex>(
          find
              .ancestor(of: find.text(side), matching: find.byType(CssFlex))
              .first,
        )
        .box
        .decoration
        ?.color;
    expect(fill('Bonjour'), _standard.color(A2uiColorToken.surface));
    await tester.tap(find.text('Bonjour'));
    await tester.pumpAndSettle();
    expect(fill('Hello'), _standard.color(A2uiColorToken.surfaceSecondary));
  });

  testWidgets('Escape hides the Tooltip', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Tooltip', {'trigger': 't', 'content': 'c'}),
      _text('t', 'Churn'),
      _text('c', 'Customers lost'),
    ]);
    await _key(tester, LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.text('Customers lost'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Customers lost'), findsNothing);
  });

  for (final (align, left, right) in [
    ('start', true, false),
    ('center', false, false),
    ('end', false, true),
  ]) {
    testWidgets('PopoverContent, align: $align', (tester) async {
      await pumpComponents(tester, theme: _standard, width: 800, [
        {
          'id': 'root',
          'component': 'Row',
          'justify': 'center',
          'children': ['p'],
        },
        {
          'id': 'p',
          'component': 'Popover',
          'children': ['t', 'c'],
        },
        {
          'id': 't',
          'component': 'PopoverTrigger',
          'children': ['tt'],
        },
        _text('tt', 'Open'),
        {
          'id': 'c',
          'component': 'PopoverContent',
          'align': align,
          'width': 50,
          'children': ['cc'],
        },
        _text('cc', 'Body'),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final panel = rectOfNode(
        tester,
        singleNode(
          find.semantics.byPredicate(
            (node) => node.role == SemanticsRole.dialog && node.label == 'Open',
          ),
        ),
      );
      final trigger = tester.getRect(find.text('Open'));
      expect((panel.left - trigger.left).abs() < 1, left);
      expect((panel.right - trigger.right).abs() < 1, right);
    });
  }

  testWidgets('a Popover goes to the other side where there is no room', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Popover', {
        'children': ['t', 'c'],
        'open': true,
      }),
      {
        'id': 't',
        'component': 'PopoverTrigger',
        'children': ['tt'],
      },
      _text('tt', 'Open'),
      {
        'id': 'c',
        'component': 'PopoverContent',
        'side': 'left',
        'children': ['cc'],
      },
      _text('cc', 'Body'),
    ]);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Body')).left,
      greaterThan(tester.getRect(find.text('Open')).right),
    );
  });

  testWidgets('a screen reader hears the tip once, with its trigger', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Tooltip', {'trigger': 't', 'content': 'c'}),
      _text('t', 'Churn'),
      _text('c', 'Customers lost'),
    ]);
    await tester.tap(find.text('Churn'));
    await tester.pumpAndSettle();
    expect(find.text('Customers lost'), findsOneWidget);
    expect(find.semantics.byLabel('Customers lost'), findsNothing);
    expect(
      find.semantics.byPredicate((node) => node.tooltip == 'Customers lost'),
      findsOne,
    );
  });

  testWidgets('Escape in a Popover gives its trigger the focus', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      _root('Popover', {
        'children': ['t', 'c'],
        'open': true,
      }),
      {
        'id': 't',
        'component': 'PopoverTrigger',
        'children': ['tt'],
      },
      _text('tt', 'Open'),
      {
        'id': 'c',
        'component': 'PopoverContent',
        'children': ['f'],
      },
      {'id': 'f', 'component': 'TextField', 'label': 'Name'},
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(_focused(), 'a2ui PopoverTrigger');
  });

  group('Modal', () {
    List<Map<String, Object?>> modal(
      Map<String, Object?> props,
      Map<String, Object?> content,
    ) => [
      _root('Modal', {'title': 'Order', 'trigger': 't', 'content': 'c'})
        ..addAll(props),
      _text('t', 'Open'),
      {...content, 'id': 'c'},
    ];

    testWidgets('a hidden one is not read out', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        modal({
          'open': true,
          '@accessibility': {'hidden': true},
        }, _text('c', 'Inside')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsOneWidget);
      expect(find.semantics.byLabel('Inside'), findsNothing);
    });

    testWidgets('its description is read with it', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        modal({
          'open': true,
          '@accessibility': {'description': 'Check it before you send it'},
        }, _text('c', 'Inside')),
      );
      await tester.pumpAndSettle();
      expect(
        find.semantics.byPredicate(
          (node) => node.hint == 'Check it before you send it',
        ),
        findsOne,
      );
    });

    testWidgets('Escape on a page over it leaves it open', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        modal({'open': true}, _text('c', 'Inside')),
      );
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator))
        ..push(MaterialPageRoute<void>(builder: (_) => const Text('Page')));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.escape);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsOneWidget);
    });

    testWidgets('Escape closes one the data opened', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'v': false},
        modal({'open': _bound}, _text('c', 'Inside')),
      );
      surfaces.setData('/v', true);
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/v'), false);
    });

    testWidgets('a finger that scrolls the page from its trigger does not '
        'open it', (tester) async {
      await pumpComponents(
        tester,
        theme: _standard,
        modal({}, _text('c', 'Inside')),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Open')),
      );
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, 30));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsNothing);
    });

    testWidgets('a right click on its trigger does not open it', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        theme: _standard,
        modal({}, _text('c', 'Inside')),
      );
      await tester.tap(
        find.text('Open'),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsNothing);
    });
  });

  for (final (name, input) in <(String, Map<String, Object?>)>[
    (
      'Select',
      {
        'options': ['Europe', 'Asia'],
        'value': 'Asia',
      },
    ),
    ('TextField', {'value': 'Berlin'}),
    ('Slider', {'value': 40}),
    (
      'ButtonGroup',
      {
        'options': [
          {'value': 'a', 'label': 'A'},
        ],
      },
    ),
  ]) {
    // text.tsx:177-179: `flex: 0 1 auto; min-width: 0` and no
    // `overflow-wrap`, so CSS squeezes the box and lets the word run out.
    testWidgets('a Text beside a $name in a Row keeps its word whole', (
      tester,
    ) async {
      await pumpComponents(tester, width: 800, theme: _standard, [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['a', 'b'],
        },
        _text('a', 'Region'),
        {'id': 'b', 'component': name, ...input},
      ]);
      final word = tester.renderObject<RenderParagraph>(
        find.text('Region', findRichText: true),
      );
      final whole = word.getMinIntrinsicWidth(double.infinity);
      expect(word.size.width, whole);
      // The input stays where the squeezed box ends.
      final row = tester.getRect(find.byType(CssFlex).first);
      final input0 = tester.renderObject<RenderBox>(
        find.byType(CssFlexItem).at(1),
      );
      final left = input0.localToGlobal(Offset.zero).dx;
      expect(left, lessThan(row.left + whole + 8));
      expect(left + input0.size.width, closeTo(row.right, .01));
    });
  }

  testWidgets('a word that would run past the end of its Row breaks, to be '
      'read', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      {
        'id': 'root',
        'component': 'Row',
        'children': ['b', 'a'],
      },
      {'id': 'b', 'component': 'TextField', 'value': 'Berlin'},
      _text('a', 'Region'),
    ]);
    final text = tester.getRect(find.text('Region', findRichText: true));
    expect(text.right, lessThanOrEqualTo(360));
  });

  testWidgets('a word longer than its Row breaks, to be read', (tester) async {
    await pumpComponents(tester, theme: _standard, [
      {
        'id': 'root',
        'component': 'Row',
        'children': ['a', 'b'],
      },
      _text('a', 'https://example.com/a-long-address-with-no-space-in-it'),
      {'id': 'b', 'component': 'TextField', 'value': 'Berlin'},
    ]);
    final text = tester.getRect(
      find.textContaining('example', findRichText: true),
    );
    expect(text.right, lessThan(360));
  });

  for (final (name, props) in <(String, Map<String, Object?>)>[
    (
      'EmptyState',
      {
        'title': 'None',
        'actionLabel': 'Add',
        'onAction': {
          'event': {'name': 'add'},
        },
      },
    ),
    ('Switch', {'label': 'Add'}),
  ]) {
    for (final around in ['Modal', 'Popover']) {
      // feedback.tsx:293-296, :527-540: `onClickCapture` hears every click.
      testWidgets("a screen reader's press on a $name opens the $around "
          'around it', (tester) async {
        await pumpComponents(tester, [
          if (around == 'Modal')
            {
              'id': 'root',
              'component': 'Modal',
              'title': 'Dialog',
              'trigger': 'c',
              'content': 'x',
            }
          else ...[
            {
              'id': 'root',
              'component': 'Popover',
              'children': ['t', 'p'],
            },
            {
              'id': 't',
              'component': 'PopoverTrigger',
              'children': ['c'],
            },
            {
              'id': 'p',
              'component': 'PopoverContent',
              'children': ['x'],
            },
          ],
          {'id': 'c', 'component': name, ...props},
          _text('x', 'Inside'),
        ]);
        await tester.pump();
        tester.semantics.tap(
          find.semantics
              .byPredicate(
                (node) =>
                    node.label == 'Add' &&
                    node.getSemanticsData().hasAction(SemanticsAction.tap),
              )
              .first,
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('Inside', findRichText: true), findsOneWidget);
      });
    }
  }

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    for (final around in ['Modal', 'Popover']) {
      testWidgets('a $around that goes away under a pressed ${kind.name} gets '
          'no click', (tester) async {
        final surfaces = await pumpComponents(tester, theme: _standard, [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['a', 'm'],
          },
          _text('a', 'Above'),
          if (around == 'Modal')
            {'id': 'm', 'component': 'Modal', 'trigger': 't', 'content': 'x'}
          else ...[
            {
              'id': 'm',
              'component': 'Popover',
              'children': ['tt', 'p'],
            },
            {
              'id': 'tt',
              'component': 'PopoverTrigger',
              'children': ['t'],
            },
            {
              'id': 'p',
              'component': 'PopoverContent',
              'children': ['x'],
            },
          ],
          _text('t', 'Open'),
          _text('x', 'Inside'),
        ]);
        final press = await tester.startGesture(
          tester.getCenter(find.text('Open', findRichText: true)),
          kind: kind,
        );
        await tester.pump(const Duration(milliseconds: 50));
        surfaces.processor.processMessages([
          {
            'version': '1.0',
            'updateComponents': {
              'surfaceId': testSurfaceId,
              'components': [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['a'],
                },
              ],
            },
          },
        ]);
        await tester.pump();
        await press.up();
        expect(tester.takeException(), isNull);
      });
    }
  }

  // feedback.tsx:384, `aria-labelledby={popover.triggerId}`.
  testWidgets('a Popover open from the start is named by its trigger', (
    tester,
  ) async {
    await pumpComponents(tester, theme: _standard, [
      {
        'id': 'root',
        'component': 'Popover',
        'open': true,
        'children': ['tt', 'p'],
      },
      {
        'id': 'tt',
        'component': 'PopoverTrigger',
        'children': ['t'],
      },
      {
        'id': 'p',
        'component': 'PopoverContent',
        'children': ['x'],
      },
      _text('t', 'Open'),
      _text('x', 'Inside'),
    ]);
    await tester.pumpAndSettle();
    final dialog = find.semantics
        .byPredicate((node) => node.role == SemanticsRole.dialog)
        .evaluate()
        .single;
    expect(dialog.label, 'Open');
  });

  for (final field in ['TextField', 'TextArea']) {
    testWidgets('a mouse press on a Button after typing in a $field focuses '
        'the Button', (tester) async {
      final surfaces = await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['f', 'b'],
        },
        {'id': 'f', 'component': field, 'label': 'Note'},
        {
          'id': 'b',
          'component': 'Button',
          'label': 'More',
          'onClick': {
            'event': {'name': 'more'},
          },
        },
      ]);
      await tester.tap(
        find.byType(EditableText),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.tap(find.text('More'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(surfaces.actions, hasLength(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(surfaces.actions, hasLength(2));
    });
  }

  for (final (platform, kind, stays) in [
    (TargetPlatform.windows, PointerDeviceKind.mouse, false),
    (TargetPlatform.android, PointerDeviceKind.mouse, false),
    (TargetPlatform.android, PointerDeviceKind.touch, true),
  ]) {
    testWidgets('a ${kind.name} press on nothing ${stays ? 'leaves' : 'ends'} '
        'the focus of a TextField (${platform.name})', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {'id': 'root', 'component': 'TextField', 'label': 'Note'},
      ]);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      final focus = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.tapAt(const Offset(500, 500), kind: kind);
      await tester.pump();
      expect(focus.hasPrimaryFocus, stays);
    }, variant: TargetPlatformVariant.only(platform));
  }
}
