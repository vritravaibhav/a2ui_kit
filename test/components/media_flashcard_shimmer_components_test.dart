// Widget tests of CarouselMediaItem, FlashcardFlip and ShimmerText.

import 'dart:ui' as ui;

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart'
    show fakeUrlLauncher, openedInNewTab, renderStandard;

final A2uiKitTheme _standard = A2uiKitTheme.standard(Brightness.light);

final List<(String, A2uiKitTheme?, Brightness)> _looks = [
  for (final brightness in Brightness.values) ...[
    ('playground, ${brightness.name}', null, brightness),
    (
      'standard, ${brightness.name}',
      A2uiKitTheme.standard(brightness),
      brightness,
    ),
  ],
];

const _urls = [
  'https://example.com/1.png',
  'https://example.com/2.png',
  'https://example.com/3.png',
];

/// Puts [_urls] in the image cache: a test has no network.
Future<void> _cachePictures(WidgetTester tester) async {
  for (final url in _urls) {
    final picture = await tester.runAsync(
      () => createTestImage(width: 40, height: 20),
    );
    PaintingBinding.instance.imageCache.putIfAbsent(
      NetworkImage(url),
      () => OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: picture!)),
      ),
    );
  }
  addTearDown(PaintingBinding.instance.imageCache.clear);
}

/// Three media slides in a [container].
List<Map<String, Object?>> _slides({
  String container = 'Carousel',
  Map<String, Object?> props = const {},
}) => [
  {
    'id': 'root',
    'component': container,
    'children': ['m0', 'm1', 'm2'],
  },
  for (var i = 0; i < 3; i++) ...[
    {
      'id': 'm$i',
      'component': 'CarouselMediaItem',
      'url': _urls[i],
      'description': 'Picture $i',
      'size': 'sm',
      'children': ['c$i'],
      ...props,
    },
    {'id': 'c$i', 'component': 'Caption', 'text': 'Caption $i'},
  ],
];

Finder _picture(String label) => find.bySemanticsLabel(label);

