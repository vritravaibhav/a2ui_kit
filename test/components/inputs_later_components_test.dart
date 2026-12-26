// Widget tests of the standard Pressable, TextArea, Radio, Slider,
// SegmentedControl and ChoicePicker, after CopilotKit's react-core
// standard/inputs.tsx. DateTimeInput has a file of its own,
// date_time_input_test.dart. Sizes come from upstream's styles; a browser's
// own behaviour (a range input's values and keys, a text area's rows) is
// Chromium 159's, as measured there.

import 'dart:ui' show CheckedState, Tristate;

import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/slider.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/input_controls.dart';
import '../helpers/paint_calls.dart';
import '../helpers/parity.dart';

Map<String, Object?> _root(String component, Map<String, Object?> props) => {
  'id': 'root',
  'component': component,
  ...props,
};

Map<String, Object?> _column(List<String> children) => {
  'id': 'root',
  'component': 'Column',
  'children': children,
};

Map<String, Object?> _text(String id, Object text) => {
  'id': id,
  'component': 'Text',
  'text': text,
};

Map<String, Object?> _event(String name) => {
  'event': {'name': name},
};

/// A Form holding [field] and a submit Button.
List<Map<String, Object?>> _form(Map<String, Object?> field) => [
  {
    'id': 'root',
    'component': 'Form',
    'children': ['field', 'send'],
    'onSubmit': _event('submit'),
  },
  {'id': 'field', ...field},
  {'id': 'send', 'component': 'Button', 'label': 'Send', 'submit': true},
];

/// A check that `/value` is filled in.
List<Map<String, Object?>> _requiredCheck() => [
  {
    'condition': {
      '@call': 'required',
      'args': {
        'value': {'@path': '/value'},
      },
    },
    'message': 'Fill it in',
  },
];

const Map<String, Object?> _bound = {'@path': '/value'};

SemanticsNode _node(String what, SemanticsNodePredicate test) =>
    singleNode(find.semantics.byPredicate(test, describeMatch: (_) => what));

/// The radio (a segment included) named [name].
SemanticsNode _radio(String name) => _node(
  'radio "$name"',
  (node) =>
      node.flagsCollection.isInMutuallyExclusiveGroup && node.label == name,
);

/// The labels of the checked nodes: radios, segments and check boxes.
List<String> _checked() => [
  for (final node
      in find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isChecked == CheckedState.isTrue,
          )
          .evaluate())
    node.label,
];

/// The labels of the pressed toggle buttons: chosen chips.
List<String> _pressed() => [
  for (final node
      in find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isToggled == Tristate.isTrue,
          )
          .evaluate())
    node.label,
];

SemanticsNode _button() =>
    _node('the button', (node) => node.flagsCollection.isButton);

/// The texts of the alerts on screen.
List<String> _alertTexts() => [
  for (final node in alerts().evaluate()) node.label,
];

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// The focus node of the element that [text] is in.
FocusNode _focusOf(WidgetTester tester, String text) =>
    Focus.of(tester.element(find.text(text)), createDependency: false);

/// Whether a focus ring shows.
bool _ringShows(WidgetTester tester) => tester
    .widgetList<FocusRing>(find.byType(FocusRing))
    .any((ring) => ring.visible);

/// The opacity the widget showing [finder] is drawn with.
double _opacityOf(WidgetTester tester, Finder finder) => tester
    .widgetList<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)),
    )
    .fold(1, (opacity, widget) => opacity * widget.opacity);

/// A mouse over the surface.
Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

