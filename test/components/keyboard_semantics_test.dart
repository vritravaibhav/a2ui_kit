// Tab tells a screen reader where it is: each control that names itself is
// the one semantics node with the name, the tap and the keyboard's focus,
// as a `<button>` or an `<a>` is. And what a control says or does as its
// component goes away under a finger.

import 'dart:ui' show Tristate;

import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../goldens/chart_samples.dart';
import '../helpers/harness.dart';

const Map<String, Object?> _event = {
  'event': {'name': 'go'},
};

/// The controls, by what they are called: their component, and the name the
/// node has.
const List<(String, List<Map<String, Object?>>, String)> _controls = [
  (
    'Link',
    [
      {
        'id': 'root',
        'component': 'Link',
        'text': 'Docs',
        'href': 'https://example.com',
      },
    ],
    'Docs (opens in a new tab)',
  ),
  (
    'LinkCard',
    [
      {
        'id': 'root',
        'component': 'LinkCard',
        'title': 'Docs',
        'href': 'https://example.com',
      },
    ],
    'Docs',
  ),
  (
    'LinkCard with onClick',
    [
      {
        'id': 'root',
        'component': 'LinkCard',
        'title': 'Docs',
        'href': 'https://example.com',
        'onClick': _event,
      },
    ],
    'Docs',
  ),
  (
    'Citation',
    [
      {
        'id': 'root',
        'component': 'Citation',
        'label': '1',
        'title': 'Docs',
        'url': 'https://example.com',
      },
    ],
    'Source 1',
  ),
  (
    "VideoEmbed's link",
    [
      {
        'id': 'root',
        'component': 'VideoEmbed',
        'url': 'https://youtu.be/dQw4w9WgXcQ',
        'title': 'Talk',
      },
    ],
    'Talk',
  ),
  (
    "a Carousel's arrow",
    [
      {
        'id': 'root',
        'component': 'Carousel',
        'children': ['a', 'b', 'c'],
      },
      {
        'id': 'a',
        'component': 'CarouselItem',
        'width': 80,
        'children': ['t'],
      },
      {
        'id': 'b',
        'component': 'CarouselItem',
        'width': 80,
        'children': ['t'],
      },
      {
        'id': 'c',
        'component': 'CarouselItem',
        'width': 80,
        'children': ['t'],
      },
      {'id': 't', 'component': 'Text', 'text': 'Slide'},
    ],
    'Next',
  ),
];

/// The nodes a screen reader finds the keyboard's focus on.
List<SemanticsNode> _focused() => find.semantics
    .byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue)
    .evaluate()
    .toList();

void main() {
  group('Tab reaches the control a screen reader names', () {
    setUp(() => debugKitIsWebOverride = false);
    tearDown(() => debugKitIsWebOverride = null);

    for (final (name, components, label) in _controls) {
      testWidgets(name, (tester) async {
        await pumpComponents(tester, components);
        await tester.pumpAndSettle();
        for (var i = 0; i < 4; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          if (_focused().any((node) => node.label.contains(label))) break;
        }
        final node = _focused().single;
        expect(node.label, contains(label));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      });
    }

    testWidgets("a Modal's close button", (tester) async {
      await pumpComponents(tester, const [
        {'id': 'root', 'component': 'Modal', 'trigger': 't', 'content': 'c'},
        {'id': 't', 'component': 'Button', 'label': 'Show'},
        {'id': 'c', 'component': 'Text', 'text': 'Body'},
      ]);
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(_focused().single.label, 'Close');
    });
  });

  testWidgets('each picture of an ImageGrid is one named button', (
    tester,
  ) async {
    await pumpComponents(tester, const [
      {
        'id': 'root',
        'component': 'ImageGrid',
        'images': [
          {'url': 'https://example.com/a.png', 'description': 'Ada'},
          {'url': 'https://example.com/b.png', 'description': 'Bob'},
        ],
      },
    ]);
    final tappable = find.semantics
        .byPredicate(
          (node) => node.getSemanticsData().hasAction(SemanticsAction.tap),
        )
        .evaluate();
    expect(tappable.map((node) => node.getSemanticsData().label), [
      'Ada',
      'Bob',
    ]);
  });

  group('a Favicon keeps its size', () {
    const icon = {
      'component': 'Favicon',
      'url': 'https://example.com',
      'size': 24,
    };
    for (final (name, components) in <(String, List<Map<String, Object?>>)>[
      (
        'on its own',
        [
          {'id': 'root', ...icon},
        ],
      ),
      (
        'in a List',
        [
          {
            'id': 'root',
            'component': 'List',
            'children': ['i'],
          },
          {'id': 'i', ...icon},
        ],
      ),
      (
        'in a Grid',
        [
          {
            'id': 'root',
            'component': 'Grid',
            'columns': 3,
            'children': ['i'],
          },
          {'id': 'i', ...icon},
        ],
      ),
    ]) {
      testWidgets(name, (tester) async {
        await pumpComponents(tester, components);
        expect(tester.getSize(find.byType(Image)), const Size.square(24));
      });
    }
  });

  group('goes away under a pressed finger without an error', () {
    for (final (name, props) in <(String, Map<String, Object?>)>[
      for (final sample in ['heatmap', 'radar_chart', 'sankey_chart'])
        (sample, chartSamples[sample]!.single),
      (
        'map',
        {
          'component': 'Map',
          'markers': [
            {'lat': 1, 'lng': 1, 'label': 'A'},
          ],
        },
      ),
    ]) {
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
        testWidgets('$name, ${kind.name}', (tester) async {
          final surfaces = await pumpComponents(tester, [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['x'],
            },
            {...props, 'id': 'x'},
          ]);
          await tester.pump(const Duration(seconds: 1));
          final place = tester.getTopLeft(find.byType(SizedBox).first);
          final finger = await tester.startGesture(
            place + const Offset(180, 140),
            kind: kind,
          );
          await tester.pump();
          surfaces.apply([
            {
              'version': '1.0',
              'updateComponents': {
                'surfaceId': testSurfaceId,
                'components': [
                  {'id': 'root', 'component': 'Column', 'children': <String>[]},
                ],
              },
            },
          ]);
          await tester.pump();
          for (var i = 0; i < 4; i++) {
            await finger.moveBy(const Offset(4, 12));
            await tester.pump();
          }
          await finger.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
