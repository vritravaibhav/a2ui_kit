import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/standard/media/video_poster.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/media/video_url.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:flutter/widgets.dart';

/// `youtubeId` (content.tsx:27-30): the id after `youtu.be/`, `v=`,
/// `embed/` or `shorts/`, wherever it is in the URL.
final RegExp _youTube = RegExp(
  r'(?:youtu\.be/|v=|embed/|shorts/)([A-Za-z0-9_-]{11})',
);

/// `vimeoId` (content.tsx:31-33).
final RegExp _vimeo = RegExp(r'vimeo\.com/(?:video/)?([0-9]+)');

/// The playground `VideoEmbed`: a YouTube or Vimeo player at 16:9 in a 12px
/// round black box, with its `title` under it (content.tsx:197-230). Any
/// other `url` shows "Unsupported video URL".
///
/// The player is the site's own page in a frame, on the web only. Documented
/// difference (README): elsewhere the video's picture shows instead (a black
/// box for Vimeo, which gives no picture by id), and a click opens the video
/// in the browser.
Widget buildVideoEmbed(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = VideoEmbedProps(props);
  final url = view.url ?? '';
  final title = view.title;
  final tokens = playgroundTokens(context);
  final muted = playgroundText(12, color: tokens.mutedForeground);
  final youTube = _youTube.firstMatch(url)?.group(1);
  final vimeo = _vimeo.firstMatch(url)?.group(1);
  final Widget player;
  if (youTube == null && vimeo == null) {
    player = Center(child: Text('Unsupported video URL', style: muted));
  } else if (kitIsWeb) {
    player = EmbedFrame(
      EmbedFrameSpec(
        src: youTube != null
            ? 'https://www.youtube-nocookie.com/embed/$youTube'
            : 'https://player.vimeo.com/video/$vimeo',
        title: title ?? 'Video',
        allow: 'accelerometer; encrypted-media; picture-in-picture',
        allowFullscreen: true,
        lazy: true,
      ),
    );
  } else {
    // The page of the video by its id: the URL itself may only hold one.
    final (site, page) = youTube != null
        ? ('youtube.com', 'https://www.youtube.com/watch?v=$youTube')
        : ('vimeo.com', 'https://vimeo.com/$vimeo');
    player = VideoPoster(
      posterUrl: youTube != null ? youTubePosterUrl(youTube) : null,
      name: 'Open ${title ?? 'video'} on $site',
      isLink: true,
      borderRadius: BorderRadius.circular(11),
      onPlay: () => unawaited(openSafeUrl(context, page)),
    );
  }
  return CssFlex(
    flex: const A2uiFlexStyle(rowGap: 6, columnGap: 6),
    children: [
      CssFlexItem(
        style: const A2uiFlexItemStyle(width: A2uiLength.percent(1)),
        // A block box: `aspect-video w-full overflow-hidden`.
        child: ReplacedBox(
          sizing: const ReplacedSizing(
            width: A2uiLength.percent(1),
            aspectRatio: 16 / 9,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: videoBlack,
              border: Border.all(color: tokens.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: player,
            ),
          ),
        ),
      ),
      if (title != null && title.isNotEmpty)
        CssFlexItem(
          style: A2uiFlexItemStyle.normal,
          child: Text(title, style: muted),
        ),
    ],
  );
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/content.tsx
