// Widget tests of the standard Video and AudioPlayer: what the parity tests
// (test/parity/media_test.dart, data_media_parity_test.dart) do not cover.

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/media/media_controls.dart';
import 'package:a2ui_kit/src/components/standard/media/video.dart';
import 'package:a2ui_kit/src/components/standard/media/video_poster.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/media/kit_media.dart';
import 'package:a2ui_kit/src/foundation/media/video_url.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import '../helpers/fake_video_player.dart';
import '../helpers/harness.dart';
import '../helpers/parity.dart';

const String _clip = 'https://cdn.example.com/clip.mp4';

Map<String, Object?> _video([Map<String, Object?> props = const {}]) => {
  'id': 'root',
  'component': 'Video',
  'url': _clip,
  ...props,
};

Map<String, Object?> _audio([Map<String, Object?> props = const {}]) => {
  'id': 'root',
  'component': 'AudioPlayer',
  'url': 'https://cdn.example.com/clip.mp3',
  ...props,
};

/// A control of the player, by its name.
Finder _control(String name) => find.bySemanticsLabel(name);

/// The node a screen reader taps for the button or link named [name].
SemanticsFinder _node(String name) => find.semantics.byPredicate(
  (node) => node.label == name,
  describeMatch: (_) => 'a node named "$name"',
);

/// Player [id]'s file has loaded, and the kit has heard.
Future<void> _ready(
  WidgetTester tester,
  FakeVideoPlayer player,
  int id, {
  Duration duration = const Duration(seconds: 60),
}) async {
  player.ready(id, duration: duration);
  await tester.pump();
  await tester.pump();
}

double _barOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byType(KitMediaControls),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

