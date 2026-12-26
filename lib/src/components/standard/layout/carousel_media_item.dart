import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/node_guard.dart' show NodeGuard;
import 'package:a2ui_kit/src/components/standard/layout/containers.dart';
import 'package:a2ui_kit/src/components/standard/layout/flex_container.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/lightbox.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/a2ui_kit_theme.dart' show A2uiKitLook;
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// The width of a CarouselMediaItem by size: 160, 240 or 320px
/// (`CAROUSEL_MEDIA_WIDTH`, layout.tsx:571-574).
double carouselMediaWidth(A2uiSize size) => switch (size) {
  A2uiSize.sm => 160,
  A2uiSize.md => 240,
  A2uiSize.lg => 320,
};

/// The standard `CarouselMediaItem`: a slide with an image on top of its
/// `children` (layout.tsx:722-801).
///
/// `size` (md) makes it 160, 240 or 320px wide, over any `width`; the image
/// is as wide, 4:3 unless `aspectRatio` is set, and cropped to fill. A click
/// on the image opens `href` in a new tab; else it sends `onClick`; else,
/// unless `lightbox` is false, it opens every media slide of the Carousel
/// full-screen at this one (outside a Carousel, every media item of the
/// container around it). As in CopilotKit, `onVisible` is not sent, and the
/// image is no tab stop.
Widget buildCarouselMediaItem(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = CarouselMediaItemProps(props);
  final width = carouselMediaWidth(view.size);
  final css = containerCss(context, props)
    ..direction = Axis.vertical
    ..width = A2uiLength.px(width);
  // `gap: spacing(props.gap ?? 2)` (layout.tsx:777).
  css.gap = css.steps(props.value('gap') ?? 2);
  return withRole(
    props.string('role'),
    flexContainer(
      context,
      props: props,
      css: css,
      leading: [
        _Media(
          view: view,
          envelope: KitEnvelope.of(props),
          width: width,
          fontSize: css.fontSize,
        ),
      ],
      children: view.children,
      buildChild: buildChild,
      childPosition: CardScope.of(context),
      // `onVisible` reaches no element (layout.tsx:727-801).
      wired: false,
    ),
  );
}

/// Marks the slides of a Carousel (`[data-a2ui-carousel]`,
/// layout.tsx:694): a media slide's lightbox shows every one inside it.
class CarouselSlides extends InheritedWidget {
  /// Marks [child].
  const CarouselSlides({required super.child, super.key});

  @override
  bool updateShouldNotify(CarouselSlides oldWidget) => false;
}

/// The `<img>` of a CarouselMediaItem.
class _Media extends StatelessWidget {
  const _Media({
    required this.view,
    required this.envelope,
    required this.width,
    required this.fontSize,
  });

  final CarouselMediaItemProps view;
  final KitEnvelope envelope;
  final double width;
  final double fontSize;

  String get _url => view.url ?? '';
  String get _alt => view.description ?? '';
  String? get _href {
    final href = view.href;
    return href == null || href.isEmpty ? null : href;
  }

  bool get _showsLightbox =>
      view.lightbox && _href == null && view.onClick == null;

  /// The element whose media slides the lightbox shows
  /// (`own.closest("[data-a2ui-carousel]") ?? own.parentElement
  /// .parentElement`, layout.tsx:747-748).
  Element? _scope(BuildContext context) {
    final carousel = context
        .getElementForInheritedWidgetOfExactType<CarouselSlides>();
    if (carousel != null) return carousel;
    // The container around the item is the component around it: the second
    // [NodeGuard] up. The playground wraps each component in an element of its
    // own, so there it is the item's own wrapper, which holds it alone.
    final look = A2uiKitScope.maybeOf(context)?.options.look;
    if (look == A2uiKitLook.playground) return null;
    Element? container;
    var views = 0;
    context.visitAncestorElements((element) {
      if (element.widget is! NodeGuard) return true;
      container = element;
      return ++views < 2;
    });
    return container;
  }

  void _click(BuildContext context) {
    if (_href case final href?) {
      unawaited(openSafeUrl(context, href));
      return;
    }
    if (view.onClick case final onClick?) {
      unawaited(onClick());
      return;
    }
    final slides = <_Media>[];
    void visit(Element element) {
      if (element.widget case final _Media media) slides.add(media);
      element.visitChildren(visit);
    }

    _scope(context)?.visitChildren(visit);
    if (slides.isEmpty) slides.add(this);
    final index = slides.indexOf(this);
    unawaited(
      showLightbox(
        context,
        [
          for (final slide in slides)
            LightboxImage(url: slide._url, alt: slide._alt),
        ],
        index: index < 0 ? 0 : index,
        hidden: envelope.hidden,
        live: envelope.live,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final aspect = cssAspectRatio(view.aspectRatio);
    final alt = _alt;
    // Where the picture failed, a browser shows its description in its box.
    Widget failed() => Align(
      alignment: AlignmentDirectional.topStart,
      child: Text(
        alt,
        style: TextStyle(color: theme.color(A2uiColorToken.textSecondary)),
      ),
    );
    var image = KitImageFailures.hasFailed(_url)
        ? failed()
        : Image(
            image: kitNetworkImage(
              context,
              _url,
              box: aspect == null || aspect <= 0
                  ? null
                  : Size(width, width / aspect),
            ),
            width: aspect == null ? double.infinity : null,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) {
              KitImageFailures.markFailed(_url);
              return failed();
            },
          );
    image = ClipRRect(
      borderRadius: BorderRadius.circular(theme.radius('lg') ?? 12),
      child: ExcludeSemantics(child: image),
    );
    if (aspect != null) {
      image = ReplacedBox(
        sizing: ReplacedSizing(
          width: const A2uiLength.percent(1),
          aspectRatio: aspect,
          fontSize: fontSize,
        ),
        child: image,
      );
    }
    final clickable = _showsLightbox || _href != null || view.onClick != null;
    // An `<img>` with an empty `alt` is no image to a screen reader, but it
    // still takes the click.
    return Semantics(
      container: true,
      image: alt.isNotEmpty,
      label: alt.isEmpty ? null : alt,
      child: MouseRegion(
        cursor: _showsLightbox
            ? SystemMouseCursors.zoomIn
            : clickable
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: clickable ? () => _click(context) : null,
          child: image,
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/layout.tsx
