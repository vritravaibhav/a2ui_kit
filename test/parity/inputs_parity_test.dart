// Parity tests of CopilotKit's standard inputs, ported from
// packages/react-core/src/v2/generative-ui/standard/__tests__/
// inputs-parity.test.tsx (MIT, (c) Atai Barkai), itself ported from the
// a2ui-renderer standard catalog. Each test names its upstream file and
// line.
//
// ignore: lines_longer_than_80_chars (port_status.dart reads this line whole)
// Parity for: Badge, Button, CheckBox, DateTimeInput, Form, ListItem, Pressable, PulseIndicator, RadioGroup, SegmentedControl, Select, Slider, Text, TextArea, TextField, Column, Popover, PopoverTrigger, PopoverContent
//
// Upstream's queries map as in inputs_test.dart: `getByText(text)` is a
// text on screen that reads `text` (not what a text field holds),
// `findByPlaceholderText` the text field with that placeholder, a select
// the Select's Material menu (RULEBOOK section 2) with its items as
// `select.options`, and a radio the semantics node of that name in a
// mutually exclusive group.
//
// Not ported (bound to internals):
// - :64 `container.querySelector("select")`, `("textarea")`, `("form")` and
//   `('input[type="date"]')`: DOM tags. The behaviour, that each renders, is
//   tested as a node with the form role and, inside it, the Select's own
//   button node valued by its chosen option, a text field, and the button
//   that shows an empty date (a documented difference).
// - :35 `input[type="range"]`: a DOM query. Tested as the slider node.
// - :109 `input[type="radio"][value="enterprise"]`: a DOM query. Tested as
//   the radio named "enterprise" (a string option's label is its value).
// - :158 `select.style.width` ("100%") and `select.style.paddingLeft` (not
//   empty): inline styles. The behaviours, that the Select fills its field
//   and leaves room for its icon, are tested as the Select's width against
//   its field's and as its text starting after the icon.
//
// Translated (upstream reads inline style strings; the test reads what is
// drawn, so it counts as ported):
// - :241 "renders primary buttons and solid badges with token colours, not
//   literals": inline `color` strings (`var(--a2ui-color-on-accent,
//   #fff)`), read as a primary Button's and a solid Badge's text drawn in
//   the theme's on-accent token, in both looks.
// - :221 "Pressable tooltip, ariaPressed and insetBorder apply": the
//   `title` attribute is a Tooltip's message, `aria-pressed` the toggled
//   state of the button's node, and the inline `inset 0 0 0 1px` shadow the
//   hairline painted inside the box.
// - :304 "PulseIndicator takes endScale and startOpacity": the ring's custom
//   properties `--a2ui-pulse-scale` and `--a2ui-pulse-opacity`, read as the
//   scale and the opacity its animation draws with.
// - :259 "Popover sideOffset moves the content and a block trigger fills
//   the width": the trigger's inline `width: 100%` and the dialog's
//   `margin-top: 12px`, read as the width of the trigger's node in a Column
//   and the gap between it and the dialog's.

import 'dart:ui' show CheckedState, Tristate;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/input_controls.dart';
import '../helpers/parity.dart';

/// The field that [label] heads: CopilotKit's `Field`.
Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(FieldFrame));

/// The Select labelled [label]: upstream's `findByLabelText(label)` of a
/// `<select>`, which is a Material menu here.
Finder _select(String label) =>
    find.descendant(of: _field(label), matching: find.byType(MenuAnchor));

/// The texts of the options in the open Select menu, in order: the text of
/// upstream's `select.options`.
List<String?> _menuOptions(WidgetTester tester) {
  final items = find.descendant(
    of: find.byType(MenuItemButton),
    matching: find.byType(Text),
  );
  return [for (final text in tester.widgetList<Text>(items)) text.data];
}

