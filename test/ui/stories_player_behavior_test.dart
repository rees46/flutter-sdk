// The behaviour of the player set in the theme of the block (DEV-4951): the swipe that
// closes it, video slides on a slow network, the order of the viewed campaigns.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_media_cache.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_player_behavior.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_sound.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'stories_v3_harness.dart';

/// Players the viewer creates; their events come when a test sends them.
class _FakeVideos extends VideoPlayerPlatform {
  final List<String> created = <String>[];
  final List<int> disposed = <int>[];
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
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => const SizedBox();

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}
}

/// No disk: videos play from the network, the cache fill only reports its bytes.
class _NoCache extends StoriesMediaCache {
  final List<String> cancelled = <String>[];

  @override
  Future<File?> cached(String url) async => null;

  @override
  void fill(String url) {}

  @override
  void preload(String url) {}

  @override
  void cancel(String url) => cancelled.add(url);
}

/// A picture that is ready at once: no decoding in the fake time of the tests.
class _ReadyImage extends ImageProvider<_ReadyImage> {
  const _ReadyImage(this.image);

  final ui.Image image;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ReadyImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _ReadyImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture<ImageInfo>(ImageInfo(image: image.clone())),
  );
}

Map<String, dynamic> _video(String id, {int duration = 2}) => <String, dynamic>{
  'id': id,
  'type': 'video',
  'background': 'https://cdn.example/$id.mp4',
  'preview': 'https://cdn.example/$id.jpg',
  'duration': duration,
  'elements': <Map<String, dynamic>>[
    <String, dynamic>{
      'type': 'text_block',
      'text_input': 'Slide $id',
      'font_size': 20,
      'y_offset': 60,
    },
  ],
};

Story _story(String id, {bool viewed = false, bool pinned = false}) => Story(
  id: id,
  name: id,
  avatar: '',
  viewed: viewed,
  pinned: pinned,
  slides: const <StorySlide>[],
);

