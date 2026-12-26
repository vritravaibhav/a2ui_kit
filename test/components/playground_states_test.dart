// Widget tests of the playground's CodeBlock, Kbd, Skeleton and EmptyState,
// after its renderers (content.tsx, feedback.tsx) and CSS (globals.css,
// motion.css).

import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:a2ui_kit/a2ui_kit.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/harness.dart';

final _light = A2uiKitTheme.playground(Brightness.light);
final _dark = A2uiKitTheme.playground(Brightness.dark);

Map<String, Object?> _root(String component, [Map<String, Object?>? props]) => {
  'id': 'root',
  'component': component,
  ...?props,
};

/// The coloured pieces of the code shown.
Map<String, Color?> _colours(WidgetTester tester, String code) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.text(code, findRichText: true),
  );
  final colours = <String, Color?>{};
  paragraph.text.visitChildren((span) {
    if (span is TextSpan && span.text != null) {
      colours[span.text!.trim()] = span.style?.color;
    }
    return true;
  });
  return colours;
}

void main() {
  group('CodeBlock', () {
    testWidgets('colours the code by the theme', (tester) async {
      const code = 'const x = "hi"; // note';
      await pumpComponents(tester, theme: _light, [
        _root('CodeBlock', {'code': code, 'language': 'python'}),
      ]);
      expect(find.text('python'), findsOneWidget);
      var colours = _colours(tester, code);
      expect(colours['const'], oklch(.5, .18, 300));
      expect(colours['x'], oklch(.3, .02, 285));
      expect(colours['hi'], oklch(.5, .12, 150));
      expect(colours['// note'], oklch(.58, .015, 285));

      await pumpComponents(tester, theme: _dark, brightness: Brightness.dark, [
        _root('CodeBlock', {'code': code}),
      ]);
      // MaterialApp fades from one theme to the other.
      await tester.pumpAndSettle();
      colours = _colours(tester, code);
      expect(colours['const'], oklch(.74, .16, 300));
      expect(find.text('code'), findsOneWidget);
    });

    testWidgets('the filename names it before the language', (tester) async {
      await pumpComponents(tester, theme: _light, [
        _root('CodeBlock', {
          'code': 'a',
          'language': 'ts',
          'filename': 'main.ts',
        }),
      ]);
      expect(find.text('main.ts'), findsOneWidget);
      expect(find.text('ts'), findsNothing);
    });

    testWidgets('tabs reach every fourth column; a last break is no line', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _light, [
        _root('CodeBlock', {'code': '\ta\nbc\td\n'}),
      ]);
      expect(find.text('    a\nbc  d', findRichText: true), findsOneWidget);
    });

    testWidgets('Copy copies the code as it came and says so for 1.2s', (
      tester,
    ) async {
      final copied = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text']);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpComponents(tester, theme: _light, [
        _root('CodeBlock', {'code': '\ta\n'}),
      ]);
      await tester.tap(find.text('Copy'));
      await tester.pump();
      expect(copied, ['\ta\n']);
      expect(find.text('Copied'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1199));
      expect(find.text('Copied'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2));
      expect(find.text('Copy'), findsOneWidget);
      // Gone with its timer running.
      await tester.tap(find.text('Copy'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a long line scrolls inside the card; empty code is a gap', (
      tester,
    ) async {
      await pumpComponents(tester, theme: _light, width: 320, [
        _root('CodeBlock', {'code': 'x = ${'long ' * 60}'}),
      ]);
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(A2uiSurface),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      // A keyboard scroller: Tab passes Copy, then reaches the code.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));

      await pumpComponents(tester, theme: _light, [_root('CodeBlock')]);
      expect(tester.takeException(), isNull);
    });
  });

  group('Kbd', () {
    testWidgets('a cap for each key, then the label', (tester) async {
      await pumpComponents(tester, theme: _light, [
        _root('Kbd', {
          'keys': ['Ctrl', '', 'K'],
          'label': 'Search',
        }),
      ]);
      Rect cap(String key) => tester.getRect(
        find
            .ancestor(of: find.text(key), matching: find.byType(Container))
            .first,
      );
      expect(cap('').width, 24);
      expect(cap('K').width, tester.getSize(find.text('K')).width + 14);
      expect(cap('').left - cap('Ctrl').right, 4);
      expect(cap('K').left - cap('').right, 4);
      expect(tester.getRect(find.text('Search')).left - cap('K').right, 8);
      expect(
        tester.widget<Text>(find.text('Search')).style?.color,
        _light.playground.mutedForeground,
      );
    });

    testWidgets('no keys, no label', (tester) async {
      await pumpComponents(tester, theme: _light, [_root('Kbd')]);
      expect(tester.takeException(), isNull);
    });
  });

  group('Skeleton', () {
    List<Size> bars(WidgetTester tester) => [
      for (final element in find.byType(ChartShimmer).evaluate()) element.size!,
    ];

    testWidgets('text: three lines, the last 60%; `lines` of them', (
      tester,
    ) async {
      await pumpComponents(tester, width: 300, theme: _light, [
        _root('Skeleton'),
      ]);
      expect(bars(tester), const [Size(300, 12), Size(300, 12), Size(180, 12)]);
      final tops = [
        for (var i = 0; i < 3; i++)
          tester.getTopLeft(find.byType(ChartShimmer).at(i)).dy,
      ];
      expect(tops[1] - tops[0], 20);
      // A shorter line starts where the others do.
      expect(tester.getTopLeft(find.byType(ChartShimmer).at(2)).dx, 0);

      for (final (lines, count) in [(1, 1), (2.9, 2), (0, 0), (-4, 0)]) {
        await pumpComponents(tester, width: 300, theme: _light, [
          _root('Skeleton', {'lines': lines}),
        ]);
        expect(bars(tester), hasLength(count), reason: '$lines');
        if (count > 0) expect(bars(tester).last.width, 180);
      }
    });

    testWidgets('card and chart', (tester) async {
      await pumpComponents(tester, width: 300, theme: _light, [
        _root('Skeleton', {'variant': 'card'}),
      ]);
      // 300, less the border and padding, the circle and its gap.
      const room = 300.0 - 34 - 52;
      expect(bars(tester).first, const Size(40, 40));
      expect(bars(tester)[1].width, closeTo(room / 3, .01));
      expect(bars(tester)[2].width, room);
      expect(bars(tester)[3].width, closeTo(room * .8, .01));
      for (var i = 1; i < 4; i++) {
        expect(tester.getTopLeft(find.byType(ChartShimmer).at(i)).dx, 17 + 52);
      }

      await pumpComponents(tester, width: 300, theme: _light, [
        _root('Skeleton', {'variant': 'chart'}),
      ]);
      expect(bars(tester), hasLength(7));
      expect(bars(tester)[5].height, closeTo(158 * .9, .01));
      expect(tester.getSize(find.byType(A2uiSurface)).height, 192);
    });

    testWidgets('pulses to half in 500ms, and not with reduced motion', (
      tester,
    ) async {
      double opacity() => tester
          .widget<Opacity>(
            find
                .descendant(
                  of: find.byType(ChartShimmer).first,
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      await pumpComponents(tester, theme: _light, [_root('Skeleton')]);
      await tester.pump();
      expect(opacity(), 1);
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacity(), closeTo(.5, .001));
      await tester.pumpWidget(const SizedBox());

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpComponents(tester, theme: _light, [_root('Skeleton')]);
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacity(), 1);
    });
  });

  group('EmptyState', () {
    testWidgets('the button shows only with an action, and sends it', (
      tester,
    ) async {
      final surfaces = await pumpComponents(tester, theme: _light, [
        _root('EmptyState', {
          'title': 'No results',
          'description': 'Try another word.',
          'icon': 'search',
          'actionLabel': 'Clear',
          'onAction': {
            'event': {'name': 'clear'},
          },
        }),
      ]);
      expect(find.text('No results'), findsOneWidget);
      expect(find.text('Try another word.'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(surfaces.actions.map((action) => action.name), ['clear']);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(surfaces.actions, hasLength(2));

      await pumpComponents(tester, theme: _light, [
        _root('EmptyState', {'title': 'None', 'actionLabel': 'Clear'}),
      ]);
      expect(find.text('Clear'), findsNothing);
    });

    testWidgets('a dashed border and the gaps of the playground', (
      tester,
    ) async {
      await pumpComponents(tester, width: 340, theme: _light, [
        _root('EmptyState', {'title': 'None', 'description': 'Nothing yet.'}),
      ]);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              '${widget.foregroundPainter.runtimeType}' == '_DashedBorder',
        ),
        // Drawn after the inbox icon's two paths.
        paints
          ..path()
          ..path()
          ..path(
            color: const Color(0xff000000).withValues(alpha: .12),
            strokeWidth: 1,
            style: PaintingStyle.stroke,
          ),
      );
      final title = tester.getRect(find.text('None'));
      // 1px border, 32px padding, a 40px circle, 12px.
      expect(title.top, 85);
      expect(
        tester.getRect(find.text('Nothing yet.')).top - title.bottom,
        closeTo(8, .01),
      );
    });
  });

  for (final (name, theme) in [
    ('playground light', _light),
    ('playground dark', _dark),
    ('standard', A2uiKitTheme.standard(Brightness.light)),
  ]) {
    testWidgets('320px at twice the text size: $name', (tester) async {
      await pumpComponents(
        tester,
        width: 320,
        textScale: 2,
        theme: theme,
        brightness: theme.brightness,
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['a', 'b', 'c', 'd', 'e', 'f'],
          },
          {
            'id': 'a',
            'component': 'CodeBlock',
            'filename': 'a/very/long/path/to/some/component/file.tsx',
            'code': 'const a = <Foo bar={1}>text</Foo>;\n\nlet b;',
          },
          {
            'id': 'b',
            'component': 'Kbd',
            'keys': ['Ctrl', 'Shift', 'P'],
            'label': 'Open the command palette',
          },
          {'id': 'c', 'component': 'Skeleton', 'variant': 'card'},
          {'id': 'd', 'component': 'Skeleton', 'variant': 'chart'},
          {'id': 'e', 'component': 'Skeleton'},
          {
            'id': 'f',
            'component': 'EmptyState',
            'title': 'Nothing matches your search yet',
            'description': 'Try fewer words, or look through all of them.',
            'actionLabel': 'Show all of them',
            'onAction': {
              'event': {'name': 'all'},
            },
          },
        ],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Show all of them'), findsOneWidget);
    });
  }
}