/// Chooses the option [label] in the open Select menu: upstream's
/// `fireEvent.change(select, { target: { value } })`.
Future<void> _pick(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(MenuItemButton),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

/// The semantics nodes that pass [test], described as [what].
SemanticsFinder _nodes(String what, SemanticsNodePredicate test) =>
    find.semantics.byPredicate(test, describeMatch: (_) => what);

/// The radios named [name]: upstream's radio inputs of that value.
SemanticsFinder _radios(String name) => _nodes(
  'radios named "$name"',
  (node) =>
      node.flagsCollection.isInMutuallyExclusiveGroup && node.label == name,
);

/// The checked state of the one node [finder] finds: the input's `checked`.
CheckedState _checkedState(SemanticsFinder finder) {
  expect(finder, findsOne);
  return finder.evaluate().single.flagsCollection.isChecked;
}

/// The text field whose placeholder is [placeholder]: upstream's
/// `findByPlaceholderText(placeholder)`.
Finder _withPlaceholder(String placeholder) =>
    find.ancestor(of: find.text(placeholder), matching: find.byType(TextField));

/// The texts on screen that read [text], without what a text field holds:
/// upstream's `findByText(text)`, which skips an input's value.
Finder _shownText(String text) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText() == text,
);

/// inputs-parity.test.tsx:64's surface: a Form holding a Select, a
/// RadioGroup, a SegmentedControl, a TextArea and a DateTimeInput.
const List<Map<String, Object?>> _formOfInputs = [
  {
    'id': 'root',
    'component': 'Form',
    'children': ['s', 'r', 'g', 'a', 'd'],
    'onSubmit': {
      'event': {'name': 'submit'},
    },
  },
  {
    'id': 's',
    'component': 'Select',
    'value': {'@path': '/plan'},
    'options': [
      {'value': 'team', 'label': 'Team'},
      'enterprise',
    ],
  },
  {
    'id': 'r',
    'component': 'RadioGroup',
    'value': {'@path': '/plan'},
    'options': ['team', 'enterprise'],
    'label': 'Plan',
  },
  {
    'id': 'g',
    'component': 'SegmentedControl',
    'value': {'@path': '/plan'},
    'options': ['team', 'enterprise'],
  },
  {
    'id': 'a',
    'component': 'TextArea',
    'value': {'@path': '/notes'},
    'rows': 2,
  },
  {
    'id': 'd',
    'component': 'DateTimeInput',
    'value': {'@path': '/when'},
  },
];

