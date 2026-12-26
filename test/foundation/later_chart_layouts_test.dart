// Unit tests of the layouts behind the playground's later charts: the
// polar circle and focus of @tanstack/charts 1.1.0, its `pie` over a part
// of a turn, the treemap of d3-hierarchy 3.1.2, the Sankey layout of
// d3-sankey 0.12.3, and CSS's colour mixing. The expected values are worked
// out by hand from the published source or the CSS specification each test
// names; the two larger ones (marked so) come from a second transcription
// of the same source in another language.

import 'dart:math' as math;

import 'package:a2ui_kit/src/foundation/chart/sankey_layout.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_guides.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_polar.dart';
import 'package:a2ui_kit/src/foundation/chart/tanstack_stack.dart';
import 'package:a2ui_kit/src/foundation/chart/treemap_layout.dart';
import 'package:a2ui_kit/src/foundation/css/css_color.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _near(double value, [double by = 1e-9]) => closeTo(value, by);

void _expectRect(Rect rect, List<double> ltrb, {double by = 1e-9}) {
  expect(rect.left, _near(ltrb[0], by), reason: '$rect left of $ltrb');
  expect(rect.top, _near(ltrb[1], by), reason: '$rect top of $ltrb');
  expect(rect.right, _near(ltrb[2], by), reason: '$rect right of $ltrb');
  expect(rect.bottom, _near(ltrb[3], by), reason: '$rect bottom of $ltrb');
}

void _expectColor(Color color, int r, int g, int b, {int by = 1}) {
  expect((color.r * 255).round(), closeTo(r, by), reason: '$color red');
  expect((color.g * 255).round(), closeTo(g, by), reason: '$color green');
  expect((color.b * 255).round(), closeTo(b, by), reason: '$color blue');
}

void main() {
  _pieTests();
  _polarTests();
  _treemapTests();
  _sankeyTests();
  _colorTests();
}

void _pieTests() {
  group('polar-pie.js over a part of a turn', () {
    test('a half turn is shared by value, from its start', () {
      final slices = tanstackPie(
        [.25, .75],
        startAngle: -math.pi / 2,
        endAngle: math.pi / 2,
      );
      // span = π; the first takes π / 4: -π/2 .. -π/4.
      expect(slices[0].startAngle, _near(-math.pi / 2));
      expect(slices[0].endAngle, _near(-math.pi / 4));
      expect(slices[1].startAngle, _near(-math.pi / 4));
      expect(slices[1].endAngle, _near(math.pi / 2));
    });

    test('off a whole turn there is a gap between slices but none after the '
        'last', () {
      final slices = tanstackPie([1, 1], gapAngle: .2, endAngle: math.pi);
      // One gap: (π - .2) / 2 each (dist/proportional-interval-internal.js,
      // `gapAfterLast` false).
      const each = (math.pi - .2) / 2;
      expect(slices[0].endAngle, _near(each));
      expect(slices[1].startAngle, _near(each + .2));
      expect(slices[1].endAngle, _near(math.pi));
    });

    test('the whole-turn test forgives 1e-12 and no more '
        '(dist/polar-pie.js:4, 33)', () {
      double lastEnd(double end) =>
          tanstackPie([1, 1], gapAngle: .2, endAngle: end).last.endAngle;
      expect(lastEnd(2 * math.pi - 5e-13), _near(2 * math.pi - .2));
      expect(lastEnd(2 * math.pi - 1e-9), _near(2 * math.pi, 1e-8));
    });

    test('a sweep that runs backwards goes anticlockwise', () {
      final slices = tanstackPie([1, 3], startAngle: math.pi, endAngle: 0);
      expect(slices[0].startAngle, _near(math.pi));
      expect(slices[0].endAngle, _near(math.pi * .75));
      expect(slices[1].endAngle, _near(0));
    });
  });
}

