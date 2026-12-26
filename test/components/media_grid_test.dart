// Widget tests of the standard Favicon and ImageGrid and the playground
// ImageGallery and VideoEmbed. The parity tests are in
// test/parity/media_test.dart, data_media_parity_test.dart and
// composites_test.dart.

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/standard/media/css_image.dart';
import 'package:a2ui_kit/src/components/standard/media/video_poster.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart';

String _url(int i) => 'https://example.com/$i.png';

List<Map<String, Object?>> _pictures(int count, {bool captions = false}) => [
  for (var i = 0; i < count; i++)
    {
      'url': _url(i),
      'description': 'pic $i',
      if (captions) 'caption': 'cap $i',
    },
];

/// The gallery's own items, which have no `description`.
List<Map<String, Object?>> _tiles(int count, {bool captions = false}) => [
  for (var i = 0; i < count; i++)
    {'url': _url(i), if (captions) 'caption': 'cap $i'},
];

Map<String, Object?> _root(String component, Map<String, Object?> props) => {
  'id': 'root',
  'component': component,
  ...props,
};

/// [root] in a Column, as a surface shows it, not stretched to the page.
List<Map<String, Object?>> _inColumn(Map<String, Object?> root) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['c'],
  },
  {...root, 'id': 'c'},
];

Rect _pictureRect(WidgetTester tester, int i) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is CssImage && widget.url == _url(i),
  ),
);

