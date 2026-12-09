// Video previews of the campaigns in the feed (`avatar_video`, DEV-4943): muted, looped,
// over the poster `avatar`; not on a slow network or with reduced motion; players only
// for the cells on the screen, paused in the background.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3;
import 'package:rees46_sdk/src/ui/widgets/stories_avatar_video.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_media_cache.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_player_behavior.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_sound.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_videos.dart';
import 'stories_v3_harness.dart';

/// No disk: `fetch` gives the file of [files] or nothing (the video plays from the network).
class _Cache extends StoriesMediaCache {
  final Map<String, File> files = <String, File>{};
  final List<String> fetched = <String>[];

  @override
  Future<File?> fetch(String url) async {
    fetched.add(url);
    return files[url];
  }

  @override
  Future<File?> cached(String url) async => null;

  @override
  void fill(String url) {}

  @override
  void preload(String url) {}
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

/// A frame, the futures of the platform (they complete outside the fake time) and a frame.
Future<void> frames(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 5)),
  );
  await tester.pump();
}

String _mp4(int id) => 'https://cdn.example/avatar-$id.mp4';

Map<String, dynamic> _campaign(int id, {bool video = true}) => harnessStory(
  id,
  <Map<String, dynamic>>[harnessSlide('${id}1')],
  extra: <String, dynamic>{
    'avatar': 'https://cdn.example/avatar-$id.png',
    if (video) 'avatar_video': _mp4(id),
  },
);

