// Parity tests of the standard catalog's data-model bindings on literal
// props, ported from packages/react-core/src/v2/generative-ui/standard/
// __tests__/bindings-parity.test.tsx (MIT, (c) Atai Barkai), itself ported
// from the a2ui-renderer standard catalog. Each test names its upstream
// line.
//
// ignore: lines_longer_than_80_chars (port_status.dart reads this line whole)
// Parity for: Chart, DateTimeInput, FollowUp, ImageGrid, List, RadioGroup, SegmentedControl, Select, Slider, TextField, Column, Table
//
// Upstream renders `standardUI`, as `renderStandard` does, and mocks
// recharts away so that the Chart shows its data-table fallback. The
// Flutter Chart has no fallback and always draws; the bound values are
// read from its data table in the semantics tree (`tableCells`: a cell
// whose text is the value, inside the table node, with the table roles
// RULEBOOK section 0 gives it). `reportError` not called is `errors`
// empty, read after a pump.
//
// Not ported (bound to internals):
// - :166 the native `<select>`'s option values (in :131): the Select is a
//   Material menu (a documented difference). An option's value is read as
//   what choosing its menu item writes to the bound path.
// - :172 `input[type="radio"]` (in :131): read as the radios of the
//   semantics tree (in a mutually exclusive group) under the RadioGroup's
//   radio-group node; a SegmentedControl's `role="radio"` buttons are no
//   `input[type="radio"]`, so its two are counted apart.
// - :23, :57 `input[type="range"]` and its `min`, `max` and `step`: read as
//   the slider node's least and greatest value and the values a step up and
//   down.
// - :208 `input[type="date"]` and its `min` and `max`: read as the first and
//   last date that the picker of the date field offers (a documented
//   difference: the field is a button that opens Material's picker).
// - :207 `getByPlaceholderText` (in :175): read as the text the empty field
//   shows.
// - :100 `querySelectorAll("tbody tr")` (in :79): read as the table's row
//   nodes after its header row.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/input_controls.dart';
import '../helpers/parity.dart';

/// The value of each option of the one Select on screen, in order:
/// upstream's `Array.from(select.options).map((o) => o.value)`. The Select
/// is a menu, so an option's value is what choosing its menu item writes at
/// [path] of [view]'s data model.
Future<List<Object?>> _selectOptionValues(
  WidgetTester tester,
  ParitySurface view,
  String path,
) async {
  final items = find.byType(MenuItemButton);
  Future<void> open() async {
    await tester.tap(find.byType(MenuAnchor));
    await tester.pumpAndSettle();
  }

  await open();
  final values = List<Object?>.filled(items.evaluate().length, null);
  // From the last option up. Choosing the option already chosen writes
  // nothing, and the value at the path is then still that option's.
  for (var i = values.length - 1; i >= 0; i--) {
    if (items.evaluate().isEmpty) await open();
    await tester.tap(items.at(i));
    await tester.pumpAndSettle();
    values[i] = view.dataAt(path);
  }
  return values;
}

