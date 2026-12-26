import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/bottom_baseline.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/foundation/text/inline_element.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// The size of a Favicon in pixels: its `size`, 16 by default; 0 for a
/// number no `<img width>` can be.
double faviconSize(FaviconProps view) =>
    view.size.isFinite ? math.max(0, view.size) : 0;

/// The standard `Favicon`: the icon of the site at `url`, from Google's
/// favicon service (media.tsx:457-477), which is told the site's host.
///
/// `size` is its width and height in pixels, 16 by default, and its corners
/// are 4px round. `frame` puts it in a 1px border, 2px inside the size.
/// `inline` sets it in the middle of the text's line, inside a Text. A
/// screen reader reads its `alt`, the host by default; an empty `alt` makes
/// it decorative. A `url` with no host draws nothing, and an icon that
/// fails to load leaves its box empty.
Widget buildFavicon(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = FaviconProps(props);
  final host = hostOf(view.url ?? '');
  if (host == null || host.isEmpty) return const SizedBox.shrink();
  final theme = A2uiKitScope.themeOf(context);
  // A box in a Text's line is scaled by the line; pixels stay pixels.
  final boxScale = InlineBoxScale.of(context);
  final size = faviconSize(view) / (boxScale > 0 ? boxScale : 1);
  final radius = theme.radius('xs') ?? 4;
  final alt = view.alt ?? host;
  final envelope = KitEnvelope.of(props);
  final hasName = alt.isNotEmpty;
  // The border and the padding are inside the size (`box-sizing:
  // border-box`, as every box of the kit).
  final inset = view.frame ? 3.0 : 0.0;
  Widget icon = Image.network(
    faviconSrc(host),
    fit: BoxFit.fill,
    semanticLabel: hasName ? alt : null,
    excludeFromSemantics: true,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
  );
  // An `<img>`'s radius clips its content box, inside the frame.
  icon = ClipRRect(
    borderRadius: BorderRadius.circular(math.max(0, radius - inset)),
    child: icon,
  );
  icon = DecoratedBox(
    decoration: view.frame
        ? BoxDecoration(
            color: theme.color(A2uiColorToken.surface),
            border: Border.all(
              color: theme.color(A2uiColorToken.borderDefault),
            ),
            borderRadius: BorderRadius.circular(radius),
          )
        : const BoxDecoration(),
    child: Padding(
      padding: EdgeInsets.all(math.min(inset, size / 2)),
      child: icon,
    ),
  );
  icon = Semantics(
    image: hasName,
    container: hasName && !envelope.wrapped,
    label: envelope.label != null || !hasName ? null : alt,
    // An `<img>` with a width and a height keeps them where its place is
    // wider (a List, a Grid cell, the surface).
    child: Align(
      alignment: AlignmentDirectional.topStart,
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(dimension: size, child: icon),
    ),
  );
  if (!view.inline) return icon;
  // `vertical-align: middle`: the middle of the icon is half an x-height
  // above the text's baseline (CSS 2.1, section 10.8.1); a half of the font
  // size stands in for the font's own x-height, as CSS gives `ex` where a
  // font has none (CSS Values 4, section 6.1.1).
  final fontSize = baseFontSize(context);
  return OwnBaseline(distance: size / 2 + fontSize / 4, child: icon);
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
