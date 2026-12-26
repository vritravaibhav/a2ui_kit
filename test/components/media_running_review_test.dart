// Tests the running review found missing (RUN-7 and RUN-8) for VideoEmbed,
// ImageGallery, ImageGrid, AudioPlayer, Video, Map, HtmlView and Favicon:
// each fails on a careless edit the older tests let through. What is
// expected is CopilotKit's, cited by file and line: content.tsx in the
// playground's catalog/renderers, the others in react-core's
// generative-ui/standard. Where the source leaves it to the browser, it is
// what Chromium 159 does. The maps' tiles are offline
// (test/helpers/harness.dart).

import 'package:a2ui_kit/src/components/standard/media/css_image.dart';
import 'package:a2ui_kit/src/components/standard/media/media_controls.dart';
import 'package:a2ui_kit/src/components/standard/media/video.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/map/cooperative_map.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/media/kit_media.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_video_player.dart';
import '../helpers/harness.dart';
import '../helpers/parity.dart';

Map<String, Object?> _root(String component, Map<String, Object?> props) => {
  'id': 'root',
  'component': component,
  ...props,
};

/// [root] in a Column, where a component keeps its own width.
List<Map<String, Object?>> _inColumn(Map<String, Object?> root) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': ['c'],
  },
  {...root, 'id': 'c'},
];

/// The node a screen reader reads as [name].
SemanticsFinder _node(String name) => find.semantics.byPredicate(
  (node) => node.label == name,
  describeMatch: (_) => 'a node named "$name"',
);

