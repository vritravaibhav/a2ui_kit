// Widget tests of the standard DateTimeInput, after CopilotKit's react-core
// standard/inputs.tsx (:595-:960), and tests of the date format it uses.
// The messages of its constraints and the locales' date formats are
// Chromium 159's, as measured there.

import 'dart:ui' show Tristate;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/format/date_time.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/input_controls.dart';
import '../helpers/parity.dart';

const Map<String, Object?> _bound = {'@path': '/value'};

Map<String, Object?> _input(Map<String, Object?> props, {String id = 'root'}) =>
    {
      'id': id,
      'component': 'DateTimeInput',
      'label': 'When',
      'value': _bound,
      ...props,
    };

const Map<String, Object?> _both = {'enableDate': true, 'enableTime': true};

/// The input inside a Form with a submit Button.
List<Map<String, Object?>> _form(Map<String, Object?> props) => [
  {
    'id': 'root',
    'component': 'Form',
    'children': ['when', 'send'],
    'onSubmit': {
      'event': {'name': 'submit'},
    },
  },
  _input(props, id: 'when'),
  {'id': 'send', 'component': 'Button', 'label': 'Send', 'submit': true},
];

List<String> _alertTexts() => [
  for (final node in alerts().evaluate()) node.label,
];

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

bool _ringShows(WidgetTester tester) => tester
    .widgetList<FocusRing>(find.byType(FocusRing))
    .any((ring) => ring.visible);

/// The texts of the options in the open list of times.
List<String?> _menuTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(MenuItemButton),
      matching: find.byType(Text),
    ),
  ))
    text.data,
];

