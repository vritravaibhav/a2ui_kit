import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/media/media_controls.dart';
import 'package:a2ui_kit/src/components/standard/media/video.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/media/kit_media.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// The standard `AudioPlayer`: the player of the audio file at `url`, the
/// full width, with its `description` above it (media.tsx:838-870). The
/// description also names the player for screen readers.
///
/// A file that does not load leaves the player greyed, as a browser does.
/// Documented differences (README): the player's controls are the kit's, as
/// Flutter has no `<audio controls>`; on Windows and Linux, where Flutter's
/// video_player has no implementation, a link opens the file.
Widget buildAudioPlayer(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = AudioPlayerProps(props);
  final description = view.description;
  final theme = A2uiKitScope.themeOf(context);
  final url = view.url ?? '';
  return CssFlex(
    flex: A2uiFlexStyle(rowGap: theme.space(1), columnGap: theme.space(1)),
    children: [
      if (description != null && description.isNotEmpty)
        CssFlexItem(
          style: A2uiFlexItemStyle.normal,
          child: Text(
            description,
            style: TextStyle(
              fontSize: baseFontSize(context) * .875,
              color: theme.color(A2uiColorToken.textSecondary),
            ),
          ),
        ),
      CssFlexItem(
        style: const A2uiFlexItemStyle(width: A2uiLength.percent(1)),
        child: _Audio(key: ValueKey(url), url: url, description: description),
      ),
    ],
  );
}

class _Audio extends StatefulWidget {
  const _Audio({required this.url, required this.description, super.key});

  final String url;
  final String? description;

  @override
  State<_Audio> createState() => _AudioState();
}

class _AudioState extends State<_Audio> {
  late final KitMedia _media;
  late KitMediaState _state;

  @override
  void initState() {
    super.initState();
    _media = KitMedia(widget.url)..addListener(_changed);
    _state = _media.state;
  }

  void _changed() {
    if (_media.state == _state) return;
    setState(() => _state = _media.state);
  }

  @override
  void dispose() {
    _media
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_state == KitMediaState.unsupported) {
      return VideoLink(
        url: widget.url,
        title: widget.description,
        isAudio: true,
        width: const A2uiLength.percent(1),
        maxWidth: const A2uiLength.percent(1),
      );
    }
    final theme = A2uiKitScope.themeOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.description,
      // Chrome's `<audio controls>`: a pill 54px high.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.color(A2uiColorToken.surfaceSecondary),
          borderRadius: BorderRadius.circular(mediaControlsHeight / 2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: KitMediaControls(
            media: _media,
            color: theme.color(A2uiColorToken.textDefault),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
