import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/catalog_options.dart';
import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/components/standard/layout/container_css.dart';
import 'package:a2ui_kit/src/components/standard/media/media_controls.dart';
import 'package:a2ui_kit/src/components/standard/media/video_poster.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/interaction/envelope.dart';
import 'package:a2ui_kit/src/foundation/interaction/links.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:a2ui_kit/src/foundation/media/kit_media.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:a2ui_kit/src/foundation/media/video_url.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/tokens.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

/// The standard `Video` (media.tsx:721-836).
///
/// A video file plays in the kit's player, after `posterUrl`, with its
/// `captions` (WebVTT; the first track shows). A YouTube video shows its
/// poster until the reader plays it, so no third-party script runs before.
/// A page of another video site, and a file that does not load, is a link
/// that opens in the browser. `aspectRatio` is `16 / 9` and `width` and
/// `maxWidth` the full width unless set (4px steps); `title` names the video
/// for screen readers.
///
/// Documented differences (README): the player's controls are the kit's, as
/// Flutter has no `<video controls>`; off the web a YouTube video opens in
/// the browser, as Flutter has no `<iframe>` there; on Windows and Linux,
/// where Flutter's video_player has no implementation, a file is a link.
Widget buildVideo(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final url = VideoProps(props).url ?? '';
  return switch (videoSourceOf(url)) {
    VideoSource.page => VideoLink.of(context, props, url: url),
    // No key: a video that plays goes on to the next URL (`isPlaying` is the
    // component's state, media.tsx:723).
    VideoSource.youtube => _YouTubeVideo(
      id: youTubeIdOf(url)!,
      url: url,
      props: props,
    ),
    VideoSource.file => _FileVideo(key: ValueKey(url), url: url, props: props),
  };
}

/// The box of a Video (media.tsx:726-733).
({ReplacedSizing sizing, BorderRadius radius}) _boxOf(
  BuildContext context,
  ComponentProps props,
) {
  final theme = A2uiKitScope.themeOf(context);
  final fontSize = baseFontSize(context);
  final css = ContainerCss.layout(
    const ComponentProps({}),
    theme: theme,
    fontSize: fontSize,
  );
  return (
    sizing: ReplacedSizing(
      width: css.steps(props.value('width')) ?? const A2uiLength.percent(1),
      maxWidth:
          css.steps(props.value('maxWidth')) ?? const A2uiLength.percent(1),
      // A ratio CSS cannot read (`16:9`) is dropped, and the content's own
      // counts.
      aspectRatio: cssAspectRatio(VideoProps(props).aspectRatio),
      fontSize: fontSize,
    ),
    radius: BorderRadius.circular(theme.radius('lg') ?? 12),
  );
}

/// CopilotKit's `VideoLink` (media.tsx:643-714): a link to a video that
/// cannot play here, in place of a dead player, on a black box as high as
/// its content. A URL that is not http or https is no link.
class VideoLink extends StatelessWidget {
  /// The link to [url] in a box of [width] and [maxWidth].
  const VideoLink({
    required this.url,
    required this.width,
    required this.maxWidth,
    this.title,
    this.envelope = KitEnvelope.none,
    this.isAudio = false,
    super.key,
  });

  /// The link of a Video of [props], in the Video's box.
  factory VideoLink.of(
    BuildContext context,
    ComponentProps props, {
    required String url,
  }) {
    final sizing = _boxOf(context, props).sizing;
    return VideoLink(
      url: url,
      title: VideoProps(props).title,
      width: sizing.width,
      maxWidth: sizing.maxWidth,
      envelope: KitEnvelope.of(props),
    );
  }

  /// The video's URL.
  final String url;

  /// The video's title.
  final String? title;

  /// The box's CSS width.
  final A2uiLength? width;

  /// The box's CSS maximum width.
  final A2uiLength? maxWidth;

  /// The component's accessibility envelope.
  final KitEnvelope envelope;

  /// Whether the file is audio: the same link, for an AudioPlayer.
  final bool isAudio;

