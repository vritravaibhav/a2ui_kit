// Widget tests of the standard HtmlView: the frame on the web and the
// static document elsewhere. The parity tests are in
// test/parity/media_test.dart and data_media_parity_test.dart.

import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/standard/layout/focusable_scroll_box.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';
import '../helpers/parity.dart';

Future<TestSurfaces> _pump(
  WidgetTester tester,
  String html, {
  Map<String, Object?> props = const {},
  double width = 360,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  A2uiKitTheme? theme,
}) => pumpComponents(
  tester,
  width: width,
  textScale: textScale,
  brightness: brightness,
  theme: theme,
  [
    {
      'id': 'root',
      'component': 'Column',
      'children': ['h'],
    },
    {'id': 'h', 'component': 'HtmlView', 'html': html, ...props},
  ],
);

/// The text a reader sees.
String _text(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(find.byType(RichText)))
    text.text.toPlainText(),
].join('\n');

/// Taps the first link of the document.
Future<void> _tapLink(WidgetTester tester, String text) async {
  await tester.tapOnText(find.textRange.ofSubstring(text));
  await tester.pump();
}

void main() {
  group('off the web', () {
    setUp(() => debugKitIsWebOverride = false);
    tearDown(() => debugKitIsWebOverride = null);

    testWidgets('draws the text, and nothing that runs or needs a browser', (
      tester,
    ) async {
      await _pump(tester, '''
<html><head><title>Head</title><style>p{color:red}</style></head>
<body><h1>Report</h1><p>One <b>bold</b></p>
<script>window.x = 1</script>
<iframe src="https://example.com">framed</iframe>
<noscript>No script</noscript><svg><text>drawn</text></svg>
<svg style="display:block"><text>shape</text></svg>
<select style="display:block"><option>choice</option></select>
<table><tr><td>Cell</td></tr></table></body></html>
''');
      final text = _text(tester);
      expect(text, contains('Report'));
      expect(text, contains('One bold'));
      expect(text, contains('Cell'));
      // The frame runs no scripts either: it shows what stands in for them.
      expect(text, contains('No script'));
      for (final hidden in [
        'Head',
        'color:red',
        'window.x',
        'framed',
        'drawn',
        'shape',
        'choice',
      ]) {
        expect(text, isNot(contains(hidden)));
      }
      expect(find.byType(EmbedFrame), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a link opens in the browser, an unsafe one does nothing', (
      tester,
    ) async {
      final launcher = fakeUrlLauncher();
      await _pump(tester, '''
<p><a href="https://example.com/a">Safe</a></p>
<p><a href="javascript:alert(1)">Unsafe</a></p>
<p><a href="file:///C:/a">Local</a></p>
''');
      await _tapLink(tester, 'Unsafe');
      await _tapLink(tester, 'Local');
      expect(launcher.opened, isEmpty);
      await _tapLink(tester, 'Safe');
      expect(launcher.opened, [openedInNewTab('https://example.com/a')]);
    });

    testWidgets('pictures come from the web and data URLs only', (
      tester,
    ) async {
      await _pump(tester, '''
<img src="https://example.com/a.png"><img src="asset:secret.png">
<img src="file:///C:/secret.png"><img src="relative.png">
''');
      final images = [
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          image.image,
      ];
      expect(images, [const NetworkImage('https://example.com/a.png')]);
    });

    testWidgets('360 high and the full width unless set', (tester) async {
      await _pump(tester, '<p>Hi</p>');
      expect(tester.getSize(find.byType(ReplacedBox)), const Size(360, 360));
      await _pump(tester, '<p>Hi</p>', props: {'height': 100, 'width': '50%'});
      expect(tester.getSize(find.byType(ReplacedBox)), const Size(180, 100));
    });

    testWidgets('another document starts at its top', (tester) async {
      String lines(String name) =>
          [for (var i = 0; i < 40; i++) '<p>$name $i</p>'].join();
      final surfaces = await pumpComponents(
        tester,
        const [
          {
            'id': 'root',
            'component': 'HtmlView',
            'html': {'@path': '/html'},
            'height': 120,
          },
        ],
        data: {'html': lines('One')},
      );
      double top() => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(FocusableScrollBox),
              matching: find.byType(Scrollable),
            ),
          )
          .position
          .pixels;
      await tester.drag(find.byType(FocusableScrollBox), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(top(), greaterThan(0));
      surfaces.setData('/html', lines('Two'));
      await tester.pumpAndSettle();
      expect(top(), 0);
    });

    testWidgets('a long document scrolls with the keyboard', (tester) async {
      await _pump(
        tester,
        [for (var i = 0; i < 40; i++) '<p>Line $i</p>'].join(),
        props: {'height': 120, 'title': 'Notes'},
      );
      await tester.pump();
      expect(
        find.semantics.byPredicate((node) => node.label == 'Notes'),
        findsOne,
      );
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(FocusableScrollBox),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(scroll.pixels, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(scroll.pixels, scroll.maxScrollExtent);
    });

    for (final brightness in Brightness.values) {
      for (final look in ['standard', 'playground']) {
        testWidgets('fits 320px at text scale 2 ($look, ${brightness.name})', (
          tester,
        ) async {
          await _pump(
            tester,
            '''
<h1>A long heading of a report</h1><table border="1"><tr>
<td>One cell of text</td><td>Another cell</td></tr></table>
''',
            width: 320,
            textScale: 2,
            brightness: brightness,
            theme: look == 'standard'
                ? A2uiKitTheme.standard(brightness)
                : null,
          );
          expect(tester.takeException(), isNull);
          final box = tester.getSize(find.byType(ReplacedBox));
          expect(box, const Size(320, 360));
          // The text is in the theme's ink, not black.
          final ink = DefaultTextStyle.of(
            tester.element(find.byType(RichText).first),
          ).style.color!;
          expect(
            ink.computeLuminance(),
            brightness == Brightness.dark ? greaterThan(.5) : lessThan(.2),
          );
        });
      }
    }
  });

  testWidgets('on the web it is a frame that may do nothing', (tester) async {
    debugKitIsWebOverride = true;
    addTearDown(() => debugKitIsWebOverride = null);
    await _pump(tester, '<p>Hi</p>');
    final frame = find.byType(EmbedFrame);
    expect(tester.widget<EmbedFrame>(frame).spec.attributes, {
      'sandbox': '',
      'title': 'HTML content',
      'srcdoc': '<p>Hi</p>',
    });
    // The frame is inside the 1px border.
    expect(tester.getSize(frame), const Size(358, 358));
  });
}