void main() {
  group('video URLs', () {
    test('a media element loads http, https, data and blob URLs only', () {
      expect(mediaUri(_clip).toString(), _clip);
      expect(mediaUri('  $_clip ').toString(), _clip);
      expect(mediaUri('data:video/mp4;base64,AAAA'), isNotNull);
      for (final url in [
        'file:///C:/clip.mp4',
        'content://media/1',
        'asset:clip.mp4',
        'javascript:alert(1)',
        'clip.mp4',
        '',
      ]) {
        expect(mediaUri(url), isNull, reason: url);
      }
    });

    test('on the web a relative URL is the page`s', () {
      debugKitIsWebOverride = true;
      debugKitPageHrefOverride = 'https://app.example.com/chat/1';
      addTearDown(() {
        debugKitIsWebOverride = null;
        debugKitPageHrefOverride = null;
      });
      expect(
        mediaUri('clip.mp4').toString(),
        'https://app.example.com/chat/clip.mp4',
      );
    });

    test('a YouTube id comes from every kind of YouTube link', () {
      for (final url in [
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'https://m.youtube.com/watch?t=4&v=dQw4w9WgXcQ',
        'https://youtu.be/dQw4w9WgXcQ?si=a',
        'https://www.youtube.com/embed/dQw4w9WgXcQ',
        'https://youtube.com/shorts/dQw4w9WgXcQ',
        'https://www.youtube.com/live/dQw4w9WgXcQ',
        'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
      ]) {
        expect(youTubeIdOf(url), 'dQw4w9WgXcQ', reason: url);
      }
      expect(youTubeIdOf('https://evil.example/?v=dQw4w9WgXcQ'), isNull);
      expect(youTubeIdOf('youtube'), isNull);
    });

    test('times read as a browser writes them', () {
      expect(mediaTime(const Duration(seconds: 7)), '0:07');
      expect(mediaTime(const Duration(minutes: 12, seconds: 30)), '12:30');
      expect(
        mediaTime(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });
  });

  group('Video', () {
    testWidgets('a file plays, pauses, seeks and mutes from the keyboard', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [
        _video({'title': 'Launch'}),
      ]);
      expect(player.urls, [_clip]);
      await _ready(tester, player, 0);
      // 16:9 at the full width.
      expect(tester.getSize(find.byType(Stack).first).width, 360);
      expect(find.byType(VideoPlayer), findsOneWidget);
      expect(find.text('0:00 / 1:00'), findsOneWidget);
      expect(_node('Launch'), findsOne);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(player.playing, {0});
      expect(_control('Pause'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(player.positions[0], const Duration(seconds: 5));
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(player.positions[0], const Duration(seconds: 60));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(player.positions[0], Duration.zero);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(player.volumes[0], 0);
      expect(_control('Unmute'), findsOneWidget);

      await tester.tap(_control('Pause'));
      await tester.pump();
      expect(player.playing, isEmpty);
    });

    testWidgets('the seek bar follows a tap, a drag and a screen reader', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [_video()]);
      await _ready(tester, player, 0, duration: const Duration(seconds: 100));
      final bar = tester.getRect(_control('Seek'));
      await tester.tapAt(bar.center);
      await tester.pump();
      expect(player.positions[0]!.inSeconds, closeTo(50, 1));
      await tester.dragFrom(
        bar.centerLeft + const Offset(2, 0),
        Offset(bar.width * .8, 0),
      );
      await tester.pump();
      expect(player.positions[0]!.inSeconds, closeTo(80, 2));
      final node = _node('Seek');
      expect(node, isSemantics(isSlider: true));
      tester.semantics.increase(node);
      await tester.pump();
      expect(player.positions[0]!.inSeconds, closeTo(85, 2));
    });

    testWidgets('the controls hide while it plays and come back', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [_video()]);
      await _ready(tester, player, 0);
      expect(_barOpacity(tester), 1);
      // A mouse click on the picture plays it.
      final picture = tester.getRect(find.byType(VideoPlayer)).center;
      await tester.tapAt(picture, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(player.playing, {0});
      await tester.pump(const Duration(seconds: 4));
      expect(_barOpacity(tester), 0);
      // They stay there for a screen reader.
      expect(_node('Pause'), findsOne);
      // A finger brings them back, and does not pause.
      await tester.tapAt(picture);
      await tester.pump();
      expect(_barOpacity(tester), 1);
      expect(player.playing, {0});
      await tester.pump(const Duration(seconds: 4));
      // The keyboard's focus in them keeps them.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(seconds: 4));
      expect(_barOpacity(tester), 1);
    });

    testWidgets('full screen covers the app, Escape leaves it, and a removed '
        'Video takes it along', (tester) async {
      final player = fakeVideoPlayer();
      final surfaces = await pumpComponents(tester, [_video()]);
      await _ready(tester, player, 0);
      await tester.tap(_control('Full screen'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(KitMediaControls)).width,
        tester.view.physicalSize.width / tester.view.devicePixelRatio,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(KitMediaControls)).width, 360);

      await tester.tap(_control('Full screen'));
      await tester.pumpAndSettle();
      surfaces.apply([
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': testSurfaceId,
            'components': [
              {'id': 'root', 'component': 'Text', 'text': 'Gone'},
            ],
          },
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(KitMediaControls), findsNothing);
      expect(find.text('Gone'), findsOneWidget);
      expect(player.disposed, [0]);
    });

    testWidgets('the poster shows until it plays', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [
        _video({'posterUrl': 'https://example.com/p.png'}),
      ]);
      await _ready(tester, player, 0);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
      await tester.tap(_control('Play'));
      await tester.pump();
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('captions show, and the button turns to the next track', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      final asked = <Uri>[];
      final before = KitMedia.fetchCaptions;
      KitMedia.fetchCaptions = (url) async {
        asked.add(url);
        if (url.path.endsWith('de.vtt')) throw Exception('404');
        return 'WEBVTT\n\n00:00:00.000 --> 00:00:50.000\nHello there\n';
      };
      addTearDown(() => KitMedia.fetchCaptions = before);
      await pumpComponents(tester, [
        _video({
          'captions': [
            {
              'url': 'https://example.com/en.vtt',
              'label': 'English',
              'language': 'en',
            },
            {'url': 'https://example.com/de.vtt', 'language': 'de'},
          ],
        }),
      ]);
      player.ready(0);
      await tester.pumpAndSettle();
      expect(asked, [Uri.parse('https://example.com/en.vtt')]);
      expect(find.text('Hello there'), findsOneWidget);
      expect(_node('Captions'), isSemantics(value: 'English'));
      // A file that does not load shows nothing.
      await tester.tap(_control('Captions'));
      await tester.pumpAndSettle();
      expect(_node('Captions'), isSemantics(value: 'de'));
      expect(find.text('Hello there'), findsNothing);
      await tester.tap(_control('Captions'));
      await tester.pumpAndSettle();
      expect(_node('Captions'), isSemantics(value: 'Off'));
      expect(asked, hasLength(2));
    });

    testWidgets('no video_player implementation makes a file a link', (
      tester,
    ) async {
      noVideoPlayer();
      final launcher = fakeUrlLauncher();
      await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['v'],
        },
        {
          ..._video({'title': 'Launch', 'width': 50}),
          'id': 'v',
        },
      ]);
      await tester.pump();
      expect(find.byType(KitMediaControls), findsNothing);
      expect(tester.getSize(find.byType(VideoLink)).width, 200);
      expect(
        _node('Open Launch on cdn.example.com'),
        isSemantics(isLink: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(launcher.opened, [openedInNewTab(_clip)]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a URL no player loads is a box and no link', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [
        _video({'url': 'file:///C:/secret.mp4', 'title': 'Launch'}),
      ]);
      expect(player.urls, isEmpty);
      expect(find.text('Launch'), findsOneWidget);
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isLink),
        findsNothing,
      );
    });

    testWidgets('an error while it plays turns it into the link', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [_video()]);
      await _ready(tester, player, 0);
      await tester.tap(_control('Play'));
      await tester.pump();
      player.fail(0);
      await tester.pump();
      await tester.pump();
      expect(find.byType(VideoLink), findsOneWidget);
    });

    testWidgets('off the web YouTube opens in the browser', (tester) async {
      debugKitIsWebOverride = false;
      addTearDown(() => debugKitIsWebOverride = null);
      final launcher = fakeUrlLauncher();
      await pumpComponents(tester, [
        _video({'url': 'https://youtu.be/dQw4w9WgXcQ', 'title': 'Talk'}),
      ]);
      expect(
        tester.widget<VideoPoster>(find.byType(VideoPoster)).posterUrl,
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      await tester.tap(_control('Play Talk'));
      await tester.pump();
      expect(launcher.opened, [openedInNewTab('https://youtu.be/dQw4w9WgXcQ')]);
      expect(find.byType(EmbedFrame), findsNothing);
    });

    testWidgets('the envelope names the poster and then the frame', (
      tester,
    ) async {
      debugKitIsWebOverride = true;
      addTearDown(() => debugKitIsWebOverride = null);
      await pumpComponents(tester, [
        _video({
          'url': 'https://youtu.be/dQw4w9WgXcQ',
          'title': 'Talk',
          'accessibility': {'label': 'Keynote'},
        }),
      ]);
      expect(_node('Keynote'), isSemantics(isButton: true));
      expect(_node('Play Talk'), findsNothing);
      tester.semantics.tap(_node('Keynote'));
      await tester.pump();
      final spec = tester.widget<EmbedFrame>(find.byType(EmbedFrame)).spec;
      expect(spec.attributes['aria-label'], 'Keynote');
      expect(spec.attributes['title'], 'Talk');
      expect(spec.attributes.keys.first, 'sandbox');
    });

    testWidgets('a playing YouTube frame goes on to a new URL', (tester) async {
      debugKitIsWebOverride = true;
      addTearDown(() => debugKitIsWebOverride = null);
      final surfaces = await pumpComponents(
        tester,
        [
          _video({
            'url': {'@path': '/video'},
          }),
        ],
        data: {'video': 'https://youtu.be/dQw4w9WgXcQ'},
      );
      surfaces.setData('/video', 'https://youtu.be/aircAruvnKk');
      await tester.pump();
      // Not asked to play yet: the poster, of the new video.
      expect(find.byType(EmbedFrame), findsNothing);
      tester.semantics.tap(_node('Play video'));
      await tester.pump();
      String? src() => tester
          .widget<EmbedFrame>(find.byType(EmbedFrame))
          .spec
          .attributes['src'];
      const player = 'https://www.youtube-nocookie.com/embed/';
      expect(src(), '${player}aircAruvnKk?autoplay=1');
      surfaces.setData('/video', 'https://youtu.be/dQw4w9WgXcQ');
      await tester.pump();
      expect(src(), '${player}dQw4w9WgXcQ?autoplay=1');
    });

    testWidgets('a removed player is disposed, loaded or not', (tester) async {
      final player = fakeVideoPlayer();
      final surfaces = await pumpComponents(
        tester,
        [
          _video({
            'url': {'@path': '/url'},
          }),
        ],
        data: {'url': _clip},
      );
      surfaces.setData('/url', 'https://cdn.example.com/other.mp4');
      await tester.pump();
      await tester.pump();
      expect(player.urls, [_clip, 'https://cdn.example.com/other.mp4']);
      player.ready(1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(player.disposed, [0, 1]);
      expect(tester.takeException(), isNull);
    });

    for (final brightness in Brightness.values) {
      for (final look in ['standard', 'playground']) {
        testWidgets('fits 320px at text scale 2 ($look, ${brightness.name})', (
          tester,
        ) async {
          final player = fakeVideoPlayer();
          await pumpComponents(
            tester,
            width: 320,
            textScale: 2,
            brightness: brightness,
            theme: look == 'standard'
                ? A2uiKitTheme.standard(brightness)
                : null,
            [
              {
                'id': 'root',
                'component': 'Column',
                'children': ['v', 'y', 'p', 'a'],
              },
              {
                ..._video({
                  'title': 'A long title of a video that wraps',
                  'captions': [
                    {'url': 'https://example.com/en.vtt'},
                  ],
                }),
                'id': 'v',
              },
              {
                ..._video({'url': 'https://youtu.be/dQw4w9WgXcQ'}),
                'id': 'y',
              },
              {
                ..._video({
                  'url': 'https://vimeo.com/76979871',
                  'title': 'A long title of a video that wraps',
                }),
                'id': 'p',
              },
              {
                ..._audio({'description': 'A long description that wraps'}),
                'id': 'a',
              },
            ],
          );
          player
            ..ready(0, duration: const Duration(hours: 2))
            ..ready(1, duration: const Duration(hours: 2));
          await tester.pump();
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(KitMediaControls), findsNWidgets(2));
          for (final name in ['Play', 'Seek', 'Mute']) {
            expect(_node(name), findsNWidgets(2), reason: name);
          }
        });
      }
    }
  });

  group('AudioPlayer', () {
    testWidgets('plays, under its description, which names it', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, theme: standardLight, [
        _audio({'description': 'Episode 1'}),
      ]);
      await _ready(tester, player, 0);
      expect(find.text('Episode 1'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Episode 1')).style!.fontSize, 14);
      expect(tester.getSize(find.byType(KitMediaControls)).height, 54);
      expect(find.byType(VideoPlayer), findsNothing);
      expect(_control('Full screen'), findsNothing);
      await tester.tap(_control('Play'));
      await tester.pump();
      expect(player.playing, {0});
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(player.disposed, [0]);
    });

    testWidgets('a file that does not load leaves it greyed', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [_audio()]);
      player.fail(0);
      await tester.pump();
      await tester.pump();
      expect(
        _node('Play'),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await tester.tap(_control('Play'), warnIfMissed: false);
      await tester.pump();
      expect(player.playing, isEmpty);
    });

    testWidgets('no video_player implementation makes it a link', (
      tester,
    ) async {
      noVideoPlayer();
      await pumpComponents(tester, [_audio()]);
      await tester.pump();
      expect(find.text('Listen to audio'), findsOneWidget);
      expect(_node('Open audio on cdn.example.com'), isSemantics(isLink: true));
    });
  });
}
