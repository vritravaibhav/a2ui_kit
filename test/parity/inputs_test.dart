// Parity tests of CopilotKit's standard inputs, ported from
// packages/react-core/src/v2/generative-ui/standard/__tests__/inputs.test.tsx
// (MIT, (c) Atai Barkai). Each test names its upstream file and line.
//
// ignore: lines_longer_than_80_chars (port_status.dart reads this line whole)
// Parity for: Button, CheckBox, DateTimeInput, Form, Pressable, RadioGroup, SegmentedControl, Select, Slider, TextArea, TextField, Column, Row, Text
//
// Upstream renders a catalog of its own: the layout and input components
// and a test-only `Label` leaf, a span that shows a data value. These
// render the standard catalog, with the standard `Text` bound to the same
// path in place of that leaf. Upstream's queries map as follows:
// - `findByLabelText(label)` of a TextField or a Select: the control in the
//   field that the label heads, and an input's `value` is the field's text;
//   of a CheckBox: its semantics node of that name, whose checked state is
//   the input's `checked`;
// - `getByRole("button" | "radio" | "form", { name })`: the semantics node
//   that is a button, a radio (in a mutually exclusive group) or has the
//   form role, labelled `name`; `getByRole("group", { name })` of a
//   RadioGroup: the node of that name that holds its radios; of the
//   accessibility envelope: a node of that name and description around the
//   field's own node, not the field itself (Flutter has no group role);
//   `aria-description` is a node's hint, and `aria-hidden` leaves no node;
// - `fireEvent.change` of a TextField: `enterText`; of a select: choosing
//   the option in the Select's menu (RULEBOOK section 2: a native select is
//   a Material menu), whose items are `select.options`; of a range input: a
//   press where its thumb has the value; of a date or a time input: typing
//   it into the Material picker the field opens, and Backspace for "" (a
//   documented difference: the field is a button, whose value reads the
//   date or time as the locale writes it, `10/23/2026` for `2026-10-23`);
// - `form.checkValidity()`: whether every field of the Form's controller
//   has no validation message (test/helpers/input_controls.dart);
// - `forwardEvent` calls: `ParitySurface.actions`, where `componentId` is
//   `sourceComponentId` and `SURFACE_ID` is `testSurfaceId`.
//
// Not ported (bound to internals): no whole test. In the ported ones, the
// `narrow(element, HTMLInputElement | HTMLSelectElement)` checks (:125,
// :159, :166, :251, :263) assert the DOM element's class; the finders
// above find a text field, a check box, a Select or a radio instead.
//
// Translated (the test says how where it does):
// - :277 `tabIndex` 0 and -1: whether the segment's focus node is skipped
//   when Tab moves the focus; `document.activeElement`: the primary focus.
// - :505 `fireEvent.keyDown(button, Enter)` sends no event at all, because
//   jsdom makes no click of a key; a browser does, so Enter on the Button
//   sends "button" here, and still not "outer". The Pressable's own name is
//   its content's upstream; here its content is a node of its own, so the
//   Pressable is the button node around the Button's.
// - :646 `input.min` and `input.max`: a date's are the first and last date
//   its picker offers; a time's are what a Form around the input holds back
//   (the test adds one), since a time picker has no bounds.
// - :701 sets `process.env.TZ` to Europe/Vienna, which a Dart program
//   cannot do. The same value is described, and 2:30 of every day of the
//   year with it, so a shift shows in whatever zone the tests run.

import 'dart:ui' show CheckedState;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/button.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/inputs/date_time_input.dart';
import 'package:a2ui_kit/src/document/catalog_document.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/input_controls.dart';
import '../helpers/parity.dart';

/// The schema of [component] in the catalog document.
Map<String, Object?> _schemaOf(String component) {
  final components =
      a2uiKitCatalogDocument['components']! as Map<String, Object?>;
  return components[component]! as Map<String, Object?>;
}

/// The property schemas of [component] in the catalog document.
Map<String, Object?> _propertiesOf(String component) =>
    _schemaOf(component)['properties']! as Map<String, Object?>;

/// The last segment of the `$ref` of the property schema [schema]
/// (`Action`, `ChildList`, `ComponentId`), or null for a plain value.
String? _refOf(Object? schema) => switch (schema) {
  <String, Object?>{r'$ref': final String ref} => ref.split('/').last,
  _ => null,
};

/// The events of [component], its action props: the keys of upstream's
/// `manifestComponents[component].events`.
List<String> _eventsOf(String component) => [
  for (final MapEntry(:key, :value) in _propertiesOf(component).entries)
    if (_refOf(value) == 'Action') key,
];

/// The kind of child slot a prop whose `$ref` ends in [ref] is: CopilotKit's
/// `childRefKind` (shared/src/generative-ui/child-refs.ts:37-44).
String? _slotKind(String? ref) => switch (ref) {
  'ComponentId' => 'single',
  'ChildList' => 'multiple',
  _ => null,
};

