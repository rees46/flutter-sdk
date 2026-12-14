// A fake video platform for the widget tests of the stories: players are created and
// get their events when a test sends them.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Players the viewer creates; their events come when a test sends them.
class FakeVideos extends VideoPlayerPlatform {
  final List<String> created = <String>[];
  final List<int> disposed = <int>[];

  /// Calls of the players: `play 0`, `pause 0`, `volume 0 0.0`, `looping 0 true`.
  final List<String> calls = <String>[];

  /// Mix with others asked of the platform.
  final List<bool> mixWithOthers = <bool>[];

  /// Players not disposed yet.
  int get alive => created.length - disposed.length;
  final Map<int, StreamController<VideoEvent>> _events =
      <int, StreamController<VideoEvent>>{};

  @override
  Future<void> init() async {}

  @override
  Future<int?> create(DataSource dataSource) async => createWithOptions(
    VideoCreationOptions(
      dataSource: dataSource,
      viewType: VideoViewType.textureView,
    ),
  );

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = created.length;
    created.add(options.dataSource.uri ?? '');
    _events[id] = StreamController<VideoEvent>();
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;

  /// Data of player [id] came: buffered up to [seconds].
  void buffer(int id, int seconds) => _events[id]!.add(
    VideoEvent(
      eventType: VideoEventType.bufferingUpdate,
      buffered: <DurationRange>[
        DurationRange(Duration.zero, Duration(seconds: seconds)),
      ],
    ),
  );

  /// Player [id] played to its end.
  void complete(int id) =>
      _events[id]!.add(VideoEvent(eventType: VideoEventType.completed));

  /// Player [id] failed.
  void fail(int id) => _events[id]!.addError(
    PlatformException(code: 'VideoError', message: 'cannot play'),
  );

  /// Player [id] is ready to play.
  void ready(int id) => _events[id]!.add(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(seconds: 30),
      size: const Size(100, 100),
    ),
  );

  @override
  Future<void> dispose(int playerId) async => disposed.add(playerId);

  @override
  Future<void> setLooping(int playerId, bool looping) async =>
      calls.add('looping $playerId $looping');

  @override
  Future<void> play(int playerId) async => calls.add('play $playerId');

  @override
  Future<void> pause(int playerId) async => calls.add('pause $playerId');

  @override
  Future<void> setVolume(int playerId, double volume) async =>
      calls.add('volume $playerId $volume');

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => const SizedBox();

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async =>
      this.mixWithOthers.add(mixWithOthers);

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}
}
