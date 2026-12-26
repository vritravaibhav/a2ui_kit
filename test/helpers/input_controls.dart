// How a test uses the inputs that upstream's tests drive with
// `fireEvent.change(input, { target: { value } })`: a range input is
// pressed where its thumb has the value, and a date or a time input is
// chosen in the Material picker its field opens (a documented difference).

import 'package:a2ui_kit/src/foundation/interaction/form_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rectangle of [node] on screen, in logical pixels.
Rect rectOfNode(WidgetTester tester, SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? at = node;
  while (at != null) {
    final transform = at.transform;
    if (transform != null) rect = MatrixUtils.transformRect(transform, rect);
    at = at.parent;
  }
  final ratio = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    rect.left / ratio,
    rect.top / ratio,
    rect.right / ratio,
    rect.bottom / ratio,
  );
}

/// The slider named [name] (any slider when null): upstream's
/// `input[type="range"]`.
SemanticsFinder rangeInput([String? name]) => find.semantics.byPredicate(
  (node) =>
      node.flagsCollection.isSlider && (name == null || node.label == name),
  describeMatch: (_) => 'sliders named "$name"',
);

/// The one node [finder] finds.
SemanticsNode singleNode(SemanticsFinder finder) {
  expect(finder, findsOne);
  return finder.evaluate().single;
}

/// Where the thumb of [slider] is centred while it holds [value], from
/// [min] to [max]: a 20px thumb, 2px inside the track's ends.
Offset thumbCentre(
  WidgetTester tester,
  SemanticsNode slider,
  double value, {
  double min = 0,
  double max = 100,
}) {
  final rect = rectOfNode(tester, slider);
  final along = (value - min) / (max - min);
  return Offset(rect.left + 12 + along * (rect.width - 24), rect.center.dy);
}

/// The date or time field named [name]: upstream's
/// `getByLabelText(name)` of an `input[type="date"]` or `[type="time"]`,
/// here a button whose value is the date or time as the locale writes it.
SemanticsFinder dateTimeField(String name) => find.semantics.byPredicate(
  (node) => node.flagsCollection.isButton && node.label == name,
  describeMatch: (_) => 'date and time fields named "$name"',
);

/// What the date or time field named [name] shows as its value ("" while it
/// is empty).
String dateTimeValue(String name) => singleNode(dateTimeField(name)).value;

/// Opens the picker of the date or time field named [name].
Future<void> openDateTimeField(WidgetTester tester, String name) async {
  final node = singleNode(dateTimeField(name));
  await tester.tapAt(rectOfNode(tester, node).center);
  await tester.pumpAndSettle();
}

/// Types [date], as the locale en_US writes it (`10/23/2026`), into the date
/// picker of the field named [name] and confirms it.
Future<void> chooseDate(WidgetTester tester, String name, String date) async {
  await openDateTimeField(tester, name);
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.byType(TextField),
    ),
    date,
  );
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Types the time [hour]:[minute] [period] (`2`, `30`, `PM`) into the time
/// picker of the field named [name] and confirms it.
Future<void> chooseTime(
  WidgetTester tester,
  String name,
  String hour,
  String minute,
  String period,
) async {
  await openDateTimeField(tester, name);
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  final fields = find.descendant(
    of: find.byType(TimePickerDialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(fields.first, hour);
  await tester.enterText(fields.last, minute);
  await tester.tap(find.text(period));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Empties the date or time field named [name] with Backspace: upstream's
/// change to "". Its picker, which the tap that focuses it opens, is closed
/// with Escape first.
Future<void> emptyDateTimeField(WidgetTester tester, String name) async {
  await openDateTimeField(tester, name);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
  await tester.pumpAndSettle();
}

/// The controller of the one Form on screen.
A2uiFormController formController(WidgetTester tester) =>
    tester.widget<A2uiFormScope>(find.byType(A2uiFormScope)).controller;

/// The validation message of each field of the one Form on screen, in tree
/// order, null for a valid one: upstream's `input.validationMessage`.
List<String?> validationMessages(WidgetTester tester) => [
  for (final field in formController(tester).fields) field.validationMessage,
];

/// Upstream's `form.checkValidity()` of the one Form on screen.
bool checkValidity(WidgetTester tester) =>
    validationMessages(tester).every((message) => message == null);