void main() {
  group('standard catalog: data-model bindings on literal props (parity)', () {
    // bindings-parity.test.tsx:23
    testWidgets(
      'Slider min/max/step/label/unit/marks accept { path } bindings',
      (tester) async {
        final view = await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Slider',
              'value': {'@path': '/seats'},
              'min': {'@path': '/limits/min'},
              'max': {'@path': '/limits/max'},
              'step': {'@path': '/limits/step'},
              'label': {'@path': '/copy/label'},
              'unit': {'@path': '/copy/unit'},
              'marks': {'@path': '/marks'},
            },
          ],
          data: {
            'seats': 12,
            'limits': {'min': 5, 'max': 40, 'step': 5},
            'copy': {'label': 'Seats', 'unit': 'users'},
            'marks': [
              {'value': 5, 'label': 'Few'},
              {'value': 40},
            ],
          },
        );
        expect(find.text('Seats'), findsOneWidget);
        await tester.pump();
        expect(view.errors, isEmpty);
        final range = singleNode(rangeInput('Seats'));
        expect(range.minValue, '5');
        expect(range.maxValue, '40');
        // step "5": the range input holds 10 for 12 (Chromium 159), and
        // moves to 15 and 5.
        expect(range.increasedValue, '15 users');
        expect(range.decreasedValue, '5 users');
        expect(find.text('12 users'), findsOneWidget);
        expect(find.text('Few'), findsOneWidget);
      },
    );

    // bindings-parity.test.tsx:57
    testWidgets('Slider keeps its defaults when bound paths are missing', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Slider',
            'value': {'@path': '/v'},
            'min': {'@path': '/nope/min'},
            'max': {'@path': '/nope/max'},
            'label': 'Volume',
          },
        ],
        data: {'v': 30},
      );
      expect(find.text('Volume'), findsOneWidget);
      final range = singleNode(rangeInput('Volume'));
      expect(range.minValue, '0');
      expect(range.maxValue, '100');
      await tester.pump();
      expect(view.errors, isEmpty);
    });

    // bindings-parity.test.tsx:79
    testWidgets('Table rows and columns resolve from data paths', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Table',
            'columns': {'@path': '/cols'},
            'rows': {'@path': '/rows'},
          },
        ],
        data: {
          'cols': [
            'Plan',
            {'label': 'Price', 'align': 'end'},
          ],
          'rows': [
            ['Team', r'$29'],
            ['Enterprise', r'$99'],
          ],
        },
      );
      expect(find.text('Enterprise'), findsOneWidget);
      await tester.pump();
      expect(view.errors, isEmpty);
      expect(find.text('Price'), findsOneWidget);
      // `tbody tr`: two body rows, after the header row.
      final rows = tableRows(tester);
      expect(rows, hasLength(3));
      expect(rows.skip(1), [
        tableRow(['Team', r'$29']),
        tableRow(['Enterprise', r'$99']),
      ]);
    });

    // bindings-parity.test.tsx:103
    testWidgets('Chart data and series resolve from data paths', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Chart',
            'chartType': 'bar',
            'data': {'@path': '/sales'},
            'xKey': 'month',
            'series': {'@path': '/series'},
            'title': 'Sales',
          },
        ],
        data: {
          'sales': [
            {'month': 'Jan', 'revenue': 10},
            {'month': 'Feb', 'revenue': 20},
          ],
          'series': [
            {'key': 'revenue', 'label': 'Revenue'},
          ],
        },
      );
      expect(find.text('Sales'), findsOneWidget);
      expect(view.errors, isEmpty);
    });

    // bindings-parity.test.tsx:103, :126-128: "Revenue", "Feb" and "20" in
    // the Chart's data table.
    testWidgets(
      'Chart data and series resolve from data paths: the cells of its '
      'table',
      (tester) async {
        await renderStandard(
          tester,
          [
            {
              'id': 'root',
              'component': 'Chart',
              'chartType': 'bar',
              'data': {'@path': '/sales'},
              'xKey': 'month',
              'series': {'@path': '/series'},
              'title': 'Sales',
            },
          ],
          data: {
            'sales': [
              {'month': 'Jan', 'revenue': 10},
              {'month': 'Feb', 'revenue': 20},
            ],
            'series': [
              {'key': 'revenue', 'label': 'Revenue'},
            ],
          },
        );
        // `findAllByText("Revenue")`, `getAllByText("Feb")` and
        // `getAllByText("20")`, each at least once: a cell (the series
        // label a column header) whose text is the value, in the table.
        expect(tableCells('Revenue'), findsAny);
        expect(tableCells('Feb'), findsAny);
        expect(tableCells('20'), findsAny);
      },
    );

    // bindings-parity.test.tsx:131
    testWidgets('Select, RadioGroup and SegmentedControl options resolve '
        'from data paths', (tester) async {
      final view = await renderStandard(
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
            'options': {'@path': '/plans'},
            'label': {'@path': '/copy/plan'},
          },
          {
            'id': 'r',
            'component': 'RadioGroup',
            'value': {'@path': '/plan'},
            'options': {'@path': '/plans'},
          },
          {
            'id': 'g',
            'component': 'SegmentedControl',
            'value': {'@path': '/plan'},
            'options': {'@path': '/plans'},
          },
        ],
        data: {
          'plan': 'team',
          'plans': [
            {'value': 'team', 'label': 'Team'},
            {'value': 'enterprise', 'label': 'Enterprise'},
          ],
          'copy': {'plan': 'Choose a plan'},
        },
      );
      expect(find.text('Choose a plan'), findsOneWidget);
      expect(view.errors, isEmpty);
      // The <select>'s option values, the empty ones left out.
      final values = await _selectOptionValues(tester, view, '/plan');
      expect(
        [
          for (final value in values)
            if (value != null && value != '') value,
        ],
        ['team', 'enterprise'],
      );
      // Two radio inputs, the RadioGroup's, and the SegmentedControl's two
      // `role="radio"` buttons, each pair in a radio group.
      final groups = find.semantics
          .byPredicate((node) => node.role == SemanticsRole.radioGroup)
          .evaluate()
          .toList();
      expect(groups, hasLength(2));
      for (final group in groups) {
        final labels = <String>[];
        bool visit(SemanticsNode node) {
          if (node.flagsCollection.isInMutuallyExclusiveGroup) {
            labels.add(node.label);
          }
          node.visitChildren(visit);
          return true;
        }

        group.visitChildren(visit);
        expect(labels, ['Team', 'Enterprise']);
      }
    });

    // bindings-parity.test.tsx:175
    testWidgets('List items, text-field labels and DateTimeInput bounds '
        'resolve from data paths', (tester) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['l', 'f', 'd'],
          },
          {
            'id': 'l',
            'component': 'List',
            'items': {'@path': '/todos'},
          },
          {
            'id': 'f',
            'component': 'TextField',
            'value': {'@path': '/name'},
            'label': {'@path': '/copy/name'},
            'placeholder': {'@path': '/copy/hint'},
          },
          {
            'id': 'd',
            'component': 'DateTimeInput',
            'value': {'@path': '/when'},
            'min': {'@path': '/range/from'},
            'max': {'@path': '/range/to'},
          },
        ],
        data: {
          'todos': [
            'Write tests',
            {'label': 'Ship it'},
          ],
          'name': '',
          'copy': {'name': 'Name', 'hint': 'Your name'},
          'when': '2026-01-05',
          'range': {'from': '2026-01-01', 'to': '2026-01-31'},
        },
      );
      expect(find.text('Ship it'), findsOneWidget);
      expect(view.errors, isEmpty);
      expect(find.text('Write tests'), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      // getByPlaceholderText("Your name"): the text in the empty field.
      expect(
        find.descendant(
          of: find.byType(TextField),
          matching: find.text('Your name'),
        ),
        findsOneWidget,
      );
      // date.min and date.max.
      await tester.tap(find.text('01/05/2026'));
      await tester.pumpAndSettle();
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.firstDate, DateTime(2026));
      expect(picker.lastDate, DateTime(2026, 1, 31));
    });

    // bindings-parity.test.tsx:215
    testWidgets('FollowUp items and ImageGrid images resolve from data paths', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['f', 'g'],
          },
          {
            'id': 'f',
            'component': 'FollowUp',
            'items': {'@path': '/next'},
          },
          {
            'id': 'g',
            'component': 'ImageGrid',
            'images': {'@path': '/pics'},
          },
        ],
        data: {
          'next': [
            'Cheaper',
            {'label': 'Luxury'},
          ],
          'pics': [
            {'url': 'https://example.com/1.png', 'description': 'one'},
          ],
        },
      );
      expect(
        find.semantics.byPredicate(
          (node) => node.label == 'Luxury' && node.flagsCollection.isButton,
        ),
        findsOne,
      );
      // getByAltText("one"): the image node a screen reader reads by it.
      expect(
        find.semantics.byPredicate(
          (node) => node.label == 'one' && node.flagsCollection.isImage,
        ),
        findsOne,
      );
      await tester.pump();
      expect(view.errors, isEmpty);
    });
  });
}