/// The child slots of [component]: upstream's
/// `manifestComponents[component].slots`.
Map<String, String> _slotsOf(String component) => {
  for (final MapEntry(:key, :value) in _propertiesOf(component).entries)
    if (_slotKind(_refOf(value)) case final String kind) key: kind,
};

/// The field that [label] heads: CopilotKit's `Field`.
Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(FieldFrame));

/// The text field labelled [label]: upstream's `findByLabelText(label)`.
Finder _textField(String label) =>
    find.descendant(of: _field(label), matching: find.byType(TextField));

/// The text in the text field labelled [label]: the input's `value`.
String _textIn(WidgetTester tester, String label) =>
    tester.widget<TextField>(_textField(label)).controller!.text;

/// The Select labelled [label]: upstream's `findByLabelText(label)` of a
/// `<select>`, which is a Material menu here.
Finder _select(String label) =>
    find.descendant(of: _field(label), matching: find.byType(MenuAnchor));

/// The texts of the options in the open Select menu, in order: the labels
/// of upstream's `select.options`.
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

/// The buttons named [name]: upstream's `getAllByRole("button", { name })`.
SemanticsFinder _buttons(String name) => _nodes(
  'buttons named "$name"',
  (node) => node.flagsCollection.isButton && node.label == name,
);

/// The radios named [name]: upstream's `getAllByRole("radio", { name })`.
SemanticsFinder _radios(String name) => _nodes(
  'radios named "$name"',
  (node) =>
      node.flagsCollection.isInMutuallyExclusiveGroup && node.label == name,
);

/// The check boxes named [name]: upstream's `getAllByLabelText(name)` of a
/// checkbox.
SemanticsFinder _checkBoxes(String name) => _nodes(
  'check boxes named "$name"',
  (node) =>
      node.flagsCollection.isChecked != CheckedState.none &&
      !node.flagsCollection.isInMutuallyExclusiveGroup &&
      node.label == name,
);

/// The one node [finder] finds: upstream's `getBy` queries.
SemanticsNode _single(SemanticsFinder finder) {
  expect(finder, findsOne);
  return finder.evaluate().single;
}

/// The checked state of the one node [finder] finds: the input's `checked`.
CheckedState _checkedState(SemanticsFinder finder) =>
    _single(finder).flagsCollection.isChecked;

/// Clicks the button named [name]: upstream's
/// `fireEvent.click(getByRole("button", { name }))`.
Future<void> _click(WidgetTester tester, String name) async {
  expect(_buttons(name), findsOne);
  await tester.tap(find.text(name));
  await tester.pump();
}

/// The texts on screen that read [text], without what a text field holds:
/// upstream's `getByText(text)`, which skips an input's value.
Finder _shownText(String text) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText() == text,
);

/// The text of the subtree [finder] finds: upstream's `textContent`.
String _textContent(WidgetTester tester, Finder finder) {
  final texts = find.descendant(of: finder, matching: find.byType(RichText));
  return [
    for (final text in tester.widgetList<RichText>(texts))
      text.text.toPlainText(),
  ].join();
}

/// The focus node of the control whose text is [label].
FocusNode _focusNodeOf(WidgetTester tester, String label) =>
    Focus.of(tester.element(find.text(label)), createDependency: false);

/// The value of [date] and [time] in words: upstream's `inWords`.
String _inWords(String date, String time, DateTimeMode mode) =>
    describeDateTime((date: date, time: time), mode)!;

/// A DateTimeInput with the id [id] and the [props], bound to `/when`.
Map<String, Object?> _when(Map<String, Object?> props, {String id = 'root'}) =>
    {
      'id': id,
      'component': 'DateTimeInput',
      'value': {'@path': '/when'},
      ...props,
    };

/// `PLAN_OPTIONS` (inputs.test.tsx:65).
List<Map<String, Object?>> _planOptions() => [
  {'value': 'team', 'label': 'Team'},
  {'value': 'enterprise', 'label': 'Enterprise'},
];

/// `planControls` (inputs.test.tsx:218).
List<Map<String, Object?>> _planControls() => [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['s', 'r', 'g'],
  },
  {
    'id': 's',
    'component': 'Select',
    'label': 'Plan',
    'value': {'@path': '/plan'},
    'options': {'@path': '/plans'},
  },
  {
    'id': 'r',
    'component': 'RadioGroup',
    'label': 'Plan choice',
    'value': {'@path': '/plan'},
    'options': ['team', 'enterprise'],
  },
  {
    'id': 'g',
    'component': 'SegmentedControl',
    'label': 'Plan segment',
    'value': {'@path': '/plan'},
    'options': [
      {'value': 'team', 'label': 'Team seg'},
      {'value': 'enterprise', 'label': 'Ent seg'},
    ],
  },
];

