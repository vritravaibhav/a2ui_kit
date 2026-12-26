import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/standard/media/css_image.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_grid.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:flutter/widgets.dart';

/// The playground `ImageGallery`: a grid of square pictures with captions
/// (content.tsx:161-195).
///
/// Two to four `columns` (3 by default), 8px apart. The first picture takes
/// two columns and two rows where that fills the last row: with more than
/// three pictures, when their number and three more fit the columns. Each
/// picture fills a 12px round tile and grows 3% under the mouse; its
/// `caption`, one line, lies over its bottom on a dark gradient. A click
/// does nothing, as in the playground.
Widget buildImageGallery(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = ImageGalleryProps(props);
  final images = <({String url, String? caption})>[
    for (final item in view.images)
      if (ComponentProps.unwrap(item) case final Map<Object?, Object?> image)
        (
          url: ComponentProps.asString(image['url']) ?? '',
          caption: ComponentProps.asString(image['caption']),
        ),
  ];
  // `Math.min(4, Math.max(2, props.columns ?? 3))`. `repeat()` takes whole
  // numbers only, so CSS drops the template of any other: one column.
  final columns = (view.columns ?? 3).clamp(2.0, 4.0);
  final isWhole = columns == columns.roundToDouble();
  final hero = images.length > 3 && (images.length + 3).remainder(columns) == 0;
  return CssGrid(
    columns: GridColumns.tracks(
      isWhole
          ? [
              for (var i = 0; i < columns.round(); i++)
                const GridTrack(fraction: 1),
            ]
          : const [GridTrack.auto()],
    ),
    rowGap: 8,
    columnGap: 8,
    implicitColumns: !isWhole,
    children: [
      for (var i = 0; i < images.length; i++)
        CssGridItem(
          key: ValueKey(i),
          placement: i == 0 && hero
              ? const GridPlacement(span: 2, rowSpan: 2)
              : GridPlacement.cell,
          child: _Tile(url: images[i].url, caption: images[i].caption),
        ),
    ],
  );
}

class _Tile extends StatefulWidget {
  const _Tile({required this.url, this.caption});

  final String url;
  final String? caption;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = playgroundTokens(context);
    final dark = A2uiKitScope.themeOf(context).brightness == Brightness.dark;
    final caption = widget.caption;
    // `bg-black/[0.03] dark:bg-white/[0.03]`, `from-black/80` and
    // `text-white/90` (content.tsx:173, :187).
    const black = Color(0xff000000);
    const white = Color(0xffffffff);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        decoration: BoxDecoration(
          color: (dark ? white : black).withValues(alpha: .03),
          border: Border.all(color: tokens.line),
          borderRadius: BorderRadius.circular(12),
        ),
        // The figure is a block box; its caption is absolute over its foot.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              // `transition duration-500 group-hover:scale-[1.03]`, on
              // Tailwind's default curve.
              AnimatedScale(
                scale: _hovered ? 1.03 : 1,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: const Cubic(.4, 0, .2, 1),
                child: CssImage(
                  url: widget.url,
                  alt: caption ?? '',
                  failedStyle: playgroundText(
                    11,
                    color: tokens.mutedForeground,
                  ),
                  sizing: const ReplacedSizing(
                    width: A2uiLength.percent(1),
                    height: A2uiLength.percent(1),
                    aspectRatio: 1,
                  ),
                ),
              ),
              if (caption != null && caption.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          black.withValues(alpha: .8),
                          black.withValues(alpha: 0),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 24, 10, 8),
                      child: Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: playgroundText(
                          11,
                          weight: FontWeight.w500,
                          color: white.withValues(alpha: .9),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/content.tsx