TanstackPolarPoint _polar(
  TanstackPolarLayout layout,
  String axis,
  double angle,
  double radius, {
  String group = 'A',
  int datum = 0,
}) => TanstackPolarPoint(
  layout: layout,
  angle: angle,
  radius: radius,
  key: '$group:$axis',
  markId: 'm',
  group: group,
  datum: datum,
  color: const Color(0xff000000),
  xValue: axis,
  yValue: radius,
);

void _polarTests() {
  group('polar.js', () {
    test('the circle: half the shorter side less the inset, by the ratio', () {
      final wide = TanstackPolarLayout(
        const Rect.fromLTWH(0, 4, 300, 200),
        radiusRatio: .78,
      );
      expect(wide.center, const Offset(150, 104));
      expect(wide.radius, _near(78));
      final tall = TanstackPolarLayout(
        const Rect.fromLTWH(0, 0, 100, 240),
        inset: 2,
      );
      expect(tall.radius, 48);
      // An inset past the box leaves 0, never less.
      expect(
        TanstackPolarLayout(const Rect.fromLTWH(0, 0, 1, 1), inset: 2).radius,
        0,
      );
    });

    test('n axes share the turn, the first at 12 o’clock; one is at 0', () {
      final four = ['a', 'b', 'c', 'd'];
      expect(
        [for (var i = 0; i < 4; i++) tanstackWrappedAngle(four, i)],
        [_near(0), _near(math.pi / 2), _near(math.pi), _near(math.pi * 1.5)],
      );
      expect(tanstackWrappedAngle(['a'], 0), 0);
    });

    test('pointRadial: clockwise from 12 o’clock', () {
      Offset at(double angle) => d3PointRadial(angle, 10);
      expect(at(0).dx, _near(0));
      expect(at(0).dy, _near(-10));
      expect(at(math.pi / 2).dx, _near(10));
      expect(at(math.pi / 2).dy, _near(0));
      expect(at(math.pi).dy, _near(10));
      expect(at(math.pi * 1.5).dx, _near(-10));
    });

    test('an outside label is centred within 1e-6 of the vertical, else '
        'leads away; its baseline turns at 1px', () {
      expect(tanstackOutsideAnchor(0), TanstackAnchor.middle);
      expect(tanstackOutsideAnchor(9e-7), TanstackAnchor.middle);
      expect(tanstackOutsideAnchor(1.1e-6), TanstackAnchor.start);
      expect(tanstackOutsideAnchor(-1.1e-6), TanstackAnchor.end);
      expect(tanstackOutsideAnchor(math.pi), TanstackAnchor.middle);
      expect(tanstackOutsideAnchor(math.pi * 1.5), TanstackAnchor.end);
      expect(tanstackOutsideBaseline(.99), TanstackBaseline.middle);
      expect(tanstackOutsideBaseline(-.99), TanstackBaseline.middle);
      expect(tanstackOutsideBaseline(1), TanstackBaseline.hanging);
      expect(tanstackOutsideBaseline(-1), TanstackBaseline.alphabetic);
    });
  });

  group('polar-focus-internal.js', () {
    final layout = TanstackPolarLayout(const Rect.fromLTWH(0, 0, 200, 200));
    // North, east, south; B only north and east.
    final points = [
      _polar(layout, 'n', 0, 80),
      _polar(layout, 'e', math.pi / 2, 50),
      _polar(layout, 's', math.pi, 20),
      _polar(layout, 'n', 0, 40, group: 'B'),
      _polar(layout, 'e', math.pi / 2, 90, group: 'B'),
    ];

    test('the spoke nearest the pointer, then the point nearest it, then '
        'the others there from the centre out', () {
      // (100, 55) is on the north spoke, 45 from the centre: B at 40.
      final focused = tanstackAngleFocusResolve(points, 100, 55, 48);
      expect(focused, [points[3], points[0]]);
      // Near A's end, A leads.
      expect(tanstackAngleFocusResolve(points, 100, 25, 48), [
        points[0],
        points[3],
      ]);
    });

    test('a spoke ends at the circle: past it the distance counts, up to '
        'the most allowed', () {
      // 48 above the circle's top: just within; 48.1 is not.
      expect(tanstackAngleFocusResolve(points, 100, -48, 48), hasLength(2));
      expect(tanstackAngleFocusResolve(points, 100, -48.1, 48), isEmpty);
      // Straight away from every spoke, west: the centre is the nearest
      // place of each.
      expect(tanstackAngleFocusResolve(points, 52, 100, 48), isNotEmpty);
      expect(tanstackAngleFocusResolve(points, 51.9, 100, 48), isEmpty);
    });

    test('the keys go clockwise, one stop an axis, the innermost point', () {
      expect(tanstackAngleFocusNavigation(points), [
        points[3],
        points[1],
        points[2],
      ]);
    });
  });
}

