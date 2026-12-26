import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';

/// U+25B6, the play sign CopilotKit draws on a video, asked for as text
/// (U+FE0E) as a browser draws it: some platforms' fonts have it as a
/// coloured emoji only.
const String playSign = '▶\ufe0e';

/// The black of a video's box and the white on it (media.tsx:690-691, :755,
/// :785, :815).
const Color videoBlack = Color(0xff000000);

/// See [videoBlack].
const Color videoWhite = Color(0xffffffff);

/// A video's picture with a play badge in its middle, filling its box: what
/// CopilotKit shows before a YouTube video plays (media.tsx:772-821), and
/// what the kit shows off the web in place of a video site's frame. A click
/// or Enter runs [onPlay].
class VideoPoster extends StatelessWidget {
  /// The picture at [posterUrl], black without one or when it fails.
  const VideoPoster({
    required this.name,
    required this.onPlay,
    this.posterUrl,
    this.borderRadius = BorderRadius.zero,
    this.isLink = false,
    this.isMerged = false,
    super.key,
  });

  /// The picture's URL.
  final String? posterUrl;

  /// What a screen reader calls it; null when the node around it is named.
  final String? name;

  /// Plays the video, or opens it.
  final VoidCallback onPlay;

  /// The box's corners.
  final BorderRadius borderRadius;

  /// Whether it is a link (it opens a page) rather than a button.
  final bool isLink;

  /// Whether its role belongs to the semantics node around it (NodeView's,
  /// for an accessibility envelope) rather than to one of its own.
  final bool isMerged;

  @override
  Widget build(BuildContext context) {
    final posterUrl = this.posterUrl;
    return Semantics(
      container: !isMerged,
      button: !isLink,
      link: isLink,
      label: name,
      onTap: onPlay,
      child: Activatable(
        excludeSemantics: true,
        onActivate: onPlay,
        borderRadius: borderRadius,
        // A plain `<button>`: the browser's own outline.
        ringColor: A2uiColorToken.outlineRing,
        ringOffset: 0,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: ColoredBox(
            color: videoBlack,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (posterUrl != null && posterUrl.isNotEmpty)
                  Image(
                    image: kitNetworkImage(context, posterUrl),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stack) =>
                        const SizedBox.shrink(),
                  ),
                Center(
                  // 56 by 40, 12px round, `rgba(0,0,0,.7)`
                  // (media.tsx:801-820).
                  child: Container(
                    width: 56,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: videoBlack.withValues(alpha: .7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      playSign,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: videoWhite,
                        fontSize: 18,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
