// Widget tests of the playground's Combobox, Switch, DatePicker, ButtonGroup
// and ChipSelect, after its renderers (inputs.tsx), the shadcn parts they
// are made of (components/ui) and the libraries under those: cmdk 1.1.1,
// react-day-picker 10.0.2 and Radix's toggle group and roving focus.

import 'dart:ui' show CheckedState, PointerDeviceKind, SemanticsRole, Tristate;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/playground/inputs/combobox.dart'
    show CommandOrder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';

final _light = A2uiKitTheme.playground(Brightness.light);
final _dark = A2uiKitTheme.playground(Brightness.dark);

Map<String, Object?> _root(String component, Map<String, Object?> props) => {
  'id': 'root',
  'component': component,
  ...props,
};

const _cities = [
  {'value': 'lon', 'label': 'London'},
  {'value': 'par', 'label': 'Paris'},
  {'value': 'nyc', 'label': 'New York'},
  {'value': 'rom', 'label': 'Rome'},
];

const Map<String, Object?> _bound = {'@path': '/v'};

/// The colour the nearest box round [finder] is filled with.
Color? _fill(WidgetTester tester, Finder finder) {
  for (final element
      in find
          .ancestor(of: finder, matching: find.byType(DecoratedBox))
          .evaluate()) {
    final decoration = (element.widget as DecoratedBox).decoration;
    if (decoration is BoxDecoration && decoration.color != null) {
      return decoration.color;
    }
  }
  return null;
}

