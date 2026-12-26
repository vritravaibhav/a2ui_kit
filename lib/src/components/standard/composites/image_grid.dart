import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/media/css_image.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/lightbox.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_grid.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/text_styles.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// One picture of an ImageGrid.
typedef _GridImage = ({
  String url,
  String? description,
  String? caption,
  String? href,
});

/// The standard `ImageGrid`: a gallery of pictures (composites.tsx:672-748).
///
/// `columns` (3 by default) equal columns, `gap` steps apart (2, 8px);
/// each picture fills its cell at `aspectRatio` (`1 / 1`), 8px round, with
/// its `caption` under it. `layout: "bento"` makes the first picture two
/// columns wide and two rows high, and fills the holes round it. A click
/// opens the picture's `href` in a new tab, or all the pictures full-screen
/// at that one, with arrows between them. No pictures draw nothing.
///
/// As in CopilotKit, a click is the pointer's only: its `<img onClick>` is
/// no tab stop.
Widget buildImageGrid(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ImageGridProps(props);
  final images = <_GridImage>[
    for (final item in view.images)
      if (ComponentProps.unwrap(item) case final Map<Object?, Object?> image)
        (
          url: ComponentProps.asString(image['url']) ?? '',
          description: ComponentProps.asString(image['description']),
          caption: ComponentProps.asString(image['caption']),
          href: ComponentProps.asString(image['href']),
        ),
  ];
  if (images.isEmpty) return const SizedBox.shrink();
  final theme = A2uiKitScope.themeOf(context);
  final fontSize = baseFontSize(context);
  final css = ContainerCss.layout(
    const ComponentProps({}),
    theme: theme,
    fontSize: fontSize,
  );
  final columns = view.columns.isFinite
      ? math.max(1, view.columns.floor()).clamp(1, cssGridMaxTracks)
      : 1;
  final isBento = view.layout == ImageGridLayout.bento && images.length > 1;
  final gap =
      css
          .steps(props.value('gap') ?? 2)
          ?.resolve(percentBase: 0, fontSize: fontSize) ??
      0;
  // An aspect ratio CSS cannot read is none: the picture's own.
  final aspect = cssAspectRatio(view.aspectRatio);
  final radius = BorderRadius.circular(theme.radius('md') ?? 8);
  final (em, lineHeight) = textScale(A2uiTextSize.xs);
  final secondary = theme.color(A2uiColorToken.textSecondary);
  final caption = TextStyle(
    fontSize: fontSize * em,
    height: lineHeight,
    color: secondary,
  );
  final envelope = KitEnvelope.of(props);

  void open(int index) {
    final href = images[index].href;
    if (href != null && href.isNotEmpty) {
      unawaited(openSafeUrl(context, href));
      return;
    }
    unawaited(
      showLightbox(
        context,
        [
          for (final image in images)
            LightboxImage(url: image.url, alt: image.description),
        ],
        index: index,
        hidden: envelope.hidden,
        live: envelope.live,
      ),
    );
  }

  Widget figure(int index) {
    final image = images[index];
    final isLead = isBento && index == 0;
    final text = image.caption;
    final href = image.href;
    return CssFlex(
      flex: const A2uiFlexStyle(rowGap: 4, columnGap: 4),
      children: [
        CssFlexItem(
          // `width: 100%; height: 100%`: the whole cell once the grid gives
          // it a height, less the caption.
          style: const A2uiFlexItemStyle(
            width: A2uiLength.percent(1),
            height: A2uiLength.percent(1),
          ),
          child: MouseRegion(
            cursor: href != null && href.isNotEmpty
                ? SystemMouseCursors.click
                : SystemMouseCursors.zoomIn,
            // One `<img alt onClick>`: its name and its tap are one node.
            child: MergeSemantics(
              child: GestureDetector(
                onTap: () => open(index),
                child: ClipRRect(
                  borderRadius: radius,
                  child: CssImage(
                    url: image.url,
                    alt: image.description ?? '',
                    failedStyle: caption,
                    sizing: ReplacedSizing(
                      width: const A2uiLength.percent(1),
                      height: const A2uiLength.percent(1),
                      aspectRatio: isLead ? null : aspect,
                      fontSize: fontSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (text != null && text.isNotEmpty)
          CssFlexItem(
            style: A2uiFlexItemStyle.normal,
            child: Text(text, style: caption),
          ),
      ],
    );
  }

  return CssGrid(
    columns: GridColumns.tracks([
      for (var i = 0; i < columns; i++) const GridTrack(fraction: 1),
    ]),
    rowGap: gap,
    columnGap: gap,
    dense: isBento,
    children: [
      for (var i = 0; i < images.length; i++)
        CssGridItem(
          key: ValueKey('${images[i].url}-$i'),
          placement: isBento && i == 0
              ? GridPlacement(span: math.min(2, columns), rowSpan: 2)
              : GridPlacement.cell,
          child: figure(i),
        ),
    ],
  );
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/composites.tsx