void main() {
  group('close_swipe', () {
    test('a vertical swipe longer than 100 in the direction of the theme', () {
      const any = StoriesSettings();
      const down = StoriesSettings(closeSwipe: StoriesCloseSwipe.down);
      const up = StoriesSettings(closeSwipe: StoriesCloseSwipe.up);
      expect(storiesClosesBySwipe(any, 0, 150), isTrue);
      expect(storiesClosesBySwipe(any, 0, -150), isTrue);
      expect(storiesClosesBySwipe(any, 0, 100), isFalse, reason: 'too short');
      expect(storiesClosesBySwipe(any, 160, 150), isFalse, reason: 'sideways');
      expect(storiesClosesBySwipe(down, 0, 150), isTrue);
      expect(storiesClosesBySwipe(down, 0, -150), isFalse);
      expect(storiesClosesBySwipe(up, 0, -150), isTrue);
      expect(storiesClosesBySwipe(up, 0, 150), isFalse);
    });
  });

  group('viewed_order', () {
    test('end: pinned, unviewed, viewed — a stable order', () {
      final stories = <Story>[
        _story('a', viewed: true),
        _story('b'),
        _story('p', viewed: true, pinned: true),
        _story('c', viewed: true),
        _story('d'),
      ];
      List<String> ids(List<Story> list) => <String>[
        for (final story in list) story.id,
      ];
      const end = StoriesSettings(viewedOrder: StoriesViewedOrder.end);
      bool viewed(Story story) => story.viewed;
      expect(ids(storiesOrderViewed(end, stories, viewed: viewed)), <String>[
        'p',
        'b',
        'd',
        'a',
        'c',
      ]);
      // Viewed since the last ordering ("a" was not): to the very end.
      expect(
        ids(
          storiesOrderViewed(
            end,
            stories,
            viewed: viewed,
            viewedBefore: <String>{'c', 'p'},
          ),
        ),
        <String>['p', 'b', 'd', 'c', 'a'],
      );
      expect(
        storiesOrderViewed(const StoriesSettings(), stories, viewed: viewed),
        same(stories),
      );
    });
  });

  group('the player', () {
    final h = StoriesV3Harness();
    late _FakeVideos videos;
    late _NoCache cache;
    late VideoPlayerPlatform platform;
    late StoriesMediaCache previousCache;

    setUp(() {
      h.setUp();
      platform = VideoPlayerPlatform.instance;
      videos = _FakeVideos();
      VideoPlayerPlatform.instance = videos;
      previousCache = StoriesMediaCache.instance;
      cache = _NoCache();
      StoriesMediaCache.instance = cache;
      StoriesNetwork.api = h.api;
      StoriesSound.api = h.api;
    });

    tearDown(() {
      h.tearDown();
      VideoPlayerPlatform.instance = platform;
      StoriesMediaCache.instance = previousCache;
    });

    Future<void> bar(WidgetTester tester) async {
      final image = (await tester.runAsync(createTestImage))!;
      await h.bar(tester, imageProvider: (url) => _ReadyImage(image));
    }

    // The controller disposes its player past a real-time await.
    Future<void> flush(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    List<String> views() => <String>[
      for (final event in h.sent())
        if (event.startsWith('view ')) event.substring(5),
    ];

    testWidgets('close_swipe: up closes, down does not', (tester) async {
      h.settings = <String, dynamic>{'close_swipe': 'up'};
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[harnessSlide('101')]),
      );
      await bar(tester);
      await h.open(tester, 'Story 5');
      final viewer = find.byType(PersonalizationStoryViewer);
      await tester.timedDrag(
        viewer,
        const Offset(0, 250),
        const Duration(milliseconds: 300),
      );
      await h.settle(tester);
      expect(viewer, findsOneWidget);
      await tester.timedDrag(
        viewer,
        const Offset(0, -250),
        const Duration(milliseconds: 300),
      );
      await h.settle(tester);
      expect(viewer, findsNothing);
    });

    testWidgets('close_swipe: down does not close upwards', (tester) async {
      h.settings = <String, dynamic>{'close_swipe': 'down'};
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[harnessSlide('101')]),
      );
      await bar(tester);
      await h.open(tester, 'Story 5');
      final viewer = find.byType(PersonalizationStoryViewer);
      await tester.timedDrag(
        viewer,
        const Offset(0, -250),
        const Duration(milliseconds: 300),
      );
      await h.settle(tester);
      expect(viewer, findsOneWidget);
      await tester.timedDrag(
        viewer,
        const Offset(0, 250),
        const Duration(milliseconds: 300),
      );
      await h.settle(tester);
      expect(viewer, findsNothing);
    });

    testWidgets('viewed_order end: at load and after the player closes', (
      tester,
    ) async {
      h.settings = <String, dynamic>{'viewed_order': 'end'};
      h.stories.addAll(<Map<String, dynamic>>[
        harnessStory(1, <Map<String, dynamic>>[
          harnessSlide('11'),
        ], viewed: true),
        harnessStory(2, <Map<String, dynamic>>[
          harnessSlide('21', duration: 1),
        ]),
        harnessStory(3, <Map<String, dynamic>>[harnessSlide('31')]),
        harnessStory(
          4,
          <Map<String, dynamic>>[harnessSlide('41')],
          pinned: true,
          viewed: true,
        ),
      ]);
      await bar(tester);
      expect(h.barLabels(tester), <String>[
        'Story 4',
        'Story 2',
        'Story 3',
        'Story 1',
      ]);
      // 2 runs to its end, 3 opens: 2 is viewed now.
      await h.open(tester, 'Story 2');
      await h.wait(tester, const Duration(milliseconds: 1500));
      await h.settle(tester);
      expect(find.text('Slide 31'), findsOneWidget);
      // While the player is open the feed keeps its order.
      expect(h.barLabels(tester), <String>[
        'Story 4',
        'Story 2',
        'Story 3',
        'Story 1',
      ]);
      await h.tapCross(tester);
      expect(h.barLabels(tester), <String>[
        'Story 4',
        'Story 3',
        'Story 1',
        'Story 2',
      ]);
    });

    testWidgets('viewed_order keep: the order of the block', (tester) async {
      h.stories.addAll(<Map<String, dynamic>>[
        harnessStory(1, <Map<String, dynamic>>[
          harnessSlide('11'),
        ], viewed: true),
        harnessStory(2, <Map<String, dynamic>>[harnessSlide('21')]),
      ]);
      await bar(tester);
      expect(h.barLabels(tester), <String>['Story 1', 'Story 2']);
    });

    testWidgets('a slow network known to the platform: the poster, no video', (
      tester,
    ) async {
      h.api.slowNetwork = true;
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[_video('101'), _video('102')]),
      );
      await bar(tester);
      await h.open(tester, 'Story 5');
      expect(videos.created, isEmpty);
      // The slide runs by its duration, 2 s.
      await h.wait(tester, const Duration(milliseconds: 2500));
      await h.settle(tester);
      expect(views(), <String>['5/101', '5/102']);
      expect(videos.created, isEmpty);
      expect(
        find.byKey(
          const ValueKey<String>(
            'packages/rees46_sdk/assets/icons/speaker.svg',
          ),
        ),
        findsNothing,
      );
      expect(
        find.byKey(
          const ValueKey<String>(
            'packages/rees46_sdk/assets/icons/speaker-off.svg',
          ),
        ),
        findsNothing,
      );
      await h.tapCross(tester);
    });

    testWidgets('slow_network_video: video plays the video anyway', (
      tester,
    ) async {
      h.api.slowNetwork = true;
      h.settings = <String, dynamic>{'slow_network_video': 'video'};
      h.stories.add(harnessStory(5, <Map<String, dynamic>>[_video('101')]));
      await bar(tester);
      await h.open(tester, 'Story 5');
      expect(videos.created, <String>['https://cdn.example/101.mp4']);
      await h.tapCross(tester);
    });

    testWidgets('no data for 3 s: the poster, and the next videos at once; '
        'the next opening tries video again', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[_video('101'), _video('102')]),
      );
      await bar(tester);
      await h.open(tester, 'Story 5');
      expect(videos.created, hasLength(1));
      await h.wait(tester, const Duration(milliseconds: 2500));
      expect(videos.disposed, isEmpty);
      await h.wait(tester, const Duration(milliseconds: 700));
      await flush(tester);
      expect(videos.disposed, <int>[0]);
      expect(cache.cancelled, <String>['https://cdn.example/101.mp4']);
      // The poster runs by the slide's duration; 102 is a poster at once.
      await h.wait(tester, const Duration(milliseconds: 2500));
      await h.settle(tester);
      expect(views(), <String>['5/101', '5/102']);
      expect(videos.created, hasLength(1));
      await h.tapCross(tester);
      await h.open(tester, 'Story 5');
      expect(videos.created, hasLength(2));
      await h.tapCross(tester);
    });

    testWidgets(
      'data comes but no start for 10 s: only this slide is a poster',
      (tester) async {
        h.stories.add(
          harnessStory(5, <Map<String, dynamic>>[_video('101'), _video('102')]),
        );
        await bar(tester);
        await h.open(tester, 'Story 5');
        for (var second = 1; second <= 9; second++) {
          videos.buffer(0, second);
          await h.wait(tester, const Duration(seconds: 1));
        }
        expect(videos.disposed, isEmpty, reason: 'data comes: not at 3 s');
        await h.wait(tester, const Duration(milliseconds: 1500));
        await flush(tester);
        expect(videos.disposed, <int>[0]);
        await h.wait(tester, const Duration(milliseconds: 2500));
        await h.settle(tester);
        expect(views(), <String>['5/101', '5/102']);
        // Not a slow network: 102 tries its video.
        expect(videos.created, hasLength(2));
        await h.tapCross(tester);
      },
    );

    testWidgets('the cache fill brings data too', (tester) async {
      h.stories.add(harnessStory(5, <Map<String, dynamic>>[_video('101')]));
      await bar(tester);
      await h.open(tester, 'Story 5');
      // The bytes of the download reach the watch of the slide: no poster at 3 s.
      for (var i = 0; i < 5; i++) {
        await h.wait(tester, const Duration(seconds: 1));
        _bytes(cache, 'https://cdn.example/101.mp4');
      }
      await flush(tester);
      expect(videos.disposed, isEmpty);
      await h.tapCross(tester);
    });

    testWidgets('a video that starts plays on, no poster', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[_video('101', duration: 30)]),
      );
      await bar(tester);
      await h.open(tester, 'Story 5');
      await h.wait(tester, const Duration(seconds: 2));
      videos.ready(0);
      await h.wait(tester, const Duration(seconds: 12));
      await flush(tester);
      expect(videos.disposed, isEmpty);
      await h.tapCross(tester);
    });
  });

  testWidgets('the watch: no data, data, start', (tester) async {
    final gaveUp = <bool>[];
    final watch = StoriesVideoWatch(gaveUp.add);
    await tester.pump(const Duration(milliseconds: 2900));
    watch.data();
    await tester.pump(const Duration(milliseconds: 2900));
    expect(gaveUp, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(gaveUp, <bool>[true]);

    gaveUp.clear();
    final slow = StoriesVideoWatch(gaveUp.add);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
      slow.data();
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(gaveUp, <bool>[false]);

    gaveUp.clear();
    final started = StoriesVideoWatch(gaveUp.add);
    await tester.pump(const Duration(seconds: 1));
    started.stop();
    await tester.pump(const Duration(seconds: 20));
    expect(gaveUp, isEmpty);
    expect(started.done, isTrue);
  });
}

/// A piece of the download of [url] came.
void _bytes(StoriesMediaCache cache, String url) => cache.debugData(url);