  @override
  Widget build(BuildContext context) {
    final theme = A2uiKitScope.themeOf(context);
    final fontSize = baseFontSize(context);
    final trimmed = url.trim();
    final href = _http.hasMatch(trimmed) ? trimmed : null;
    final host = switch (hostOf(url)) {
      null || '' => null,
      final host => host,
    };
    final radius = BorderRadius.circular(theme.radius('lg') ?? 12);
    final box = CssFlex(
      flex: A2uiFlexStyle(
        justify: A2uiJustify.center,
        align: A2uiAlign.center,
        rowGap: theme.space(2),
        columnGap: theme.space(2),
      ),
      box: A2uiBoxStyle(
        width: width,
        maxWidth: maxWidth,
        padding: EdgeInsets.all(theme.space(6)),
        decoration: BoxDecoration(color: videoBlack, borderRadius: radius),
      ),
      children: [
        CssFlexItem(
          style: A2uiFlexItemStyle.normal,
          child: ExcludeSemantics(
            // `rgba(255,255,255,.15)`, 40px round (media.tsx:659-673).
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: videoWhite.withValues(alpha: .15),
                shape: BoxShape.circle,
              ),
              child: const Text(
                playSign,
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: videoWhite, fontSize: 16, height: 1),
              ),
            ),
          ),
        ),
        CssFlexItem(
          style: A2uiFlexItemStyle.normal,
          child: Text(
            title ?? (isAudio ? 'Listen to audio' : 'Watch video'),
            style: const TextStyle(
              color: videoWhite,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (host != null)
          CssFlexItem(
            style: A2uiFlexItemStyle.normal,
            child: Text(
              host,
              style: TextStyle(
                color: videoWhite.withValues(alpha: .7),
                fontSize: fontSize * .875,
              ),
            ),
          ),
      ],
    );
    if (href == null) return box;
    void open() => unawaited(openSafeUrl(context, href));
    return Semantics(
      container: !envelope.wrapped,
      link: true,
      label: envelope.label != null
          ? null
          : 'Open ${title ?? (isAudio ? 'audio' : 'video')} '
                'on ${host ?? 'its site'}',
      onTap: open,
      child: Activatable(
        excludeSemantics: true,
        onActivate: open,
        borderRadius: radius,
        // A plain `<a>`: the browser's own outline.
        ringColor: A2uiColorToken.outlineRing,
        ringOffset: 0,
        child: box,
      ),
    );
  }
}

/// The size of a `<video>` or an `<iframe>` with none of its own.
const Size _defaultSize = Size(300, 150);

final RegExp _http = RegExp('^https?:', caseSensitive: false);

/// A YouTube video (media.tsx:770-835): its poster, then on the web
/// YouTube's own player in a frame.
///
/// The player is cross-origin (youtube-nocookie.com), so
/// `allow-same-origin` only lets it use its own origin: it cannot get to
/// the page around it (media.tsx:716-720).
class _YouTubeVideo extends StatefulWidget {
  const _YouTubeVideo({
    required this.id,
    required this.url,
    required this.props,
  });

  final String id;
  final String url;
  final ComponentProps props;

  @override
  State<_YouTubeVideo> createState() => _YouTubeVideoState();
}

class _YouTubeVideoState extends State<_YouTubeVideo> {
  bool _isPlaying = false;