List<List<double>> _cells(TreemapNode root) => [
  for (final n in root.leaves) [n.x0, n.y0, n.x1, n.y1],
];

void _treemapTests() {
  group('d3-hierarchy', () {
    test('squarify by hand: 50, 30 and 20 in 100 by 100', () {
      // alpha = 1 / (100 φ) = .00618. 50: worst ratio 3.24; with 30 (sum
      // 80, beta 39.55): max(50 / 39.55, 39.55 / 30) = 1.32, better; with
      // 20 (beta 61.8): 61.8 / 20 = 3.09, worse. So 50 and 30 stack in an
      // 80 wide column, 20 takes the rest.
      final root = treemapTree(['r/a', 'r/b', 'r/c'], [50, 30, 20]);
      layoutTreemap(root, 100, 100);
      final leaves = root.leaves.toList();
      _expectRect(leaves[0].rect, [0, 0, 80, 62.5]);
      _expectRect(leaves[1].rect, [0, 62.5, 80, 100]);
      _expectRect(leaves[2].rect, [80, 0, 100, 100]);
    });

    test(
      'squarify: 6, 6, 4, 3, 2, 2, 1 in 6 by 4 (a second transcription)',
      () {
        final root = treemapTree(
          [for (var i = 0; i < 7; i++) 'r/$i'],
          [6, 6, 4, 3, 2, 2, 1],
        );
        layoutTreemap(root, 6, 4);
        final want = <List<double>>[
          [0, 0, 3, 2],
          [0, 2, 3, 4],
          [3, 0, 4.714286, 2.333333],
          [4.714286, 0, 6, 2.333333],
          [3, 2.333333, 5.4, 3.166667],
          [3, 3.166667, 5.4, 4],
          [5.4, 2.333333, 6, 4],
        ];
        for (final (i, leaf) in root.leaves.indexed) {
          _expectRect(leaf.rect, want[i], by: 1e-6);
        }
      },
    );

    test('children sort from the largest down, equal ones in data order, '
        'and a parent is worth its children', () {
      final root = treemapTree(['r/a', 'r/b', 'r/c', 'r/d'], [1, 5, 3, 5]);
      expect([for (final n in root.leaves) n.datum], [1, 3, 2, 0]);
      expect(root.value, 14);
      final many = treemapTree(
        [for (var i = 0; i < 60; i++) 'r/$i'],
        [for (var i = 0; i < 60; i++) 7],
      );
      expect(
        [for (final n in many.leaves) n.datum],
        [for (var i = 0; i < 60; i++) i],
      );
    });

    test('padding: 1.5 from the edge and 3 apart; a level deeper, 3 and 6', () {
      final flat = treemapTree(['r/a', 'r/b'], [1, 1]);
      layoutTreemap(flat, 200, 100, paddingInner: 3, paddingOuter: 1.5);
      expect(_cells(flat), [
        [1.5, 1.5, 98.5, 98.5],
        [101.5, 1.5, 198.5, 98.5],
      ]);
      final deep = treemapTree(['r/g/a', 'r/g/b', 'r/h/c'], [1, 1, 2]);
      layoutTreemap(deep, 200, 100, paddingInner: 3, paddingOuter: 1.5);
      // g is 0..100 less 1.5 on each side: 97 by 97, its two halves one
      // above the other, each 1.5 smaller again.
      expect(_cells(deep), [
        [3, 3, 97, 48.5],
        [3, 51.5, 97, 97],
        [103, 3, 197, 97],
      ]);
    });

    test('one leaf fills the box, padding or not: made-up roots with one '
        'child give way to it (stratify.js:81-84)', () {
      final root = treemapTree(['r/g/a'], [4]);
      expect(root.datum, 0);
      layoutTreemap(root, 80, 60, paddingInner: 3, paddingOuter: 1.5);
      expect(_cells(root), [
        [0, 0, 80, 60],
      ]);
      // One group of two: the group is the root.
      final group = treemapTree(['r/g/a', 'r/g/b'], [4, 4]);
      layoutTreemap(group, 80, 60, paddingInner: 3, paddingOuter: 1.5);
      expect(_cells(group).first.take(2), [1.5, 1.5]);
    });

    test('a node thinner than its padding shrinks to its middle', () {
      final root = treemapTree(['r/a', 'r/b'], [1, 1]);
      layoutTreemap(root, 4, 100, paddingInner: 3, paddingOuter: 1.5);
      // 4 wide, 100 tall: the two stack, 50 tall each, 1 wide.
      expect(_cells(root), [
        [1.5, 1.5, 2.5, 48.5],
        [1.5, 51.5, 2.5, 98.5],
      ]);
      layoutTreemap(root, 2, 100, paddingInner: 3, paddingOuter: 1.5);
      for (final [x0, _, x1, _] in _cells(root)) {
        expect((x0, x1), (1, 1));
      }
    });

    test('a delimiter: its own slashes and backslashes stay in the name', () {
      final root = treemapTree(
        ['r|a/b', r'r|a\', 'r|a'],
        [3, 2, 1],
        delimiter: '|',
      );
      expect([for (final n in root.leaves) n.datum], [0, 1, 2]);
      expect(root.leaves.first.id, r'/r/a\/b');
      // A backslash before the delimiter keeps it in the name: one leaf
      // under the root, not a group.
      final escaped = treemapTree([r'r|a\|b', 'r|c'], [2, 1], delimiter: '|');
      expect(escaped.children, hasLength(2));
      expect(escaped.children.first.children, isEmpty);
    });

    test('no rows, a path twice and a sum past a double are refused', () {
      final refused = throwsA(isA<TreemapDataError>());
      expect(() => treemapTree([], []), refused);
      expect(() => treemapTree(['r/a', 'r/a'], [1, 2]), refused);
      expect(() => treemapTree(['r/a', 'r/b'], [1e308, 1e308]), refused);
    });
  });
}

SankeyLayout _sankey(
  List<(String, String, double)> links, {
  Rect extent = const Rect.fromLTRB(0, 0, 110, 100),
  double nodePadding = 20,
  int iterations = 6,
}) {
  final names = [
    ...{
      for (final (s, t, _) in links) ...[s, t],
    },
  ];
  return SankeyLayout(
    nodeCount: names.length,
    links: [
      for (final (s, t, v) in links)
        (source: names.indexOf(s), target: names.indexOf(t), value: v),
    ],
    extent: extent,
    nodeWidth: 10,
    nodePadding: nodePadding,
    iterations: iterations,
  );
}

void _sankeyTests() {
  group('d3-sankey', () {
    test('one link fills the height, straight across', () {
      final s = _sankey([('a', 'b', 7)]);
      _expectRect(s.nodes[0].rect, [0, 0, 10, 100]);
      _expectRect(s.nodes[1].rect, [100, 0, 110, 100]);
      final link = s.links.single;
      expect((link.width, link.y0, link.y1), (100, 50, 50));
      expect(s.lastLayer, 1);
    });

    test('one pass by hand: 30 and 10 out of 40, 20 apart in 100', () {
      // The scale is min(100 / 40, (100 - 20) / 40) = 2: a is 80 tall, b
      // 60, c 20. Spread at first: a 10..90, b 0..60, c 80..100. Right to
      // left: a's tops for straight links are 0 (b) and 80 - 60 = 20 (c),
      // (0 * 30 + 20 * 10) / 40 = 5: a 5..85. Left to right: b wants 5 -
      // 20 / 2 = -5 and c -5 + 60 + 20 = 75; then the column is pushed
      // back inside: b 0..60, c 80..100.
      final s = _sankey([('a', 'b', 30), ('a', 'c', 10)], iterations: 1);
      _expectRect(s.nodes[0].rect, [0, 5, 10, 85]);
      _expectRect(s.nodes[1].rect, [100, 0, 110, 60]);
      _expectRect(s.nodes[2].rect, [100, 80, 110, 100]);
      final [ab, ac] = s.links;
      expect((ab.width, ab.y0, ab.y1), (60, 35, 30));
      expect((ac.width, ac.y0, ac.y1), (20, 75, 90));
    });

    test('six passes by default', () {
      // A second transcription's a; it differs from one pass's 5.
      final s = _sankey([('a', 'b', 30), ('a', 'c', 10)]);
      expect(s.nodes[0].y0, _near(3.094205, 1e-6));
    });

    test('the playground’s sample at 640 by 280 (a second transcription)', () {
      const pricing = 'Visited pricing';
      const trial = 'Started trial';
      final s = _sankey(
        [
          ('Organic', pricing, 21000),
          ('Paid ads', pricing, 12500),
          ('Referral', pricing, 6500),
          (pricing, trial, 14200),
          (pricing, 'Bounced', 25800),
          (trial, 'Paid', 5100),
          (trial, 'Churned in trial', 9100),
        ],
        extent: const Rect.fromLTRB(2, 6, 638, 274),
        nodePadding: 14,
      );
      // Organic, Visited pricing, Paid ads, Referral, Started trial,
      // Bounced, Paid, Churned in trial.
      final want = <(List<double>, int)>[
        ([2, 6, 12, 132], 0),
        ([210.666667, 14.645338, 220.666667, 254.645338], 1),
        ([2, 146, 12, 221], 0),
        ([2, 235, 12, 274], 0),
        ([419.333333, 176.630356, 429.333333, 261.830356], 2),
        ([628, 6, 638, 160.8], 3),
        ([628, 174.8, 638, 205.4], 3),
        ([628, 219.4, 638, 274], 3),
      ];
      for (final (i, (rect, layer)) in want.indexed) {
        _expectRect(s.nodes[i].rect, rect, by: 1e-5);
        expect(s.nodes[i].layer, layer);
      }
      final links = <(double, double, double)>[
        (126, 69, 77.645338),
        (75, 183.5, 178.145338),
        (39, 254.5, 235.145338),
        (85.2, 212.045338, 219.230356),
        (154.8, 92.045338, 83.4),
        (30.6, 191.930356, 190.1),
        (54.6, 234.530356, 246.7),
      ];
      for (final (i, (width, y0, y1)) in links.indexed) {
        expect(s.links[i].width, _near(width, 1e-5));
        expect(s.links[i].y0, _near(y0, 1e-5));
        expect(s.links[i].y1, _near(y1, 1e-5));
      }
    });

    test('justify: a node nothing leaves is in the last column, another at '
        'the longest way to it', () {
      final s = _sankey([
        ('a', 'b', 1),
        ('b', 'c', 1),
        ('a', 'c', 1),
        ('a', 'd', 1),
      ]);
      expect([for (final n in s.nodes) n.layer], [0, 1, 2, 2]);
      expect([for (final n in s.nodes) n.x0], [0, 50, 100, 100]);
    });

    test('a node is worth the larger of what reaches and leaves it', () {
      final s = _sankey([('a', 'b', 10), ('b', 'c', 4)]);
      expect([for (final n in s.nodes) n.value], [10, 10, 4]);
    });

    test('nodes come closer than their padding where a column has no room', () {
      // 11 in a column 100 tall: 100 / 10 = 10 apart, not 20, and no height
      // left for them.
      final s = _sankey([for (var i = 0; i < 11; i++) ('a', 'b$i', 1)]);
      final column = s.nodes.skip(1).toList()
        ..sort((a, b) => a.y0.compareTo(b.y0));
      for (var i = 1; i < column.length; i++) {
        expect(column[i].y0 - column[i - 1].y1, _near(10, 1e-6));
      }
      expect(column.first.rect.height, _near(0));
    });

    test('a circle and a number past a double are refused', () {
      final refused = throwsA(isA<SankeyLayoutError>());
      expect(() => _sankey([('a', 'b', 1), ('b', 'a', 1)]), refused);
      expect(() => _sankey([('a', 'a', 1)]), refused);
      expect(() => _sankey([('a', 'c', 1e308), ('b', 'c', 1e308)]), refused);
    });
  });
}

void _colorTests() {
  // The primaries in OKLCH, by CSS Color 4's `lin_sRGB_to_XYZ` and
  // `XYZ_to_OKLab` (section 17): red is oklch(0.628 0.2577 29.23), as CSS
  // Images 4 writes it, blue oklch(0.452 0.3132 264.05).
  const red = Color(0xffff0000);
  const blue = Color(0xff0000ff);
  const white = Color(0xffffffff);
  const grey = Color(0xff808080);

  group('color-mix(in oklch, …)', () {
    test('its ends are its colours', () {
      _expectColor(mixOklch(red, 1, blue), 255, 0, 0);
      _expectColor(mixOklch(red, 0, blue), 0, 0, 255);
    });

    test('the hue takes the shorter way round', () {
      // 29.23 to 264.05 is 234.82 up, so 125.18 down: half way is 326.64,
      // with L (.628 + .452) / 2 and C (.2577 + .3132) / 2.
      final half = oklch(.54, .28545, 326.64);
      _expectColor(
        mixOklch(red, .5, blue),
        (half.r * 255).round(),
        (half.g * 255).round(),
        (half.b * 255).round(),
      );
    });

    test('a grey has no hue of its own', () {
      // White with red: L (1 + .628) / 2, C .2577 / 2, red's hue.
      final half = oklch(.814, .12885, 29.23);
      for (final mixed in [
        mixOklch(red, .5, white),
        mixOklch(white, .5, red),
      ]) {
        _expectColor(
          mixed,
          (half.r * 255).round(),
          (half.g * 255).round(),
          (half.b * 255).round(),
        );
      }
      final greys = mixOklch(grey, .5, white);
      expect(greys.r, _near(greys.g, 1e-3));
      expect(greys.g, _near(greys.b, 1e-3));
    });

    test('alpha mixes, and weighs the colours by it', () {
      final faint = red.withValues(alpha: 0);
      final mixed = mixOklch(faint, .5, blue);
      expect(mixed.a, .5);
      // Nothing of the clear red's lightness or chroma; only its hue, which
      // is not premultiplied.
      final want = oklch(.452, .3132, 326.64);
      _expectColor(
        mixed,
        (want.r * 255).round(),
        (want.g * 255).round(),
        (want.b * 255).round(),
      );
      expect(mixOklch(faint, .5, faint).a, 0);
    });
  });

  group("a CSS gradient's colours", () {
    test('run through Oklab, both ends as given', () {
      final colors = oklabGradient(red, blue);
      expect(colors, hasLength(17));
      expect(colors.first, red);
      expect(colors.last, blue);
      // The Oklab of red (.62796, .22486, .12585) and blue
      // (.45201, -.03246, -.31153): half way (.539985, .0962, -.09284).
      final c = math.sqrt(.0962 * .0962 + .09284 * .09284);
      final h = math.atan2(-.09284, .0962) * 180 / math.pi;
      final half = oklch(.539985, c, h);
      _expectColor(
        colors[8],
        (half.r * 255).round(),
        (half.g * 255).round(),
        (half.b * 255).round(),
      );
    });

    test('of a colour and itself stay it', () {
      for (final color in oklabGradient(grey, grey)) {
        _expectColor(color, 128, 128, 128);
      }
    });
  });
}