Color? _ink(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

/// The 3px halos drawn.
int _halos(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(find.byType(DecoratedBox))
    .where(
      (box) => switch (box.decoration) {
        BoxDecoration(border: Border(top: BorderSide(width: 3))) => true,
        _ => false,
      },
    )
    .length;

bool _isChecked(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.bySemanticsLabel(label))
        .flagsCollection
        .isChecked ==
    CheckedState.isTrue;

bool _isToggled(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.bySemanticsLabel(label))
        .flagsCollection
        .isToggled ==
    Tristate.isTrue;

Future<TestGesture> _hover(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(at);
  await tester.pumpAndSettle();
  return mouse;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// The options in the order they show, by their labels.
List<String> _listed(WidgetTester tester, Iterable<String> labels) {
  final shown = [
    for (final label in labels)
      if (find.text(label).evaluate().isNotEmpty) label,
  ];
  return shown..sort(
    (a, b) => tester
        .getTopLeft(find.text(a).last)
        .dy
        .compareTo(tester.getTopLeft(find.text(b).last).dy),
  );
}

void main() {
  group('Switch', () {
    testWidgets('writes the bound path from the switch and its label', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        [
          _root('Switch', {
            'label': 'Alerts',
            'description': 'Daily at nine',
            'value': _bound,
          }),
        ],
        data: {'v': true},
      );
      final handle = tester.ensureSemantics();
      final data = surfaces.surface.dataModel;
      Tristate on() => tester
          .getSemantics(find.bySemanticsLabel('Alerts'))
          .flagsCollection
          .isToggled;
      expect(find.text('Daily at nine'), findsOneWidget);
      expect(on(), Tristate.isTrue);

      await tester.tap(find.text('Alerts'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), isFalse);
      expect(on(), Tristate.isFalse);

      // The press area reaches 12px beside the 32px track, to the well's
      // 1px border and 2px short of its edge.
      final well = tester.getRect(find.byType(Row).first);
      await tester.tapAt(Offset(well.right - 1, well.center.dy));
      await tester.pumpAndSettle();
      expect(data.get('/v'), isTrue);

      // The agent's value shows.
      surfaces.setData('/v', false);
      await tester.pumpAndSettle();
      expect(on(), Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('Space and Enter turn it over; its ring shows for keys', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('Switch', {'label': 'Alerts', 'value': _bound}),
      ]);
      expect(_halos(tester), 0);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_halos(tester), 1);
      await _key(tester, LogicalKeyboardKey.space);
      expect(surfaces.surface.dataModel.get('/v'), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), isFalse);
    });

    testWidgets('a literal value stays editable; the thumb moves 14px', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _light, [
        _root('Switch', {'label': 'Alerts', 'value': false}),
      ]);
      final thumb = find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedContainer && widget.constraints?.maxWidth == 16,
      );
      final track = find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedContainer && widget.constraints?.maxWidth == 32,
      );
      expect(tester.getSize(track), const Size(32, 18.4));
      final off = tester.getTopLeft(thumb);
      expect(off.dx, tester.getTopLeft(track).dx + 1);
      await tester.tap(track);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(thumb).dx, off.dx + 14);
    });
  });

  group('ButtonGroup', () {
    testWidgets('chooses one, writes it and keeps it when pressed again', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        [
          _root('ButtonGroup', {
            'label': 'City',
            'value': _bound,
            'options': _cities,
          }),
        ],
        data: {'v': 'par'},
      );
      final data = surfaces.surface.dataModel;
      expect(find.text('City'), findsOneWidget);
      expect(_ink(tester, 'Paris'), _light.playground.foreground);
      expect(_ink(tester, 'London'), _light.playground.mutedForeground);
      expect(_fill(tester, find.text('Paris')), const Color(0xffffffff));

      await tester.tap(find.text('Rome'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), 'rom');
      expect(_ink(tester, 'Rome'), _light.playground.foreground);
      await tester.tap(find.text('Rome'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), 'rom');

      surfaces.setData('/v', 'lon');
      await tester.pumpAndSettle();
      expect(_ink(tester, 'London'), _light.playground.foreground);
    });

    testWidgets('28px segments with the 8px sides the toggle group gives', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _light, [
        _root('ButtonGroup', {'options': _cities}),
      ]);
      final london = tester.getRect(find.text('London'));
      final paris = tester.getRect(find.text('Paris'));
      expect(paris.left - london.right, 16);
      // 1px border, 2px padding, 28px, 2px, 1px.
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.byType(SingleChildScrollView).last,
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .height,
        34,
      );
    });

    testWidgets('one tab stop, the chosen one; arrows move, Enter chooses', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        [
          _root('ButtonGroup', {'value': _bound, 'options': _cities}),
        ],
        data: {'v': 'nyc'},
      );
      final data = surfaces.surface.dataModel;
      Future<void> press(LogicalKeyboardKey key) => _key(tester, key);
      await press(LogicalKeyboardKey.tab);
      await press(LogicalKeyboardKey.arrowRight);
      // Moving chooses nothing.
      expect(data.get('/v'), 'nyc');
      await press(LogicalKeyboardKey.enter);
      expect(data.get('/v'), 'rom');
      // Past the last is the first.
      await press(LogicalKeyboardKey.arrowDown);
      await press(LogicalKeyboardKey.space);
      expect(data.get('/v'), 'lon');
      await press(LogicalKeyboardKey.arrowLeft);
      await press(LogicalKeyboardKey.space);
      expect(data.get('/v'), 'rom');
      await press(LogicalKeyboardKey.home);
      await press(LogicalKeyboardKey.space);
      expect(data.get('/v'), 'lon');
      await press(LogicalKeyboardKey.end);
      await press(LogicalKeyboardKey.space);
      expect(data.get('/v'), 'rom');
    });

    testWidgets('Tab comes back to the chosen one, not where the arrows were', (
      tester,
    ) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['group', 'after'],
          },
          {
            'id': 'group',
            'component': 'ButtonGroup',
            'value': _bound,
            'options': _cities,
          },
          {'id': 'after', 'component': 'TextField', 'label': 'After'},
        ],
        data: {'v': 'lon'},
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      // Out of the group and back.
      await _key(tester, LogicalKeyboardKey.tab);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      // One after London.
      expect(surfaces.surface.dataModel.get('/v'), 'par');
    });

    testWidgets('radios in a radio group; odd options are skipped', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpComponents(tester, theme: _light, [
        _root('ButtonGroup', {
          'value': 'a',
          'options': [
            {'value': 'a', 'label': ''},
            {'value': 'b', 'label': 'Bee'},
          ],
        }),
      ]);
      expect(find.text('a'), findsOneWidget);
      final a = tester.getSemantics(find.bySemanticsLabel('a'));
      expect(a.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(a.flagsCollection.isChecked, CheckedState.isTrue);
      final b = tester.getSemantics(find.bySemanticsLabel('Bee'));
      expect(b.flagsCollection.isChecked, CheckedState.isFalse);
      handle.dispose();
    });
  });

  group('ChipSelect', () {
    testWidgets('adds and removes values in the order pressed', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _light,
        [
          _root('ChipSelect', {
            'label': 'Cities',
            'value': _bound,
            'options': _cities,
          }),
        ],
        data: {
          'v': ['rom'],
        },
      );
      final data = surfaces.surface.dataModel;
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byType(LucideGlyph), findsOneWidget);
      await tester.tap(find.text('London'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), ['rom', 'lon']);
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Rome'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), ['lon']);
      await tester.tap(find.text('London'));
      await tester.pumpAndSettle();
      expect(data.get('/v'), isEmpty);
      expect(find.textContaining('selected'), findsNothing);

      surfaces.setData('/v', ['par', 'elsewhere']);
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
    });

    testWidgets('a literal or missing value stays editable', (tester) async {
      await pumpComponents(tester, theme: _light, [
        _root('ChipSelect', {'options': _cities}),
      ]);
      await tester.tap(find.text('Paris'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
    });

    for (final (theme, brightness) in [
      (_light, Brightness.light),
      (_dark, Brightness.dark),
    ]) {
      testWidgets('its colours, ${brightness.name}', (tester) async {
        await pumpComponents(tester, theme: theme, brightness: brightness, [
          _root('ChipSelect', {
            'value': ['lon'],
            'options': _cities,
          }),
        ]);
        final tokens = theme.playground;
        final accent = tokens.tones[A2uiTone.accent]!;
        final mono = brightness == Brightness.dark
            ? const Color(0xffffffff)
            : const Color(0xff000000);
        expect(_ink(tester, 'London'), accent);
        expect(
          _fill(tester, find.text('London')),
          accent.withValues(alpha: accent.a * .14),
        );
        expect(_fill(tester, find.text('Paris')), mono.withValues(alpha: .02));
        // `hover:text-foreground` outranks both inks.
        final mouse = await _hover(
          tester,
          tester.getCenter(find.text('London')),
        );
        expect(_ink(tester, 'London'), tokens.foreground);
        await mouse.moveTo(tester.getCenter(find.text('Paris')));
        await tester.pumpAndSettle();
        expect(_fill(tester, find.text('Paris')), mono.withValues(alpha: .05));
      });
    }

    testWidgets('one tab stop with arrows; Space presses', (tester) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('ChipSelect', {'value': _bound, 'options': _cities}),
      ]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      await _key(tester, LogicalKeyboardKey.space);
      expect(surfaces.surface.dataModel.get('/v'), ['rom']);
    });
  });

  group('Combobox', () {
    Future<TestSurfaces> pump(
      WidgetTester tester, {
      Object? options = _cities,
      Object? value = _bound,
      Object? data,
      String? placeholder,
    }) => pumpComponents(tester, theme: _light, data: data, [
      _root('Combobox', {
        'label': 'City',
        'value': value,
        'options': options,
        'placeholder': ?placeholder,
      }),
    ]);

    testWidgets('shows the choice, the placeholder or its own words', (
      tester,
    ) async {
      final surfaces = await pump(tester, data: {'v': 'par'});
      expect(find.text('Paris'), findsOneWidget);
      expect(_ink(tester, 'Paris'), _light.playground.foreground);
      surfaces.setData('/v', 'nowhere');
      await tester.pumpAndSettle();
      expect(find.text('Search options'), findsOneWidget);
      expect(_ink(tester, 'Search options'), _light.playground.mutedForeground);
      await pump(tester, placeholder: 'Pick a city');
      await tester.pumpAndSettle();
      expect(find.text('Pick a city'), findsOneWidget);
    });

    testWidgets('opens under the button, types, and Enter chooses', (
      tester,
    ) async {
      final surfaces = await pump(tester);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasPrimaryFocus, isTrue);
      // The search is in the surface's type, not the app's Material theme's.
      final around = DefaultTextStyle.of(
        tester.element(find.text('London')),
      ).style;
      expect(field.style.fontFamily, around.fontFamily);
      expect(field.style.letterSpacing, around.letterSpacing);
      final trigger = tester.getRect(find.text('Search options'));
      expect(
        tester.getTopLeft(find.text('London')).dy,
        greaterThan(trigger.bottom),
      );
      expect(_listed(tester, ['London', 'Paris', 'New York', 'Rome']), [
        'London',
        'Paris',
        'New York',
        'Rome',
      ]);

      await tester.enterText(find.byType(EditableText), 'york');
      await tester.pumpAndSettle();
      expect(find.text('New York'), findsOneWidget);
      expect(find.text('London'), findsNothing);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), 'nyc');
      expect(find.byType(EditableText), findsNothing);
      expect(find.text('New York'), findsOneWidget);
    });

    testWidgets('says when nothing matches, and finds by value', (
      tester,
    ) async {
      final surfaces = await pump(tester);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No match found'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), isNull);
      await tester.enterText(find.byType(EditableText), 'nyc');
      await tester.pumpAndSettle();
      expect(find.text('New York'), findsOneWidget);
    });

    testWidgets('the arrows move the highlight and stop at the ends', (
      tester,
    ) async {
      final surfaces = await pump(tester);
      final data = surfaces.surface.dataModel;
      // The button's words change with the choice; its arrows stay.
      final button = tester.getCenter(find.byType(LucideGlyph).first);
      Future<void> choose(List<LogicalKeyboardKey> keys, String value) async {
        await tester.tapAt(button);
        await tester.pumpAndSettle();
        for (final key in keys) {
          await _key(tester, key);
        }
        await _key(tester, LogicalKeyboardKey.enter);
        expect(data.get('/v'), value, reason: '$keys');
      }

      const down = LogicalKeyboardKey.arrowDown;
      const up = LogicalKeyboardKey.arrowUp;
      await choose([], 'lon');
      await choose([down], 'par');
      await choose([up], 'lon');
      await choose([down, down, down, down, down], 'rom');
      await choose([LogicalKeyboardKey.end, up], 'nyc');
      await choose([down, LogicalKeyboardKey.home], 'lon');

      await tester.tapAt(button);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await _key(tester, LogicalKeyboardKey.keyN);
      await _key(tester, LogicalKeyboardKey.keyJ);
      await _key(tester, LogicalKeyboardKey.keyP);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(data.get('/v'), 'par');
    });

    testWidgets('a click chooses; the chosen one has the tick', (tester) async {
      final surfaces = await pump(tester, data: {'v': 'par'});
      await tester.tap(find.text('Paris'));
      await tester.pumpAndSettle();
      final paris = tester.getRect(find.text('Paris').last);
      final ticks = find.byWidgetPredicate(
        (widget) =>
            widget is LucideGlyph &&
            widget.icon == lucideImport('Check', LucideRelease.playground),
      );
      expect(ticks, findsOneWidget);
      expect(tester.getCenter(ticks).dy, closeTo(paris.center.dy, 1));
      await _hover(tester, tester.getCenter(find.text('Rome')));
      expect(_fill(tester, find.text('Rome')), oklch(.96, .004, 285));
      await tester.tap(find.text('Rome'));
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/v'), 'rom');
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('Escape and a press outside close it; the focus goes back', (
      tester,
    ) async {
      await pump(tester);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.byType(EditableText), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(EditableText), findsNothing);
      // The button has the focus again.
      await _key(tester, LogicalKeyboardKey.space);
      expect(find.byType(EditableText), findsOneWidget);
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      // Its button closes it too.
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
    });

    for (final (name, room, corner, slid) in [
      // The room over the button, in 4px units: 100px and 480px of 600.
      ('below', 25, Alignment.topLeft, -1),
      ('above, where there is no room below', 120, Alignment.bottomLeft, 1),
    ]) {
      testWidgets('grows from the corner at its button, $name', (tester) async {
        await pumpComponents(tester, theme: _light, [
          {
            'id': 'root',
            'component': 'Column',
            'gap': 0,
            'children': ['room', 'list'],
          },
          {'id': 'room', 'component': 'Box', 'height': room},
          {
            ..._root('Combobox', {'options': _cities}),
            'id': 'list',
          },
        ]);
        await tester.tap(find.text('Search options'));
        await tester.pump();
        await tester.pump();
        final panel = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.role == SemanticsRole.dialog,
        );
        Offset at() {
          final box = tester.renderObject<RenderBox>(panel);
          return box.localToGlobal(corner.alongSize(box.size));
        }

        await tester.pump(const Duration(milliseconds: 30));
        final eased = Curves.ease.transform(.3);
        final early = at();
        final box = tester.renderObject<RenderBox>(panel);
        final scale = box.getTransformTo(null).entry(0, 0);
        expect(scale, closeTo(.95 + .05 * eased, 1e-6));
        await tester.pumpAndSettle();
        final button = tester.getRect(
          find
              .ancestor(
                of: find.text('Search options'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(at().dx, moreOrLessEquals(button.left));
        expect(
          at().dy,
          moreOrLessEquals(slid < 0 ? button.bottom + 4 : button.top - 4),
        );
        // Only the slide moved that corner: it was 8px nearer the button.
        expect(early.dx, moreOrLessEquals(at().dx));
        expect(
          early.dy,
          moreOrLessEquals(at().dy + slid * 8 * (1 - eased), epsilon: 1e-3),
        );
      });
    }

    testWidgets('a long list keeps the highlighted option in view', (
      tester,
    ) async {
      final surfaces = await pump(
        tester,
        options: [
          for (var i = 0; i < 60; i++) {'value': 'v$i', 'label': 'Item $i'},
        ],
      );
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      final list = tester.getRect(
        find
            .ancestor(
              of: find.text('Item 0'),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      expect(list.height, 288);
      await _key(tester, LogicalKeyboardKey.end);
      final last = tester.getRect(find.text('Item 59'));
      expect(last.bottom, lessThanOrEqualTo(list.bottom));
      expect(last.top, greaterThan(list.top));
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), 'v59');
    });

    testWidgets('new options from the agent show in an open list', (
      tester,
    ) async {
      final surfaces = await pump(
        tester,
        options: {'@path': '/o'},
        data: {
          'o': [
            {'value': 'a', 'label': 'Aaa'},
          ],
        },
      );
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      surfaces.setData('/o', [
        {'value': 'b', 'label': 'Bbb'},
        {'value': 'c', 'label': 'Ccc'},
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Aaa'), findsNothing);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(surfaces.surface.dataModel.get('/v'), 'b');
      surfaces.setData('/o', <Object?>[]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test("the options' order as the search changes (cmdk's)", () {
      // "ba" is at the start of "bar", and in "abba" after a jump.
      final order = CommandOrder(['abba', 'bar', 'zoo', 'cob'])..search('ba');
      expect(order.shown, [1, 0]);
      // A shorter search: "cob" matches again, and goes last, after the
      // two that stayed; they are sorted by it.
      order.search('b');
      expect(order.shown, [1, 0, 3]);
      // A cleared one keeps the last order, "zoo" before "cob".
      order.search('');
      expect(order.shown, [1, 0, 2, 3]);
    });
  });

  group('DatePicker', () {
    Future<TestSurfaces> pump(
      WidgetTester tester, {
      Object? data = const {'v': '2026-12-26'},
      Map<String, Object?> props = const {},
    }) => pumpComponents(tester, theme: _light, data: data, [
      _root('DatePicker', {'label': 'Due', 'value': _bound, ...props}),
    ]);

    Finder day(String label) => find.bySemanticsLabel(label);

    testWidgets('writes the date as the playground does', (tester) async {
      final surfaces = await pump(tester);
      expect(find.text('Sat, Dec 26, 2026'), findsOneWidget);
      for (final (value, shown) in [
        ('2026-01-05', 'Mon, Jan 5, 2026'),
        ('2026-01-05T10:00', 'Mon, Jan 5, 2026'),
        ('0987-01-05', 'Fri, Jan 5, 0987'),
        ('2026-02-30', 'Pick a date'),
        ('soon', 'Pick a date'),
        ('', 'Pick a date'),
      ]) {
        surfaces.setData('/v', value);
        await tester.pumpAndSettle();
        expect(find.text(shown), findsOneWidget, reason: value);
      }
      await pump(tester, data: null, props: {'placeholder': 'When?'});
      expect(find.text('When?'), findsOneWidget);
    });

    testWidgets('shows the month of the date and writes the day pressed', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final surfaces = await pump(tester);
      await tester.tap(find.text('Sat, Dec 26, 2026'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      for (final name in ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(day('Sunday, November 29th, 2026'), findsOneWidget);
      expect(day('Saturday, January 2nd, 2027'), findsOneWidget);
      expect(day('Sunday, January 3rd, 2027'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^(Today, )?Saturday, December 26th, 2026, selected$'),
        ),
        findsOneWidget,
      );

      await tester.tap(day('Tuesday, December 1st, 2026'));
      await tester.pumpAndSettle();
      expect(surfaces.surface.dataModel.get('/v'), '2026-12-01');
      expect(find.text('December 2026'), findsNothing);
      expect(find.text('Tue, Dec 1, 2026'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the chosen day pressed again only closes it', (tester) async {
      final surfaces = await pump(tester, data: {'v': '2026-12-26T09:00'});
      await tester.tap(find.text('Sat, Dec 26, 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('26'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsNothing);
      expect(surfaces.surface.dataModel.get('/v'), '2026-12-26T09:00');
    });

    testWidgets('the arrows beside the month turn it', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      await tester.tap(find.text('Sat, Dec 26, 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Go to the Next Month'));
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Go to the Previous Month'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Go to the Previous Month'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the keys move by day, week, month and year', (tester) async {
      final surfaces = await pump(tester);
      final data = surfaces.surface.dataModel;
      Future<void> move(
        String from,
        LogicalKeyboardKey key,
        String to, {
        bool shift = false,
      }) async {
        surfaces.setData('/v', from);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining(RegExp(r', \d{4}$')));
        await tester.pumpAndSettle();
        // The previous month's arrow has the focus; the next one's, then
        // the chosen day.
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.tab);
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await _key(tester, key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await _key(tester, LogicalKeyboardKey.enter);
        expect(data.get('/v'), to, reason: '$from $key shift: $shift');
      }

      const left = LogicalKeyboardKey.arrowLeft;
      const right = LogicalKeyboardKey.arrowRight;
      const up = LogicalKeyboardKey.arrowUp;
      const down = LogicalKeyboardKey.arrowDown;
      await move('2026-12-26', left, '2026-12-25');
      await move('2026-12-31', right, '2027-01-01');
      await move('2026-12-02', up, '2026-11-25');
      await move('2026-12-26', down, '2027-01-02');
      await move('2026-03-31', left, '2026-02-28', shift: true);
      await move('2026-01-31', right, '2026-02-28', shift: true);
      await move('2028-02-29', up, '2027-02-28', shift: true);
      await move('2026-12-26', down, '2027-12-26', shift: true);
      await move('2026-12-26', LogicalKeyboardKey.pageUp, '2026-11-26');
      await move('2026-12-26', LogicalKeyboardKey.pageDown, '2027-01-26');
      await move(
        '2026-12-26',
        LogicalKeyboardKey.pageDown,
        '2027-12-26',
        shift: true,
      );
      await move('2026-12-23', LogicalKeyboardKey.home, '2026-12-20');
      await move('2026-12-30', LogicalKeyboardKey.end, '2027-01-02');
    });

    testWidgets('Escape closes it and the focus goes back', (tester) async {
      await pump(tester);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('December 2026'), findsOneWidget);
      // Tab goes round inside: previous, next, the day, previous.
      for (var i = 0; i < 3; i++) {
        await _key(tester, LogicalKeyboardKey.tab);
      }
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('November 2026'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text('November 2026'), findsNothing);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('December 2026'), findsOneWidget);
    });

    // Chromium keeps the last focus the user gave when code moves the focus
    // (document.cc:6111-6115).
    testWidgets('opened by a press it shows no ring, by a key it does', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(
        find.text('Sat, Dec 26, 2026'),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(_halos(tester), 0);
      await _key(tester, LogicalKeyboardKey.escape);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('December 2026'), findsOneWidget);
      expect(_halos(tester), 1);
    });

    testWidgets('28px days, 8px between the weeks', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Sat, Dec 26, 2026'));
      await tester.pumpAndSettle();
      final a = tester.getCenter(find.text('15'));
      final b = tester.getCenter(find.text('16'));
      final below = tester.getCenter(find.text('22'));
      expect(b - a, const Offset(28, 0));
      expect(below - a, const Offset(0, 36));
      expect(
        _fill(tester, find.text('26')),
        isNot(_fill(tester, find.text('25'))),
      );
    });
  });

  group('a value the agent sends after an edit', () {
    /// A choice in each input, by pressing [pick] (and [open] first).
    for (final (component, props, first, next, open, pick, isShown)
        in <
          (
            String,
            Map<String, Object?>,
            Object,
            Object,
            String?,
            String,
            bool Function(WidgetTester tester),
          )
        >[
          (
            'Combobox',
            {'options': _cities},
            'lon',
            'rom',
            'London',
            'Paris',
            (tester) => find.text('Paris').evaluate().isNotEmpty,
          ),
          (
            'ButtonGroup',
            {'options': _cities},
            'lon',
            'rom',
            null,
            'Paris',
            (tester) => _isChecked(tester, 'Paris'),
          ),
          (
            'ChipSelect',
            {'options': _cities},
            ['lon'],
            ['rom'],
            null,
            'Paris',
            (tester) => _isToggled(tester, 'Paris'),
          ),
          (
            'Switch',
            {'label': 'Alerts'},
            false,
            false,
            null,
            'Alerts',
            (tester) => _isToggled(tester, 'Alerts'),
          ),
          (
            'DatePicker',
            {'label': 'Due'},
            '2026-01-05',
            '2026-01-20',
            'Mon, Jan 5, 2026',
            '14',
            (tester) => find.text('Wed, Jan 14, 2026').evaluate().isNotEmpty,
          ),
        ]) {
      testWidgets(
        '$component keeps the edit of a literal, and follows a path',
        (tester) async {
          final handle = tester.ensureSemantics();
          for (final bound in [false, true]) {
            final surfaces = await pumpComponents(
              tester,
              theme: _light,
              [
                _root(component, {...props, 'value': bound ? _bound : first}),
              ],
              data: {'v': first},
            );
            if (open != null) {
              await tester.tap(find.text(open));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text(pick).last);
            await tester.pumpAndSettle();
            expect(isShown(tester), isTrue, reason: 'bound: $bound');

            // A switch is off again in both: `false` was its first value.
            if (bound) {
              surfaces.setData('/v', next);
            } else {
              surfaces.apply([
                {
                  'version': '1.0',
                  'updateComponents': {
                    'surfaceId': testSurfaceId,
                    'components': [
                      _root(component, {
                        ...props,
                        'value': component == 'Switch' ? null : next,
                      }),
                    ],
                  },
                },
              ]);
            }
            await tester.pumpAndSettle();
            expect(isShown(tester), !bound, reason: 'bound: $bound');
            await tester.pumpWidget(const SizedBox());
          }
          handle.dispose();
        },
      );
    }
  });

  group('the popover', () {
    testWidgets('keeps clear of the keyboard of a phone', (tester) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpComponents(tester, theme: _light, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['space', 'field'],
        },
        {'id': 'space', 'component': 'Box', 'height': 70},
        {
          'id': 'field',
          'component': 'Combobox',
          'value': _bound,
          'options': _cities,
        },
      ]);
      await tester.tap(find.text('Search options'));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.text('Search options'));
      // Under its button, which is 280px down, while there is room.
      expect(tester.getTopLeft(find.text('London')).dy, greaterThan(280));

      // The keyboard comes up over the lower half, the button's too.
      tester.view.viewInsets = const FakeViewPadding(bottom: 560);
      await tester.pumpAndSettle();
      expect(button.top, greaterThan(240));
      for (final shown in [
        find.byType(EditableText),
        find.text('London').first,
      ]) {
        expect(tester.getRect(shown).bottom, lessThanOrEqualTo(240));
      }

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('London')).dy, greaterThan(280));
    });

    testWidgets('one never opened goes away without an error', (tester) async {
      await pumpComponents(tester, theme: _light, [
        _root('Combobox', {'options': _cities}),
      ]);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('all of them', () {
    final all = [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['a', 'b', 'c', 'd', 'e'],
      },
      {
        'id': 'a',
        'component': 'Combobox',
        'label': 'A label that is much longer than the room there is for it',
        'options': _cities,
      },
      {
        'id': 'b',
        'component': 'Switch',
        'label': 'Send me an email whenever something changes at all',
        'description': 'We send at most one a day, and never at night.',
      },
      {'id': 'c', 'component': 'DatePicker', 'label': 'When'},
      {
        'id': 'd',
        'component': 'ButtonGroup',
        'label': 'City',
        'options': _cities,
      },
      {
        'id': 'e',
        'component': 'ChipSelect',
        'label': 'Cities you know well enough to show a friend round',
        'value': ['lon', 'par'],
        'options': [
          ..._cities,
          {'value': 'x', 'label': 'A place with a very long name indeed'},
        ],
      },
    ];

    for (final (name, theme) in [
      ('playground light', _light),
      ('playground dark', _dark),
      ('standard', A2uiKitTheme.standard(Brightness.light)),
    ]) {
      testWidgets('320px at twice the text size, open too: $name', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpComponents(
          tester,
          all,
          width: 320,
          textScale: 2,
          theme: theme,
          brightness: theme.brightness,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Search options'));
        await tester.pumpAndSettle();
        expect(find.text('London'), findsWidgets);
        expect(tester.takeException(), isNull);
        await _key(tester, LogicalKeyboardKey.escape);
        await tester.ensureVisible(find.text('Pick a date'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pick a date'));
        await tester.pumpAndSettle();
        expect(find.text('Su'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('go away while open without an error', (tester) async {
      await pumpComponents(tester, all, theme: _light);
      await tester.tap(find.text('Search options'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      await pumpComponents(tester, all, theme: _light);
      await tester.tap(find.text('Pick a date'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
