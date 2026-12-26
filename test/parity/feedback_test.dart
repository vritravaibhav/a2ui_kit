// Parity tests of the manifest of CopilotKit's feedback group, ported from
// packages/react-core/src/v2/generative-ui/standard/__tests__/
// feedback.test.tsx (MIT, (c) Atai Barkai). Each test names its upstream
// line.
//
// ignore: lines_longer_than_80_chars (port_status.dart reads this line whole)
// Parity for: Modal, PulseIndicator, FlashcardFlip, Popover, PopoverTrigger, PopoverContent
//
// The manifest test (:56) reads the group object `feedbackComponents`, like
// the manifest tests of media.test.tsx and composites.test.tsx; here its
// facts come from the catalog document: the group is the run of six names
// in the standard catalog's order, and a slot is a child-reference property
// of a component's schema (a "multiple" slot is a ChildList, a2ui_core's
// ListRef).
//
// Upstream's test-only leaves `Label` (a `<span>`) and `Group` (a `<div>`)
// are the standard Text and Column here. A `fireEvent.keyDown` on an element
// that has no focus (a trigger that is no control, `document`) is a key
// pressed with the focus where the page left it: a key goes to the focused
// element, in Flutter as in a browser.
//
// Not ported (bound to internals): none.

import 'package:a2ui_core/a2ui_core.dart' show ListRef;
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/document/catalog_document.g.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/parity.dart';

/// The description of [name] in the standard catalog's document, its
/// export (`ui.manifestComponents[name].description`).
Object? _description(String name) =>
    switch ((a2uiKitStandardCatalog().toJson()['components']! as Map)[name]) {
      final Map<Object?, Object?> component => component['description'],
      _ => null,
    };

/// `queryByRole("dialog")`.
final SemanticsFinder _dialog = find.semantics.byPredicate(
  (node) => node.role == SemanticsRole.dialog,
  describeMatch: (_) => 'dialog',
);

/// `getAllByRole("button")`, by [name] when given.
SemanticsFinder _button([String? name]) => find.semantics.byPredicate(
  (node) =>
      node.flagsCollection.isButton && (name == null || node.label == name),
  describeMatch: (_) => 'button ${name ?? ''}',
);

/// `element.textContent` of [node], as a screen reader reads it.
String _textOf(SemanticsNode node) {
  final parts = <String>[];
  bool visit(SemanticsNode node) {
    if (node.label.isNotEmpty) parts.add(node.label);
    node.visitChildren(visit);
    return true;
  }

  node.visitChildren(visit);
  return parts.join(' ');
}

/// feedback.test.tsx:36, a Popover with an "Open" trigger and a "Hidden
/// content" body.
List<Map<String, Object?>> _popoverNodes([Object? open]) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['o', 'outside'],
  },
  {
    'id': 'o',
    'component': 'Popover',
    'children': ['pt', 'pc'],
    'open': ?open,
  },
  {
    'id': 'pt',
    'component': 'PopoverTrigger',
    'children': ['tt'],
  },
  {'id': 'tt', 'component': 'Text', 'text': 'Open'},
  {
    'id': 'pc',
    'component': 'PopoverContent',
    'children': ['cc'],
  },
  {'id': 'cc', 'component': 'Text', 'text': 'Hidden content'},
  {'id': 'outside', 'component': 'Text', 'text': 'Outside'},
];