void main() {
  group('CarouselMediaItem', () {
    for (final (size, width) in [('sm', 160), ('md', 240), ('lg', 320)]) {
      testWidgets('size $size is ${width}px wide, its image 4:3', (
        tester,
      ) async {
        await _cachePictures(tester);
        await pumpComponents(
          tester,
          theme: _standard,
          _slides(props: {'size': size, 'width': 100}),
        );
        final picture = tester.getRect(_picture('Picture 0'));
        expect(picture.width, width);
        expect(picture.height, moreOrLessEquals(width * 3 / 4, epsilon: .5));
        // `gap` 2: 8px between the image and the children.
        final caption = tester.getRect(find.text('Caption 0'));
        expect(caption.top - picture.bottom, moreOrLessEquals(8));
      });
    }

    testWidgets('a tap opens every slide of the Carousel at this one', (
      tester,
    ) async {
      await _cachePictures(tester);
      await pumpComponents(tester, theme: _standard, _slides());
      await tester.tap(_picture('Picture 1'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.text('3 / 3'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsNothing);
      expect(find.text('Caption 1'), findsOneWidget);
    });

    testWidgets('outside a Carousel, those of the container around it', (
      tester,
    ) async {
      await _cachePictures(tester);
      await renderStandard(tester, width: 800, _slides(container: 'Row'));
      await tester.tap(_picture('Picture 2'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
    });

    testWidgets("in the playground's, whose wrapper holds one item, itself", (
      tester,
    ) async {
      await _cachePictures(tester);
      await pumpComponents(tester, width: 800, _slides(container: 'Row'));
      await tester.tap(_picture('Picture 2'));
      await tester.pumpAndSettle();
      expect(_picture('Close'), findsWidgets);
      expect(find.textContaining(' / '), findsNothing);
    });

    testWidgets('its lightbox takes the envelope: live, or hidden', (
      tester,
    ) async {
      for (final hidden in [false, true]) {
        await _cachePictures(tester);
        await pumpComponents(
          tester,
          width: 800,
          _slides(
            props: {
              'accessibility': {'live': 'polite', 'hidden': hidden},
            },
          ),
        );
        // Hidden from a screen reader, the picture still takes the click.
        await tester.tapAt(const Offset(40, 40));
        await tester.pumpAndSettle();
        expect(find.text('1 / 3'), findsOneWidget);
        final dialogs = find.semantics
            .byPredicate((node) => node.role == SemanticsRole.dialog)
            .evaluate();
        expect(
          dialogs.map((node) => node.flagsCollection.isLiveRegion),
          hidden ? isEmpty : [true],
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('href opens a new tab, not the lightbox', (tester) async {
      await _cachePictures(tester);
      final launcher = fakeUrlLauncher();
      await pumpComponents(
        tester,
        theme: _standard,
        _slides(
          props: {
            'href': 'https://example.com/story',
            'onClick': {
              'event': {'name': 'never'},
            },
          },
        ),
      );
      await tester.tap(_picture('Picture 0'));
      await tester.pumpAndSettle();
      expect(launcher.opened, [openedInNewTab('https://example.com/story')]);
      expect(find.textContaining(' / 3'), findsNothing);
    });

    testWidgets('onClick is sent, and the lightbox stays closed', (
      tester,
    ) async {
      await _cachePictures(tester);
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        _slides(
          props: {
            'onClick': {
              'event': {'name': 'open'},
            },
          },
        ),
      );
      await tester.tap(_picture('Picture 0'));
      await tester.pumpAndSettle();
      expect(surfaces.actions.single.name, 'open');
      expect(surfaces.actions.single.sourceComponentId, 'm0');
      expect(find.textContaining(' / 3'), findsNothing);
    });

    testWidgets('lightbox: false, and a drag, open nothing', (tester) async {
      await _cachePictures(tester);
      await pumpComponents(
        tester,
        theme: _standard,
        _slides(props: {'lightbox': false}),
      );
      await tester.tap(_picture('Picture 0'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.textContaining(' / 3'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await pumpComponents(tester, theme: _standard, _slides());
      await tester.drag(_picture('Picture 0'), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining(' / 3'), findsNothing);
    });

    testWidgets('a picture that does not load shows its description', (
      tester,
    ) async {
      addTearDown(KitImageFailures.reset);
      KitImageFailures.markFailed('https://example.com/none.png');
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['m'],
        },
        {
          'id': 'm',
          'component': 'CarouselMediaItem',
          'url': 'https://example.com/none.png',
          'description': 'A harbour',
          'aspectRatio': '2 / 1',
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.text('A harbour'), findsOneWidget);
      expect(tester.getSize(_picture('A harbour')), const Size(240, 120));
      expect(tester.takeException(), isNull);
    });
  });

  group('FlashcardFlip', () {
    const nodes = [
      {
        'id': 'root',
        'component': 'FlashcardFlip',
        'front': 'Bonjour',
        'back': 'Hello',
        'hint': 'French',
      },
    ];

    testWidgets('a tap, Enter and Space flip it', (tester) async {
      await pumpComponents(tester, theme: _standard, nodes);
      expect(find.text('Bonjour'), findsOneWidget);
      expect(find.text('Hello'), findsNothing);
      await tester.tap(find.text('Bonjour'));
      await tester.pump();
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Bonjour'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('Bonjour'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('Space flips it in a scrollable container', (tester) async {
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'Column',
          'scrollable': true,
          'children': ['card'],
        },
        {...nodes.single, 'id': 'card'},
      ]);
      await tester.tap(find.text('Bonjour'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('Bonjour'), findsOneWidget);
    });

    testWidgets('it fills its container, 140px tall at least', (tester) async {
      await pumpComponents(tester, theme: _standard, nodes);
      expect(tester.getSize(find.byType(FocusRing)), const Size(360, 140));
    });

    testWidgets('a ring for the keyboard, none for the mouse', (tester) async {
      await pumpComponents(tester, theme: _standard, nodes);
      bool ringed() => tester.widget<FocusRing>(find.byType(FocusRing)).visible;
      await tester.tap(find.text('Bonjour'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(ringed(), isFalse);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(ringed(), isTrue);
    });

    testWidgets('a screen reader gets a toggle button', (tester) async {
      await pumpComponents(tester, theme: _standard, nodes);
      final card = find.semantics.byPredicate(
        (node) => node.label.contains('Bonjour'),
      );
      expect(
        card.evaluate().single,
        isSemantics(isButton: true, hasToggledState: true, isToggled: false),
      );
      tester.semantics.tap(card);
      await tester.pump();
      expect(
        find.semantics
            .byPredicate((node) => node.label.contains('Hello'))
            .evaluate()
            .single,
        isSemantics(isButton: true, hasToggledState: true, isToggled: true),
      );
    });

    testWidgets('its texts follow the data and keep the side', (tester) async {
      final surfaces = await pumpComponents(
        tester,
        theme: _standard,
        data: {'back': 'Hello'},
        [
          {
            'id': 'root',
            'component': 'FlashcardFlip',
            'front': 'Bonjour',
            'back': {'@path': '/back'},
          },
        ],
      );
      await tester.tap(find.text('Bonjour'));
      await tester.pump();
      surfaces.setData('/back', 'Good day');
      await tester.pump();
      expect(find.text('Good day'), findsOneWidget);
    });
  });

  group('ShimmerText', () {
    /// The colours at the left and right end of the text.
    Future<(Color, Color)> ends(WidgetTester tester) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(ShaderMask),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final (data, width, height) = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        final size = (data!, image.width, image.height);
        image.dispose();
        return size;
      }))!;
      Color at(int x) {
        final i = ((height ~/ 2) * width + x) * 4;
        return Color.fromARGB(
          data.getUint8(i + 3),
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
      }

      return (at(5), at(width - 6));
    }

    // One word: the test font fills each letter's box.
    const nodes = [
      {'id': 'root', 'component': 'ShimmerText', 'text': 'Thinking'},
    ];

    /// The width of the text: a wider box is wider than its letters.
    const width = 130.0;

    double light(Color color) => color.computeLuminance();

    testWidgets('the highlight crosses it left to right in 1.5s', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _standard, width: width, nodes);
      final (left, right) = await ends(tester);
      expect(light(left), greaterThan(light(right) + .2));
      await tester.pump(const Duration(milliseconds: 740));
      final (left2, right2) = await ends(tester);
      expect(light(right2), greaterThan(light(left2) + .2));
      await tester.pump(const Duration(milliseconds: 760));
      final (left3, _) = await ends(tester);
      expect(light(left3), moreOrLessEquals(light(left), epsilon: .05));
    });

    testWidgets('with reduced motion it stands at the right edge, also when '
        'the setting changes', (tester) async {
      await pumpComponents(tester, theme: _standard, width: width, nodes);
      expect(tester.hasRunningAnimations, isTrue);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pump();
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      final (left, right) = await ends(tester);
      expect(light(right), greaterThan(light(left) + .2));
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pump();
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('color, size and lineThrough', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpComponents(tester, theme: _standard, [
        {
          'id': 'root',
          'component': 'ShimmerText',
          'text': 'Thinking',
          'color': '#ff0000',
          'size': 'lg',
          'lineThrough': true,
        },
      ]);
      final (left, _) = await ends(tester);
      expect(left, const Color(0xffff0000));
      final style = tester
          .widget<RichText>(
            find.descendant(
              of: find.byType(ShaderMask),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(style.fontSize, 18);
      expect(style.decoration, TextDecoration.lineThrough);
    });

    testWidgets('truncate cuts it to one line', (tester) async {
      await pumpComponents(tester, theme: _standard, width: 200, [
        {
          'id': 'root',
          'component': 'ShimmerText',
          'text': 'Reading the files of the project',
          'truncate': true,
        },
      ]);
      final size = tester.getSize(find.byType(ShaderMask));
      expect(size.width, lessThanOrEqualTo(200));
      expect(size.height, lessThan(30));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('at 320px and text scale 2', () {
    for (final (name, theme, brightness) in _looks) {
      testWidgets('CarouselMediaItem ($name)', (tester) async {
        await _cachePictures(tester);
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          _slides(props: {'size': 'lg'}),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_picture('Picture 0')).width, 320);
      });

      testWidgets('FlashcardFlip ($name)', (tester) async {
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          [
            {
              'id': 'root',
              'component': 'FlashcardFlip',
              'front': 'What is the capital city of the Netherlands?',
              'back': 'Amsterdam, and the government sits in The Hague',
              'hint': 'A question that some people get wrong',
            },
          ],
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(FocusRing)).width, 320);
        await tester.tap(find.byType(FocusRing));
        await tester.pump();
        expect(find.textContaining('Amsterdam'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('ShimmerText ($name)', (tester) async {
        await pumpComponents(
          tester,
          theme: theme,
          brightness: brightness,
          width: 320,
          textScale: 2,
          [
            {
              'id': 'root',
              'component': 'ShimmerText',
              'text': 'Reading the files of the project',
            },
          ],
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(ShaderMask)).width,
          lessThanOrEqualTo(320),
        );
      });
    }
  });
}
