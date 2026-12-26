import 'dart:async';

import 'package:a2ui_kit/src/foundation/media/fetch_text.dart'
    if (dart.library.js_interop) 'package:a2ui_kit/src/foundation/media/fetch_text_web.dart';
import 'package:a2ui_kit/src/foundation/platform.dart';
import 'package:a2ui_kit/src/foundation/url/whatwg_url.dart';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// Where a [KitMedia] is.
enum KitMediaState {
  /// Its length and first frame are loading (`preload="metadata"`).
  loading,

  /// It can play.
  ready,

  /// It did not load, or stopped on an error: a browser's `error` event.
  failed,

  /// The app has no video_player implementation here: on Windows and Linux,
  /// unless the app adds one.
  unsupported,
}

/// A caption track of a video: CopilotKit's `captions` item, a `<track>`.
@immutable
class KitCaptionTrack {
  /// The track at [url].
  const KitCaptionTrack({
    required this.url,
    this.kind = 'subtitles',
    this.language,
    this.label,
  });

  /// `src`: a WebVTT file.
  final String url;

  /// `kind`: `subtitles`, `captions` or `descriptions`.
  final String kind;

  /// `srclang`.
  final String? language;

  /// `label`.
  final String? label;

  /// Whether a browser draws the track over the video: `descriptions` are
  /// for screen readers, and Chrome draws none.
  bool get isDrawn => kind != 'descriptions';

  /// What the captions button calls it.
  String get name => switch ((label, language)) {
    (final String label, _) when label.isNotEmpty => label,
    (_, final String language) when language.isNotEmpty => language,
    _ => 'On',
  };

  @override
  bool operator ==(Object other) =>
      other is KitCaptionTrack &&
      other.url == url &&
      other.kind == kind &&
      other.language == language &&
      other.label == label;

  @override
  int get hashCode => Object.hash(url, kind, language, label);
}

