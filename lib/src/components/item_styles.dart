import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/carousel_media_item.dart'
    show carouselMediaWidth;
import 'package:a2ui_kit/src/components/standard/media/favicon.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/block_width.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/svg/svg_drawing.dart';
import 'package:flutter/widgets.dart';

/// The components whose root takes CopilotKit's shared layout props
/// (`layoutStyle`), and so their flex item props too.
const Set<String> layoutContainerTypes = {
  'Box', 'Column', 'Row', 'Grid', 'GridItem', 'Card', 'Flow', 'FlowItem', //
  'Carousel', 'CarouselItem', 'CarouselMediaItem', 'Pressable', 'Form',
};

/// The playground components whose root is `w-full min-w-0`: in a Row they
/// share its width, and shrink below their content.
const Set<String> _fullWidthTypes = {
  // layout.tsx and content.tsx.
  'Section', 'Accordion', 'CodeBlock', 'Quote', 'ImageGallery', 'VideoEmbed',
  // data.tsx.
  'DataTable', 'StatGroup', 'KeyValueList', 'Timeline', 'Progress', //
  'RadialProgress', 'TagList', 'Agenda', 'ComparisonTable',
  // charts.tsx: `ChartFrame` (chart-kit.tsx:272-279), Sparkline and Gauge.
  'LineChart', 'AreaChart', 'BarChart', 'PieChart', 'ScatterChart', //
  'Heatmap', 'Sparkline', 'RadarChart', 'CandlestickChart', 'Treemap', //
  'SankeyChart', 'Gauge',
  // maps.tsx.
  'MapView', 'RouteMap', 'LocationCard', 'PlaceList',
  // inputs.tsx: `Field`, and Switch's own.
  'Combobox', 'Switch', 'DatePicker', 'ButtonGroup', 'ChipSelect',
  // feedback.tsx.
  'Callout', 'EmptyState', 'Alert',
  // domain.tsx.
  'WeatherCard', 'ProfileCard', 'ReceiptCard', 'EventCard', //
  'StockTicker', 'RecipeCard',
};