BoxDecoration _boxAround(WidgetTester tester, String text) =>
    tester
            .widget<Container>(
              find
                  .ancestor(
                    of: find.text(text),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

const String _long =
    'A label that is a good deal longer than the column it stands in is wide';

/// Every component of this file with everything it can show, texts long.
List<Map<String, Object?>> _everything() => [
  _column(['p', 'a', 'r', 's', 'g', 'h', 'c', 'm', 'd', 'e']),
  {
    'id': 'p',
    'component': 'Pressable',
    'padding': 3,
    'insetBorder': true,
    'children': ['pt', 'pb'],
  },
  _text('pt', _long),
  {'id': 'pb', 'component': 'Button', 'label': _long},
  {
    'id': 'a',
    'component': 'TextArea',
    'label': _long,
    'placeholder': _long,
    'required': true,
  },
  {'id': 'r', 'component': 'Radio', 'label': _long},
  {
    'id': 's',
    'component': 'Slider',
    'label': _long,
    'unit': 'kilometres per hour',
    'value': 40,
    'marks': [
      {'value': 0, 'label': 'Hardly any of it at all'},
      {'value': 50, 'label': 'About a half of it'},
      {'value': 100, 'label': 'Very nearly all of it'},
    ],
  },
  {
    'id': 'g',
    'component': 'SegmentedControl',
    'label': _long,
    'value': 'Day',
    'options': ['Day', 'Week', 'Month', 'Quarter'],
  },
  {
    'id': 'h',
    'component': 'SegmentedControl',
    'block': true,
    'variant': 'outline',
    'options': ['Day', 'Week', 'Month', 'Quarter'],
  },
  {
    'id': 'c',
    'component': 'ChoicePicker',
    'label': _long,
    'filterable': true,
    'options': [
      {'value': 'a', 'label': _long, 'description': _long},
      'b',
    ],
    'value': ['a'],
  },
  {
    'id': 'm',
    'component': 'ChoicePicker',
    'displayStyle': 'chips',
    'variant': 'multipleSelection',
    'options': [_long, 'Short', 'Shorter'],
    'value': [_long],
  },
  {
    'id': 'd',
    'component': 'DateTimeInput',
    'label': _long,
    'enableDate': true,
    'enableTime': true,
    'clearable': true,
    'value': '2026-10-23T14:30',
  },
  {
    'id': 'e',
    'component': 'DateTimeInput',
    'label': _long,
    'enableTime': true,
    'timeStep': 30,
    'clearable': true,
    'value': '14:30',
  },
];

void main() {
  group('at 320px', () {
    for (final standard in [true, false]) {
      for (final brightness in Brightness.values) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('${standard ? 'standard' : 'playground'} look, '
              '${brightness.name}, text scale $scale: long texts fit', (
            tester,
          ) async {
            if (standard) {
              final view = await renderStandard(
                tester,
                _everything(),
                width: 320,
                textScale: scale,
                brightness: brightness,
              );
              await tester.pump();
              expect(view.errors, isEmpty);
            } else {
              final surfaces = await pumpComponents(
                tester,
                _everything(),
                width: 320,
                textScale: scale,
                brightness: brightness,
                theme: A2uiKitTheme.playground(brightness),
              );
              await tester.pump();
              expect(surfaces.errors, isEmpty);
            }
            expect(tester.takeException(), isNull);
            for (final text in ['Day', 'Shorter', '02:30 PM', 'b']) {
              final found = find.text(text);
              if (text == '02:30 PM') continue;
              expect(found, findsWidgets);
              for (final element in found.evaluate()) {
                final box = element.renderObject! as RenderBox;
                final right = box.localToGlobal(Offset(box.size.width, 0)).dx;
                expect(right, lessThanOrEqualTo(320), reason: text);
              }
            }
          });
        }
      }
    }
  });

  testWidgets('in a Row the fields share the width, and a Radio takes its '
      'own', (tester) async {
    // A field's wrapper is `width: 100%`, a Radio's `inline-flex`.
    for (final component in [
      'TextArea',
      'Slider',
      'SegmentedControl',
      'ChoicePicker',
      'DateTimeInput',
    ]) {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Row',
          'gap': 2,
          'children': ['a', 'b'],
        },
        {
          'id': 'a',
          'component': component,
          'label': 'Left',
          if (component == 'SegmentedControl' || component == 'ChoicePicker')
            'options': ['x'],
        },
        {'id': 'b', 'component': 'TextField', 'label': 'Right'},
      ]);
      // (360 - 8) / 2 wide, and 8px between.
      expect(tester.getTopLeft(find.text('Left')).dx, 0, reason: component);
      expect(tester.getTopLeft(find.text('Right')).dx, 184, reason: component);
      await tester.pumpWidget(const SizedBox());
    }
    await renderStandard(tester, [
      {
        'id': 'root',
        'component': 'Row',
        'gap': 2,
        'children': ['a', 'b'],
      },
      {'id': 'a', 'component': 'Radio', 'label': 'One'},
      _text('b', 'After'),
    ]);
    final label = tester.getRect(find.text('One'));
    // The 20px radio, 8px, its label, and the gap of the Row.
    expect(label.left, 28);
    expect(tester.getTopLeft(find.text('After')).dx, label.right + 8);
  });

  group(':focus-visible', () {
    final controls = <String, (Map<String, Object?>, String)>{
      'Pressable': (
        {
          'component': 'Pressable',
          'children': ['t'],
        },
        'Text',
      ),
      'Radio': ({'component': 'Radio', 'label': 'One'}, 'One'),
      'SegmentedControl': (
        {
          'component': 'SegmentedControl',
          'options': ['Day', 'Week'],
        },
        'Day',
      ),
      'ChoicePicker': (
        {
          'component': 'ChoicePicker',
          'options': ['Red', 'Blue'],
        },
        'Red',
      ),
      'ChoicePicker chips': (
        {
          'component': 'ChoicePicker',
          'displayStyle': 'chips',
          'options': ['Red', 'Blue'],
        },
        'Red',
      ),
    };
    for (final MapEntry(key: name, value: (props, text)) in controls.entries) {
      testWidgets('$name: a mouse press focuses it with no ring until a key', (
        tester,
      ) async {
        await renderStandard(tester, [
          _column(['c']),
          {'id': 'c', ...props},
          _text('t', 'Text'),
        ]);
        expect(_focusOf(tester, text).hasPrimaryFocus, isFalse);
        await tester.tap(find.text(text), kind: PointerDeviceKind.mouse);
        await tester.pump();
        expect(_focusOf(tester, text).hasPrimaryFocus, isTrue);
        expect(_ringShows(tester), isFalse);
        await _key(tester, LogicalKeyboardKey.shiftLeft);
        expect(_ringShows(tester), isTrue);
      });

      testWidgets('$name: Tab focuses it with the ring', (tester) async {
        await renderStandard(tester, [
          _column(['c']),
          {'id': 'c', ...props},
          _text('t', 'Text'),
        ]);
        expect(_ringShows(tester), isFalse);
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_focusOf(tester, text).hasPrimaryFocus, isTrue);
        expect(_ringShows(tester), isTrue);
      });
    }

    testWidgets('Slider: a mouse press focuses it with no ring until a key', (
      tester,
    ) async {
      await renderStandard(tester, [
        _root('Slider', {'label': 'Volume'}),
      ]);
      final slider = singleNode(rangeInput('Volume'));
      await tester.tapAt(
        thumbCentre(tester, slider, 40),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(
        singleNode(rangeInput('Volume')).flagsCollection.isFocused,
        Tristate.isTrue,
      );
      expect(_ringShows(tester), isFalse);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_ringShows(tester), isTrue);
    });
  });

  for (final (component, props) in [
    ('TextField', {'label': 'Need'}),
    ('TextArea', {'label': 'Need'}),
    (
      'Select',
      {
        'label': 'Need',
        'options': ['x'],
      },
    ),
    ('CheckBox', {'label': 'Need'}),
    (
      'RadioGroup',
      {
        'label': 'Group',
        'options': ['Need'],
      },
    ),
  ]) {
    testWidgets('a required $component says so to a screen reader', (
      tester,
    ) async {
      for (final required in [true, false]) {
        await renderStandard(tester, [
          _root(component, {...props, 'required': required}),
        ]);
        final said = [
          for (final node
              in find.semantics
                  .byPredicate((node) => node.label.contains('Need'))
                  .evaluate())
            node.flagsCollection.isRequired == Tristate.isTrue,
        ];
        expect(said, contains(required));
        expect(said, isNot(contains(!required)));
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  for (final material3 in [true, false]) {
    testWidgets('the placeholder is in the type of the text, Material '
        '${material3 ? 3 : 2}', (tester) async {
      final surfaces = TestSurfaces()
        ..create([
          _root('TextField', {'placeholder': 'Type here'}),
        ]);
      addTearDown(surfaces.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: material3,
            textTheme: const TextTheme(
              bodyLarge: TextStyle(fontFamily: 'Three', letterSpacing: .5),
              titleMedium: TextStyle(fontFamily: 'Two', letterSpacing: .2),
            ),
          ),
          home: Scaffold(body: A2uiSurface(surface: surfaces.surface)),
        ),
      );
      final hint = tester.widget<Text>(find.text('Type here')).style!;
      final text = tester.widget<EditableText>(find.byType(EditableText)).style;
      expect(hint.fontFamily, material3 ? 'Three' : 'Two');
      expect(hint.fontFamily, text.fontFamily);
      expect(hint.letterSpacing, text.letterSpacing);
    });
  }

  group('Pressable', () {
    testWidgets('a click, Enter and Space send onClick', (tester) async {
      final view = await renderStandard(tester, [
        _root('Pressable', {
          'children': ['t'],
          'onClick': _event('go'),
        }),
        _text('t', 'Open'),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(view.actionNames, ['go']);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(view.actionNames, ['go', 'go']);
      await _key(tester, LogicalKeyboardKey.space);
      expect(view.actionNames, ['go', 'go', 'go']);
      await _key(tester, LogicalKeyboardKey.keyA);
      expect(view.actionNames, hasLength(3));
    });

    testWidgets('href opens the URL in a new tab, instead of onClick', (
      tester,
    ) async {
      final launcher = fakeUrlLauncher();
      final view = await renderStandard(tester, [
        _root('Pressable', {
          'children': ['t'],
          'href': 'https://example.com/docs',
          'onClick': _event('go'),
        }),
        _text('t', 'Open'),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(launcher.opened, [openedInNewTab('https://example.com/docs')]);
      expect(view.actionNames, isEmpty);
    });

    testWidgets('an unsafe href opens nothing', (tester) async {
      final launcher = fakeUrlLauncher();
      await renderStandard(tester, [
        _root('Pressable', {
          'children': ['t'],
          'href': 'javascript:alert(1)',
        }),
        _text('t', 'Open'),
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(launcher.opened, isEmpty);
    });

    testWidgets('disabled: greyed out, no focus, and a click presses nothing '
        'around it', (tester) async {
      final view = await renderStandard(tester, [
        _root('Pressable', {
          'children': ['inner'],
          'onClick': _event('outer'),
        }),
        {
          'id': 'inner',
          'component': 'Pressable',
          'disabled': true,
          'children': ['t'],
          'onClick': _event('inner'),
        },
        _text('t', 'Off'),
      ]);
      expect(_opacityOf(tester, find.text('Off')), .5);
      await tester.tap(find.text('Off'));
      await tester.pump();
      expect(view.actionNames, isEmpty);
      expect(_focusOf(tester, 'Off').canRequestFocus, isFalse);
      final inner = _node(
        'the disabled button',
        (node) =>
            node.flagsCollection.isButton &&
            node.flagsCollection.isEnabled == Tristate.isFalse,
      );
      expect(inner.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    });

    for (final (component, props) in [
      ('Button', {'label': 'Off'}),
      (
        'Select',
        {
          'placeholder': 'Off',
          'options': ['x'],
        },
      ),
    ]) {
      testWidgets('a click on a disabled $component in it does not press it', (
        tester,
      ) async {
        final view = await renderStandard(tester, [
          _root('Pressable', {
            'children': ['inner', 't'],
            'onClick': _event('outer'),
          }),
          {'id': 'inner', 'component': component, 'disabled': true, ...props},
          _text('t', 'Beside'),
        ]);
        await tester.tap(find.text('Off'));
        await tester.pumpAndSettle();
        expect(view.actionNames, isEmpty);
        final inner = _node(
          'the disabled $component',
          (node) =>
              node.flagsCollection.isButton &&
              node.flagsCollection.isEnabled == Tristate.isFalse,
        );
        expect(
          inner.getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse,
        );
        await tester.tap(find.text('Beside'));
        await tester.pump();
        expect(view.actionNames, ['outer']);
      });
    }

    testWidgets('keeps the state of what is in it when disabled flips', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          _root('Pressable', {
            'children': ['f'],
            'disabled': {'@path': '/off'},
          }),
          {'id': 'f', 'component': 'TextField', 'value': 'Draft'},
        ],
        data: {'off': false},
      );
      await tester.enterText(find.byType(TextField), 'Final');
      await view.update([agentWrite('/off', true)]);
      expect(find.text('Final'), findsOneWidget);
      expect(_opacityOf(tester, find.text('Final')), .5);
      await view.update([agentWrite('/off', false)]);
      expect(find.text('Final'), findsOneWidget);
    });

    testWidgets('hoverBackground shows under a mouse, over background', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          _root('Pressable', {
            'children': ['t'],
            'background': 'surface-secondary',
            'hoverBackground': '#112233',
            'disabled': {'@path': '/off'},
          }),
          _text('t', 'Hover'),
        ],
        data: {'off': false},
      );
      const hover = Color(0xff112233);
      final rest = standardLight.color(A2uiColorToken.surfaceSecondary);
      expect(paintedPage(tester), paints..something(paintedFill(rest)));
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Hover')));
      await tester.pump();
      expect(paintedPage(tester), paints..something(paintedFill(hover)));
      await view.update([agentWrite('/off', true)]);
      expect(paintedPage(tester), isNot(paints..something(paintedFill(hover))));
      await view.update([agentWrite('/off', false)]);
      expect(paintedPage(tester), paints..something(paintedFill(hover)));
      await mouse.moveTo(const Offset(700, 500));
      await tester.pump();
      expect(paintedPage(tester), isNot(paints..something(paintedFill(hover))));
      expect(paintedPage(tester), paints..something(paintedFill(rest)));
    });

    testWidgets('insetBorder is a hairline that takes no space, in the '
        'corners of radius', (tester) async {
      Future<Rect> box({required bool inset}) async {
        await renderStandard(tester, [
          _root('Pressable', {
            'children': ['t'],
            'insetBorder': inset,
            'radius': 'md',
          }),
          _text('t', 'Boxed'),
        ]);
        return rectOfNode(tester, _button());
      }

      final plain = await box(inset: false);
      final ink = standardLight.color(A2uiColorToken.borderDefault);
      expect(
        paintedPage(tester),
        isNot(paints..something(paintedDRRect(color: ink))),
      );
      await tester.pumpWidget(const SizedBox());
      final inset = await box(inset: true);
      expect(inset, plain);
      expect(
        paintedPage(tester),
        paints..something(
          paintedDRRect(
            outer: inset,
            inner: inset.deflate(1),
            color: ink,
            radius: standardLight.radius('md'),
          ),
        ),
      );
    });

    testWidgets('shadow draws nothing, as upstream (BUG(port))', (
      tester,
    ) async {
      final shadow = paintedShadow(
        standardLight.shadow(A2uiShadowToken.sm).first,
      );
      Future<void> render(String component) => renderStandard(tester, [
        _root(component, {
          'shadow': true,
          'children': ['t'],
        }),
        _text('t', 'Text'),
      ]);
      await render('Column');
      expect(paintedPage(tester), paints..something(shadow));
      await tester.pumpWidget(const SizedBox());
      await render('Pressable');
      expect(find.text('Text'), findsOneWidget);
      expect(paintedPage(tester), isNot(paints..something(shadow)));
    });

    testWidgets('is a column with no gap; gap and padding apply', (
      tester,
    ) async {
      Future<(Offset, Offset)> tops(Map<String, Object?> props) async {
        await tester.pumpWidget(const SizedBox());
        await renderStandard(tester, [
          _root('Pressable', {
            'children': ['a', 'b'],
            ...props,
          }),
          _text('a', 'A'),
          _text('b', 'B'),
        ]);
        return (
          tester.getTopLeft(find.text('A')),
          tester.getTopLeft(find.text('B')),
        );
      }

      final (a, b) = await tops({});
      final line = tester.getSize(find.text('A')).height;
      expect((a, b), (Offset.zero, Offset(0, line)));
      final (a2, b2) = await tops({'gap': 2, 'padding': 3});
      expect((a2, b2), (const Offset(12, 12), Offset(12, 12 + line + 8)));
    });

    testWidgets('tooltip shows on hover', (tester) async {
      await renderStandard(tester, [
        _root('Pressable', {
          'children': ['t'],
          'tooltip': 'More about it',
        }),
        _text('t', 'Hover'),
      ]);
      expect(find.text('More about it'), findsNothing);
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Hover')));
      await tester.pumpAndSettle();
      expect(find.text('More about it'), findsOneWidget);
    });

    for (final (pressed, state) in [
      (true, Tristate.isTrue),
      (false, Tristate.isFalse),
      (null, Tristate.none),
    ]) {
      testWidgets('ariaPressed $pressed: a toggle button for screen readers', (
        tester,
      ) async {
        await renderStandard(tester, [
          _root('Pressable', {
            'children': ['t'],
            'ariaPressed': ?pressed,
          }),
          _text('t', 'Mute'),
        ]);
        expect(_button().flagsCollection.isToggled, state);
        expect(_button().label, 'Mute');
      });
    }

    testWidgets('the envelope names it, and what is in it stays readable', (
      tester,
    ) async {
      await renderStandard(tester, [
        _root('Pressable', {
          'children': ['t'],
          'accessibility': {'label': 'Open the report'},
        }),
        _text('t', 'Report'),
      ]);
      expect(_button().label, 'Open the report');
      expect(find.semantics.byLabel('Report'), findsOne);
    });

    testWidgets('onVisible is sent once; no children and no props are fine', (
      tester,
    ) async {
      final view = await renderStandard(tester, [
        _column(['p', 'q']),
        {
          'id': 'p',
          'component': 'Pressable',
          'children': ['t'],
          'onVisible': _event('seen'),
        },
        _text('t', 'Seen'),
        {'id': 'q', 'component': 'Pressable'},
      ]);
      await tester.pumpAndSettle();
      expect(view.actionNames, ['seen']);
      await tester.pump(const Duration(seconds: 1));
      expect(view.actionNames, ['seen']);
      expect(view.errors, isEmpty);
    });
  });

  group('TextArea', () {
    double height(WidgetTester tester) => tester
        .getSize(
          find
              .ancestor(
                of: find.byType(TextField),
                matching: find.byType(Container),
              )
              .first,
        )
        .height;

    // `<textarea>` in Chromium 159 with upstream's inline style (16px text,
    // 1.5 line height, size xl).
    for (final (props, expected) in <(Map<String, Object?>, double)>[
      ({}, 92),
      ({'rows': 3}, 92),
      ({'rows': 0}, 68),
      ({'rows': 2.5}, 68),
      ({'rows': 1}, 44),
      ({'rows': 3, 'maxRows': 2}, 66),
      ({'rows': 3, 'maxRows': 0}, 92),
      ({'rows': 2, 'maxRows': 5}, 68),
    ]) {
      testWidgets('$props is ${expected}px tall', (tester) async {
        await renderStandard(tester, [_root('TextArea', props)]);
        expect(height(tester), expected);
      });
    }

    testWidgets('a long placeholder makes it no taller', (tester) async {
      await renderStandard(tester, [
        _root('TextArea', {'placeholder': _long * 5, 'autoResize': true}),
      ]);
      expect(height(tester), 92);
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump();
      expect(height(tester), 92);
    });

    testWidgets('text past the rows scrolls inside it', (tester) async {
      await renderStandard(tester, [
        _root('TextArea', {'value': '1\n2\n3\n4\n5\n6', 'autoResize': false}),
      ]);
      expect(height(tester), 92);
      await tester.enterText(find.byType(TextField), '1\n2\n3\n4\n5\n6\n7\n8');
      await tester.pump();
      expect(height(tester), 92);
    });

    testWidgets('autoResize grows with the text from the first edit, up to '
        'maxRows', (tester) async {
      await renderStandard(tester, [
        _root('TextArea', {
          'value': '1\n2\n3\n4\n5',
          'autoResize': true,
          'maxRows': 6,
        }),
      ]);
      expect(height(tester), 92);
      await tester.enterText(find.byType(TextField), '1\n2\n3\n4\n5!');
      await tester.pump();
      expect(height(tester), 5 * 24 + 20);
      await tester.enterText(find.byType(TextField), '1\n2\n3\n4\n5\n6\n7\n8');
      await tester.pump();
      // `calc(6 * 1.5em + 18px)`.
      expect(height(tester), 6 * 24 + 18);
      await tester.enterText(find.byType(TextField), '1');
      await tester.pump();
      expect(height(tester), 92);
    });

    testWidgets('writes each edit, Enter included, and Enter never submits', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          ..._form({'component': 'TextArea', 'value': _bound}),
        ],
        data: {'value': 'Seven'},
      );
      expect(find.text('Seven'), findsOneWidget);
      await tester.showKeyboard(find.byType(TextField));
      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pump();
      expect(view.actionNames, isEmpty);
      await tester.enterText(find.byType(TextField), 'a\nb');
      expect(view.dataAt('/value'), 'a\nb');
    });

    testWidgets('a required one holds a Form back until it is filled in', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        _form({'component': 'TextArea', 'required': true, 'value': _bound}),
        data: {'value': ''},
      );
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(view.actionNames, isEmpty);
      expect(_alertTexts(), ['Please fill out this field.']);
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump();
      expect(_alertTexts(), isEmpty);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(view.actionNames, ['submit']);
    });

    testWidgets('disabled: greyed out, not editable, and no part of a Form', (
      tester,
    ) async {
      await renderStandard(
        tester,
        _form({
          'component': 'TextArea',
          'required': true,
          'disabled': true,
          'label': 'Notes',
        }),
      );
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(_opacityOf(tester, find.byType(TextField)), .5);
      expect(checkValidity(tester), isTrue);
    });

    testWidgets('invalid draws the danger border; a check shows once left', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          _column(['a', 'b']),
          {
            'id': 'a',
            'component': 'TextArea',
            'label': 'A',
            'value': _bound,
            'checks': _requiredCheck(),
          },
          {'id': 'b', 'component': 'TextArea', 'label': 'B', 'invalid': true},
        ],
        data: {'value': ''},
      );
      Color borderOf(int index) =>
          ((tester
                              .widget<Container>(
                                find
                                    .ancestor(
                                      of: find.byType(TextField).at(index),
                                      matching: find.byType(Container),
                                    )
                                    .first,
                              )
                              .decoration!
                          as BoxDecoration)
                      .border!
                  as Border)
              .top
              .color;
      final danger = standardLight.color(A2uiColorToken.borderDanger);
      expect(borderOf(1), danger);
      expect(borderOf(0), isNot(danger));
      expect(_alertTexts(), isEmpty);
      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alertTexts(), ['Fill it in']);
      expect(borderOf(0), isNot(danger));
      expect(
        [
          for (final node
              in find.semantics
                  .byPredicate((node) => node.flagsCollection.isTextField)
                  .evaluate())
            (node.label, node.validationResult),
        ],
        [
          ('A', SemanticsValidationResult.invalid),
          ('B', SemanticsValidationResult.invalid),
        ],
      );
    });

    testWidgets('size sets the text; the placeholder names it with no label', (
      tester,
    ) async {
      await renderStandard(tester, [
        _root('TextArea', {'size': 'sm', 'placeholder': 'Say more'}),
      ]);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.style!.fontSize, 16 * controlFontEm(A2uiControlSize.sm));
      expect(find.text('Say more'), findsOneWidget);
      expect(
        _node(
          'the text area',
          (node) => node.flagsCollection.isTextField,
        ).label,
        'Say more',
      );
    });
  });

  group('Radio', () {
    testWidgets('a click chooses it, and it stays chosen; it writes nothing', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          _root('Radio', {'label': 'Express', 'value': _bound}),
        ],
        data: {'value': 'x'},
      );
      expect(_checked(), isEmpty);
      await tester.tap(find.text('Express'));
      await tester.pump();
      expect(_checked(), ['Express']);
      await tester.tap(find.text('Express'));
      await tester.pump();
      expect(_checked(), ['Express']);
      expect(view.dataAt('/value'), 'x');
    });

    testWidgets('shows its value with no label, and nothing with neither', (
      tester,
    ) async {
      final view = await renderStandard(tester, [
        _column(['a', 'b']),
        {'id': 'a', 'component': 'Radio', 'value': 'express'},
        {'id': 'b', 'component': 'Radio'},
      ]);
      expect(find.text('express'), findsOneWidget);
      expect(_radio('').flagsCollection.isChecked, CheckedState.isFalse);
      expect(view.errors, isEmpty);
    });

    testWidgets('Space chooses it; Enter submits the Form', (tester) async {
      final view = await renderStandard(
        tester,
        _form({'component': 'Radio', 'label': 'Express', 'required': true}),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_checked(), isEmpty);
      // `required`, not chosen: a radio with no name is valid in Chromium.
      expect(view.actionNames, ['submit']);
      expect(_radio('Express').flagsCollection.isRequired, Tristate.isTrue);
      await _key(tester, LogicalKeyboardKey.space);
      expect(_checked(), ['Express']);
    });

    testWidgets('disabled: not chosen, not greyed out', (tester) async {
      await renderStandard(tester, [
        _root('Radio', {'label': 'Express', 'disabled': true}),
      ]);
      await tester.tap(find.text('Express'));
      await tester.pump();
      expect(_checked(), isEmpty);
      expect(_radio('Express').flagsCollection.isEnabled, Tristate.isFalse);
      expect(_opacityOf(tester, find.text('Express')), 1);
    });

    testWidgets('the envelope names it in place of its label', (tester) async {
      await renderStandard(tester, [
        _root('Radio', {
          'label': 'Express',
          'accessibility': {
            'label': 'Express delivery',
            'description': '1 day',
          },
        }),
      ]);
      expect(_radio('Express delivery').hint, '1 day');
      expect(find.semantics.byLabel('Express'), findsNothing);
    });
  });

  group('HtmlRange', () {
    // What `<input type="range">` holds in Chromium 159.
    for (final (min, max, step, given, held) in <(num, num, num, num, num)>[
      (0, 10, 10 / 3, 10, 6.66666666666667),
      (0, 10, 10 / 3, 5, 3.33333333333333),
      (5, 40, 5, 12, 10),
      (5, 40, 5, 12.5, 15),
      (0, 1, .1, .3, .3),
      (0, 1, .1, .7, .7),
      (0, 1, 1 / 7, 1, 1),
      (0, 100, 7, 100, 98),
      (0, 100, 0, 3.4, 3),
      (10, 0, 1, 5, 10),
      (0, 10, 100, 7, 0),
      (-10, 10, 4, -4, -2),
      (-10, 10, 4, 10, 10),
    ]) {
      test('$min..$max by $step holds $held for $given', () {
        final range = HtmlRange(
          min: min.toDouble(),
          max: max.toDouble(),
          step: step.toDouble(),
        );
        expect(range.hold(given.toDouble()), held);
      });
    }

    test('fractionOf is 0 to 1, and 0 in an empty range', () {
      const range = HtmlRange(min: 10, max: 30, step: 1);
      expect(range.fractionOf(15), .25);
      expect(range.fractionOf(5), 0);
      expect(range.fractionOf(99), 1);
      expect(const HtmlRange(min: 5, max: 5, step: 1).fractionOf(5), 0);
    });
  });

  group('Slider', () {
    Future<ParitySurface> render(
      WidgetTester tester,
      Map<String, Object?> props, {
      Object? value = 50,
    }) => renderStandard(
      tester,
      [
        _root('Slider', {'label': 'Volume', 'value': _bound, ...props}),
      ],
      data: {'value': value},
    );

    testWidgets('the keys move it as in Chrome', (tester) async {
      final view = await render(tester, {'max': 200});
      await _focusSlider(tester);
      for (final (key, value) in [
        (LogicalKeyboardKey.arrowRight, 51),
        (LogicalKeyboardKey.arrowUp, 52),
        (LogicalKeyboardKey.arrowLeft, 51),
        (LogicalKeyboardKey.arrowDown, 50),
        // A tenth of the range.
        (LogicalKeyboardKey.pageUp, 70),
        (LogicalKeyboardKey.pageDown, 50),
        (LogicalKeyboardKey.home, 0),
        (LogicalKeyboardKey.arrowLeft, 0),
        (LogicalKeyboardKey.end, 200),
        (LogicalKeyboardKey.arrowRight, 200),
      ]) {
        await _key(tester, key);
        expect(view.dataAt('/value'), value, reason: key.keyLabel);
      }
    });

    testWidgets('a page is a step when a step is more than a tenth', (
      tester,
    ) async {
      final view = await render(tester, {'step': 25});
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.pageUp);
      expect(view.dataAt('/value'), 75);
    });

    testWidgets('right to left: the start is at the right, and so are the '
        'left and right keys', (tester) async {
      final surfaces = TestSurfaces()
        ..create(
          [
            _root('Slider', {'label': 'Volume', 'value': _bound}),
          ],
          data: {'value': 50},
        );
      addTearDown(surfaces.dispose);
      await tester.pumpWidget(
        surfaceApp(
          surfaces.surface,
          view: Directionality(
            textDirection: TextDirection.rtl,
            child: A2uiSurface(surface: surfaces.surface),
          ),
        ),
      );
      await tester.pump();
      Object? value() => surfaces.surface.dataModel.get('/value');
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(value(), 51);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(value(), 50);
      await tester.tapAt(
        thumbCentre(tester, singleNode(rangeInput('Volume')), 80),
      );
      await tester.pump();
      expect(value(), 20);
    });

    testWidgets('writes whole numbers as JSON does', (tester) async {
      final view = await render(tester, {'step': .5});
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(view.dataAt('/value'), 50.5);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(view.dataAt('/value'), isA<int>());
      expect(view.dataAt('/value'), 51);
    });

    testWidgets('a mouse press moves the thumb at once, and drags it', (
      tester,
    ) async {
      final view = await render(tester, {});
      final node = singleNode(rangeInput('Volume'));
      final gesture = await tester.startGesture(
        thumbCentre(tester, node, 20),
        kind: PointerDeviceKind.mouse,
      );
      expect(view.dataAt('/value'), 20);
      await gesture.moveTo(thumbCentre(tester, node, 35));
      await gesture.moveTo(thumbCentre(tester, node, 40));
      expect(view.dataAt('/value'), 40);
      await gesture.moveTo(const Offset(5000, 0));
      expect(view.dataAt('/value'), 100);
      await gesture.up();
    });

    testWidgets('a mouse press on the thumb leaves it where it is', (
      tester,
    ) async {
      final view = await render(tester, {});
      final node = singleNode(rangeInput('Volume'));
      final gesture = await tester.startGesture(
        thumbCentre(tester, node, 50) + const Offset(9, 0),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.up();
      await tester.pump();
      expect(view.dataAt('/value'), 50);
      final beside = await tester.startGesture(
        thumbCentre(tester, node, 50) + const Offset(11, 0),
        kind: PointerDeviceKind.mouse,
      );
      expect(view.dataAt('/value'), isNot(50));
      await beside.up();
    });

    testWidgets('a finger moves it on a tap or a sideways drag, and not while '
        'it scrolls the page', (tester) async {
      final view = await render(tester, {});
      final node = singleNode(rangeInput('Volume'));
      final scroll = await tester.startGesture(thumbCentre(tester, node, 10));
      await scroll.moveBy(const Offset(0, 40));
      await scroll.moveBy(const Offset(0, 40));
      await scroll.up();
      await tester.pump();
      expect(view.dataAt('/value'), 50);
      final drag = await tester.startGesture(thumbCentre(tester, node, 50));
      await drag.moveTo(thumbCentre(tester, node, 65));
      await drag.moveTo(thumbCentre(tester, node, 75));
      await drag.up();
      await tester.pump();
      expect(view.dataAt('/value'), 75);
      await tester.tapAt(thumbCentre(tester, node, 10));
      await tester.pump();
      expect(view.dataAt('/value'), 10);
    });

    testWidgets('discrete snaps to a mark within 5px', (tester) async {
      // 360px: the thumb moves over 336, so 1 is 3.36px.
      const marks = {
        'marks': [
          {'value': 0},
          {'value': 50},
          {'value': 50.5},
          {'value': 500},
        ],
      };
      final view = await render(tester, {
        ...marks,
        'sliderStyle': 'discrete',
      }, value: 0);
      final node = singleNode(rangeInput('Volume'));
      final mark = thumbCentre(tester, node, 50);
      Future<Object?> press(double dx) async {
        await tester.tapAt(thumbCentre(tester, node, 90));
        await tester.tapAt(mark + Offset(dx, 0));
        await tester.pump();
        return view.dataAt('/value');
      }

      expect(await press(5), 50);
      expect(await press(-5), 50);
      expect(await press(5.5), 52);
      expect(await press(-5.5), 48);
    });

    testWidgets('continuous does not snap to its marks', (tester) async {
      final view = await render(tester, {
        'marks': [
          {'value': 50},
        ],
      }, value: 0);
      final node = singleNode(rangeInput('Volume'));
      await tester.tapAt(thumbCentre(tester, node, 50) + const Offset(5, 0));
      await tester.pump();
      expect(view.dataAt('/value'), 51);
    });

    testWidgets('steps divides the range, and steps: 3 stops short of its end '
        'as in a browser (BUG(port))', (tester) async {
      final view = await render(tester, {'max': 10, 'steps': 4}, value: 0);
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(view.dataAt('/value'), 2.5);
      await tester.pumpWidget(const SizedBox());
      final thirds = await render(tester, {'max': 10, 'steps': 3}, value: 0);
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.end);
      expect(thirds.dataAt('/value'), 6.66666666666667);
    });

    testWidgets('the value shows as given, the thumb where a range input '
        'holds it', (tester) async {
      await render(tester, {'unit': '%', 'step': 10}, value: 150);
      expect(find.text('150 %'), findsOneWidget);
      final node = singleNode(rangeInput('Volume'));
      // `aria-valuetext`.
      expect(node.value, '150 %');
      final thumb = thumbCentre(tester, node, 100);
      final ink = standardLight.color(A2uiColorToken.borderDefault);
      expect(
        paintedPage(tester),
        paints..something(
          paintedDRRect(
            outer: Rect.fromCenter(center: thumb, width: 20, height: 20),
            color: ink,
          ),
        ),
      );
    });

    testWidgets('no value is the minimum, which nothing writes', (
      tester,
    ) async {
      final view = await render(tester, {'min': 5}, value: null);
      expect(find.text('5'), findsOneWidget);
      expect(view.dataAt('/value'), isNull);
    });

    testWidgets('the value text needs a label or a unit; the gap above the '
        'track stays', (tester) async {
      double height() => tester.getSize(find.byType(A2uiSurface)).height;
      await renderStandard(tester, [
        _root('Slider', {'value': 3, 'name': 'volume'}),
      ]);
      expect(find.text('3'), findsNothing);
      expect(height(), 8 + 24);
      // `aria-label={props.name}` with no label.
      expect(singleNode(rangeInput('volume')).value, '3');
      await tester.pumpWidget(const SizedBox());
      await renderStandard(tester, [
        _root('Slider', {'value': 3, 'unit': 'kg'}),
      ]);
      expect(find.text('3 kg'), findsOneWidget);
    });

    testWidgets('marks stand evenly, whatever their values', (tester) async {
      await render(tester, {
        'marks': [
          {'value': 0, 'label': 'Low'},
          {'value': 10},
          {'value': 100, 'label': 'Top'},
        ],
      });
      final low = tester.getRect(find.text('Low'));
      final ten = tester.getRect(find.text('10'));
      final top = tester.getRect(find.text('Top'));
      expect(low.left, 0);
      expect(top.right, 360);
      expect(ten.left - low.right, closeTo(top.left - ten.right, .01));
    });

    testWidgets('disabled: greyed out, and nothing moves it', (tester) async {
      final view = await render(tester, {'disabled': true});
      final node = singleNode(rangeInput('Volume'));
      await tester.tapAt(thumbCentre(tester, node, 10));
      await tester.tapAt(
        thumbCentre(tester, node, 10),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(view.dataAt('/value'), 50);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isFalse,
      );
      expect(
        tester
            .widgetList<Opacity>(find.byType(Opacity))
            .map((opacity) => opacity.opacity),
        contains(.5),
      );
    });

    testWidgets('a screen reader raises and lowers it a step', (tester) async {
      final view = await render(tester, {'step': 10, 'unit': 'dB'});
      final slider = rangeInput('Volume');
      expect(singleNode(slider).increasedValue, '60 dB');
      tester.semantics.increase(slider);
      await tester.pump();
      expect(view.dataAt('/value'), 60);
      tester.semantics.decrease(slider);
      tester.semantics.decrease(slider);
      await tester.pump();
      expect(view.dataAt('/value'), 40);
    });

    testWidgets('an agent write moves it until the user has; a literal value '
        'keeps the move', (tester) async {
      final view = await render(tester, {});
      await view.update([agentWrite('/value', 30)]);
      expect(find.text('30'), findsOneWidget);
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await view.update([agentWrite('/value', 90)]);
      expect(find.text('31'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await renderStandard(tester, [
        _root('Slider', {'label': 'Volume', 'value': 5}),
      ]);
      await _focusSlider(tester);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('6'), findsOneWidget);
    });

    testWidgets('a check shows at once with a value, else once it was left', (
      tester,
    ) async {
      final checks = {
        'checks': [
          {'condition': false, 'message': 'Too loud'},
        ],
      };
      await render(tester, checks);
      expect(_alertTexts(), ['Too loud']);
      await tester.pumpWidget(const SizedBox());
      await render(tester, checks, value: null);
      expect(_alertTexts(), isEmpty);
      await _focusSlider(tester);
      await tester.pump();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alertTexts(), ['Too loud']);
    });
  });

  group('SegmentedControl', () {
    Future<ParitySurface> render(
      WidgetTester tester,
      Map<String, Object?> props, {
      Object? value = 'b',
    }) => renderStandard(
      tester,
      [
        _root('SegmentedControl', {
          'label': 'Range',
          'value': _bound,
          'options': ['a', 'b', 'c'],
          ...props,
        }),
      ],
      data: {'value': value},
    );

    Rect trackRect(WidgetTester tester) => rectOfNode(
      tester,
      _node('the group', (node) => node.role == SemanticsRole.radioGroup),
    );

    testWidgets('the chosen segment is raised on the surface colour; the '
        'default size is lg, a pill', (tester) async {
      await render(tester, {});
      expect(_checked(), ['b']);
      expect(rectOfNode(tester, _radio('b')).height, 32);
      expect(
        trackRect(tester),
        const Rect.fromLTWH(0, 0, 360, 36).shift(trackRect(tester).topLeft),
      );
      final chosen = _boxAround(tester, 'b');
      expect(chosen.color, standardLight.color(A2uiColorToken.surface));
      expect(chosen.boxShadow, standardLight.shadow(A2uiShadowToken.xs));
      expect(chosen.borderRadius, BorderRadius.circular(9999));
      final other = _boxAround(tester, 'a');
      expect((other.color, other.boxShadow), (null, null));
      Color? ink(String text) =>
          tester.widget<Text>(find.text(text)).style!.color;
      expect(ink('b'), standardLight.color(A2uiColorToken.textDefault));
      expect(ink('a'), standardLight.color(A2uiColorToken.textSecondary));
    });

    testWidgets('solid fills it with the accent; pill: false has the theme '
        'radii; sm is smaller', (tester) async {
      await render(tester, {'variant': 'solid', 'pill': false, 'size': 'sm'});
      final chosen = _boxAround(tester, 'b');
      expect(chosen.color, standardLight.color(A2uiColorToken.accent));
      expect(chosen.boxShadow, isNull);
      expect(
        chosen.borderRadius,
        BorderRadius.circular(standardLight.radius('sm')!),
      );
      expect(
        tester.widget<Text>(find.text('b')).style!.color,
        standardLight.color(A2uiColorToken.onAccent),
      );
      expect(
        rectOfNode(tester, _radio('b')).height,
        controlHeight(A2uiControlSize.sm) - 4,
      );
    });

    testWidgets('outline draws a border around the track, others none', (
      tester,
    ) async {
      final ink = standardLight.color(A2uiColorToken.borderDefault);
      final border = paintedDRRect(color: ink);
      await render(tester, {'variant': 'soft'});
      expect(paintedPage(tester), isNot(paints..something(border)));
      await tester.pumpWidget(const SizedBox());
      await render(tester, {'variant': 'outline'});
      expect(paintedPage(tester), paints..something(border));
      expect(trackRect(tester).height, 38);
    });

    testWidgets('block shares the width out equally', (tester) async {
      const options = {
        'options': ['a', 'a longer one'],
      };
      double width(String name) => rectOfNode(tester, _radio(name)).width;
      await render(tester, options);
      expect(width('a'), lessThan(width('a longer one')));
      await tester.pumpWidget(const SizedBox());
      await render(tester, {...options, 'block': true});
      // 360 less the 2px padding at both ends and the 2px gap.
      expect(width('a'), 177);
      expect(width('a longer one'), 177);
    });

    testWidgets('Home, End and the arrow keys choose, and wrap', (
      tester,
    ) async {
      final view = await render(tester, {});
      _focusOf(tester, 'b').requestFocus();
      await tester.pump();
      for (final (key, value) in [
        (LogicalKeyboardKey.home, 'a'),
        (LogicalKeyboardKey.arrowLeft, 'c'),
        (LogicalKeyboardKey.arrowDown, 'a'),
        (LogicalKeyboardKey.end, 'c'),
        (LogicalKeyboardKey.arrowUp, 'b'),
      ]) {
        await _key(tester, key);
        expect(view.dataAt('/value'), value, reason: key.keyLabel);
        expect(_focusOf(tester, value).hasPrimaryFocus, isTrue);
        expect(_checked(), [value]);
      }
    });

    testWidgets('pressing the chosen segment writes too, so the agent no '
        'longer changes it', (tester) async {
      final view = await render(tester, {});
      await view.update([agentWrite('/value', 'a')]);
      expect(_checked(), ['a']);
      await tester.tap(find.text('a'));
      await view.update([agentWrite('/value', 'c')]);
      expect(_checked(), ['a']);
      expect(view.dataAt('/value'), 'a');
    });

    testWidgets('with no choice the first segment is the tab stop', (
      tester,
    ) async {
      await render(tester, {}, value: 'gone');
      expect(_checked(), isEmpty);
      expect(
        [
          for (final name in ['a', 'b', 'c'])
            _focusOf(tester, name).skipTraversal,
        ],
        [false, true, true],
      );
    });

    testWidgets('a literal value keeps a choice; no options draw no segment', (
      tester,
    ) async {
      await renderStandard(tester, [
        _root('SegmentedControl', {
          'value': 'a',
          'options': ['a', 'b'],
        }),
      ]);
      await tester.tap(find.text('b'));
      await tester.pump();
      expect(_checked(), ['b']);
      await tester.pumpWidget(const SizedBox());
      final view = await renderStandard(tester, [
        _root('SegmentedControl', {'options': <Object?>[]}),
      ]);
      expect(tester.takeException(), isNull);
      expect(view.errors, isEmpty);
    });

    testWidgets('disabled: greyed out, and nothing chooses', (tester) async {
      final view = await render(tester, {'disabled': true});
      await tester.tap(find.text('a'));
      await tester.pump();
      expect(view.dataAt('/value'), 'b');
      expect(_opacityOf(tester, find.text('a')), .5);
      expect(_radio('a').flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('a check shows under it, once left with no value', (
      tester,
    ) async {
      await render(tester, {'checks': _requiredCheck()}, value: '');
      expect(_alertTexts(), isEmpty);
      _focusOf(tester, 'a').requestFocus();
      await tester.pump();
      _focusOf(tester, 'a').unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alertTexts(), ['Fill it in']);
      await tester.tap(find.text('a'));
      await tester.pump();
      expect(_alertTexts(), isEmpty);
    });
  });

  group('ChoicePicker', () {
    Future<ParitySurface> render(
      WidgetTester tester,
      Map<String, Object?> props, {
      Object? value = const <Object?>[],
    }) => renderStandard(
      tester,
      [
        _root('ChoicePicker', {
          'label': 'Colours',
          'value': _bound,
          'options': ['Red', 'Green', 'Blue'],
          ...props,
        }),
      ],
      data: {'value': value},
    );

    testWidgets('one choice, always as a list; choosing it again clears it', (
      tester,
    ) async {
      final view = await render(tester, {});
      await tester.tap(find.text('Green'));
      await tester.pump();
      expect(view.dataAt('/value'), ['Green']);
      expect(_checked(), ['Green']);
      await tester.tap(find.text('Red'));
      await tester.pump();
      expect(view.dataAt('/value'), ['Red']);
      await tester.tap(find.text('Red'));
      await tester.pump();
      expect(view.dataAt('/value'), <Object?>[]);
      expect(_checked(), isEmpty);
    });

    testWidgets('several choices in the order they were made, keeping values '
        'that are no option', (tester) async {
      final view = await render(
        tester,
        {'variant': 'multipleSelection'},
        value: ['gone'],
      );
      await tester.tap(find.text('Blue'));
      await tester.pump();
      await tester.tap(find.text('Red'));
      await tester.pump();
      expect(view.dataAt('/value'), ['gone', 'Blue', 'Red']);
      expect(_checked(), ['Red', 'Blue']);
      await tester.tap(find.text('Blue'));
      await tester.pump();
      expect(view.dataAt('/value'), ['gone', 'Red']);
      expect(
        find.semantics.byPredicate(
          (node) => node.flagsCollection.isInMutuallyExclusiveGroup,
        ),
        findsNothing,
      );
    });

    for (final multiple in [false, true]) {
      testWidgets('chips are toggle buttons, '
          '${multiple ? 'several' : 'one'} at a time', (tester) async {
        final view = await render(tester, {
          'displayStyle': 'chips',
          if (multiple) 'variant': 'multipleSelection',
        });
        await tester.tap(find.text('Red'));
        await tester.pump();
        await tester.tap(find.text('Blue'));
        await tester.pump();
        expect(view.dataAt('/value'), [if (multiple) 'Red', 'Blue']);
        expect(_pressed(), [if (multiple) 'Red', 'Blue']);
        final chosen = _boxAround(tester, 'Blue');
        final other = _boxAround(tester, 'Green');
        expect(
          chosen.color,
          standardLight.color(A2uiColorToken.surfaceSecondary),
        );
        expect(
          (chosen.border! as Border).top.color,
          standardLight.color(A2uiColorToken.accent),
        );
        expect(other.color, isNull);
        expect(
          (other.border! as Border).top.color,
          standardLight.color(A2uiColorToken.borderDefault),
        );
      });
    }

    testWidgets('filterable keeps the options whose label contains the text, '
        'in any case; Escape clears it', (tester) async {
      final view = await render(
        tester,
        {'filterable': true, 'variant': 'multipleSelection'},
        value: ['Red'],
      );
      final field = find.byType(TextField);
      expect(find.text('Filter…'), findsOneWidget);
      expect(find.semantics.byLabel('Filter options'), findsOne);
      await tester.enterText(field, 'RE');
      await tester.pump();
      expect(find.text('Red'), findsOneWidget);
      expect(find.text('Green'), findsOneWidget);
      expect(find.text('Blue'), findsNothing);
      await tester.enterText(field, 'blu');
      await tester.pump();
      await tester.tap(find.text('Blue'));
      await tester.pump();
      // The one filtered away stays chosen.
      expect(view.dataAt('/value'), ['Red', 'Blue']);
      await tester.tap(field);
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.escape);
      expect(tester.widget<TextField>(field).controller!.text, '');
      expect(find.text('Red'), findsOneWidget);
      expect(view.dataAt('/value'), ['Red', 'Blue']);
    });

    testWidgets('keeps the filter when disabled flips', (tester) async {
      final view = await renderStandard(
        tester,
        [
          _root('ChoicePicker', {
            'filterable': true,
            'disabled': {'@path': '/off'},
            'options': ['Red', 'Blue'],
          }),
        ],
        data: {'off': false},
      );
      await tester.enterText(find.byType(TextField), 'blu');
      await view.update([agentWrite('/off', true)]);
      expect(find.text('Red'), findsNothing);
      expect(_opacityOf(tester, find.text('Blue')), .5);
      await tester.tap(find.text('Blue'));
      await tester.pump();
      expect(_checked(), isEmpty);
      await view.update([agentWrite('/off', false)]);
      expect(find.text('Red'), findsNothing);
      await tester.tap(find.text('Blue'));
      await tester.pump();
      expect(_checked(), ['Blue']);
    });

    testWidgets('radios are one tab stop, and the arrow keys choose', (
      tester,
    ) async {
      final view = await render(tester, {}, value: ['Blue']);
      expect(
        [
          for (final name in ['Red', 'Green', 'Blue'])
            _focusOf(tester, name).skipTraversal,
        ],
        [true, true, false],
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusOf(tester, 'Blue').hasPrimaryFocus, isTrue);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(view.dataAt('/value'), ['Red']);
      expect(_focusOf(tester, 'Red').hasPrimaryFocus, isTrue);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(view.dataAt('/value'), ['Blue']);
    });

    testWidgets(
      'check boxes and chips are each a tab stop, and Space chooses',
      (tester) async {
        final view = await render(tester, {'variant': 'multipleSelection'});
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.space);
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.space);
        expect(view.dataAt('/value'), ['Red', 'Green']);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        expect(view.dataAt('/value'), ['Red', 'Green']);
      },
    );

    testWidgets('shows descriptions, and the group is named and required', (
      tester,
    ) async {
      await render(tester, {
        'required': true,
        'options': [
          {'value': 'r', 'label': 'Red', 'description': 'Warm'},
        ],
      });
      expect(find.text('Warm'), findsOneWidget);
      expect(_radio('Red').hint, 'Warm');
      final group = _node(
        'the group',
        (node) => node.role == SemanticsRole.radioGroup,
      );
      expect(group.label, 'Colours');
      expect(group.flagsCollection.isRequired, Tristate.isTrue);
    });

    testWidgets('a required one holds a Form back with a message, which a '
        'choice clears', (tester) async {
      final view = await renderStandard(
        tester,
        _form({
          'component': 'ChoicePicker',
          'required': true,
          'options': ['Red', 'Blue'],
          'value': _bound,
        }),
        data: {'value': <Object?>[]},
      );
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(view.actionNames, isEmpty);
      expect(_alertTexts(), ['Please fill out this field.']);
      await tester.tap(find.text('Blue'));
      await tester.pump();
      expect(_alertTexts(), isEmpty);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(view.actionNames, ['submit']);
    });

    testWidgets('a Form forgets a picker that is no longer required, or gone', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        _form({
          'component': 'ChoicePicker',
          'required': {'@path': '/need'},
          'options': ['Red'],
        }),
        data: {'need': true},
      );
      expect(checkValidity(tester), isFalse);
      await view.update([agentWrite('/need', false)]);
      expect(checkValidity(tester), isTrue);
      await view.update([agentWrite('/need', true)]);
      expect(checkValidity(tester), isFalse);
      await view.update([
        agentComponents([
          {
            'id': 'root',
            'component': 'Form',
            'children': ['send'],
          },
        ]),
      ]);
      expect(formController(tester).fields, isEmpty);
    });

    testWidgets('no value is no choice, and no options draw none', (
      tester,
    ) async {
      final view = await renderStandard(tester, [
        _column(['a', 'b']),
        {
          'id': 'a',
          'component': 'ChoicePicker',
          'options': ['Red'],
        },
        {'id': 'b', 'component': 'ChoicePicker', 'options': <Object?>[]},
      ]);
      expect(_checked(), isEmpty);
      await tester.tap(find.text('Red'));
      await tester.pump();
      expect(_checked(), ['Red']);
      expect(view.errors, isEmpty);
    });

    testWidgets('a check shows once it was left', (tester) async {
      await render(tester, {'checks': _requiredCheck()});
      expect(_alertTexts(), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alertTexts(), ['Fill it in']);
    });
  });
}

/// Gives the one slider on screen the focus.
Future<void> _focusSlider(WidgetTester tester) async {
  FocusNode? node;
  void visit(Element element) {
    if (element.widget case Focus(
      focusNode: final found?,
    ) when found.debugLabel == 'a2ui Slider') {
      node = found;
    }
    element.visitChildElements(visit);
  }

  tester.element(find.byType(Scaffold)).visitChildElements(visit);
  node!.requestFocus();
  await tester.pump();
}