void main() {
  group('standard catalog: inputs (parity)', () {
    // inputs-parity.test.tsx:15
    testWidgets('TextField writes to the data model and Text reflects it', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['f', 't'],
          },
          {
            'id': 'f',
            'component': 'TextField',
            'value': {'@path': '/name'},
            'placeholder': 'Your name',
          },
          {
            'id': 't',
            'component': 'Text',
            'text': {'@path': '/name'},
          },
        ],
        data: {'name': ''},
      );
      await tester.enterText(_withPlaceholder('Your name'), 'Ada');
      await tester.pump();
      expect(_shownText('Ada'), findsOneWidget);
    });

    // inputs-parity.test.tsx:35
    testWidgets('Slider and CheckBox bind and render their labels', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['s', 'c', 't'],
          },
          {
            'id': 's',
            'component': 'Slider',
            'value': {'@path': '/seats'},
            'min': 1,
            'max': 50,
            'step': 1,
          },
          {
            'id': 'c',
            'component': 'CheckBox',
            'value': {'@path': '/annual'},
            'label': 'Annual',
          },
          {
            'id': 't',
            'component': 'Text',
            'text': {'@path': '/seats'},
          },
        ],
        data: {'seats': 8, 'annual': false},
      );
      expect(find.text('Annual'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      final range = singleNode(rangeInput());
      await tester.tapAt(thumbCentre(tester, range, 12, min: 1, max: 50));
      await tester.pump();
      expect(find.text('12'), findsOneWidget);
    });

    // inputs-parity.test.tsx:64
    testWidgets(
      'Select, RadioGroup, SegmentedControl, TextArea, DateTimeInput, Form '
      'render',
      (tester) async {
        await renderStandard(
          tester,
          _formOfInputs,
          data: {'plan': 'team', 'notes': '', 'when': ''},
        );
        expect(find.text('Plan'), findsOneWidget);
        // `querySelector("form")`: the Form, a node with the form role.
        final form = _nodes('forms', (node) => node.role == SemanticsRole.form);
        expect(form, findsOne);
        // `querySelector("select")`, a node of its own inside the form: the
        // test below.
        FinderBase<SemanticsNode> inForm(SemanticsFinder matching) =>
            find.semantics.descendant(of: form, matching: matching);
        // `querySelector("textarea")`: a text field of several lines.
        expect(
          inForm(
            _nodes(
              'text areas',
              (node) =>
                  node.flagsCollection.isTextField &&
                  node.flagsCollection.isMultiline,
            ),
          ),
          findsOne,
        );
        // `querySelector('input[type="date"]')`: the empty date's text, in
        // a button.
        expect(find.text('mm/dd/yyyy'), findsOneWidget);
        // The SegmentedControl: a second radio group.
        final groups = _nodes(
          'radio groups',
          (node) => node.role == SemanticsRole.radioGroup,
        );
        expect(inForm(groups), findsNWidgets(2));
        for (final name in ['team', 'enterprise']) {
          expect(inForm(_radios(name)), findsNWidgets(2));
        }
      },
    );

    // inputs-parity.test.tsx:64, :103-105: the `select` inside the `form`.
    testWidgets(
      'Select, RadioGroup, SegmentedControl, TextArea, DateTimeInput, Form '
      'render: the Select is a node of its own inside the form',
      (tester) async {
        await renderStandard(
          tester,
          _formOfInputs,
          data: {'plan': 'team', 'notes': '', 'when': ''},
        );
        // The Select's button, valued by its chosen option, under the form
        // node and not the form node itself.
        final form = _nodes('forms', (node) => node.role == SemanticsRole.form);
        expect(form, findsOne);
        expect(
          find.semantics.descendant(
            of: form,
            matching: _nodes(
              'the select',
              (node) => node.flagsCollection.isButton && node.value == 'Team',
            ),
          ),
          findsOne,
        );
      },
    );

    // inputs-parity.test.tsx:109
    testWidgets('Select change propagates to RadioGroup and SegmentedControl', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['s', 'r', 'g'],
          },
          {
            'id': 's',
            'component': 'Select',
            'value': {'@path': '/plan'},
            'options': ['team', 'enterprise'],
          },
          {
            'id': 'r',
            'component': 'RadioGroup',
            'value': {'@path': '/plan'},
            'options': ['team', 'enterprise'],
          },
          {
            'id': 'g',
            'component': 'SegmentedControl',
            'value': {'@path': '/plan'},
            'options': [
              {'value': 'team', 'label': 'Team seg'},
              {'value': 'enterprise', 'label': 'Ent seg'},
            ],
          },
        ],
        data: {'plan': 'team'},
      );
      expect(find.text('Ent seg'), findsOneWidget);
      await tester.tap(find.byType(MenuAnchor));
      await tester.pumpAndSettle();
      await _pick(tester, 'enterprise');
      expect(_checkedState(_radios('enterprise')), CheckedState.isTrue);
      expect(_checkedState(_radios('Ent seg')), CheckedState.isTrue);
      await tester.tap(find.text('Team seg'));
      await tester.pump();
      // The Select's own value: what its button reads.
      expect(
        _nodes(
          'the select',
          (node) => node.flagsCollection.isButton && node.value == 'team',
        ),
        findsOne,
      );
    });

    // inputs-parity.test.tsx:158
    testWidgets(
      'Select shows clearLabel on the empty option, an icon and full width',
      (tester) async {
        await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Select',
            'label': 'Plan',
            'clearable': true,
            'clearLabel': 'Any plan',
            'icon': 'search',
            'block': true,
            'options': ['team'],
          },
        ]);
        final select = _select('Plan');
        // `select.style.width` is "100%": the Select fills its field.
        expect(
          tester.getSize(select).width,
          tester.getSize(find.byType(FieldFrame)).width,
        );
        // `select.style.paddingLeft` is set: the text starts after the icon.
        final icon = find.descendant(
          of: select,
          matching: find.byType(LucideGlyph),
        );
        expect(icon, findsOneWidget);
        expect(
          tester.getRect(icon).right,
          lessThanOrEqualTo(tester.getRect(find.text('Any plan')).left),
        );
        await tester.tap(select);
        await tester.pumpAndSettle();
        expect(_menuOptions(tester).first, 'Any plan');
      },
    );

    // inputs-parity.test.tsx:177
    testWidgets('Pressable and Form repeat a template child per data item', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['p', 'f'],
          },
          {
            'id': 'p',
            'component': 'Pressable',
            'children': {'componentId': 'pr', 'path': '/a'},
          },
          {
            'id': 'pr',
            'component': 'Text',
            'text': {'@path': 'name'},
          },
          {
            'id': 'f',
            'component': 'Form',
            'children': {'componentId': 'fr', 'path': '/b'},
          },
          {
            'id': 'fr',
            'component': 'Text',
            'text': {'@path': 'name'},
          },
        ],
        data: {
          'a': [
            {'name': 'P1'},
            {'name': 'P2'},
          ],
          'b': [
            {'name': 'F1'},
          ],
        },
      );
      expect(find.text('P1'), findsOneWidget);
      expect(find.text('P2'), findsOneWidget);
      expect(find.text('F1'), findsOneWidget);
    });

    // inputs-parity.test.tsx:201
    testWidgets('ListItem action inside a Pressable dispatches only the '
        'ListItem action', (tester) async {
      final view = await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Pressable',
          'children': ['li'],
          'onClick': {
            'event': {'name': 'outer-a'},
          },
        },
        {
          'id': 'li',
          'component': 'ListItem',
          'label': 'Row',
          'action': {
            'event': {'name': 'item-a'},
          },
        },
      ]);
      await tester.tap(find.text('Row'));
      await tester.pump();
      expect(view.actionNames, ['item-a']);
    });

    // inputs-parity.test.tsx:221 (translated: what is painted and read)
    testWidgets('Pressable tooltip, ariaPressed and insetBorder apply', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Pressable',
          'tooltip': 'More',
          'ariaPressed': true,
          'insetBorder': true,
          'children': ['t'],
        },
        {'id': 't', 'component': 'Text', 'text': 'Toggle'},
      ]);
      final pressable = singleNode(
        _nodes('the pressable', (node) => node.flagsCollection.isButton),
      );
      // `title`: the tooltip around the text, and a hover shows it.
      expect(
        tester
            .widget<Tooltip>(
              find.ancestor(
                of: find.text('Toggle'),
                matching: find.byType(Tooltip),
              ),
            )
            .message,
        'More',
      );
      expect(pressable.flagsCollection.isToggled, Tristate.isTrue);
      // `inset 0 0 0 1px`: a ring 1px wide inside the box's edge.
      final box = rectOfNode(tester, pressable);
      final outer = RRect.fromRectAndRadius(box, Radius.zero);
      expect(
        paintedPage(tester),
        paints..drrect(
          outer: outer,
          inner: outer.deflate(1),
          color: standardLight.color(A2uiColorToken.borderDefault),
        ),
      );
    });

    // `var(--a2ui-color-on-accent, #fff)`: the theme's on-accent token. The
    // light token is white, the very literal ruled out, so the dark look
    // (on-accent 0xff0d0d0d) is rendered too: a hard-coded white fails
    // there. Each look gets a test of its own (MaterialApp animates a theme
    // change).
    for (final brightness in [Brightness.light, Brightness.dark]) {
      // inputs-parity.test.tsx:241 (translated: the colour drawn)
      testWidgets(
        'renders primary buttons and solid badges with token colours, not '
        'literals ($brightness)',
        (tester) async {
          await renderStandard(tester, brightness: brightness, [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['b', 'g'],
            },
            {
              'id': 'b',
              'component': 'Button',
              'label': 'Go',
              'variant': 'primary',
              'onClick': {
                'event': {'name': 'go'},
              },
            },
            {
              'id': 'g',
              'component': 'Badge',
              'label': 'New',
              'variant': 'solid',
            },
          ]);
          final onAccent = A2uiKitTheme.standard(
            brightness,
          ).color(A2uiColorToken.onAccent);
          // The colour each label paints: its RichText's root style, what
          // it inherits merged with its own.
          Color? painted(String text) => tester
              .widget<RichText>(find.text(text, findRichText: true))
              .text
              .style
              ?.color;
          expect(painted('Go'), onAccent, reason: '$brightness');
          expect(painted('New'), onAccent, reason: '$brightness');
          if (brightness == Brightness.dark) {
            expect(onAccent, isNot(const Color(0xffffffff)));
          }
        },
      );
    }

    // inputs-parity.test.tsx:259 (translated: what is drawn)
    testWidgets('Popover sideOffset moves the content and a block trigger '
        'fills the width', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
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
          'block': true,
          'children': ['b'],
        },
        {'id': 'b', 'component': 'Text', 'text': 'Toggle'},
        {
          'id': 'c',
          'component': 'PopoverContent',
          'sideOffset': 12,
          'children': ['x'],
        },
        {'id': 'x', 'component': 'Text', 'text': 'Body'},
      ]);
      final trigger = rectOfNode(
        tester,
        find.semantics
            .byPredicate((node) => node.flagsCollection.isButton)
            .evaluate()
            .single,
      );
      await tester.tap(find.text('Toggle'));
      await tester.pumpAndSettle();
      final dialog = rectOfNode(
        tester,
        find.semantics
            .byPredicate((node) => node.role == SemanticsRole.dialog)
            .evaluate()
            .single,
      );
      expect(dialog.top - trigger.bottom, closeTo(12, .01));
      expect(trigger.width, 360);
    });

    // inputs-parity.test.tsx:276
    testWidgets('Popover with showOnHover and hoverOpenDelay opens after the '
        'delay', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Popover',
          'showOnHover': true,
          'hoverOpenDelay': 300,
          'children': ['t', 'c'],
        },
        {
          'id': 't',
          'component': 'PopoverTrigger',
          'children': ['b'],
        },
        {'id': 'b', 'component': 'Text', 'text': 'Hover'},
        {
          'id': 'c',
          'component': 'PopoverContent',
          'children': ['x'],
        },
        {'id': 'x', 'component': 'Text', 'text': 'Delayed body'},
      ]);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(790, 590));
      await mouse.moveTo(tester.getCenter(find.text('Hover')));
      await tester.pump();
      expect(find.text('Delayed body'), findsNothing);
      await tester.pump(const Duration(milliseconds: 299));
      expect(find.text('Delayed body'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(find.text('Delayed body'), findsOneWidget);
    });

    // inputs-parity.test.tsx:304 (translated: what the animation draws)
    testWidgets('PulseIndicator takes endScale and startOpacity', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['p'],
        },
        {
          'id': 'p',
          'component': 'PulseIndicator',
          'label': 'Live',
          'endScale': 3,
          'startOpacity': 0.4,
        },
      ]);
      expect(find.semantics.byLabel('Live'), findsOne);
      (double, double) ring() {
        final fade = find.byType(Opacity);
        final grow = find
            .ancestor(of: fade, matching: find.byType(Transform))
            .first;
        return (
          tester.widget<Transform>(grow).transform.storage[0],
          tester.widget<Opacity>(fade).opacity,
        );
      }

      // `0% { scale(1); opacity: var(--a2ui-pulse-opacity) }`.
      expect(ring(), (1, 0.4));
      // Halfway through its 1500ms, on `ease-out` to
      // `100% { scale(var(--a2ui-pulse-scale)); opacity: 0 }`.
      await tester.pump(const Duration(milliseconds: 750));
      final eased = Curves.easeOut.transform(.5);
      expect(ring(), (1 + (3 - 1) * eased, 0.4 * (1 - eased)));
    });
  });
}