/// How [child] takes part in the flex container around it, from its type
/// and props, as its React renderer styles its root element.
///
/// Numbers are lengths of [step] pixels; `em` lengths resolve against
/// [fontSize].
A2uiFlexItemStyle flexItemStyleOf(
  KitNode child, {
  double step = 4,
  double fontSize = 16,
}) {
  final props = ComponentProps(child.props.peek());
  A2uiLength? steps(Object? value) {
    final length = A2uiLength.steps(value, step: step);
    return length is A2uiEm
        ? A2uiLength.px(length.resolve(fontSize: fontSize))
        : length;
  }

  final weight = props.number('weight');
  switch (child.type) {
    case final type when layoutContainerTypes.contains(type):
      final flex = props.number('flex');
      final overflow =
          (props.boolean('scrollable') ?? false) ||
          (props.boolean('clip') ?? false);
      final fixed = type == 'CarouselItem' || type == 'CarouselMediaItem';
      final grows = flex != null && flex >= 0;
      return A2uiFlexItemStyle(
        grow: fixed ? 0 : (weight ?? (grows ? flex : 0)),
        shrink: fixed ? 0 : 1,
        basis: grows && !fixed ? const A2uiLength.percent(0) : null,
        // A CarouselMediaItem's width is its size's, over `width`
        // (layout.tsx:776).
        width: type == 'CarouselMediaItem'
            ? A2uiLength.px(
                carouselMediaWidth(
                  A2uiSize.fromWire(props.value('size')) ?? A2uiSize.md,
                ),
              )
            : steps(props.value('width')),
        height: steps(props.value('height')),
        minWidth:
            steps(props.value('minWidth') ?? props.value('minSize')) ??
            A2uiLength.zero,
        maxWidth:
            steps(props.value('maxWidth') ?? props.value('maxSize')) ??
            const A2uiLength.percent(1),
        minHeight:
            steps(props.value('minHeight') ?? props.value('minSize')) ??
            (overflow ? A2uiLength.zero : null),
        maxHeight: steps(props.value('maxHeight') ?? props.value('maxSize')),
      );
    case 'Text':
      final clipped = _clipsText(props);
      if (props.boolean('inline') ?? false) {
        return A2uiFlexItemStyle(
          width: steps(props.value('width')),
          minWidth: clipped ? A2uiLength.zero : null,
        );
      }
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: steps(props.value('width')),
        minWidth: A2uiLength.zero,
        keepsWords: !clipped,
      );
    case 'Title' || 'Label':
      return A2uiFlexItemStyle(
        width: steps(props.value('width')),
        minWidth: _clipsText(props) ? A2uiLength.zero : null,
      );
    case 'ShimmerText':
      // `truncate` and `maxLines` set `overflow: hidden` (text.tsx:80-89).
      return A2uiFlexItemStyle(
        width: steps(props.value('width')),
        minWidth: _clipsText(props) ? A2uiLength.zero : null,
      );
    case 'Tooltip':
      // `align-self: flex-start; width: max-content; max-width: 100%`
      // (text.tsx:496-502).
      return const A2uiFlexItemStyle(
        alignSelf: A2uiAlign.start,
        maxWidth: A2uiLength.percent(1),
      );
    case 'Tabs':
      // `width: 100%; min-width: 0; flex-grow: weight` (layout.tsx:869-876).
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: const A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'FlashcardFlip':
      return const A2uiFlexItemStyle(width: A2uiLength.percent(1));
    case 'PopoverTrigger':
      // `width: 100%` with `block`, at least 24px each way
      // (feedback.tsx:297-305).
      return A2uiFlexItemStyle(
        width: (props.boolean('block') ?? false)
            ? const A2uiLength.percent(1)
            : null,
        minHeight: const A2uiLength.px(24),
      );
    case 'Popover' || 'PopoverContent':
      // Neither takes a weight.
      return A2uiFlexItemStyle.normal;
    case 'Caption':
      return A2uiFlexItemStyle(
        minWidth: _clipsText(props) ? A2uiLength.zero : null,
      );
    case 'Badge':
      return A2uiFlexItemStyle(
        shrink: 0,
        maxWidth: steps(props.value('maxWidth')),
        minWidth: A2uiLength.zero,
      );
    case 'Spacer':
      final min = steps(props.value('minSize') ?? 2);
      return A2uiFlexItemStyle(
        grow: 1,
        basis: const A2uiLength.percent(0),
        minWidth: min,
        minHeight: min,
      );
    case 'Divider':
      final vertical = props.value('axis') == 'vertical';
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        shrink: 0,
        alignSelf: A2uiAlign.stretch,
        width: vertical ? null : const A2uiLength.percent(1),
      );
    case 'Button':
      // inline-flex, or flex at 100% with `block`; never wider than its
      // container.
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: (props.boolean('block') ?? false)
            ? const A2uiLength.percent(1)
            : null,
        maxWidth: const A2uiLength.percent(1),
      );
    case 'TextField' ||
        'TextArea' ||
        'DateTimeInput' ||
        'ChoicePicker' ||
        'Slider':
      // The field's wrapper: `width: 100%; min-width: 0; flex-grow: weight`
      // (a Slider's own `div` takes the same, inputs.tsx:1521-1530).
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: const A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'Select' || 'SegmentedControl':
      // Their wrapper takes no weight.
      return const A2uiFlexItemStyle(
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'RadioGroup':
      return const A2uiFlexItemStyle(minWidth: A2uiLength.zero);
    case 'Icon':
      return A2uiFlexItemStyle(grow: weight ?? 0, shrink: 0);
    case 'Svg':
      // The `<svg>`'s width and height attributes (media.tsx:506-507):
      // pixels for a number, unlike the 4px steps of the layout props.
      return A2uiFlexItemStyle(
        width: svgLengthOf(
          props.value('width') ?? props.value('size') ?? '100%',
        ),
        height: svgLengthOf(props.value('height') ?? props.value('size')),
      );
    case 'Chart':
      // `width: 100%; min-width: 0` (Chart.tsx:500).
      return const A2uiFlexItemStyle(
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'LinkCard':
      return const A2uiFlexItemStyle(width: A2uiLength.percent(1));
    case 'EntityCard':
      return A2uiFlexItemStyle(
        width: steps(props.value('width')) ?? const A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
        maxWidth: const A2uiLength.percent(1),
        // composites.tsx:535.
        alignSelf: props.value('layout') == 'horizontal'
            ? A2uiAlign.start
            : null,
      );
    case 'List':
      // A horizontal one scrolls (`overflow-x: auto`, data.tsx:387).
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        minWidth: props.value('direction') == 'horizontal'
            ? A2uiLength.zero
            : null,
      );
    case 'Code':
      // It scrolls sideways (`overflow-x: auto`, text.tsx:387), so it may be
      // narrower than its text.
      return const A2uiFlexItemStyle(minWidth: A2uiLength.zero);
    case 'PulseIndicator':
      // `flex: none` (feedback.tsx:118).
      return const A2uiFlexItemStyle(shrink: 0);
    case 'Table':
      // `.a2ui-std-table-wrap{width:100%;max-width:100%;min-width:0}`
      // (styles.ts:73).
      return const A2uiFlexItemStyle(
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
        maxWidth: A2uiLength.percent(1),
      );
    case 'Image':
      final variant = props.value('variant');
      final variantWidth = switch (variant) {
        'icon' => const A2uiLength.px(24),
        'avatar' => const A2uiLength.px(40),
        'smallFeature' ||
        'largeFeature' ||
        'header' => const A2uiLength.percent(1),
        _ => null,
      };
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width:
            steps(props.value('width')) ??
            (props.value('aspectRatio') != null
                ? const A2uiLength.percent(1)
                : variantWidth),
        height:
            steps(props.value('height')) ??
            switch (variant) {
              'icon' => const A2uiLength.px(24),
              'avatar' => const A2uiLength.px(40),
              _ => null,
            },
        minWidth: steps(props.value('minWidth')),
        minHeight: steps(props.value('minHeight')),
        maxWidth:
            steps(props.value('maxWidth')) ??
            (variant == 'smallFeature'
                ? const A2uiLength.px(160)
                : const A2uiLength.percent(1)),
        maxHeight: steps(props.value('maxHeight')),
      );
    case 'Favicon':
      // The `<img>`'s width and height attributes (media.tsx:465-466).
      final size = A2uiLength.px(faviconSize(FaviconProps(props)));
      return A2uiFlexItemStyle(width: size, height: size);
    case 'Video':
      // media.tsx:726-733.
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: steps(props.value('width')) ?? const A2uiLength.percent(1),
        maxWidth: steps(props.value('maxWidth')) ?? const A2uiLength.percent(1),
      );
    case 'AudioPlayer':
      // `width: 100%; min-width: 0; flex-grow: weight` (media.tsx:844-852).
      return A2uiFlexItemStyle(
        grow: weight ?? 0,
        width: const A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'HtmlView':
      // Pixels for a number (media.tsx:883-884).
      return A2uiFlexItemStyle(
        width: A2uiLength.pixels(props.value('width') ?? '100%'),
        height: A2uiLength.pixels(props.value('height') ?? 360),
      );
    case 'Map' || 'ImageGrid':
      // `width: 100%` (Map.tsx:311, composites.tsx).
      return const A2uiFlexItemStyle(width: A2uiLength.percent(1));
    case 'Stat':
      // `w-full min-w-0 flex-1`.
      return const A2uiFlexItemStyle(
        grow: 1,
        basis: A2uiLength.percent(0),
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case final type when _fullWidthTypes.contains(type):
      // `w-full min-w-0`.
      return const A2uiFlexItemStyle(
        width: A2uiLength.percent(1),
        minWidth: A2uiLength.zero,
      );
    case 'Skeleton':
      // `w-full` alone (feedback.tsx:98-121).
      return const A2uiFlexItemStyle(width: A2uiLength.percent(1));
    case 'Heading' || 'Avatar' || 'AvatarGroup' || 'Rating':
      // `min-w-0`.
      return const A2uiFlexItemStyle(minWidth: A2uiLength.zero);
    default:
      return A2uiFlexItemStyle(grow: weight ?? 0);
  }
}