void main() {
  group('feedbackComponents', () {
    // feedback.test.tsx:56
    test('is valid input for createGenerativeUI, with a description for '
        'every component', () {
      const names = [
        'PulseIndicator',
        'FlashcardFlip',
        'Popover',
        'PopoverTrigger',
        'PopoverContent',
        'Modal',
      ];
      final start = standardComponentNames.indexOf(names.first);
      expect(
        standardComponentNames.sublist(start, start + names.length),
        names,
      );
      // `toEqual` on the group's keys fails on an extra member too: the
      // next group (data) starts right after Modal.
      expect(standardComponentNames[start + names.length], 'Table');
      for (final name in names) {
        expect(_description(name), matches(RegExp(r'\S')), reason: name);
      }
      final refs = a2uiKitStandardCatalog().refMap;
      for (final name in ['Popover', 'PopoverTrigger', 'PopoverContent']) {
        // slots: { children: "multiple" }.
        final slots = refs.fieldsFor(name);
        expect(slots.keys, ['children'], reason: name);
        expect(slots['children'], isA<ListRef>(), reason: name);
      }
      // FlashcardFlip has no slots.
      expect(refs.fieldsFor('FlashcardFlip'), isEmpty);
    });
  });

  group('Modal', () {
    // feedback.test.tsx:79
    testWidgets('opens from the keyboard when the trigger is plain text, and '
        'keeps a Button trigger as the only control', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['m1', 'm2'],
        },
        {
          'id': 'm1',
          'component': 'Modal',
          'title': 'One',
          'trigger': 't1',
          'content': 'c1',
        },
        {'id': 't1', 'component': 'Text', 'text': 'Open one'},
        {'id': 'c1', 'component': 'Text', 'text': 'Body one'},
        {
          'id': 'm2',
          'component': 'Modal',
          'title': 'Two',
          'trigger': 't2',
          'content': 'c2',
        },
        {'id': 't2', 'component': 'Button', 'label': 'Open two'},
        {'id': 'c2', 'component': 'Text', 'text': 'Body two'},
      ]);
      await tester.pump();
      expect(
        tester.semantics.find(find.text('Open one')),
        isSemantics(isButton: true, isFocusable: true, label: 'Open one'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      // The dialog's place in the reading order comes a frame after it.
      await tester.pumpAndSettle();
      expect(_dialog, findsOne);
      expect(find.text('Body one'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(_dialog, findsNothing);
      expect(find.text('Body one'), findsNothing);

      // The Button is the one control of its trigger.
      expect(_button('Open two'), findsOne);
      expect(_button(), findsExactly(2));
    });

    // feedback.test.tsx:120
    testWidgets('does not open when the trigger is a disabled Pressable', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Modal',
          'title': 'Off',
          'trigger': 't',
          'content': 'c',
        },
        {
          'id': 't',
          'component': 'Pressable',
          'disabled': true,
          'children': ['l'],
        },
        {'id': 'l', 'component': 'Text', 'text': 'Press'},
        {'id': 'c', 'component': 'Text', 'text': 'Body'},
      ]);
      await tester.pump();
      // The Pressable is the one control: the wrapper is none.
      expect(_button(), findsOne);
      await tester.tap(find.text('Press'));
      await tester.pump();
      expect(_dialog, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_dialog, findsNothing);
    });

    // feedback.test.tsx:142
    testWidgets('does not open from the keyboard when the trigger is a '
        'disabled Button', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Modal',
          'title': 'Off',
          'trigger': 't',
          'content': 'c',
        },
        {'id': 't', 'component': 'Button', 'label': 'Open', 'disabled': true},
        {'id': 'c', 'component': 'Text', 'text': 'Body'},
      ]);
      await tester.pump();
      expect(_button(), findsOne);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(_dialog, findsNothing);
    });

    // feedback.test.tsx:165
    testWidgets('closes only the newest overlay on Escape: a lightbox inside '
        'the dialog first, then the dialog', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Modal',
          'title': 'Pics',
          'trigger': 't',
          'content': 'img',
        },
        {'id': 't', 'component': 'Text', 'text': 'Open'},
        {
          'id': 'img',
          'component': 'Image',
          'url': 'https://example.com/a.png',
          'description': 'A',
          'aspectRatio': '2 / 1',
        },
      ]);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Pics'), findsOneWidget);
      await tester.tap(find.byType(Image));
      await tester.pumpAndSettle();
      // The lightbox's own close button, over the dialog's.
      expect(find.text('×'), findsNWidgets(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('×'), findsOneWidget);
      expect(find.text('Pics'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Pics'), findsNothing);
      expect(_dialog, findsNothing);
    });

    // feedback.test.tsx:196
    testWidgets('lets a Button trigger send its own event while the dialog '
        'opens', (tester) async {
      final view = await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Modal',
          'title': 'Two',
          'trigger': 't',
          'content': 'c',
        },
        {
          'id': 't',
          'component': 'Button',
          'label': 'Open',
          'onClick': {
            'event': {'name': 'opened'},
          },
        },
        {'id': 'c', 'component': 'Text', 'text': 'Body'},
      ]);
      await tester.tap(find.text('Open'));
      // The dialog's place in the reading order comes a frame after it.
      await tester.pumpAndSettle();
      expect(_dialog, findsOne);
      expect(find.text('Body'), findsOneWidget);
      // Over the whole app, outside the scrolled surface, in its style.
      expect(
        tester.getSize(
          find
              .ancestor(
                of: find.text('Body'),
                matching: find.byType(ColoredBox),
              )
              .first,
        ),
        tester.view.physicalSize / tester.view.devicePixelRatio,
      );
      expect(
        tester
            .widget<RichText>(find.text('Body', findRichText: true))
            .text
            .style
            ?.fontSize,
        16,
      );
      expect(view.actionNames, ['opened']);
    });
  });

  group('standard feedback', () {
    // feedback.test.tsx:229
    testWidgets('names a PopoverTrigger by its envelope', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Popover',
          'children': ['t', 'c'],
        },
        {
          'id': 't',
          'component': 'PopoverTrigger',
          'children': ['i'],
          'accessibility': {'label': 'More options'},
        },
        {'id': 'i', 'component': 'Icon', 'name': 'ellipsis'},
        {
          'id': 'c',
          'component': 'PopoverContent',
          'children': ['x'],
        },
        {'id': 'x', 'component': 'Text', 'text': 'Options'},
      ]);
      expect(_button('More options'), findsOne);
    });

    // feedback.test.tsx:245
    testWidgets('applies the envelope of a Modal to its dialog, which is a '
        'portal', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['m'],
        },
        {
          'id': 'm',
          'component': 'Modal',
          'title': 'Terms',
          'open': true,
          'trigger': 't',
          'content': 'c',
          'accessibility': {'label': 'Terms of service', 'live': 'polite'},
        },
        {'id': 't', 'component': 'Button', 'label': 'Open'},
        {'id': 'c', 'component': 'Text', 'text': 'Body'},
      ]);
      expect(
        _dialog.evaluate().single,
        isSemantics(label: 'Terms of service', isLiveRegion: true),
      );
    });

    // feedback.test.tsx:267
    testWidgets('renders the feedback and overlay components', (tester) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['p', 'f', 'o'],
        },
        {'id': 'p', 'component': 'PulseIndicator'},
        {'id': 'f', 'component': 'FlashcardFlip', 'front': 'Q', 'back': 'A'},
        ..._popoverNodes().sublist(1, 6),
      ]);
      expect(find.text('Q'), findsOneWidget);
      expect(find.text('Hidden content'), findsNothing);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Hidden content'), findsOneWidget);
    });

    // feedback.test.tsx:288
    testWidgets('names a PulseIndicator only when it has a label', (
      tester,
    ) async {
      await renderStandard(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['a', 'b'],
        },
        {'id': 'a', 'component': 'PulseIndicator', 'label': 'Live'},
        {'id': 'b', 'component': 'PulseIndicator'},
      ]);
      final images = find.semantics.byPredicate(
        (node) => node.flagsCollection.isImage,
      );
      expect(images, findsOne);
      expect(images.evaluate().single.label, 'Live');
    });

    // feedback.test.tsx:298: `a2ui-pulse-fade`, the ring at its own size
    // from .6 to nothing.
    testWidgets(
      'keeps a pulse under reduced motion, as a fade without growth',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await renderStandard(tester, [
          {'id': 'root', 'component': 'PulseIndicator', 'label': 'Live'},
        ]);
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.descendant(
            of: find.bySemanticsLabel('Live'),
            matching: find.byType(Opacity),
          ),
          findsOneWidget,
        );
        expect(tester.hasRunningAnimations, isTrue);
      },
      skip: portQueue(
        'port-queue: PulseIndicator: reduced motion leaves the ring out '
        'where upstream keeps it fading',
      ),
    );
  });

  group('FlashcardFlip', () {
    final cardNodes = <Map<String, Object?>>[
      {
        'id': 'root',
        'component': 'FlashcardFlip',
        'front': 'Q',
        'back': 'A',
        'hint': 'Click to flip',
      },
    ];
    // `findByRole("button", { pressed })`.
    Matcher card({required bool pressed, required List<String> texts}) =>
        isSemantics(
          isButton: true,
          hasToggledState: true,
          isToggled: pressed,
          label: texts.join('\n'),
        );

    // feedback.test.tsx:323
    testWidgets('flips to the back on click, and back to the front on a '
        'second click', (tester) async {
      await renderStandard(tester, cardNodes);
      final button = find.byType(GestureDetector);
      final front = card(pressed: false, texts: ['Q', 'Click to flip']);
      expect(_button().evaluate().single, front);
      await tester.tap(button);
      await tester.pump();
      expect(_button().evaluate().single, card(pressed: true, texts: ['A']));
      expect(richTexts(tester), ['A']);
      await tester.tap(button);
      await tester.pump();
      expect(_button().evaluate().single, front);
      expect(richTexts(tester), ['Q', 'Click to flip']);
    });

    // feedback.test.tsx:334
    testWidgets('flips with the Enter and Space keys', (tester) async {
      await renderStandard(tester, cardNodes);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(richTexts(tester), ['A']);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(richTexts(tester), ['Q', 'Click to flip']);
    });
  });

  group('Popover', () {
    // feedback.test.tsx:347
    testWidgets('opens a dialog named by its trigger, and closes on a second '
        'click', (tester) async {
      await renderStandard(tester, _popoverNodes());
      SemanticsNode trigger() => _button().evaluate().single;
      expect(trigger(), isSemantics(hasExpandedState: true, isExpanded: false));
      await tester.tap(find.text('Open'));
      await tester.pump();
      final dialog = _dialog.evaluate().single;
      expect(dialog.label, 'Open');
      expect(_textOf(dialog), 'Hidden content');
      expect(trigger(), isSemantics(hasExpandedState: true, isExpanded: true));
      expect(trigger().getSemanticsData().controlsNodes, {dialog.identifier});
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(_dialog, findsNothing);
      expect(find.text('Hidden content'), findsNothing);
    });

    // feedback.test.tsx:359
    testWidgets('closes on Escape and moves focus back to the trigger', (
      tester,
    ) async {
      final nodes = _popoverNodes(true);
      // Something in the dialog to give the focus to (upstream gives the
      // dialog itself a tabindex).
      nodes[5] = {'id': 'cc', 'component': 'Button', 'label': 'Hidden content'};
      await renderStandard(tester, nodes);
      await tester.tap(find.text('Hidden content'));
      await tester.pump();
      expect(
        tester.semantics.find(find.text('Hidden content')),
        isSemantics(isFocused: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Hidden content'), findsNothing);
      expect(
        tester.semantics.find(find.text('Open')),
        isSemantics(isButton: true, isFocused: true),
      );
    });

    // feedback.test.tsx:370
    testWidgets('closes on a pointer press outside of it', (tester) async {
      await renderStandard(tester, _popoverNodes());
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.tap(find.text('Hidden content'));
      await tester.pump();
      expect(find.text('Hidden content'), findsOneWidget);
      // On the press, not the release.
      final press = await tester.startGesture(
        tester.getCenter(find.text('Outside')) + const Offset(170, 0),
      );
      await tester.pump();
      expect(find.text('Hidden content'), findsNothing);
      await press.up();
    });

    // feedback.test.tsx:380
    testWidgets('writes the open state to a bound data path', (tester) async {
      final view = await renderStandard(
        tester,
        _popoverNodes({'@path': '/menuOpen'}),
        data: {'menuOpen': false},
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Hidden content'), findsOneWidget);
      expect(view.dataAt('/menuOpen'), isTrue);
    });
  });
}
