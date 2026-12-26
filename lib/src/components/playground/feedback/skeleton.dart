import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/charts/chart_kit.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:flutter/widgets.dart';

/// The bars of the chart variant, in percent of its height
/// (feedback.tsx:98).
const List<double> _bars = [40, 65, 50, 80, 58, 90, 72];

/// The playground `Skeleton`: grey shapes that pulse while something loads.
///
/// `variant` is `text` (the default: `lines` bars, 3 unless given, the last
/// 60% wide), `card` (a card with a round 40px picture and three lines) or
/// `chart` (a 192px card with seven bars). `lines` counts only for `text`;
/// a fraction is cut to a whole number, and none is drawn below 1.
///
/// The shapes fade to half and back every second ([ChartShimmer]) and hold
/// still when the platform asks for reduced motion.
Widget buildSkeleton(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = SkeletonProps(props);
  final tokens = playgroundTokens(context);
  switch (view.variant ?? SkeletonVariant.text) {
    case SkeletonVariant.chart:
      // `h-48 p-4` round a 1px border leaves 158px for the bars.
      return Container(
        height: 192,
        padding: const EdgeInsets.all(16),
        decoration: playgroundCardDecoration(tokens),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            for (final bar in _bars)
              Expanded(child: ChartShimmer(height: 158 * bar / 100, radius: 8)),
          ],
        ),
      );
    case SkeletonVariant.card:
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: playgroundCardDecoration(tokens),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            ChartShimmer(width: 40, height: 40),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [_Line(1 / 3), _Line(1), _Line(4 / 5)],
                ),
              ),
            ),
          ],
        ),
      );
    case SkeletonVariant.text:
      // `Array.from({length})`: ToLength, a whole number from 0.
      final lines = view.lines ?? 3;
      final count = lines.isFinite && lines > 0 ? lines.floor() : 0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (var i = 0; i < count; i++) _Line(i == count - 1 ? .6 : 1),
        ],
      );
  }
}

/// A line of text to come: 12px tall with 4px corners, [width] of the room.
class _Line extends StatelessWidget {
  const _Line(this.width);

  final double width;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: width,
    alignment: AlignmentDirectional.centerStart,
    child: const ChartShimmer(height: 12, radius: 4),
  );
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/feedback.tsx