/// [child], the widget of [node], at its own CSS width where its place is no
/// flex container of the kit: a List's row, a Grid's or Flow's cell, the
/// surface itself. A flex container takes the width from [flexItemStyleOf].
class OwnWidth extends StatelessWidget {
  /// Gives [child] the width [node]'s props ask for.
  const OwnWidth({required this.node, required this.child, super.key});

  /// The component.
  final KitNode node;

  /// The component's widget.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final step = A2uiKitScope.themeOf(context).spacingStep;
    final fontSize = baseFontSize(context);
    return ChildPropsBuilder<A2uiFlexItemStyle>(
      children: [node],
      derive: (node) => flexItemStyleOf(node, step: step, fontSize: fontSize),
      builder: (context, styles) => CssBlockWidth(
        width: styles.single.width,
        minWidth: styles.single.minWidth,
        maxWidth: styles.single.maxWidth,
        child: child,
      ),
    );
  }
}

/// Whether [child]'s root has a preferred aspect ratio (CSS `aspect-ratio`),
/// which a grid's `normal` alignment keeps rather than stretching it (CSS
/// Grid 1, section 6.2): a FlowItem's (`1 / 1` unless set, react-core
/// standard/layout.tsx:563-567), a Video's (`16 / 9`, media.tsx:728) or a
/// layout container's `aspectRatio`
/// (`layoutStyle`, shared standard/style-helpers.ts:165), when CSS reads it.
bool hasAspectRatio(KitNode child) {
  final props = ComponentProps(child.props.peek());
  final ratio = child.type == 'FlowItem'
      ? props.value('aspectRatio') ?? '1 / 1'
      : child.type == 'Video'
      ? VideoProps(props).aspectRatio
      : layoutContainerTypes.contains(child.type)
      ? props.value('aspectRatio')
      : null;
  return cssAspectRatio(ratio) != null;
}