/// The opacity [child] is drawn with.
double _opacity(WidgetTester tester, Finder child) => tester
    .widget<FadeTransition>(
      find.ancestor(of: child, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

// ---- Pictures ----

String _url(int i) => 'https://example.com/$i.png';

List<Map<String, Object?>> _tiles(int count) => [
  for (var i = 0; i < count; i++) {'url': _url(i)},
];

List<Map<String, Object?>> _pictures(int count) => [
  for (var i = 0; i < count; i++) {'url': _url(i), 'description': 'pic $i'},
];

Finder _picture(int i) => find.byWidgetPredicate(
  (widget) => widget is CssImage && widget.url == _url(i),
);

// ---- Media ----

const String _clip = 'https://cdn.example.com/clip.mp4';

Map<String, Object?> _video([Map<String, Object?> props = const {}]) =>
    _root('Video', {'url': _clip, ...props});

Map<String, Object?> _audio([Map<String, Object?> props = const {}]) =>
    _root('AudioPlayer', {'url': 'https://cdn.example.com/a.mp3', ...props});

/// Player [id]'s file has loaded, and the kit has heard.
Future<void> _ready(WidgetTester tester, FakeVideoPlayer player, int id) async {
  player.ready(id);
  await tester.pump();
  await tester.pump();
}

/// Caption files that say their own name (`en.vtt` says `en`), from the
/// first second to the last.
void _fakeCaptions() {
  final before = KitMedia.fetchCaptions;
  KitMedia.fetchCaptions = (url) async =>
      'WEBVTT\n\n00:00:00.000 --> 00:01:00.000\n'
      '${url.pathSegments.last.split('.').first}\n';
  addTearDown(() => KitMedia.fetchCaptions = before);
}

Map<String, Object?> _track(String name, {String? kind}) => {
  'url': 'https://example.com/$name.vtt',
  'kind': ?kind,
};

// ---- Maps ----

Map<String, Object?> _place(String label, double lat, double lng) => {
  'label': label,
  'lat': lat,
  'lng': lng,
};

final List<Map<String, Object?>> _austria = [
  _place('Vienna', 48.2, 16.37),
  _place('Graz', 47.07, 15.44),
];
final List<Map<String, Object?>> _spain = [
  _place('Madrid', 40.42, -3.7),
  _place('Seville', 37.39, -5.98),
];

Finder get _canvas => find.byType(CooperativeMap);

Finder _private(String type) =>
    find.byWidgetPredicate((widget) => widget.runtimeType.toString() == type);

Finder get _pins => _private('_Pin');

Finder get _popups => _private('_Popup');

/// MapLibre's zoom, one less than flutter_map's.
double _zoom(WidgetTester tester) =>
    tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera
        .zoom -
    1;

/// The button of [label] in the list of places.
SemanticsFinder _listed(String label) => find.semantics.byPredicate(
  (node) => node.flagsCollection.isButton && node.label.startsWith(label),
  describeMatch: (_) => 'the place "$label"',
);

void main() {
  _videoEmbedTests();
  _imageGalleryTests();
  _imageGridTests();
  _audioPlayerTests();
  _videoTests();
  _mapTests();
  _htmlViewTests();
  _faviconTests();
}

void _videoEmbedTests() {
  group('VideoEmbed', () {
    tearDown(() => debugKitIsWebOverride = null);

    Future<void> show(WidgetTester tester, String url) =>
        pumpComponents(tester, [
          _root('VideoEmbed', {'url': url}),
        ]);

    String? frame(WidgetTester tester) =>
        tester.widget<EmbedFrame>(find.byType(EmbedFrame)).spec.src;

    testWidgets('a YouTube Shorts link plays', (tester) async {
      debugKitIsWebOverride = true;
      // content.tsx:28.
      await show(tester, 'https://www.youtube.com/shorts/dQw4w9WgXcQ');
      expect(find.text('Unsupported video URL'), findsNothing);
      expect(
        frame(tester),
        'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
      );
    });

    testWidgets('a YouTube id is 11 characters: fewer are no video, more are '
        'cut', (tester) async {
      debugKitIsWebOverride = true;
      // content.tsx:28, `([\w-]{11})`, and :218-220.
      await show(tester, 'https://youtu.be/dQw4w9WgXc');
      expect(find.text('Unsupported video URL'), findsOneWidget);
      expect(find.byType(EmbedFrame), findsNothing);
      await show(tester, 'https://youtu.be/dQw4w9WgXcQAB');
      expect(
        frame(tester),
        'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
      );
    });

    testWidgets('off the web, a link to Vimeo`s player opens that video`s '
        'page', (tester) async {
      debugKitIsWebOverride = false;
      final launcher = fakeUrlLauncher();
      // Upstream plays the video of the id in the URL (content.tsx:31-33,
      // :202-203); off the web the browser opens it (README).
      await show(tester, 'https://player.vimeo.com/video/76979871?h=8272103f');
      await tester.tap(find.bySemanticsLabel('Open video on vimeo.com'));
      await tester.pump();
      expect(launcher.opened, [openedInNewTab('https://vimeo.com/76979871')]);
    });
  });
}

void _imageGalleryTests() {
  group('ImageGallery', () {
    /// The box of tile [i], its 1px border included, in a gallery 316px
    /// wide: three columns of 100px, or two of 154px.
    Rect tile(WidgetTester tester, int i) =>
        tester.getRect(_picture(i)).inflate(1);

    Future<void> show(
      WidgetTester tester,
      List<Map<String, Object?>> images, {
      num? columns,
    }) => pumpComponents(tester, width: 316, [
      _root('ImageGallery', {'images': images, 'columns': ?columns}),
    ]);

    testWidgets('three pictures are the same size, though 3 and 3 more fill '
        'the columns', (tester) async {
      // content.tsx:175, `images.length > 3`.
      await show(tester, _tiles(3));
      for (var i = 0; i < 3; i++) {
        expect(tile(tester, i), Rect.fromLTWH(108.0 * i, 0, 100, 100));
      }
    });

    testWidgets('in two or four columns too, the first is large only where '
        'the grid then fills', (tester) async {
      // content.tsx:176, `(images.length + 3) % cols === 0`.
      await show(tester, _tiles(5), columns: 2);
      expect(tile(tester, 0).size, const Size.square(316));
      expect(tile(tester, 1), const Rect.fromLTWH(0, 324, 154, 154));
      await show(tester, _tiles(4), columns: 2);
      expect(tile(tester, 0).size, const Size.square(154));
      expect(tile(tester, 1), const Rect.fromLTWH(162, 0, 154, 154));
      await show(tester, _tiles(5), columns: 4);
      expect(tile(tester, 0).size, const Size.square(154));
      expect(tile(tester, 1), const Rect.fromLTWH(162, 0, 73, 73));
    });

    testWidgets('one column asked for is two', (tester) async {
      // content.tsx:163, `Math.max(2, …)`.
      await show(tester, _tiles(2), columns: 1);
      expect(tile(tester, 0), const Rect.fromLTWH(0, 0, 154, 154));
      expect(tile(tester, 1), const Rect.fromLTWH(162, 0, 154, 154));
    });

    testWidgets('two and a half columns are one', (tester) async {
      // content.tsx:167: `repeat(2.5, …)` is no CSS, so the grid has no
      // template and one column.
      await show(tester, _tiles(2), columns: 2.5);
      expect(tile(tester, 0), const Rect.fromLTWH(0, 0, 316, 316));
      expect(tile(tester, 1), const Rect.fromLTWH(0, 324, 316, 316));
    });

    testWidgets('a long caption is cut on its one line', (tester) async {
      // content.tsx:187, `truncate`.
      const long = 'A caption much too long for the width of its picture';
      await show(tester, [
        {'url': _url(0), 'caption': long},
        {'url': _url(1), 'caption': 'Hi'},
      ]);
      // The caption lies over the picture, whose alt a failed one draws.
      RenderParagraph caption(String text) => tester.renderObject(
        find.descendant(of: find.byType(Positioned), matching: find.text(text)),
      );
      expect(caption(long).size.height, caption('Hi').size.height);
      expect(caption(long).didExceedMaxLines, isTrue);
    });

    testWidgets('a caption names its picture for a screen reader', (
      tester,
    ) async {
      // content.tsx:183, `alt={img.caption ?? ""}`.
      await show(tester, [
        {'url': _url(0), 'caption': 'The harbour'},
        {'url': _url(1)},
      ]);
      final images = find.semantics.byPredicate(
        (node) => node.flagsCollection.isImage,
      );
      expect(images.evaluate().map((node) => node.label), ['The harbour']);
    });
  });
}

void _imageGridTests() {
  group('ImageGrid', () {
    Future<void> show(
      WidgetTester tester,
      List<Map<String, Object?>> images, [
      Map<String, Object?> props = const {},
    ]) => pumpComponents(tester, width: 316, [
      _root('ImageGrid', {'images': images, ...props}),
    ]);

    testWidgets('one picture alone in a bento is no larger than a cell', (
      tester,
    ) async {
      // composites.tsx:678, `images.length > 1`.
      await show(tester, _pictures(1), {'layout': 'bento'});
      expect(tester.getRect(_picture(0)), const Rect.fromLTWH(0, 0, 100, 100));
    });

    testWidgets('a bento`s first picture fills its cell, whatever the '
        'aspectRatio of the others', (tester) async {
      // composites.tsx:728-730: two rows of 200px and the gap, not the
      // 416px of `1 / 2` at its own width.
      await show(tester, _pictures(5), {
        'layout': 'bento',
        'aspectRatio': '1 / 2',
      });
      expect(tester.getRect(_picture(0)), const Rect.fromLTWH(0, 0, 208, 408));
      expect(
        tester.getRect(_picture(1)),
        const Rect.fromLTWH(216, 0, 100, 200),
      );
      expect(
        tester.getRect(_picture(2)),
        const Rect.fromLTWH(216, 208, 100, 200),
      );
    });

    testWidgets('an empty href opens the picture full-screen', (tester) async {
      final launcher = fakeUrlLauncher();
      // composites.tsx:721-723, `image.href ? openUrl(…) : setOpen(index)`.
      await show(tester, [
        ..._pictures(1),
        {..._pictures(2).last, 'href': ''},
      ]);
      await tester.tap(_picture(1));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(launcher.opened, isEmpty);
    });

    testWidgets('a grid hidden from screen readers opens a full-screen view '
        'hidden from them too', (tester) async {
      // lightbox.tsx:47, :97: `wrapperAria` puts `aria-hidden` on it.
      SemanticsFinder close() => _node('Close');
      await show(tester, _pictures(2));
      await tester.tap(_picture(0));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(_node('Next image'), findsOne);
      expect(close(), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsNothing);

      await show(tester, _pictures(2), {
        'accessibility': {'hidden': true},
      });
      await tester.tap(_picture(0));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(_node('Next image'), findsNothing);
      expect(_node('pic 0'), findsNothing);
    });

    testWidgets('a live grid`s full-screen view is live', (tester) async {
      // lightbox.tsx:47, :97: `wrapperAria` puts `aria-live` on it.
      await show(tester, _pictures(2), {
        'accessibility': {'live': 'polite'},
      });
      await tester.tap(_picture(1));
      await tester.pumpAndSettle();
      final dialog = find.semantics.byPredicate(
        (node) => node.role == SemanticsRole.dialog,
      );
      expect(dialog, isSemantics(label: 'pic 1', isLiveRegion: true));
    });
  });
}

void _audioPlayerTests() {
  group('AudioPlayer', () {
    testWidgets('a new url loads the new recording and drops the old', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      // media.tsx:862-866, `<audio src={props.url}>`.
      final surfaces = await pumpComponents(
        tester,
        [
          _audio({
            'url': {'@path': '/url'},
          }),
        ],
        data: {'url': 'https://cdn.example.com/1.mp3'},
      );
      await _ready(tester, player, 0);
      surfaces.setData('/url', 'https://cdn.example.com/2.mp3');
      await tester.pump();
      await tester.pump();
      expect(player.urls, [
        'https://cdn.example.com/1.mp3',
        'https://cdn.example.com/2.mp3',
      ]);
      expect(player.disposed, [0]);
      await _ready(tester, player, 1);
      await tester.tap(find.bySemanticsLabel('Play'));
      await tester.pump();
      expect(player.playing, {1});
    });

    testWidgets('an empty description leaves no line above the player', (
      tester,
    ) async {
      fakeVideoPlayer();
      final controls = find.byType(KitMediaControls);
      // media.tsx:853, `props.description ? <figcaption>`.
      await pumpComponents(tester, [
        _audio({'description': 'Episode 1'}),
      ]);
      expect(tester.getTopLeft(controls).dy, greaterThan(0));
      await pumpComponents(tester, [
        _audio({'description': ''}),
      ]);
      expect(tester.getTopLeft(controls).dy, 0);
    });

    testWidgets('the player`s controls are in a group named by the '
        'description', (tester) async {
      final player = fakeVideoPlayer();
      // media.tsx:866, `<audio aria-label={props.description}>`.
      await pumpComponents(tester, [
        _audio({'description': 'Episode 1'}),
      ]);
      await _ready(tester, player, 0);
      List<String> namesAbove(SemanticsNode node) => [
        for (var at = node.parent; at != null; at = at.parent) at.label,
      ];
      for (final name in ['Play', 'Seek', 'Mute']) {
        final control = _node(name).evaluate().single;
        expect(namesAbove(control), contains('Episode 1'), reason: name);
      }
    });
  });
}

void _videoTests() {
  group('Video', () {
    final controls = find.byType(KitMediaControls);

    testWidgets('new captions take the place of the old', (tester) async {
      final player = fakeVideoPlayer();
      _fakeCaptions();
      // media.tsx:758-767: a `<track>` per caption, keyed by its URL, the
      // first the default.
      final surfaces = await pumpComponents(
        tester,
        [
          _video({
            'captions': {'@path': '/tracks'},
          }),
        ],
        data: {
          'tracks': [_track('english')],
        },
      );
      player.ready(0);
      await tester.pumpAndSettle();
      expect(find.text('english'), findsOneWidget);
      surfaces.setData('/tracks', [_track('french'), _track('german')]);
      await tester.pumpAndSettle();
      expect(find.text('french'), findsOneWidget);
      expect(find.text('english'), findsNothing);
      expect(player.urls, [_clip]);
    });

    testWidgets('a "descriptions" track is not drawn', (tester) async {
      final player = fakeVideoPlayer();
      _fakeCaptions();
      // media.tsx:762, :765: the first track is the default, and a browser
      // draws no cue of a track of this kind.
      await pumpComponents(tester, [
        _video({
          'captions': [
            _track('spoken', kind: 'descriptions'),
            _track('english'),
          ],
        }),
      ]);
      player.ready(0);
      await tester.pumpAndSettle();
      expect(find.text('spoken'), findsNothing);
      expect(find.text('english'), findsNothing);
      // The track after it can still be turned on.
      await tester.tap(find.bySemanticsLabel('Captions'));
      await tester.pumpAndSettle();
      expect(find.text('english'), findsOneWidget);
    });

    testWidgets('a caption stands above the controls while they show', (
      tester,
    ) async {
      final player = fakeVideoPlayer();
      _fakeCaptions();
      await pumpComponents(tester, [
        _video({
          'captions': [_track('english')],
        }),
      ]);
      player.ready(0);
      await tester.pumpAndSettle();
      // media.tsx:744, `controls`: the browser keeps its cues clear of them.
      expect(_opacity(tester, controls), 1);
      expect(
        tester.getRect(find.text('english')).bottom,
        lessThanOrEqualTo(tester.getRect(controls).top),
      );
    });

    testWidgets('maxWidth caps the width, in 4px steps', (tester) async {
      fakeVideoPlayer();
      // media.tsx:729; `spacing`, shared standard/tokens.ts:168-173.
      await pumpComponents(tester, _inColumn(_video({'maxWidth': 50})));
      final box = tester.getSize(find.byType(ReplacedBox));
      expect(box.width, 200);
      expect(box.height, closeTo(200 * 9 / 16, .01));
    });

    testWidgets('a file that fails in full screen brings the reader back to '
        'its link', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [
        _video({'title': 'Launch'}),
      ]);
      await _ready(tester, player, 0);
      await tester.tap(find.bySemanticsLabel('Full screen'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Exit full screen'), findsOneWidget);
      // media.tsx:736-740, :750: the link takes the place of the `<video>`,
      // and an element that is gone is not full screen.
      player.fail(0);
      await tester.pumpAndSettle();
      expect(controls, findsNothing);
      expect(find.byType(VideoLink).hitTestable(), findsOneWidget);
      expect(find.text('Launch'), findsOneWidget);
    });

    testWidgets('full screen opened while it plays hides its controls after '
        'three seconds', (tester) async {
      final player = fakeVideoPlayer();
      await pumpComponents(tester, [_video()]);
      await _ready(tester, player, 0);
      await tester.tap(find.bySemanticsLabel('Play'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Full screen'));
      await tester.pump();
      await tester.pump();
      expect(player.playing, {0});
      expect(find.bySemanticsLabel('Exit full screen'), findsOneWidget);
      expect(_opacity(tester, controls), 1);
      // As a browser's do while a video plays (media.tsx:744, `controls`).
      await tester.pump(const Duration(milliseconds: 3100));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_opacity(tester, controls), 0);
    });
  });
}

void _mapTests() {
  group('Map', () {
    /// A Map of the places at `/places`.
    Future<TestSurfaces> showBound(WidgetTester tester, Object places) =>
        pumpComponents(
          tester,
          [
            _root('Map', {
              'markers': {'@path': '/places'},
            }),
          ],
          data: {'places': places},
        );

    testWidgets('one finger on the map shows how to move it, for a second', (
      tester,
    ) async {
      await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['m', 'n'],
        },
        {
          'id': 'm',
          'component': 'Map',
          'height': 500,
          'markers': [_austria.first],
        },
        {'id': 'n', 'component': 'Map', 'height': 500},
      ]);
      final hint = find.text('Use two fingers to move the map').first;
      expect(_opacity(tester, hint), 0);
      // Map.tsx:213, `cooperativeGestures: true`; maplibre-gl 5.24.0
      // touch_pan.ts:43-46 and cooperative_gestures.ts:99-109 add
      // `maplibregl-show` for 100ms, and Map.tsx:100-101 fades it after.
      await tester.dragFrom(
        tester.getCenter(_canvas.first) + const Offset(60, 60),
        const Offset(0, -80),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(_opacity(tester, hint), 1);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(_opacity(tester, hint), 1);
      await tester.pumpAndSettle();
      expect(_opacity(tester, hint), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('new places are shown whole, also after the reader moved the '
        'map', (tester) async {
      // Map.tsx:302 makes the map anew for new markers, and :238, :246-257
      // fit it to them.
      await showBound(tester, _spain);
      final fit = _zoom(tester);
      final surfaces = await showBound(tester, _austria);
      final before = tester.getRect(_pins.first);
      await tester.dragFrom(
        tester.getRect(_canvas).topLeft + const Offset(12, 40),
        const Offset(120, 60),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_pins.first), isNot(before));
      surfaces.setData('/places', _spain);
      await tester.pumpAndSettle();
      expect(_zoom(tester), closeTo(fit, 1e-9));
      final room = tester.getRect(_canvas).deflate(47);
      for (var i = 0; i < 2; i++) {
        final tip = tester.getCenter(_pins.at(i)) + const Offset(0, 14);
        expect(room.contains(tip), isTrue, reason: 'pin $i at $tip');
      }
    });

    testWidgets('new places close the popup of an old one', (tester) async {
      // Map.tsx:302: the map is made anew, its popups closed.
      final surfaces = await showBound(tester, _austria);
      await tester.tap(_pins.first);
      await tester.pump();
      expect(
        find.descendant(of: _popups, matching: find.text('Vienna')),
        findsOneWidget,
      );
      surfaces.setData('/places', _spain);
      await tester.pumpAndSettle();
      expect(_pins, findsNWidgets(2));
      expect(_popups, findsNothing);
    });

    testWidgets('a place far north, up to 90 degrees, is on the map', (
      tester,
    ) async {
      // maplibre-gl 5.24.0 lng_lat.ts:72 refuses only what is past 90.
      await pumpComponents(tester, [
        _root('Map', {
          'markers': [_place('Camp', 88, 0)],
        }),
      ]);
      expect(_canvas, findsOneWidget);
      expect(_pins, findsOneWidget);
      expect(find.text('Camp').hitTestable(), findsNothing);
    });

    testWidgets('the reader`s pick stays when the agent sends another '
        'literal `selected`', (tester) async {
      Map<String, Object?> map(String selected) =>
          _root('Map', {'markers': _austria, 'selected': selected});
      final surfaces = await pumpComponents(tester, [map('Graz')]);
      expect(_listed('Graz'), isSemantics(isToggled: true));
      await tester.tap(_pins.first);
      await tester.pump();
      expect(_listed('Vienna'), isSemantics(isToggled: true));
      // SurfaceView.tsx:446-452, :541-543: a local value wins over the
      // model's literal, a newer one too.
      surfaces.apply([
        agentComponents([map('Nowhere')]),
      ]);
      await tester.pumpAndSettle();
      expect(_listed('Vienna'), isSemantics(isToggled: true));
      expect(
        _listed('Graz'),
        isSemantics(hasToggledState: true, isToggled: false),
      );
    });
  });
}

void _htmlViewTests() {
  group('HtmlView, off the web,', () {
    setUp(() => debugKitIsWebOverride = false);
    tearDown(() => debugKitIsWebOverride = null);

    testWidgets('is 360px high as the whole surface', (tester) async {
      // media.tsx:884, `height: px(props.height ?? 360)`.
      await pumpComponents(tester, [
        _root('HtmlView', {'html': '<p>Hi</p>'}),
      ]);
      expect(tester.getSize(find.byType(ReplacedBox)), const Size(360, 360));
    });

    testWidgets('a document with nothing to scroll is no Tab stop', (
      tester,
    ) async {
      // media.tsx:875-889: Chromium's Tab passes over an `<iframe>` with
      // nothing to focus in it.
      final surfaces = await pumpComponents(tester, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['h', 'b'],
        },
        {'id': 'h', 'component': 'HtmlView', 'html': '<p>Hi</p>'},
        {
          'id': 'b',
          'component': 'Button',
          'label': 'Go',
          'onClick': {
            'event': {'name': 'go'},
          },
        },
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect([for (final action in surfaces.actions) action.name], ['go']);
    });
  });
}

void _faviconTests() {
  group('Favicon', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('inline, its middle is half an x-height above the baseline '
          '(text scale $scale)', (tester) async {
        await pumpComponents(tester, theme: standardLight, textScale: scale, [
          {
            'id': 'root',
            'component': 'Text',
            'children': ['a', 'f'],
          },
          {'id': 'a', 'component': 'Bold', 'text': 'Read '},
          {
            'id': 'f',
            'component': 'Favicon',
            'url': 'example.com',
            'inline': true,
          },
        ]);
        final line = tester.renderObject<RenderParagraph>(
          find
              .ancestor(of: find.byType(Image), matching: find.byType(RichText))
              .first,
        );
        // The test font's letters go from 3/4 of the font size above the
        // baseline to 1/4 below it.
        final em = 16 * scale;
        const letters = TextSelection(baseOffset: 0, extentOffset: 4);
        final box = line.getBoxesForSelection(letters).single.toRect();
        expect(box.height, closeTo(em, .01));
        final baseline = line.localToGlobal(box.bottomLeft).dy - em / 4;
        // media.tsx:469, `vertical-align: middle` (CSS 2.1, 10.8.1). An
        // x-height is about half the font size.
        final middle = tester.getCenter(find.byType(Image));
        expect(baseline - middle.dy, closeTo(em / 4, 1));
      });
    }

    testWidgets('a URL with no host, as a file`s, draws and says nothing', (
      tester,
    ) async {
      // media.tsx:448-459: the hostname of `file:///…` is empty, and
      // `if (!host) return null`.
      await pumpComponents(
        tester,
        _inColumn(_root('Favicon', {'url': 'file:///C:/notes.txt'})),
      );
      expect(find.byType(Image), findsNothing);
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isImage),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