void main() {
  group('inputComponents', () {
    // inputs.test.tsx:71
    test('is valid input for createGenerativeUI, with a description for every '
        'component', () {
      // `inputComponents` is the standard catalog's run of inputs, from
      // Button on.
      const names = [
        'Button',
        'Pressable',
        'Form',
        'TextField',
        'TextArea',
        'Select',
        'CheckBox',
        'Radio',
        'RadioGroup',
        'Slider',
        'SegmentedControl',
        'ChoicePicker',
        'DateTimeInput',
      ];
      final start = standardComponentNames.indexOf('Button');
      expect(
        standardComponentNames.sublist(start, start + names.length),
        names,
      );
      // `toEqual` on the group's keys fails on an extra member too: the
      // next group (feedback) starts right after DateTimeInput.
      expect(standardComponentNames[start + names.length], 'PulseIndicator');
      for (final name in names) {
        expect(
          _schemaOf(name)['description'],
          matches(RegExp(r'\S')),
          reason: name,
        );
      }
      expect(_eventsOf('Button'), ['onClick']);
      expect(_eventsOf('Form'), ['onSubmit']);
      expect(_slotsOf('Pressable'), {'children': 'multiple'});
    });
  });

  group('standard inputs: values', () {
    // inputs.test.tsx:104
    testWidgets(
      'writes what the user types into a bound path, and an agent write to '
      'that path later does not change it',
      (tester) async {
        final view = await renderStandard(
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
              'label': 'Email',
              'value': {'@path': '/form/email'},
            },
            {
              'id': 't',
              'component': 'Text',
              'text': {'@path': '/form/email'},
            },
          ],
          data: {
            'form': {'email': ''},
          },
        );
        await tester.enterText(_textField('Email'), 'ada@example.com');
        await tester.pump();
        expect(view.dataAt('/form/email'), 'ada@example.com');
        expect(_shownText('ada@example.com'), findsOneWidget);

        await view.update([agentWrite('/form/email', 'agent@example.com')]);
        expect(view.dataAt('/form/email'), 'ada@example.com');
        expect(_textIn(tester, 'Email'), 'ada@example.com');
      },
    );

    // inputs.test.tsx:130
    testWidgets(
      'keeps a literal value in local state and does not write the data model',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'TextArea',
              'label': 'Notes',
              'value': 'Draft',
            },
          ],
          data: {'notes': 'unchanged'},
        );
        expect(_textIn(tester, 'Notes'), 'Draft');
        await tester.enterText(_textField('Notes'), 'Final');
        await tester.pump();
        expect(_textIn(tester, 'Notes'), 'Final');
        expect(view.dataAt('/'), {'notes': 'unchanged'});
      },
    );

    // inputs.test.tsx:147
    testWidgets('writes a CheckBox state to its value path', (tester) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'CheckBox',
            'label': 'Annual billing',
            'value': {'@path': '/annual'},
          },
        ],
        data: {'annual': false},
      );
      expect(
        _checkedState(_checkBoxes('Annual billing')),
        CheckedState.isFalse,
      );
      await tester.tap(find.text('Annual billing'));
      await tester.pump();
      expect(view.dataAt('/annual'), isTrue);
      expect(_checkedState(_checkBoxes('Annual billing')), CheckedState.isTrue);
    });

    // inputs.test.tsx:171
    testWidgets(
      'writes a Slider value as a number and shows it with the unit',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Slider',
              'label': 'Seats',
              'unit': 'users',
              'value': {'@path': '/seats'},
              'min': {'@path': '/limits/min'},
              'max': {'@path': '/limits/max'},
              'step': 1,
            },
          ],
          data: {
            'seats': 8,
            'limits': {'min': 1, 'max': 50},
          },
        );
        final range = singleNode(rangeInput('Seats'));
        expect(range.minValue, '1');
        expect(range.maxValue, '50');
        expect(find.text('8 users'), findsOneWidget);
        await tester.tapAt(thumbCentre(tester, range, 12, min: 1, max: 50));
        await tester.pump();
        expect(view.dataAt('/seats'), 12);
        expect(find.text('12 users'), findsOneWidget);
      },
    );

    // inputs.test.tsx:196
    testWidgets(
      'writes a DateTimeInput date and clears it with the clear button',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            _when({'label': 'Start date', 'clearable': true}),
          ],
          data: {'when': ''},
        );
        await chooseDate(tester, 'Start date', '01/05/2026');
        expect(view.dataAt('/when'), '2026-01-05');
        expect(_buttons('Clear'), findsOne);
        await tester.tap(find.text('×'));
        await tester.pump();
        expect(view.dataAt('/when'), '');
      },
    );
  });

  group('standard inputs: options', () {
    // inputs.test.tsx:246
    testWidgets(
      'reads options as strings, objects, or a bound path, and shares one '
      'value',
      (tester) async {
        final view = await renderStandard(
          tester,
          _planControls(),
          data: {'plan': 'team', 'plans': _planOptions()},
        );
        await tester.tap(_select('Plan'));
        await tester.pumpAndSettle();
        expect(_menuOptions(tester), ['Team', 'Enterprise']);

        await _pick(tester, 'Enterprise');
        expect(view.dataAt('/plan'), 'enterprise');
        expect(_checkedState(_radios('enterprise')), CheckedState.isTrue);
        expect(_checkedState(_radios('Ent seg')), CheckedState.isTrue);

        await tester.tap(find.text('Team seg'));
        await tester.pump();
        expect(view.dataAt('/plan'), 'team');
        // The Select's own value: what its button reads.
        expect(
          _single(
            _nodes(
              'the select',
              (node) => node.flagsCollection.isButton && node.label == 'Plan',
            ),
          ).value,
          'Team',
        );
      },
    );

    // inputs.test.tsx:277
    testWidgets(
      'moves the SegmentedControl selection and focus with the arrow keys, '
      'as one tab stop',
      (tester) async {
        final view = await renderStandard(
          tester,
          _planControls(),
          data: {'plan': 'team', 'plans': _planOptions()},
        );
        final team = _focusNodeOf(tester, 'Team seg');
        final enterprise = _focusNodeOf(tester, 'Ent seg');
        expect(team.skipTraversal, isFalse);
        expect(enterprise.skipTraversal, isTrue);

        team.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(view.dataAt('/plan'), 'enterprise');
        expect(enterprise.hasPrimaryFocus, isTrue);
        expect(enterprise.skipTraversal, isFalse);
        expect(team.skipTraversal, isTrue);

        // The arrow keys wrap at the end.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(view.dataAt('/plan'), 'team');
      },
    );

    // inputs.test.tsx:297
    testWidgets(
      'shows option descriptions in a RadioGroup and names the group with '
      'its legend',
      (tester) async {
        await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'RadioGroup',
            'label': 'Support',
            'variant': 'cards',
            'options': [
              {'value': 'basic', 'label': 'Basic', 'description': 'Email only'},
            ],
          },
        ]);
        // The group: the radio-group node named "Support" that holds the
        // radios (the `fieldset` its `legend` names).
        expect(
          find.semantics.descendant(
            of: find.semantics.byPredicate(
              (node) =>
                  node.role == SemanticsRole.radioGroup &&
                  node.label == 'Support',
            ),
            matching: _radios('Basic'),
          ),
          findsOne,
        );
        expect(find.text('Email only'), findsOneWidget);
      },
    );
  });

  group('standard inputs: events', () {
    // inputs.test.tsx:315
    testWidgets(
      'renders Button text when label is not set, and prefers label',
      (tester) async {
        await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Row',
            'children': ['a', 'b'],
          },
          {'id': 'a', 'component': 'Button', 'text': 'Request quote'},
          {
            'id': 'b',
            'component': 'Button',
            'label': 'Send',
            'text': 'Ignored',
          },
        ]);
        expect(_buttons('Request quote'), findsOne);
        expect(_buttons('Send'), findsOne);
        expect(find.text('Ignored', findRichText: true), findsNothing);
      },
    );

    // inputs.test.tsx:328
    testWidgets(
      'sends a bound Button event with its context read from the data model '
      'at click time',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['f', 'b'],
            },
            {
              'id': 'f',
              'component': 'TextField',
              'label': 'Email',
              'value': {'@path': '/form/email'},
            },
            {
              'id': 'b',
              'component': 'Button',
              'label': 'Subscribe',
              'onClick': {
                'event': {
                  'name': 'subscribe',
                  'context': {
                    'email': {'@path': '/form/email'},
                    'source': 'footer',
                  },
                },
              },
            },
          ],
          data: {
            'form': {'email': ''},
          },
        );
        await tester.enterText(_textField('Email'), 'ada@example.com');
        await tester.pump();
        await _click(tester, 'Subscribe');
        expect(view.actions, hasLength(1));
        final action = view.actions.single;
        expect(action.name, 'subscribe');
        expect(action.surfaceId, testSurfaceId);
        expect(action.sourceComponentId, 'b');
        // `timestamp: expect.any(String)`: a DateTime, by its type.
        expect(action.context, {
          'email': 'ada@example.com',
          'source': 'footer',
        });
        // `toEqual` on the whole event: it carries no `userMessage`.
        expect(action.userMessage, isNull);
      },
    );

    // inputs.test.tsx:366
    testWidgets(
      'applies the accessibility envelope to a field and to a CheckBox',
      (tester) async {
        await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['f', 'c'],
          },
          {
            'id': 'f',
            'component': 'TextField',
            'label': 'Email',
            'accessibility': {
              'label': 'Contact email',
              'description': 'Work address',
            },
          },
          {
            'id': 'c',
            'component': 'CheckBox',
            'label': 'Terms',
            'accessibility': {'hidden': true},
          },
        ]);
        bool named(SemanticsNode node) =>
            node.label == 'Contact email' && node.hint == 'Work address';
        // `getByRole("group", { name, description })`: the Field's envelope,
        // a node of its own that is not the text field.
        final group = _nodes(
          'the group "Contact email"',
          (node) => named(node) && !node.flagsCollection.isTextField,
        );
        expect(group, findsOne);
        // The control itself carries the name: ARIA names do not inherit.
        final input = _nodes(
          'the text field "Contact email"',
          (node) => node.flagsCollection.isTextField && named(node),
        );
        expect(input, findsOne);
        // `group.contains(input)`: the group is a node around the input.
        expect(find.semantics.ancestor(of: input, matching: group), findsOne);
        // The hidden CheckBox is drawn, and has no semantics node.
        expect(find.text('Terms'), findsOneWidget);
        expect(find.semantics.byLabel('Terms'), findsNothing);
      },
    );

    // inputs.test.tsx:394
    testWidgets('names a Button by the accessibility label of its envelope', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Button',
          'label': 'Go',
          'accessibility': {
            'label': 'Send the order',
            'description': 'Final step',
          },
        },
      ]);
      final button = _single(_buttons('Send the order'));
      expect(button.hint, 'Final step');
      // One node named so: the button, not also a wrapper around it.
      expect(find.semantics.byLabel('Send the order'), findsOne);
      expect(_textContent(tester, find.byType(KitButton)), 'Go');
    });

    // inputs.test.tsx:408
    testWidgets('does not send the event of a disabled Button', (tester) async {
      final view = await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Button',
          'label': 'Nope',
          'disabled': true,
          'onClick': {
            'event': {'name': 'nope'},
          },
        },
      ]);
      await _click(tester, 'Nope');
      expect(view.actions, isEmpty);
    });

    // inputs.test.tsx:422
    testWidgets(
      'sends only the Form onSubmit when a submit Button inside the Form is '
      'clicked',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Form',
              'label': 'Signup',
              'children': ['f', 'b'],
              'onSubmit': {
                'event': {
                  'name': 'signup',
                  'context': {
                    'email': {'@path': '/form/email'},
                  },
                },
              },
            },
            {
              'id': 'f',
              'component': 'TextField',
              'label': 'Email',
              'value': {'@path': '/form/email'},
            },
            {
              'id': 'b',
              'component': 'Button',
              'label': 'Send',
              'submit': true,
              'onClick': {
                'event': {'name': 'button-click'},
              },
            },
          ],
          data: {
            'form': {'email': ''},
          },
        );
        expect(
          _nodes(
            'forms named "Signup"',
            (node) => node.role == SemanticsRole.form && node.label == 'Signup',
          ),
          findsOne,
        );
        await tester.enterText(_textField('Email'), 'ada@example.com');
        await tester.pump();
        await _click(tester, 'Send');
        expect(view.actionNames, ['signup']);
        expect(view.actions.first.context, {'email': 'ada@example.com'});
      },
    );

    // inputs.test.tsx:464
    testWidgets(
      'sends the onClick of a submit Button that is outside of a Form',
      (tester) async {
        final view = await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Button',
            'label': 'Lone',
            'submit': true,
            'onClick': {
              'event': {'name': 'lone-submit'},
            },
          },
        ]);
        await _click(tester, 'Lone');
        expect(view.actionNames, ['lone-submit']);
      },
    );

    // inputs.test.tsx:478
    testWidgets(
      'sends only the innermost event when a control inside a Pressable is '
      'used',
      (tester) async {
        final view = await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Pressable',
            'children': ['inner', 'b'],
            'onClick': {
              'event': {'name': 'outer'},
            },
          },
          {
            'id': 'inner',
            'component': 'Pressable',
            'children': ['t'],
            'onClick': {
              'event': {'name': 'inner'},
            },
          },
          {'id': 't', 'component': 'Text', 'text': 'Inner'},
          {
            'id': 'b',
            'component': 'Button',
            'label': 'Click',
            'onClick': {
              'event': {'name': 'button'},
            },
          },
        ]);
        await _click(tester, 'Click');
        await tester.tap(find.text('Inner'));
        await tester.pump();
        expect(view.actionNames, ['button', 'inner']);
      },
    );

    // inputs.test.tsx:505
    testWidgets(
      'presses a Pressable with Enter, but not when Enter is on a Button '
      'inside it',
      (tester) async {
        final view = await renderStandard(tester, [
          {
            'id': 'root',
            'component': 'Pressable',
            'children': ['b'],
            'onClick': {
              'event': {'name': 'outer'},
            },
          },
          {
            'id': 'b',
            'component': 'Button',
            'label': 'Key',
            'onClick': {
              'event': {'name': 'button'},
            },
          },
        ]);
        // Two buttons, the Pressable around the Button.
        final button = _buttons('Key');
        expect(button, findsOne);
        expect(
          find.semantics.ancestor(
            of: button,
            matching: _nodes(
              'the pressable',
              (node) => node.flagsCollection.isButton,
            ),
          ),
          findsOne,
        );
        // Tab meets the Pressable first, then the Button.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focusNodeOf(tester, 'Key').hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(view.actionNames, ['button']);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(_focusNodeOf(tester, 'Key').hasPrimaryFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(view.actionNames, ['button', 'outer']);
      },
    );
  });

  group('standard inputs: DateTimeInput', () {
    // inputs.test.tsx:538
    test('splits an ISO value into its date and its time', () {
      expect(splitDateTime('2026-10-23T14:30'), (
        date: '2026-10-23',
        time: '14:30',
      ));
      expect(splitDateTime('2026-10-23'), (date: '2026-10-23', time: ''));
      expect(splitDateTime('09:15'), (date: '', time: '09:15'));
      expect(splitDateTime(''), (date: '', time: ''));
    });

    // inputs.test.tsx:551
    test('says the value in words with the hour of the day, and nothing for '
        'an incomplete value', () {
      final text = describeDateTime((
        date: '2026-10-23',
        time: '14:30',
      ), DateTimeMode.datetime);
      expect(text, contains('Oct 23, 2026'));
      expect(text, contains('2:30'));
      expect(text, contains('PM'));
      expect(
        describeDateTime((date: '', time: '09:05'), DateTimeMode.time),
        '9:05 AM',
      );
      expect(
        describeDateTime((date: '2026-10-23', time: ''), DateTimeMode.datetime),
        isNull,
      );
      expect(
        describeDateTime((date: 'soon', time: ''), DateTimeMode.date),
        isNull,
      );
    });

    // inputs.test.tsx:571
    test('lists the times of a day step minutes apart within the bounds, '
        'keeping a current off-step time', () {
      expect(timeSlots(360), ['00:00', '06:00', '12:00', '18:00']);
      expect(timeSlots(30, '09:00', '10:30'), [
        '09:00',
        '09:30',
        '10:00',
        '10:30',
      ]);
      expect(timeSlots(60, '09:00', '11:00', '09:45'), [
        '09:00',
        '09:45',
        '10:00',
        '11:00',
      ]);
    });

    // inputs.test.tsx:587
    testWidgets(
      'shows a date and a time as two named fields under one label and '
      'writes the value once both are set',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            _when({'label': 'Pickup', 'enableDate': true, 'enableTime': true}),
          ],
          data: {'when': ''},
        );
        final group = _nodes(
          'the group named "Pickup"',
          (node) => node.label == 'Pickup' && !node.flagsCollection.isButton,
        );
        expect(group, findsOne);
        for (final name in ['Date', 'Time']) {
          expect(
            find.semantics.descendant(of: group, matching: dateTimeField(name)),
            findsOne,
          );
        }
        // `type` "date" and "time": which picker the field opens.
        await chooseDate(tester, 'Date', '10/23/2026');
        // Half a value is not a value.
        expect(view.dataAt('/when'), '');
        expect(dateTimeValue('Date'), '10/23/2026');
        await chooseTime(tester, 'Time', '2', '30', 'PM');
        expect(view.dataAt('/when'), '2026-10-23T14:30');
        expect(
          find.text(_inWords('2026-10-23', '14:30', DateTimeMode.datetime)),
          findsOneWidget,
        );
        // Clearing the time clears the value and keeps the date.
        await emptyDateTimeField(tester, 'Time');
        expect(view.dataAt('/when'), '');
        expect(dateTimeValue('Date'), '10/23/2026');
      },
    );

    // inputs.test.tsx:621
    testWidgets(
      'shows a value the agent writes, and clears both fields with the clear '
      'button',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            _when({
              'label': 'Pickup',
              'enableDate': true,
              'enableTime': true,
              'clearable': true,
            }),
          ],
          data: {'when': '2026-10-23T09:00'},
        );
        List<String> values() => [dateTimeValue('Date'), dateTimeValue('Time')];
        expect(values(), ['10/23/2026', '9:00 AM']);
        await view.update([agentWrite('/when', '2026-11-02T17:15')]);
        expect(values(), ['11/02/2026', '5:15 PM']);
        await tester.tap(find.text('×'));
        await tester.pump();
        expect(view.dataAt('/when'), '');
        expect(values(), ['', '']);
      },
    );

    // inputs.test.tsx:646
    testWidgets('applies a time bound only on the day of that bound', (
      tester,
    ) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Form',
            'children': ['when'],
          },
          _when({
            'label': 'Pickup',
            'enableDate': true,
            'enableTime': true,
            'min': '2026-10-23T09:00',
            'max': '2026-10-30T17:00',
          }, id: 'when'),
        ],
        data: {'when': '2026-10-23T10:00'},
      );
      // date.min and date.max.
      await openDateTimeField(tester, 'Date');
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.firstDate, DateTime(2026, 10, 23));
      expect(picker.lastDate, DateTime(2026, 10, 30));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // time.min is "09:00" and time.max "" on the first day.
      expect(checkValidity(tester), isTrue);
      await chooseTime(tester, 'Time', '8', '30', 'AM');
      expect(validationMessages(tester), [
        null,
        'Value must be 9:00 AM or later.',
      ]);
      await chooseTime(tester, 'Time', '6', '00', 'PM');
      expect(checkValidity(tester), isTrue);
      // On the last day "" and "17:00".
      await chooseDate(tester, 'Date', '10/30/2026');
      expect(validationMessages(tester), [
        null,
        'Value must be 5:00 PM or earlier.',
      ]);
      await chooseTime(tester, 'Time', '8', '30', 'AM');
      expect(checkValidity(tester), isTrue);
    });

    // inputs.test.tsx:670
    testWidgets('offers the times as a list with timeStep, named in words', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'DateTimeInput',
            'label': 'Call time',
            'enableTime': true,
            'timeStep': 30,
            'min': '09:00',
            'max': '10:00',
            'value': {'@path': '/at'},
          },
        ],
        data: {'at': ''},
      );
      await tester.tap(_select('Call time'));
      await tester.pumpAndSettle();
      expect(_menuOptions(tester), [
        // The option of no value.
        'Time',
        for (final time in ['09:00', '09:30', '10:00'])
          _inWords('', time, DateTimeMode.time),
      ]);
      await _pick(tester, _inWords('', '09:30', DateTimeMode.time));
      expect(view.dataAt('/at'), '09:30');
    });

    // inputs.test.tsx:701 (translated: every day in place of one time zone)
    test('formats the value as written, not shifted by a daylight-saving gap '
        'of the viewer', () {
      // 02:30 on 29 March 2026 does not exist in Vienna.
      final text = describeDateTime((
        date: '2026-03-29',
        time: '02:30',
      ), DateTimeMode.datetime);
      expect(text, contains('2:30'));
      expect(text, isNot(contains('3:30')));
      for (var day = 0; day < 365; day++) {
        final date = DateTime.utc(
          2026,
          1,
          1 + day,
        ).toIso8601String().substring(0, 10);
        expect(
          describeDateTime((date: date, time: '02:30'), DateTimeMode.datetime),
          endsWith(', 2:30 AM'),
          reason: date,
        );
      }
    });

    // inputs.test.tsx:718
    test('lists a range over midnight from its start', () {
      expect(timeInRange('23:00', '22:00', '02:00'), isTrue);
      expect(timeInRange('01:00', '22:00', '02:00'), isTrue);
      expect(timeInRange('12:00', '22:00', '02:00'), isFalse);
      expect(timeSlots(60, '22:00', '02:00'), [
        '22:00',
        '23:00',
        '00:00',
        '01:00',
        '02:00',
      ]);
    });

    // inputs.test.tsx:731
    testWidgets(
      'marks a listed time that the date moved out of range as invalid, so a '
      'form does not submit it',
      (tester) async {
        await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Form',
              'label': 'Booking',
              'children': ['when'],
            },
            _when({
              'label': 'Call',
              'enableDate': true,
              'enableTime': true,
              'timeStep': 30,
              'min': '2026-11-02T09:00',
            }, id: 'when'),
          ],
          data: {'when': '2026-11-03T08:30'},
        );
        // The day after the bound: 08:30 is fine.
        expect(checkValidity(tester), isTrue);
        await chooseDate(tester, 'Date', '11/02/2026');
        // The list names its value in words.
        expect(dateTimeValue('Time'), '8:30 AM');
        expect(
          singleNode(dateTimeField('Time')).validationResult,
          SemanticsValidationResult.invalid,
        );
        expect(checkValidity(tester), isFalse);
        expect(
          _single(alerts()).label,
          'Pick a time from ${_inWords('', '09:00', DateTimeMode.time)} to '
          'the end of the day',
        );
        await tester.tap(find.byType(MenuAnchor));
        await tester.pumpAndSettle();
        await _pick(tester, '9:30 AM');
        expect(checkValidity(tester), isTrue);
        expect(alerts(), findsNothing);
      },
    );

    // inputs.test.tsx:771
    test('steps the slots from the range start, and compares bounds with '
        'their seconds', () {
      expect(timeSlots(30, '09:15', '10:15'), ['09:15', '09:45', '10:15']);
      expect(timeSlots(30, '09:15', '09:20'), ['09:15']);
      expect(timeSlots(90, '23:00', '02:00'), ['23:00', '00:30', '02:00']);
      expect(timeInRange('10:00:30', null, '10:00'), isFalse);
      expect(timeInRange('10:00', null, '10:00:30'), isTrue);
    });

    // inputs.test.tsx:787
    test(
      'gives an impossible date no summary rather than a rolled-over one',
      () {
        expect(
          describeDateTime((date: '2026-02-30', time: ''), DateTimeMode.date),
          isNull,
        );
        expect(
          describeDateTime((date: '', time: '25:00'), DateTimeMode.time),
          isNull,
        );
      },
    );

    // inputs.test.tsx:796
    testWidgets(
      'does not let a form submit half a date and time, and allows both '
      'empty',
      (tester) async {
        await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Form',
              'label': 'Booking',
              'children': ['when'],
            },
            _when({
              'label': 'Pickup',
              'enableDate': true,
              'enableTime': true,
            }, id: 'when'),
          ],
          data: {'when': ''},
        );
        expect(checkValidity(tester), isTrue);
        await chooseDate(tester, 'Date', '10/23/2026');
        expect(checkValidity(tester), isFalse);
        expect(validationMessages(tester), [null, 'Pick a time too']);
        await chooseTime(tester, 'Time', '2', '30', 'PM');
        expect(checkValidity(tester), isTrue);
      },
    );

    // inputs.test.tsx:823
    testWidgets(
      'keeps a half-filled date and time when the agent writes the value '
      'afterwards',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            _when({'label': 'Pickup', 'enableDate': true, 'enableTime': true}),
          ],
          data: {'when': ''},
        );
        await chooseDate(tester, 'Date', '10/23/2026');
        await view.update([agentWrite('/when', '2026-12-01T08:00')]);
        expect(dateTimeValue('Date'), '10/23/2026');
        expect(view.dataAt('/when'), '');
      },
    );

    // inputs.test.tsx:844
    testWidgets('keeps a single time field named by its label', (tester) async {
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'DateTimeInput',
            'label': 'Alarm',
            'enableTime': true,
            'value': {'@path': '/alarm'},
          },
        ],
        data: {'alarm': '07:45'},
      );
      expect(dateTimeValue('Alarm'), '7:45 AM');
      // No group: the field is the one node of that name.
      expect(find.semantics.byLabel('Alarm'), findsOne);
      expect(
        find.semantics.byValue(_inWords('', '07:45', DateTimeMode.time)),
        findsOne,
      );
      // The value in words, under the field, which reads the same in en_US.
      expect(
        find.text(_inWords('', '07:45', DateTimeMode.time)),
        findsNWidgets(2),
      );
      // `type` "time": it opens the time picker.
      await openDateTimeField(tester, 'Alarm');
      expect(find.byType(TimePickerDialog), findsOneWidget);
    });
  });

  group('beyond inputs.test.tsx (ours)', () {
    // inputs.tsx:327: the <button> takes the envelope's ARIA. With only a
    // description its content still names it; the description describes
    // it. One node: the button.
    testWidgets('describes a Button by the envelope description, named by '
        'its content', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Button',
          'label': 'Go',
          'accessibility': {'description': 'Final step'},
        },
      ]);
      expect(_single(_buttons('Go')).hint, 'Final step');
      expect(find.semantics.byLabel('Go'), findsOne);
    });

    // inputs.tsx:1197, :1230: the CheckBox's <input> takes the envelope's
    // name (`controlAria`); its wrapper takes only hidden and live, so no
    // other node is named. The aria-label is the box's name over its
    // visible label.
    testWidgets('names a CheckBox by the envelope label: one checkbox node', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'CheckBox',
          'label': 'Terms',
          'value': true,
          'accessibility': {
            'label': 'Accept the terms',
            'description': 'Required',
          },
        },
      ]);
      final box = _single(_checkBoxes('Accept the terms'));
      expect(box.hint, 'Required');
      expect(box.flagsCollection.isChecked, CheckedState.isTrue);
      expect(find.semantics.byLabel('Accept the terms'), findsOne);
      expect(find.semantics.byLabel('Terms'), findsNothing);
      expect(find.text('Terms'), findsOneWidget);
    });

    // inputs.tsx:190-213, :1137: a named Select's Field is a group of that
    // name, and the <select> takes the name and description too.
    testWidgets('names a Select and its field group by the envelope', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Select',
          'label': 'Plan',
          'options': _planOptions(),
          'value': 'team',
          'accessibility': {
            'label': 'Billing plan',
            'description': 'Billed monthly',
          },
        },
      ]);
      bool named(SemanticsNode node) =>
          node.label == 'Billing plan' && node.hint == 'Billed monthly';
      final select = _nodes(
        'the select',
        (node) => named(node) && node.flagsCollection.isButton,
      );
      expect(select, findsOne);
      expect(_single(select).value, 'Team');
      final group = _nodes(
        'the group',
        (node) => named(node) && !node.flagsCollection.isButton,
      );
      expect(group, findsOne);
      expect(find.semantics.ancestor(of: select, matching: group), findsOne);
    });
  });
}