  void _play() {
    if (kitIsWeb) {
      setState(() => _isPlaying = true);
      return;
    }
    unawaited(
      openSafeUrl(
        context,
        safeHref(widget.url) ?? 'https://www.youtube.com/watch?v=${widget.id}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = VideoProps(widget.props);
    final envelope = KitEnvelope.of(widget.props);
    final box = _boxOf(context, widget.props);
    return ReplacedBox(
      sizing: box.sizing,
      // Without a ratio: the poster's own (hqdefault.jpg is 480 by 360), or
      // an `<iframe>`'s default.
      naturalSize: _isPlaying ? _defaultSize : const Size(480, 360),
      child: _isPlaying
          ? ClipRRect(
              borderRadius: box.radius,
              child: EmbedFrame(
                EmbedFrameSpec(
                  src:
                      'https://www.youtube-nocookie.com/embed/${widget.id}'
                      '?autoplay=1',
                  title: view.title ?? 'YouTube video',
                  ariaLabel: envelope.label,
                  ariaDescription: envelope.description,
                  allow:
                      'accelerometer; autoplay; encrypted-media; gyroscope; '
                      'picture-in-picture; fullscreen',
                  sandbox: 'allow-scripts allow-same-origin allow-presentation',
                  referrerPolicy: 'strict-origin-when-cross-origin',
                  allowFullscreen: true,
                ),
              ),
            )
          : VideoPoster(
              posterUrl: view.posterUrl ?? youTubePosterUrl(widget.id),
              name: envelope.label != null
                  ? null
                  : 'Play ${view.title ?? 'video'}',
              isMerged: envelope.wrapped,
              borderRadius: box.radius,
              onPlay: _play,
            ),
    );
  }
}

/// The caption tracks of a Video's `captions`.
List<KitCaptionTrack> _tracksOf(VideoProps view) => [
  for (final item in view.captions)
    if (ComponentProps.unwrap(item) case final Map<Object?, Object?> track)
      KitCaptionTrack(
        url: ComponentProps.asString(track['url']) ?? '',
        kind: ComponentProps.asString(track['kind']) ?? 'subtitles',
        language: ComponentProps.asString(track['language']),
        label: ComponentProps.asString(track['label']),
      ),
];

/// A video file (media.tsx:740-769): the player, or the link once it failed.
class _FileVideo extends StatefulWidget {
  const _FileVideo({required this.url, required this.props, super.key});

  final String url;
  final ComponentProps props;

  @override
  State<_FileVideo> createState() => _FileVideoState();
}

class _FileVideoState extends State<_FileVideo> {
  late final KitMedia _media;
  late KitMediaState _state;
  Route<void>? _fullScreen;

  @override
  void initState() {
    super.initState();
    _media = KitMedia(widget.url, captions: _tracksOf(VideoProps(widget.props)))
      ..addListener(_changed);
    _state = _media.state;
  }

  void _changed() {
    if (_media.state == _state) return;
    setState(() => _state = _media.state);
    if (_state == KitMediaState.failed) _leaveFullScreen();
  }

  @override
  void didUpdateWidget(_FileVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _media.captions = _tracksOf(VideoProps(widget.props));
  }

  void _toggleFullScreen() {
    if (_fullScreen != null) {
      _leaveFullScreen();
      return;
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    final options =
        A2uiKitScope.maybeOf(context)?.options ?? const A2uiKitOptions();
    final theme = A2uiKitScope.themeOf(context);
    final title = VideoProps(widget.props).title;
    final route = PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => A2uiKitScope(
        options: options,
        theme: theme,
        child: _FullScreen(
          media: _media,
          title: title,
          onLeave: _leaveFullScreen,
        ),
      ),
    );
    setState(() => _fullScreen = route);
    unawaited(
      navigator.push(route).whenComplete(() {
        if (mounted && _fullScreen == route) {
          setState(() => _fullScreen = null);
        }
      }),
    );
  }

  void _leaveFullScreen() {
    final route = _fullScreen;
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
  }

  @override
  void dispose() {
    final route = _fullScreen;
    if (route != null) {
      // The navigator cannot change while this tree is being taken down.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    _media
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_state == KitMediaState.failed || _state == KitMediaState.unsupported) {
      return VideoLink.of(context, widget.props, url: widget.url);
    }
    final view = VideoProps(widget.props);
    final envelope = KitEnvelope.of(widget.props);
    final box = _boxOf(context, widget.props);
    final natural = _media.value.size;
    return ReplacedBox(
      sizing: box.sizing,
      naturalSize: natural.isEmpty ? _defaultSize : natural,
      child: Semantics(
        container: !envelope.wrapped,
        explicitChildNodes: true,
        label: envelope.label != null ? null : view.title,
        child: ClipRRect(
          borderRadius: box.radius,
          child: _fullScreen != null
              ? const ColoredBox(color: videoBlack, child: SizedBox.expand())
              : _Player(
                  media: _media,
                  posterUrl: view.posterUrl,
                  onFullScreen: _toggleFullScreen,
                ),
        ),
      ),
    );
  }
}

/// The player over the whole app: Escape or its button leaves it.
class _FullScreen extends StatelessWidget {
  const _FullScreen({
    required this.media,
    required this.title,
    required this.onLeave,
  });

  final KitMedia media;
  final String? title;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): onLeave},
    child: FocusScope(
      autofocus: true,
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title ?? 'Video',
          child: ColoredBox(
            color: videoBlack,
            child: SafeArea(
              child: DefaultTextStyle(
                style: const TextStyle(color: videoWhite, fontSize: 16),
                child: _Player(
                  media: media,
                  onFullScreen: onLeave,
                  isFullScreen: true,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The picture of [media], `object-fit: contain` on black, its captions and
/// its controls, which hide three seconds after the last touch, move or key
/// while it plays, as a browser's do.
class _Player extends StatefulWidget {
  const _Player({
    required this.media,
    required this.onFullScreen,
    this.posterUrl,
    this.isFullScreen = false,
  });

  final KitMedia media;
  final String? posterUrl;
  final VoidCallback onFullScreen;
  final bool isFullScreen;

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  static const Duration _idle = Duration(seconds: 3);

  Timer? _timer;
  bool _isIdle = false;
  bool _hasFocus = false;
  bool _wasPlaying = false;

  @override
  void initState() {
    super.initState();
    widget.media.addListener(_changed);
    _wasPlaying = widget.media.value.isPlaying;
    if (_wasPlaying) _wait();
  }

  @override
  void didUpdateWidget(_Player oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media == widget.media) return;
    oldWidget.media.removeListener(_changed);
    widget.media.addListener(_changed);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.media.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final isPlaying = widget.media.value.isPlaying;
    if (isPlaying != _wasPlaying) {
      _wasPlaying = isPlaying;
      _awake();
    }
  }

  void _wait() {
    _timer?.cancel();
    _timer = Timer(_idle, () => setState(() => _isIdle = true));
  }

  /// Shows the controls, and hides them again later while it plays.
  void _awake() {
    _timer?.cancel();
    _timer = null;
    if (_isIdle) setState(() => _isIdle = false);
    if (widget.media.value.isPlaying) _wait();
  }

  void _tapped(TapUpDetails details) {
    // A click plays or pauses; a finger shows or hides the controls.
    if (details.kind != PointerDeviceKind.touch) {
      unawaited(widget.media.toggle());
      _awake();
      return;
    }
    if (_isIdle || !widget.media.value.isPlaying) {
      _awake();
    } else {
      _timer?.cancel();
      setState(() => _isIdle = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    final showsBar = !_isIdle || _hasFocus;
    return MouseRegion(
      onHover: (_) => _awake(),
      child: ColoredBox(
        color: videoBlack,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: _tapped,
              child: ListenableBuilder(
                listenable: media,
                builder: (context, _) => _picture(context),
              ),
            ),
            Positioned.fill(
              bottom: showsBar ? mediaControlsHeight : 8,
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: media,
                  builder: (context, _) => _Captions(media: media),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !showsBar,
                child: AnimatedOpacity(
                  opacity: showsBar ? 1 : 0,
                  // A screen reader's user has the controls all along.
                  alwaysIncludeSemantics: true,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    includeSemantics: false,
                    onFocusChange: (value) {
                      setState(() => _hasFocus = value);
                      _awake();
                    },
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            videoBlack.withValues(alpha: .7),
                            videoBlack.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: KitMediaControls(
                        media: media,
                        color: videoWhite,
                        onFullScreen: widget.onFullScreen,
                        isFullScreen: widget.isFullScreen,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picture(BuildContext context) {
    final media = widget.media;
    final posterUrl = widget.posterUrl;
    final controller = media.controller;
    final hasPoster =
        posterUrl != null && posterUrl.isNotEmpty && !media.started;
    final aspect = media.value.isInitialized ? media.value.aspectRatio : 0;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller != null && media.state == KitMediaState.ready)
          Center(
            child: AspectRatio(
              aspectRatio: aspect > 0 ? aspect.toDouble() : 16 / 9,
              child: ExcludeSemantics(child: VideoPlayer(controller)),
            ),
          ),
        if (hasPoster)
          // `poster`: over the first frame until it plays, fit as the video.
          ColoredBox(
            color: videoBlack,
            child: Image(
              image: kitNetworkImage(context, posterUrl),
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
          ),
      ],
    );
  }
}

/// The caption at the media's time, centred over the video's foot on a
/// dark band, as Chrome draws a cue.
class _Captions extends StatelessWidget {
  const _Captions({required this.media});

  final KitMedia media;

  @override
  Widget build(BuildContext context) {
    final text = media.track == null ? '' : media.value.caption.text.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ExcludeSemantics(
            child: ClipRect(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: videoBlack.withValues(alpha: .8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.fade,
                    style: TextStyle(
                      color: videoWhite,
                      // Chrome's cue is 5% of the video's height.
                      fontSize: math.max(
                        12,
                        math.min(constraints.maxHeight * .06, 28),
                      ),
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