/// Whether [child]'s root is inline-level, so that in a block container
/// (a Table cell) it sits on a line with the text around it rather than
/// on a line of its own: a Badge (`inline-flex`, text.tsx:337-339), a Link
/// (an `<a>`, or `inline-flex`, text.tsx:452-493), a Button that is not
/// `block` (`inline-flex`, inputs.tsx:303), a Text, Icon or Favicon with
/// `inline` (text.tsx:176, media.tsx:427, :468), a Bold, Italic, Underline or
/// Strikethrough (a `<strong>`, `<em>`, `<u>`, `<s>`, text.tsx:257-298),
/// a CheckBox and a Radio (`inline-flex`, inputs.tsx:1199, :1252-1259), a
/// Citation (`inline-flex`, composites.tsx:246), a PulseIndicator
/// (`inline-block`, feedback.tsx:115), a Kbd (`inline-flex`,
/// renderers/content.tsx:233), a ShimmerText (`inline-block`, text.tsx:431),
/// a Tooltip, a Popover and a Modal's trigger (`inline-flex`, text.tsx:493,
/// feedback.tsx:267, :513), a Math that is not `block` (a `<span>`,
/// text.tsx:395-417), and a layout container with `inline` (`inline-flex`,
/// shared standard/style-helpers.ts:144). Every other component's root is a
/// block (a `div`, or `display: block`).
bool isInlineLevel(KitNode child) {
  final props = ComponentProps(child.props.peek());
  return switch (child.type) {
    'Badge' || 'Link' || 'CheckBox' || 'Radio' => true,
    'Citation' || 'PulseIndicator' || 'Kbd' => true,
    'ShimmerText' || 'Tooltip' || 'Popover' || 'Modal' => true,
    'Bold' || 'Italic' || 'Underline' || 'Strikethrough' => true,
    'Button' || 'Math' => !(props.boolean('block') ?? false),
    'Text' || 'Icon' || 'Favicon' => props.boolean('inline') ?? false,
    final type when layoutContainerTypes.contains(type) =>
      props.boolean('inline') ?? false,
    _ => false,
  };
}

/// Whether text props clip their text (`overflow: hidden`), which drops a
/// flex item's automatic minimum size to zero.
bool _clipsText(ComponentProps props) =>
    (props.boolean('truncate') ?? false) || (props.number('maxLines') ?? 0) > 0;

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/layout.tsx
