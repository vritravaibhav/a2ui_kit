// A component's own `width`, `minWidth` and `maxWidth` count wherever it
// stands: CopilotKit sets them on its root element, a block or a grid item
// there (shared standard/style-helpers.ts:155-165, media.tsx:728-729).

import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/block_width.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_video_player.dart';
import '../helpers/harness.dart';

const Map<String, Object?> _text = {
  'id': 'x',
  'component': 'Text',
  'text': 'x',
};

void main() {
  // The parents that stretch a child to their own width, and how wide that is
  // in the harness (360px, a List's 24px of bullets).
  const places = <String?, double>{
    null: 360,
    'List': 336,
    'Grid': 360,
    'Flow': 360,
    'Column': 360,
  };

  Future<Rect> pump(
    WidgetTester tester,
    String? parent,
    Map<String, Object?> component,
  ) async {
    fakeVideoPlayer();
    final surfaces = await pumpComponents(tester, [
      if (parent == null)
        {'id': 'root', ...component}
      else ...[
        {
          'id': 'root',
          'component': parent,
          if (parent == 'Grid' || parent == 'Flow') 'columns': 1,
          'children': ['c'],
        },
        {'id': 'c', ...component},
      ],
      _text,
    ]);
    expect(surfaces.errors, isEmpty);
    return tester.getRect(
      component['component'] == 'Video'
          ? find.byType(ReplacedBox).first
          : find.byType(DecoratedBox).last,
    );
  }

  for (final MapEntry(key: parent, value: place) in places.entries) {
    final where = parent ?? 'the surface';
    for (final (name, props, width) in <(String, Map<String, Object?>, double)>[
      ('width', {'width': 50}, 200),
      ('maxWidth', {'maxWidth': 50}, 200),
      ('a percent', {'width': '50%'}, place / 2),
      ('a width past maxWidth', {'width': 70, 'maxWidth': 50}, 200),
      ('a width under minWidth', {'width': 20, 'minWidth': 50}, 200),
      ('no width', {}, place),
    ]) {
      testWidgets('$name of a Box in $where', (tester) async {
        final box = await pump(tester, parent, {
          'component': 'Box',
          'background': 'surface',
          'children': ['x'],
          ...props,
        });
        expect(box.width, width);
      });
    }

    testWidgets('maxWidth of a Video in $where', (tester) async {
      final video = await pump(tester, parent, {
        'component': 'Video',
        'url': 'https://cdn.example.com/clip.mp4',
        'maxWidth': 50,
      });
      expect(video.size, const Size(200, 112.5));
    });

    for (final (width, expected) in [(50, 200.0), ('50%', place / 2)]) {
      testWidgets('an EntityCard of width $width in $where', (tester) async {
        final card = await pump(tester, parent, {
          'component': 'EntityCard',
          'title': 'Sam',
          'width': width,
        });
        expect(card.width, expected);
      });
    }
  }

  for (final direction in TextDirection.values) {
    testWidgets('a block of its own width sits at the start '
        '(${direction.name})', (tester) async {
      const inner = Key('inner');
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: const Center(
            child: SizedBox(
              width: 300,
              child: CssBlockWidth(
                width: A2uiLength.px(100),
                child: SizedBox(key: inner, height: 10),
              ),
            ),
          ),
        ),
      );
      final place = tester.getRect(find.byType(CssBlockWidth));
      final block = tester.getRect(find.byKey(inner));
      expect(place.size, const Size(300, 10));
      expect(block.width, 100);
      direction == TextDirection.ltr
          ? expect(block.left, place.left)
          : expect(block.right, place.right);
    });
  }

  testWidgets('a place that leaves the width open gives it no width', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: CssBlockWidth(
            width: A2uiLength.percent(1),
            child: SizedBox(width: 40, height: 10),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CssBlockWidth)), const Size(40, 10));
  });

  // composites.tsx:533-535: "A horizontal card keeps its content height inside
  // a stretched grid row. The vertical card may fill the row."
  for (final (parent, layout, fills) in [
    ('Grid', 'vertical', true),
    ('Grid', 'horizontal', false),
    ('Row', 'vertical', true),
    ('Row', 'horizontal', false),
  ]) {
    testWidgets('$layout EntityCards in a $parent '
        '${fills ? 'fill its row' : 'keep their own height'}', (tester) async {
      final surfaces = await pumpComponents(tester, width: 700, [
        {
          'id': 'root',
          'component': parent,
          if (parent == 'Grid') 'columns': 2 else 'align': 'stretch',
          'children': ['a', 'b'],
        },
        {
          'id': 'a',
          'component': 'EntityCard',
          'title': 'Short',
          'layout': layout,
        },
        {
          'id': 'b',
          'component': 'EntityCard',
          'title': 'Long',
          'description': 'Some more words, ' * 9,
          'layout': layout,
        },
      ]);
      expect(surfaces.errors, isEmpty);
      final [short, long] = tester
          .renderObjectList<RenderBox>(find.byType(ClipRRect))
          .map((box) => box.localToGlobal(Offset.zero) & box.size)
          .toList();
      expect(short.top, long.top);
      expect(short.height == long.height, fills);
      expect(short.height, fills ? long.height : lessThan(long.height));
    });
  }

  testWidgets('a new width applies at once, and the child keeps its state', (
    tester,
  ) async {
    Map<String, Object?> field(Object? width) => {
      'id': 'root',
      'component': 'Box',
      'width': ?width,
      'children': ['f'],
    };
    const input = {'id': 'f', 'component': 'TextField', 'label': 'Name'};
    final surfaces = await pumpComponents(tester, [field(null), input]);
    await tester.enterText(find.byType(EditableText), 'Sam');
    double width() => tester.getSize(find.byType(TextField)).width;
    final wide = width();
    surfaces.processor.processMessages([
      {
        'version': '1.0',
        'updateComponents': {
          'surfaceId': testSurfaceId,
          'components': [field(50)],
        },
      },
    ]);
    await tester.pump();
    expect(wide - width(), 160);
    expect(find.text('Sam'), findsOneWidget);
  });
}