/// A media file a `<video>` or an `<audio>` plays: a video_player
/// controller, its state and its captions. It never throws: a file that
/// cannot play is [KitMediaState.failed], a platform that cannot play any is
/// [KitMediaState.unsupported].
///
/// Listen to it for all of these; dispose it with the element.
class KitMedia extends ChangeNotifier {
  /// Loads the media at [url]; the first of [captions] shows, as a
  /// `<track default>`.
  KitMedia(String url, {List<KitCaptionTrack> captions = const []})
    : _captions = captions,
      _track = _defaultTrack(captions) {
    final source = mediaUri(url);
    if (source == null) {
      _state = KitMediaState.failed;
      return;
    }
    // Elsewhere than on a phone, media plays on behind another window, as a
    // browser's does; video_player also leaves no app observer behind there
    // when the platform has no implementation.
    final isPhone =
        !kitIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final controller = _controller = VideoPlayerController.networkUrl(
      source,
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: !isPhone),
    )..addListener(_changed);
    unawaited(_load(controller));
  }

  /// Reads a caption file; a test replaces it.
  @visibleForTesting
  static Future<String> Function(Uri url) fetchCaptions = fetchText;

  /// The `default` track: the first, where a browser draws it.
  static int? _defaultTrack(List<KitCaptionTrack> captions) =>
      captions.isNotEmpty && captions.first.isDrawn ? 0 : null;

  List<KitCaptionTrack> _captions;

  /// The video's caption tracks. New ones show from the first again.
  List<KitCaptionTrack> get captions => _captions;
  set captions(List<KitCaptionTrack> value) {
    if (listEquals(value, _captions)) return;
    _captions = value;
    _track = _defaultTrack(value);
    if (_state == KitMediaState.ready) unawaited(_loadCaptions());
  }

  VideoPlayerController? _controller;

  /// The controller, or null for a URL no player is given.
  VideoPlayerController? get controller => _controller;

  /// What the player reports; a value that is not initialized without one.
  VideoPlayerValue get value =>
      _controller?.value ?? const VideoPlayerValue(duration: Duration.zero);

  KitMediaState _state = KitMediaState.loading;

  /// Whether it can play.
  KitMediaState get state => _state;

  int? _track;

  /// The caption track that shows, or null for none.
  int? get track => _track;

  bool _started = false;

  /// Whether it has played: a poster shows until then.
  bool get started => _started;

  bool _disposed = false;

  Future<void> _load(VideoPlayerController controller) async {
    try {
      await controller.initialize();
      _to(KitMediaState.ready);
      await _loadCaptions();
      // ignore: avoid_catching_errors (video_player reports a platform with no implementation so)
    } on UnimplementedError {
      _to(KitMediaState.unsupported);
    } on Object {
      _to(KitMediaState.failed);
    }
  }

  void _to(KitMediaState state) {
    if (_disposed || state == _state) return;
    _state = state;
    notifyListeners();
  }

  void _changed() {
    if (_disposed) return;
    final value = this.value;
    if (value.isPlaying) _started = true;
    if (value.hasError) _state = KitMediaState.failed;
    notifyListeners();
  }

  /// Plays, or pauses; at its end it plays from the start again.
  Future<void> toggle() async {
    final controller = _controller;
    if (controller == null || _state != KitMediaState.ready) return;
    final value = controller.value;
    if (value.isPlaying) {
      await controller.pause();
      return;
    }
    if (value.duration > Duration.zero && value.position >= value.duration) {
      await controller.seekTo(Duration.zero);
    }
    if (_disposed) return;
    await controller.play();
  }

  /// Moves to [position], kept inside the media.
  Future<void> seek(Duration position) async {
    final controller = _controller;
    if (controller == null || _state != KitMediaState.ready) return;
    final end = controller.value.duration;
    await controller.seekTo(
      position < Duration.zero
          ? Duration.zero
          : position > end
          ? end
          : position,
    );
  }

  /// Turns the sound off, or on again.
  Future<void> toggleMuted() async {
    final controller = _controller;
    if (controller == null || _state != KitMediaState.ready) return;
    await controller.setVolume(controller.value.volume > 0 ? 0 : 1);
  }

  /// Shows the next caption track, and none after the last.
  Future<void> nextTrack() async {
    final drawn = [
      for (var i = 0; i < captions.length; i++)
        if (captions[i].isDrawn) i,
    ];
    if (drawn.isEmpty) return;
    final at = drawn.indexOf(_track ?? -1);
    _track = _track == null
        ? drawn.first
        : at + 1 < drawn.length
        ? drawn[at + 1]
        : null;
    notifyListeners();
    await _loadCaptions();
  }

  /// Hands the shown track's cues to the player; a track that does not load
  /// shows nothing, as a `<track>` with an error does.
  Future<void> _loadCaptions() async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    final track = _track;
    if (track == null) {
      await controller.setClosedCaptionFile(null);
      return;
    }
    ClosedCaptionFile file;
    try {
      final url = mediaUri(captions[track].url);
      final text = url == null ? '' : await fetchCaptions(url);
      file = text.trimLeft().startsWith('WEBVTT')
          ? WebVTTCaptionFile(text)
          : _NoCaptions();
    } on Object {
      file = _NoCaptions();
    }
    if (_disposed || _track != track) return;
    await controller.setClosedCaptionFile(Future.value(file));
  }

  @override
  void dispose() {
    _disposed = true;
    _controller?.removeListener(_changed);
    unawaited(_controller?.dispose());
    super.dispose();
  }
}

class _NoCaptions extends ClosedCaptionFile {
  @override
  List<Caption> get captions => const [];
}

/// The schemes a media element of a page loads: never a file of the device
/// (`file:`, `content:`), which a page has no access to.
const Set<String> _mediaSchemes = {'http', 'https', 'data', 'blob'};

/// The URL a `<video src>` loads for [url] (resolved against the page on the
/// web), or null for one it does not load.
Uri? mediaUri(String url) {
  final parsed = WhatwgUrl.parse(url, kitPageHref);
  if (parsed == null || !_mediaSchemes.contains(parsed.scheme)) return null;
  return Uri.tryParse(parsed.href);
}

/// A media time as a browser's controls write it: `0:07`, `12:30`,
/// `1:02:03`.
String mediaTime(Duration time) {
  final seconds = time.isNegative ? 0 : time.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  return hours > 0
      ? '$hours:${two(minutes)}:${two(seconds % 60)}'
      : '$minutes:${two(seconds % 60)}';
}

// PORT STATUS: confidence=medium todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