void main() {
  group('Favicon', () {
    testWidgets('16px, or its size, and nothing without a host', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        _inColumn(_root('Favicon', {'url': 'https://copilotkit.ai/docs'})),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as NetworkImage).url, faviconSrc('copilotkit.ai'));
      expect(tester.getSize(find.byType(Image)), const Size.square(16));
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.label == 'copilotkit.ai' && node.flagsCollection.isImage,
        ),
        findsOne,
      );
      await pumpComponents(
        tester,
        _inColumn(_root('Favicon', {'url': 'http://', 'size': 40})),
      );
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('a frame is inside the size; an empty alt is decoration', (
      tester,
    ) async {
      await pumpComponents(
        tester,
        _inColumn(
          _root('Favicon', {
            'url': 'example.com',
            'size': 40,
            'frame': true,
            'alt': '',
          }),
        ),
      );
      // 1px of border and 2px of padding on each side.
      expect(tester.getSize(find.byType(Image)), const Size.square(34));
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isImage),
        findsNothing,
      );
    });

    testWidgets('inline, it sits in the text`s line at any text scale', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await pumpComponents(tester, textScale: scale, [
          {
            'id': 'root',
            'component': 'Text',
            'children': ['a', 'f', 'b'],
          },
          {'id': 'a', 'component': 'Bold', 'text': 'Read '},
          {
            'id': 'f',
            'component': 'Favicon',
            'url': 'example.com',
            'inline': true,
          },
          {'id': 'b', 'component': 'Bold', 'text': ' now'},
        ]);
        expect(tester.takeException(), isNull);
        final icon = tester.getRect(find.byType(Image));
        expect(icon.width, closeTo(16, .01));
        final line = tester.getRect(find.byType(RichText).first);
        expect(icon.top, greaterThanOrEqualTo(line.top - .5));
        expect(icon.bottom, lessThanOrEqualTo(line.bottom + .5));
      }
    });
  });

  group('ImageGrid', () {
    testWidgets('three equal columns 8px apart; `gap` and `columns` change '
        'them', (tester) async {
      await pumpComponents(tester, width: 316, [
        _root('ImageGrid', {'images': _pictures(4)}),
      ]);
      expect(_pictureRect(tester, 0), const Rect.fromLTWH(0, 0, 100, 100));
      expect(_pictureRect(tester, 2), const Rect.fromLTWH(216, 0, 100, 100));
      expect(_pictureRect(tester, 3), const Rect.fromLTWH(0, 108, 100, 100));
      await pumpComponents(tester, width: 316, [
        _root('ImageGrid', {
          'images': _pictures(2),
          'columns': 2.9,
          'gap': 4,
          'aspectRatio': '3 / 2',
        }),
      ]);
      expect(_pictureRect(tester, 1), const Rect.fromLTWH(166, 0, 150, 100));
    });

    testWidgets('bento: the first takes two columns and two rows', (
      tester,
    ) async {
      await pumpComponents(tester, width: 316, [
        _root('ImageGrid', {'images': _pictures(5), 'layout': 'bento'}),
      ]);
      expect(_pictureRect(tester, 0), const Rect.fromLTWH(0, 0, 208, 208));
      expect(_pictureRect(tester, 1), const Rect.fromLTWH(216, 0, 100, 100));
      expect(_pictureRect(tester, 2), const Rect.fromLTWH(216, 108, 100, 100));
      expect(_pictureRect(tester, 3), const Rect.fromLTWH(0, 216, 100, 100));
    });

    testWidgets('no pictures draw nothing', (tester) async {
      await pumpComponents(tester, [
        _root('ImageGrid', {'images': <Object?>[]}),
      ]);
      expect(find.byType(CssImage), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a click opens a picture`s href in place of the lightbox', (
      tester,
    ) async {
      final launcher = fakeUrlLauncher();
      await pumpComponents(tester, [
        _root('ImageGrid', {
          'images': [
            {..._pictures(1).single, 'href': 'https://example.com/page'},
            {..._pictures(1).single, 'href': 'javascript:alert(1)'},
          ],
        }),
      ]);
      await tester.tap(find.byType(CssImage).last);
      await tester.pumpAndSettle();
      expect(launcher.opened, isEmpty);
      await tester.tap(find.byType(CssImage).first);
      await tester.pumpAndSettle();
      expect(launcher.opened, [openedInNewTab('https://example.com/page')]);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('1 / 2'), findsNothing);
    });

    testWidgets('a picture that fails shows its description', (tester) async {
      KitImageFailures.markFailed(_url(0));
      await pumpComponents(tester, [
        _root('ImageGrid', {'images': _pictures(1)}),
      ]);
      expect(find.text('pic 0'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('ImageGallery', () {
    testWidgets('the first is large only where the grid then fills', (
      tester,
    ) async {
      // 6 and 3 more fill three columns.
      await pumpComponents(tester, width: 316, [
        _root('ImageGallery', {'images': _tiles(6)}),
      ]);
      expect(_pictureRect(tester, 0).width, 208 - 2);
      expect(_pictureRect(tester, 1).width, 100 - 2);
      // 5 do not.
      await pumpComponents(tester, width: 316, [
        _root('ImageGallery', {'images': _tiles(5)}),
      ]);
      expect(_pictureRect(tester, 0).width, 100 - 2);
      // `columns` stays in 2 to 4.
      await pumpComponents(tester, width: 316, [
        _root('ImageGallery', {'images': _tiles(2), 'columns': 9}),
      ]);
      expect(_pictureRect(tester, 0).width, 73 - 2);
    });

    testWidgets('the mouse zooms a picture, at once with reduced motion', (
      tester,
    ) async {
      Future<double> zoomAfter(Duration time, {required bool still}) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: still);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await pumpComponents(tester, [
          _root('ImageGallery', {'images': _tiles(1)}),
        ]);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(700, 500));
        await mouse.moveTo(_pictureRect(tester, 0).center);
        await tester.pump();
        await tester.pump(time);
        final zoom = tester
            .widget<ScaleTransition>(
              find.descendant(
                of: find.byType(AnimatedScale),
                matching: find.byType(ScaleTransition),
              ),
            )
            .scale
            .value;
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox());
        return zoom;
      }

      final midway = await zoomAfter(
        const Duration(milliseconds: 100),
        still: false,
      );
      expect(midway, inExclusiveRange(1, 1.03));
      expect(
        await zoomAfter(const Duration(milliseconds: 1), still: true),
        1.03,
      );
    });
  });

  group('VideoEmbed', () {
    tearDown(() => debugKitIsWebOverride = null);

    testWidgets('on the web, the site`s player in a frame', (tester) async {
      debugKitIsWebOverride = true;
      Future<EmbedFrameSpec> specOf(String url, {String? title}) async {
        await pumpComponents(tester, [
          _root('VideoEmbed', {'url': url, 'title': ?title}),
        ]);
        return tester.widget<EmbedFrame>(find.byType(EmbedFrame)).spec;
      }

      final youTube = await specOf(
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3',
        title: 'Talk',
      );
      expect(youTube.attributes, {
        'allow': 'accelerometer; encrypted-media; picture-in-picture',
        'allowfullscreen': '',
        'loading': 'lazy',
        'title': 'Talk',
        'src': 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
      });
      expect(find.text('Talk'), findsOneWidget);
      final frame = tester.getSize(find.byType(EmbedFrame));
      expect(frame.width, 358);
      expect(frame.height, closeTo(360 * 9 / 16 - 2, .01));
      final vimeo = await specOf('https://vimeo.com/video/76979871');
      expect(vimeo.src, 'https://player.vimeo.com/video/76979871');
      expect(vimeo.title, 'Video');
    });

    testWidgets('off the web, a picture that opens the video`s own page', (
      tester,
    ) async {
      debugKitIsWebOverride = false;
      final launcher = fakeUrlLauncher();
      await pumpComponents(tester, [
        _root('VideoEmbed', {
          'url': 'https://evil.example/?v=dQw4w9WgXcQ',
          'title': 'Talk',
        }),
      ]);
      expect(
        tester.widget<VideoPoster>(find.byType(VideoPoster)).posterUrl,
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.label == 'Open Talk on youtube.com' &&
              node.flagsCollection.isLink,
        ),
        findsOne,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpComponents(tester, [
        _root('VideoEmbed', {'url': 'https://vimeo.com/76979871'}),
      ]);
      expect(
        tester.widget<VideoPoster>(find.byType(VideoPoster)).posterUrl,
        isNull,
      );
      await tester.tap(find.byType(VideoPoster));
      expect(launcher.opened, [
        openedInNewTab('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        openedInNewTab('https://vimeo.com/76979871'),
      ]);
    });

    testWidgets('another URL is not supported', (tester) async {
      await pumpComponents(tester, [
        _root('VideoEmbed', {'url': 'https://example.com/clip'}),
      ]);
      expect(find.text('Unsupported video URL'), findsOneWidget);
      expect(find.byType(VideoPoster), findsNothing);
    });
  });

  for (final brightness in Brightness.values) {
    for (final look in ['standard', 'playground']) {
      testWidgets('all fit 320px at text scale 2 ($look, '
          '${brightness.name})', (tester) async {
        KitImageFailures.markFailed(_url(1));
        await pumpComponents(
          tester,
          width: 320,
          textScale: 2,
          brightness: brightness,
          theme: look == 'standard' ? A2uiKitTheme.standard(brightness) : null,
          [
            {
              'id': 'root',
              'component': 'Column',
              'children': ['f', 'g', 'b', 'y', 'v', 'u'],
            },
            {'id': 'f', 'component': 'Favicon', 'url': 'a.com', 'frame': true},
            {
              'id': 'g',
              'component': 'ImageGrid',
              'images': _pictures(5, captions: true),
              'columns': 4,
            },
            {
              'id': 'b',
              'component': 'ImageGrid',
              'images': _pictures(5, captions: true),
              'layout': 'bento',
            },
            {
              'id': 'y',
              'component': 'ImageGallery',
              'images': _tiles(6, captions: true),
            },
            {
              'id': 'v',
              'component': 'VideoEmbed',
              'url': 'https://vimeo.com/76979871',
              'title': 'A long title of a video that wraps',
            },
            {'id': 'u', 'component': 'VideoEmbed', 'url': 'nope'},
          ],
        );
        expect(tester.takeException(), isNull);
        final muted = playgroundTokens(
          tester.element(find.text('Unsupported video URL')),
        ).mutedForeground;
        expect(
          tester.widget<Text>(find.text('Unsupported video URL')).style!.color,
          muted,
        );
      });
    }
  }
}