void main() {
  group('formatShortDateTime', () {
    final at = DateTime.utc(2026, 10, 23, 14, 30);
    // `new Intl.DateTimeFormat(locale, { dateStyle, timeStyle })` as
    // upstream calls it, in Chromium 159: the date, the time, and both.
    for (final (locale, date, time, both) in [
      ('en-US', 'Fri, Oct 23, 2026', '2:30 PM', 'Fri, Oct 23, 2026, 2:30 PM'),
      ('en-GB', 'Fri, 23 Oct 2026', '14:30', 'Fri, 23 Oct 2026, 14:30'),
      ('de', 'Fr., 23. Okt. 2026', '14:30', 'Fr., 23. Okt. 2026, 14:30'),
      ('de-DE', 'Fr., 23. Okt. 2026', '14:30', 'Fr., 23. Okt. 2026, 14:30'),
      ('fr-FR', 'ven. 23 oct. 2026', '14:30', 'ven. 23 oct. 2026, 14:30'),
      ('ja-JP', '2026年10月23日(金)', '14:30', '2026年10月23日(金) 14:30'),
      ('es-ES', 'vie, 23 oct 2026', '14:30', 'vie, 23 oct 2026, 14:30'),
      (
        'hi-IN',
        'शुक्र, 23 अक्टू॰ 2026',
        '2:30 pm',
        'शुक्र, 23 अक्टू॰ 2026, 2:30 pm',
      ),
      ('ko-KR', '2026년 10월 23일 (금)', '오후 2:30', '2026년 10월 23일 (금) 오후 2:30'),
      (
        'ar',
        'الجمعة، 23 أكتوبر 2026',
        '2:30 م',
        'الجمعة، 23 أكتوبر 2026، 2:30 م',
      ),
      ('zh-CN', '2026年10月23日周五', '14:30', '2026年10月23日周五 14:30'),
    ]) {
      test('writes $locale as Chromium does', () {
        expect(
          formatShortDateTime(at, date: true, time: false, locale: locale),
          date,
        );
        expect(
          formatShortDateTime(at, date: false, time: true, locale: locale),
          time,
        );
        expect(
          formatShortDateTime(at, date: true, time: true, locale: locale),
          both,
        );
      });
    }

    test('counts Gregorian years in th, where Chromium writes 2569 '
        '(a documented difference)', () {
      expect(
        formatShortDateTime(at, date: true, time: false, locale: 'th'),
        'ศุกร์ 23 ต.ค. 2026',
      );
    });

    test('an unknown locale is written as en-US', () {
      for (final locale in ['', 'xx-YY', 'not a locale']) {
        expect(
          formatShortDateTime(at, date: true, time: false, locale: locale),
          'Fri, Oct 23, 2026',
          reason: locale,
        );
      }
    });
  });

  group('DateTimeInput', () {
    Future<ParitySurface> render(
      WidgetTester tester,
      Map<String, Object?> props, {
      Object? value = '',
    }) => renderStandard(tester, [_input(props)], data: {'value': value});

    for (final (props, dates, times) in <(Map<String, Object?>, int, int)>[
      ({}, 1, 0),
      ({'enableDate': true}, 1, 0),
      ({'enableTime': true}, 0, 1),
      ({'enableDate': false, 'enableTime': true}, 0, 1),
      (_both, 1, 1),
      // Neither: a date, as upstream.
      ({'enableDate': false}, 1, 0),
      ({'enableDate': false, 'enableTime': false}, 1, 0),
    ]) {
      testWidgets('$props asks for ${dates == 1 ? 'a date' : ''}'
          '${dates + times == 2 ? ' and ' : ''}${times == 1 ? 'a time' : ''}', (
        tester,
      ) async {
        await render(tester, props);
        expect(find.text('mm/dd/yyyy'), findsNWidgets(dates));
        expect(find.text('--:--'), findsNWidgets(times));
      });
    }

    testWidgets('the fields share the width: 10em and 8em grow alike, 8px '
        'apart, and wrap when they do not fit', (tester) async {
      Rect rect(String name) =>
          rectOfNode(tester, singleNode(dateTimeField(name)));
      await render(tester, _both);
      // 360 - 8 - 160 - 128 = 64, half to each.
      expect(rect('Date').width, 192);
      expect(rect('Time').width, 160);
      expect(rect('Time').left, 200);
      expect(rect('Date').height, 40);
      await tester.pumpWidget(const SizedBox());
      await renderStandard(
        tester,
        [_input(_both)],
        data: {'value': ''},
        width: 280,
      );
      expect(rect('Time').top, rect('Date').bottom + 8);
      expect((rect('Date').width, rect('Time').width), (280, 280));
    });

    for (final (value, props, text) in <(String, Map<String, Object?>, String)>[
      ('2026-10-23', {}, '10/23/2026'),
      // An input's own value is empty for what is no date or time.
      ('2026-02-30', {}, ''),
      ('0000-01-01', {}, ''),
      ('2026-10-23 ', {}, ''),
      ('soon', {}, ''),
      ('14:30', {'enableTime': true}, '2:30 PM'),
      ('00:05', {'enableTime': true}, '12:05 AM'),
      ('14:30:15', {'enableTime': true}, '2:30:15 PM'),
      ('24:00', {'enableTime': true}, ''),
      ('9:05', {'enableTime': true}, ''),
    ]) {
      testWidgets('shows "$value" as "$text"', (tester) async {
        await render(tester, props, value: value);
        expect(dateTimeValue('When'), text);
      });
    }

    testWidgets('Enter and Space open the picker; Cancel and the same date '
        'write nothing', (tester) async {
      final view = await render(tester, {}, value: '2026-10-23');
      await _key(tester, LogicalKeyboardKey.tab);
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
        await _key(tester, key);
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        // Named by the field.
        expect(
          tester
              .widget<DatePickerDialog>(find.byType(DatePickerDialog))
              .helpText,
          'When',
        );
        await tester.tap(
          find.text(key == LogicalKeyboardKey.enter ? 'Cancel' : 'OK'),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsNothing);
      }
      // Nothing was written: the agent can still change it.
      await view.update([agentWrite('/value', '2026-11-02')]);
      expect(dateTimeValue('When'), '11/02/2026');
    });

    for (final key in [
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
    ]) {
      testWidgets('${key.keyLabel} empties it', (tester) async {
        final view = await render(tester, {}, value: '2026-10-23');
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, key);
        expect(view.dataAt('/value'), '');
        expect(find.text('mm/dd/yyyy'), findsOneWidget);
      });
    }

    testWidgets('picks a day in the calendar and a time on the dial', (
      tester,
    ) async {
      final view = await render(tester, _both, value: '2026-10-23T09:00');
      await openDateTimeField(tester, 'Date');
      await tester.tap(find.text('9'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(view.dataAt('/value'), '2026-10-09T09:00');
      await openDateTimeField(tester, 'Time');
      await tester.tap(find.text('PM'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(view.dataAt('/value'), '2026-10-09T21:00');
    });

    testWidgets('the picker opens on the nearest day in bounds, and refuses '
        'one out of them', (tester) async {
      final view = await render(tester, {
        'min': '2030-05-10',
        'max': '2030-05-20',
      });
      await openDateTimeField(tester, 'When');
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.initialDate, DateTime(2030, 5, 10));
      await tester.tap(find.text('21'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // The day out of bounds is off: the first one stays chosen.
      expect(view.dataAt('/value'), '2030-05-10');
    });

    // Chromium 159's messages.
    for (final (props, value, message)
        in <(Map<String, Object?>, String, String?)>[
          ({'required': true}, '', 'Please fill out this field.'),
          ({}, '', null),
          (
            {'min': '2026-10-24'},
            '2026-10-23',
            'Value must be 10/24/2026 or later.',
          ),
          ({'min': '2026-10-23'}, '2026-10-23', null),
          (
            {'max': '2026-10-22'},
            '2026-10-23',
            'Value must be 10/22/2026 or earlier.',
          ),
          ({'max': '2026-10-23'}, '2026-10-23', null),
          (
            {'min': '2026-10-22', 'max': '2026-10-22'},
            '2026-10-23',
            'Value must be 10/22/2026.',
          ),
          (
            {'min': '2026-10-25', 'max': '2026-10-20'},
            '2026-10-23',
            'Minimum date (10/25/2026) must come before Maximum date '
                '(10/20/2026).',
          ),
          (
            {'enableTime': true, 'min': '09:00'},
            '08:59',
            'Value must be 9:00 AM or later.',
          ),
          (
            {'enableTime': true, 'max': '17:00'},
            '17:01',
            'Value must be 5:00 PM or earlier.',
          ),
          // A range over midnight.
          ({'enableTime': true, 'min': '22:00', 'max': '02:00'}, '01:00', null),
          (
            {'enableTime': true, 'min': '22:00', 'max': '02:00'},
            '12:00',
            'Value must be between 10:00 PM and 2:00 AM.',
          ),
          (
            {'enableTime': true},
            '14:30:15',
            'Please enter a valid value. The two nearest valid values are '
                '2:30 PM and 2:31 PM.',
          ),
          (
            {'enableTime': true},
            '23:59:30',
            'Please enter a valid value. The nearest valid value is 11:59 PM.',
          ),
          ({'required': true, 'disabled': true}, '', null),
        ]) {
      testWidgets('in a Form, "$value" with $props is '
          '${message ?? 'valid'}', (tester) async {
        final view = await renderStandard(
          tester,
          _form(props),
          data: {'value': value},
        );
        expect(validationMessages(tester), [message]);
        await tester.tap(find.text('Send'));
        await tester.pump();
        expect(view.actionNames, [if (message == null) 'submit']);
        expect(_alertTexts(), [?message]);
      });
    }

    testWidgets('a value that fits clears the message, and the Form submits', (
      tester,
    ) async {
      final view = await renderStandard(
        tester,
        _form({'required': true}),
        data: {'value': ''},
      );
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(_alertTexts(), ['Please fill out this field.']);
      // The first invalid field has the focus.
      expect(
        singleNode(dateTimeField('When')).flagsCollection.isFocused,
        Tristate.isTrue,
      );
      await chooseDate(tester, 'When', '10/23/2026');
      expect(_alertTexts(), isEmpty);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(view.actionNames, ['submit']);
    });

    testWidgets('half a date and time asks for the other half', (tester) async {
      await renderStandard(
        tester,
        _form(_both),
        data: {'value': '2026-10-23T14:30'},
      );
      await emptyDateTimeField(tester, 'Date');
      expect(validationMessages(tester), ['Pick a date too', null]);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(_alertTexts(), ['Pick a date too']);
    });

    testWidgets('Clear shows only while there is a value, and empties half of '
        'one too', (tester) async {
      final view = await render(tester, {..._both, 'clearable': true});
      final clear = find.semantics.byLabel('Clear');
      expect(clear, findsNothing);
      await chooseDate(tester, 'Date', '10/23/2026');
      expect(clear, findsOne);
      await tester.tap(find.text('×'));
      await tester.pump();
      expect(clear, findsNothing);
      expect(dateTimeValue('Date'), '');
      expect(view.dataAt('/value'), '');
    });

    testWidgets('disabled: greyed out, and it does not open; Clear still '
        'works, as upstream (BUG(port))', (tester) async {
      final view = await render(tester, {
        'disabled': true,
        'clearable': true,
      }, value: '2026-10-23');
      await openDateTimeField(tester, 'When');
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(
        singleNode(dateTimeField('When')).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      expect(
        tester
            .widgetList<Opacity>(find.byType(Opacity))
            .map((opacity) => opacity.opacity),
        [.5],
      );
      await tester.tap(find.text('×'));
      await tester.pump();
      expect(view.dataAt('/value'), '');
    });

    testWidgets('the value in words stands under it, in the locale of the '
        'catalog, and is the hint of the field', (tester) async {
      await render(tester, {}, value: '2026-10-23');
      expect(find.text('Fri, Oct 23, 2026'), findsOneWidget);
      expect(singleNode(dateTimeField('When')).hint, 'Fri, Oct 23, 2026');
      await tester.pumpWidget(const SizedBox());
      await renderStandard(
        tester,
        [
          _input({'enableTime': true, 'timeStep': 720}),
        ],
        data: {'value': '12:00'},
        options: const A2uiKitOptions(
          look: A2uiKitLook.standard,
          locale: 'de-DE',
        ),
      );
      expect(find.text('12:00'), findsNWidgets(2));
      expect(find.text('12:00 PM'), findsNothing);
    });

    testWidgets('timeStep lists the times, keeps one that is off step, and '
        'writes "" for its first option', (tester) async {
      final view = await render(tester, {
        'enableTime': true,
        'timeStep': 720,
        'placeholder': 'Any time',
      }, value: '09:45:30');
      expect(find.byType(MenuAnchor), findsOneWidget);
      expect(dateTimeValue('When'), '9:45 AM');
      await tester.tap(find.byType(MenuAnchor));
      await tester.pumpAndSettle();
      expect(_menuTexts(tester), [
        'Any time',
        '12:00 AM',
        '9:45 AM',
        '12:00 PM',
      ]);
      await tester.tap(find.widgetWithText(MenuItemButton, 'Any time'));
      await tester.pumpAndSettle();
      expect(view.dataAt('/value'), '');
      await tester.tap(find.byType(MenuAnchor));
      await tester.pumpAndSettle();
      // The off-step time is gone with the value.
      expect(_menuTexts(tester), ['Any time', '12:00 AM', '12:00 PM']);
    });

    testWidgets('a list of times holds a Form back while it is required and '
        'empty', (tester) async {
      await renderStandard(
        tester,
        _form({'enableTime': true, 'timeStep': 60, 'required': true}),
        data: {'value': ''},
      );
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(_alertTexts(), ['Please select an item in the list.']);
    });

    testWidgets('a bound timeStep of 0 is no step: the fallback, as upstream', (
      tester,
    ) async {
      await render(tester, {'enableTime': true, 'timeStep': _bound}, value: 0);
      expect(find.byType(MenuAnchor), findsNothing);
      expect(
        find.textContaining('Couldn’t display this part: invalid props ('),
        findsOneWidget,
      );
    });

    testWidgets('the envelope names one field, and the group of two', (
      tester,
    ) async {
      const envelope = {
        'accessibility': {'label': 'Pickup time', 'description': 'Local time'},
      };
      await render(tester, envelope);
      expect(singleNode(dateTimeField('Pickup time')).hint, 'Local time');
      await tester.pumpWidget(const SizedBox());
      await renderStandard(
        tester,
        [
          {
            'id': 'root',
            'component': 'DateTimeInput',
            'value': _bound,
            ..._both,
            ...envelope,
          },
        ],
        data: {'value': ''},
      );
      expect(dateTimeField('Date'), findsOne);
      expect(dateTimeField('Pickup time'), findsNothing);
      expect(find.semantics.byLabel('Pickup time'), findsAny);
    });

    testWidgets('the placeholder names a field with no label', (tester) async {
      await renderStandard(tester, [
        {'id': 'root', 'component': 'DateTimeInput', 'placeholder': 'Birthday'},
      ]);
      expect(dateTimeField('Birthday'), findsOne);
      // A browser's date input never shows it.
      expect(find.text('Birthday'), findsNothing);
    });

    testWidgets('a literal value keeps an edit', (tester) async {
      await renderStandard(tester, [
        _input({'value': '2026-10-23'}),
      ]);
      await chooseDate(tester, 'When', '11/02/2026');
      expect(dateTimeValue('When'), '11/02/2026');
    });

    testWidgets('a check shows once it was left, and makes it invalid', (
      tester,
    ) async {
      await render(tester, {
        'checks': [
          {
            'condition': {
              '@call': 'required',
              'args': {'value': _bound},
            },
            'message': 'Pick a day',
          },
        ],
      });
      expect(_alertTexts(), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_alertTexts(), isEmpty);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(_alertTexts(), ['Pick a day']);
      expect(
        singleNode(dateTimeField('When')).validationResult,
        SemanticsValidationResult.invalid,
      );
      await chooseDate(tester, 'When', '10/23/2026');
      expect(_alertTexts(), isEmpty);
    });

    testWidgets('a mouse press focuses it; its ring shows for the keyboard', (
      tester,
    ) async {
      await render(tester, {'clearable': true}, value: '2026-10-23');
      // Clear takes the focus from a mouse with no ring.
      final press = await tester.startGesture(
        tester.getCenter(find.text('×')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(
        singleNode(find.semantics.byLabel('Clear')).flagsCollection.isFocused,
        Tristate.isTrue,
      );
      expect(_ringShows(tester), isFalse);
      await press.cancel();
      await _key(tester, LogicalKeyboardKey.shiftLeft);
      expect(_ringShows(tester), isTrue);
      await tester.pumpWidget(const SizedBox());
      await render(tester, {});
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_ringShows(tester), isTrue);
    });

    testWidgets('with reduced motion the picker shows at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await render(tester, {});
      await tester.tapAt(
        rectOfNode(tester, singleNode(dateTimeField('When'))).center,
      );
      await tester.pump();
      await tester.pump();
      final fade = find.ancestor(
        of: find.byType(DatePickerDialog),
        matching: find.byType(FadeTransition),
      );
      expect([
        for (final transition in tester.widgetList<FadeTransition>(fade))
          transition.opacity.value,
      ], everyElement(1));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('both pickers fit a 320px screen at text scale 2', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await renderStandard(
        tester,
        [_input(_both)],
        data: {'value': '2026-10-23T14:30'},
        width: 320,
        textScale: 2,
      );
      for (final (name, picker) in [
        ('Date', DatePickerDialog),
        ('Time', TimePickerDialog),
      ]) {
        await openDateTimeField(tester, name);
        expect(find.byType(picker), findsOneWidget);
        expect(tester.takeException(), isNull, reason: name);
        await _key(tester, LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(picker), findsNothing);
      }
    });

    testWidgets('a surface that goes away while the picker is open writes '
        'nothing', (tester) async {
      final view = await render(tester, {}, value: '2026-10-23');
      await openDateTimeField(tester, 'When');
      await view.update([
        agentComponents([
          {'id': 'root', 'component': 'Text', 'text': 'Gone'},
        ]),
      ]);
      await tester.pumpAndSettle();
      if (find.text('OK').evaluate().isNotEmpty) {
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Gone'), findsOneWidget);
      expect(view.dataAt('/value'), '2026-10-23');
    });
  });
}