void main() {
  group('avatar_video', () {
    test(
      'an http(s) link of API v3; anything else and the old feed — none',
      () {
        Story story(Object? link) => parseStoriesBlockV3(<String, dynamic>{
          'id': 1,
          'stories': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 5,
              'avatar': 'https://cdn.example/a.png',
              'avatar_video': link,
              'slides': <Object>[],
            },
          ],
        }).stories.single;
        expect(
          story('https://cdn.example/a.mp4').avatarVideo,
          'https://cdn.example/a.mp4',
        );
        expect(
          story(' HTTP://cdn.example/a.mp4 ').avatarVideo,
          'HTTP://cdn.example/a.mp4',
        );
        expect(story('ftp://cdn.example/a.mp4').avatarVideo, '');
        expect(story('/a.mp4').avatarVideo, '');
        expect(story(5).avatarVideo, '');
        expect(story(null).avatarVideo, '');
        expect(
          story('https://cdn.example/a.mp4').avatar,
          'https://cdn.example/a.png',
        );
        final old = Story.fromJson(<String, dynamic>{
          'id': 5,
          'avatar': 'https://cdn.example/a.png',
          'avatar_video': 'https://cdn.example/a.mp4',
        });
        expect(old.avatarVideo, '');
      },
    );
  });

  group('the feed', () {
    final h = StoriesV3Harness();
    late FakeVideos videos;
    late _Cache cache;
    late VideoPlayerPlatform platform;
    late StoriesMediaCache previousCache;

    setUp(() {
      h.setUp();
      platform = VideoPlayerPlatform.instance;
      videos = FakeVideos();
      VideoPlayerPlatform.instance = videos;
      previousCache = StoriesMediaCache.instance;
      cache = _Cache();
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
      await frames(tester);
    }

    Image poster(WidgetTester tester, int id) => tester.widget<Image>(
      find.descendant(
        of: find.byKey(ValueKey<String>('$id')),
        matching: find.byType(Image),
      ),
    );

    testWidgets('plays muted and looped over the poster, once it is ready', (
      tester,
    ) async {
      h.stories = <Map<String, dynamic>>[
        _campaign(1),
        _campaign(2, video: false),
      ];
      await bar(tester);

      expect(videos.created, <String>[
        _mp4(1),
      ], reason: 'only the one with a video');
      expect(cache.fetched, <String>[_mp4(1)]);
      expect(find.byType(StoriesAvatarVideo), findsOneWidget);
      // Not ready — the poster, no player view.
      expect(poster(tester, 1).image, isA<_ReadyImage>());
      expect(find.byType(VideoPlayer), findsNothing);

      videos.ready(0);
      await frames(tester);
      expect(find.byType(VideoPlayer), findsOneWidget);
      expect(
        poster(tester, 1).image,
        isA<_ReadyImage>(),
        reason: 'under the video',
      );
      expect(
        videos.calls,
        containsAllInOrder(<String>[
          'volume 0 0.0',
          'looping 0 true',
          'play 0',
        ]),
      );
      expect(videos.mixWithOthers, everyElement(isTrue));
      // Muted before it plays: the platform's default volume is set at initialize.
      final calls = videos.calls;
      expect(
        calls.lastIndexWhere((call) => call.startsWith('volume 0 ')),
        lessThan(calls.indexOf('play 0')),
      );
      expect(
        calls.lastWhere((call) => call.startsWith('volume 0 ')),
        'volume 0 0.0',
      );
    });

    testWidgets('a cached file plays from the disk', (tester) async {
      cache.files[_mp4(1)] = File('/cache/avatar-1.mp4');
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      expect(videos.created.single, startsWith('file://'));
      expect(videos.created.single, endsWith('/cache/avatar-1.mp4'));
    });

    testWidgets('a slow network or data saver — the poster, no player', (
      tester,
    ) async {
      h.api.slowNetwork = true;
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      expect(videos.created, isEmpty);
      expect(cache.fetched, isEmpty, reason: 'nothing is loaded');
      expect(find.byType(StoriesAvatarVideo), findsNothing);
      expect(poster(tester, 1).image, isA<_ReadyImage>());
    });

    testWidgets('3G — the poster, no player; the slides ask for 2G only', (
      tester,
    ) async {
      h.api.slowPreviewNetwork = true;
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      expect(videos.created, isEmpty);
      expect(cache.fetched, isEmpty, reason: 'nothing is loaded');
      expect(find.byType(StoriesAvatarVideo), findsNothing);
      expect(poster(tester, 1).image, isA<_ReadyImage>());
    });

    testWidgets('a fast network for the previews — the video', (tester) async {
      h.api.slowNetwork = true;
      h.api.slowPreviewNetwork = false;
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      expect(videos.created, <String>[
        _mp4(1),
      ], reason: 'asks the preview question');
    });

    testWidgets('reduced motion or a screen reader — the poster, no player', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      expect(videos.created, isEmpty);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      await frames(tester);
      expect(videos.created, isEmpty);

      // Turned off — the video plays.
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await frames(tester);
      expect(videos.created, <String>[_mp4(1)]);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await frames(tester);
      expect(videos.disposed, <int>[0], reason: 'turned on again — released');
    });

    testWidgets('an error — the poster stays, no new player', (tester) async {
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      videos.fail(0);
      await frames(tester);
      expect(videos.disposed, <int>[0]);
      expect(find.byType(VideoPlayer), findsNothing);
      expect(poster(tester, 1).image, isA<_ReadyImage>());
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-50, 0),
      );
      await frames(tester);
      expect(videos.created, hasLength(1));
    });

    testWidgets('players only for the cells on the screen', (tester) async {
      h.stories = <Map<String, dynamic>>[
        for (var i = 1; i <= 20; i++) _campaign(i),
      ];
      await bar(tester);
      // The bar is 800 wide: cell i (from 1) spans 16 + 104 × (i − 1) and is 88 wide.
      Set<String> onScreen() {
        final pixels = tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .pixels;
        return <String>{
          for (var i = 1; i <= 20; i++)
            if (16 + 104 * (i - 1) - pixels < 800 &&
                16 + 104 * (i - 1) + 88 - pixels > 0)
              _mp4(i),
        };
      }

      Set<String> alive() => <String>{
        for (final (id, url) in videos.created.indexed)
          if (!videos.disposed.contains(id)) url,
      };

      expect(alive(), onScreen());
      expect(alive(), hasLength(8));

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-520, 0),
      );
      await frames(tester);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(400),
      );
      expect(alive(), onScreen());
      expect(alive(), isNot(contains(_mp4(1))));

      // Back — the first ones are created again.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(800, 0),
      );
      await frames(tester);
      expect(alive(), onScreen());
      expect(alive(), contains(_mp4(1)));
      expect(videos.created.where((url) => url == _mp4(1)), hasLength(2));
    });

    testWidgets('the page scrolled the bar away — no player', (tester) async {
      final image = (await tester.runAsync(createTestImage))!;
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                PersonalizationStories(
                  code: harnessCode,
                  sdk: h.sdk,
                  imageProvider: (url) => _ReadyImage(image),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      await frames(tester);
      expect(videos.alive, 1);
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await frames(tester);
      expect(videos.alive, 0);
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await frames(tester);
      expect(videos.alive, 1);
    });

    testWidgets('pauses in the background and plays on after it', (
      tester,
    ) async {
      h.stories = <Map<String, dynamic>>[_campaign(1)];
      await bar(tester);
      videos.ready(0);
      await frames(tester);
      videos.calls.clear();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await frames(tester);
      expect(videos.calls, contains('pause 0'));
      expect(videos.calls, isNot(contains('play 0')));
      expect(videos.alive, 1, reason: 'the player is kept');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(tester);
      expect(videos.calls.last, 'play 0');
    });

    testWidgets('the stories player covers the feed: avatars are released and '
        'come back after it, the player shows no avatar video', (tester) async {
      h.stories = <Map<String, dynamic>>[_campaign(1), _campaign(2)];
      await bar(tester);
      videos.ready(0);
      videos.ready(1);
      await frames(tester);
      expect(videos.alive, 2);

      await h.open(tester, 'Story 1');
      await frames(tester);
      expect(find.byType(PersonalizationStoryViewer), findsOneWidget);
      expect(videos.alive, 0);
      expect(videos.created, hasLength(2), reason: 'the player uses `avatar`');

      await h.tapCross(tester);
      await frames(tester);
      expect(find.byType(PersonalizationStoryViewer), findsNothing);
      expect(videos.alive, 2);
      expect(videos.created.sublist(2), <String>[_mp4(1), _mp4(2)]);
    });
  });
}
