import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// A video_player platform that loads nothing: a test says when a player is
/// [ready] or [fail]s, and reads what the kit asked of it.
class FakeVideoPlayer extends VideoPlayerPlatform {
  /// The URL of each player made, by id (its index).
  final List<String?> urls = [];

  /// The ids of the players disposed.
  final List<int> disposed = [];

  /// The ids of the players playing.
  final Set<int> playing = {};

  /// The volume of each player.
  final Map<int, double> volumes = {};

  /// The position of each player.
  final Map<int, Duration> positions = {};

  final Map<int, StreamController<VideoEvent>> _events = {};

  /// Player [id]'s file has loaded: a browser's `loadedmetadata`.
  void ready(
    int id, {
    Duration duration = const Duration(seconds: 60),
    Size size = const Size(640, 360),
  }) => _events[id]!.add(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: duration,
      size: size,
      rotationCorrection: 0,
    ),
  );

  /// Player [id]'s file does not load, or stops: a browser's `error`.
  void fail(int id) => _events[id]!.addError(
    PlatformException(code: 'VideoError', message: 'It does not load.'),
  );

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = urls.length;
    urls.add(options.dataSource.uri);
    // A future of the test's own zone, which its pumps complete.
    _events[id] = StreamController<VideoEvent>(onCancel: Future<void>.value);
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;

  @override
  Future<void> dispose(int playerId) async => disposed.add(playerId);

  @override
  Future<void> play(int playerId) async => playing.add(playerId);

  @override
  Future<void> pause(int playerId) async => playing.remove(playerId);

  @override
  Future<void> setVolume(int playerId, double volume) async =>
      volumes[playerId] = volume;

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      positions[playerId] = position;

  @override
  Future<Duration> getPosition(int playerId) async =>
      positions[playerId] ?? Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      SizedBox.expand(key: ValueKey('video ${options.playerId}'));
}

/// Puts a [FakeVideoPlayer] in place of the platform's video_player for the
/// rest of the test.
FakeVideoPlayer fakeVideoPlayer() => _install(FakeVideoPlayer());

/// The rest of the test runs with no video_player implementation, as an app
/// on Windows or Linux does.
void noVideoPlayer() => _install(_NoVideoPlayer());

class _NoVideoPlayer extends VideoPlayerPlatform {}

T _install<T extends VideoPlayerPlatform>(T platform) {
  final before = VideoPlayerPlatform.instance;
  VideoPlayerPlatform.instance = platform;
  addTearDown(() => VideoPlayerPlatform.instance = before);
  return platform;
}
