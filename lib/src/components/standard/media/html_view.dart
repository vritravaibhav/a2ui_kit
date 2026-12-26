import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/focusable_scroll_box.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

/// The standard `HtmlView`: the document `html` in a bordered box, `height`
/// (360) and `width` (the full width) in pixels when numbers
/// (media.tsx:872-889). `title` names it for screen readers.
///
/// On the web it is an `<iframe>` with an empty sandbox: no scripts, no
/// forms, no popups and no access to the page. Documented difference
/// (README): elsewhere Flutter has no `<iframe>`, so the document is drawn as
/// Flutter widgets: its text, pictures, tables and inline styles, in the
/// app's font and colour; no scripts, `<style>` sheets, forms, frames or
/// drawings, and a link opens in the browser on a click or a tap, not by the
/// keyboard.
Widget buildHtmlView(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = HtmlViewProps(props);
  final html = view.html ?? '';
  final title = view.title ?? 'HTML content';
  final theme = A2uiKitScope.themeOf(context);
  final radius = theme.radius('md') ?? 8;
  final inner = BorderRadius.circular(radius > 1 ? radius - 1 : 0);
  return ReplacedBox(
    sizing: ReplacedSizing(
      width: _px(view.width, const A2uiLength.percent(1)),
      height: _px(view.height, const A2uiLength.px(360)),
      fontSize: baseFontSize(context),
    ),
    // An `<iframe>`'s size where CSS gives none.
    naturalSize: const Size(300, 150),
    child: Container(
      decoration: BoxDecoration(
        color: theme.color(A2uiColorToken.surface),
        border: Border.all(color: theme.color(A2uiColorToken.borderDefault)),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: inner,
        child: kitIsWeb
            ? EmbedFrame(
                EmbedFrameSpec(title: title, sandbox: '', srcdoc: html),
              )
            : _StaticHtml(
                // Another document starts at its top.
                key: ValueKey(html),
                html: html,
                title: title,
                borderRadius: inner,
              ),
      ),
    ),
  );
}

/// `px(value ?? fallback)` (media.tsx:45-48): pixels for a number, CSS for a
/// string; CSS that is no length is dropped, as a browser drops it.
A2uiLength? _px(Object? value, A2uiLength fallback) =>
    value == null ? fallback : A2uiLength.pixels(value);

/// The document off the web: static, with nothing that runs or reads the
/// device.
class _StaticHtml extends StatelessWidget {
  const _StaticHtml({
    required this.html,
    required this.title,
    required this.borderRadius,
    super.key,
  });

  final String html;
  final String title;
  final BorderRadius borderRadius;

  /// The elements that show nothing, or need a browser. A `<noscript>`
  /// shows, as in the frame, which runs no scripts.
  static const Set<String> _hidden = {
    'head', 'title', 'template', 'iframe', 'object', 'embed', //
    'svg', 'canvas', 'video', 'audio', 'input', 'select', 'textarea', 'dialog',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: title,
    child: FocusableScrollBox(
      keyboardScroller: true,
      borderRadius: borderRadius,
      child: FocusableScrollBox.scrollView(
        axis: Axis.vertical,
        child: Padding(
          // The `<body>`'s own margin.
          padding: const EdgeInsets.all(8),
          child: HtmlWidget(
            html,
            factoryBuilder: _WebImagesOnly.new,
            // Nothing in its place, whatever `display` its own style has.
            customWidgetBuilder: (element) =>
                _hidden.contains(element.localName)
                ? const SizedBox.shrink()
                : null,
            onTapUrl: (url) {
              // The document's own anchors scroll to their element.
              if (url.startsWith('#')) return false;
              unawaited(openSafeUrl(context, url));
              return true;
            },
          ),
        ),
      ),
    ),
  );
}

/// Draws pictures from the web and from `data:` only: the document is the
/// model's, and a page has no access to the app's assets or files.
class _WebImagesOnly extends WidgetFactory {
  @override
  ImageProvider? imageProviderFromAsset(String url) => null;

  @override
  ImageProvider? imageProviderFromFileUri(String url) => null;

  @override
  ImageProvider? imageProviderFromNetwork(String url) =>
      _web.hasMatch(url) ? super.imageProviderFromNetwork(url) : null;

  static final RegExp _web = RegExp('^https?:', caseSensitive: false);
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
