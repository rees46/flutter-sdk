// DEV-4921 without UI: the new events of API v3 and their body, the timer of view_time,
// the last slide of a campaign, `reaction` / `favorite` and `settings` of the feed.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/stories/stories_response.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_playback.dart';

Story _story(String id, int count) => Story(
  id: id,
  name: id,
  avatar: '',
  slides: <StorySlide>[
    for (var i = 0; i < count; i++)
      StorySlide(
        id: '$id$i',
        type: StorySlideType.image,
        background: 'https://cdn.example/$id$i.jpg',
        duration: const Duration(seconds: 5),
      ),
  ],
);

class _Ids extends pigeon.PersonalizationHostApi {
  @override
  Future<String?> getDid(String? shopId) async => 'did-1';

  @override
  Future<String> getSid(String? shopId) async => 'sid-1';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the requests wait for the events of their block', () {
    late PersonalizationSdk sdk;
    late List<String> log;
    late Completer<void> gate;

    setUp(() {
      sdk = PersonalizationSdk(api: _Ids(), shopId: 'shop');
      log = <String>[];
      gate = Completer<void>();
      StoriesApiV3.send = (method, uri, body) async {
        if (method == 'POST') {
          log.add('post');
          await gate.future;
          log.add('sent');
          return (status: 200, body: '{"status":"success"}');
        }
        log.add('get ${uri.pathSegments.last}');
        return (
          status: 200,
          body: '{"status":"success","payload":{"id":1,"stories":[]}}',
        );
      };
    });

    for (final folder in <bool>[false, true]) {
      test(folder ? 'the saved folder' : 'the feed', () async {
        final saved = StoriesApiV3.track(
          sdk,
          'app.example',
          code: 'block',
          event: StoriesV3Event.favorite,
          storyId: '5',
          slideId: '101',
        );
        final request = folder
            ? StoriesApiV3.saved(sdk, 'app.example', 'block')
            : StoriesApiV3.feed(sdk, 'app.example', 'block');
        await pumpEventQueue();
        expect(log, <String>['post']);
        gate.complete();
        await saved;
        await request;
        expect(log, <String>[
          'post',
          'sent',
          'get ${folder ? 'saved' : 'block'}',
        ]);
      });
    }
  });

  group('the events of API v3', () {
    test('the names of the contract', () {
      expect(
        <String>[
          for (final event in <StoriesV3Event>[
            StoriesV3Event.previewClick,
            StoriesV3Event.complete,
            StoriesV3Event.close,
            StoriesV3Event.viewTime,
            StoriesV3Event.like,
            StoriesV3Event.dislike,
            StoriesV3Event.unlike,
            StoriesV3Event.favorite,
            StoriesV3Event.unfavorite,
          ])
            event.wire,
        ],
        <String>[
          'preview_click',
          'complete',
          'close',
          'view_time',
          'like',
          'dislike',
          'unlike',
          'favorite',
          'unfavorite',
        ],
      );
    });

    test('view_time carries duration and progress in its body', () {
      final body = StoriesApiV3.eventBody(
        (
          shopId: 'shop',
          did: 'did',
          sid: 'sid',
          segment: '',
          stream: 'flutter',
          testMode: false,
        ),
        event: StoriesV3Event.viewTime,
        storyId: '5',
        slideId: '101',
        fields: const <String, Object>{'duration': 4300, 'progress': 42},
      );
      expect(body['event'], 'view_time');
      expect(body['story_id'], 5);
      expect(body['slide_id'], '101');
      expect(body['duration'], 4300);
      expect(body['progress'], 42);
    });
  });

  group('the timer of view_time', () {
    late Duration now;
    late List<String> sent;
    late StoriesViewTimer timer;
    var progress = 0.0;

    setUp(() {
      now = Duration.zero;
      sent = <String>[];
      progress = 0;
      timer = StoriesViewTimer(
        (story, slide, duration, percent) =>
            sent.add('${slide.id} $duration $percent'),
        now: () => now,
      );
    });

    test('the next slide sends the one before; stop sends the last', () {
      final story = _story('s', 2);
      timer.start(story, story.slides[0], () => progress);
      now += const Duration(milliseconds: 1234);
      progress = 0.246;
      timer.start(story, story.slides[1], () => progress);
      now += const Duration(milliseconds: 500);
      progress = 0.1;
      timer.stop();
      expect(sent, <String>['s0 1234 25', 's1 500 10']);
      timer.stop();
      expect(sent, hasLength(2), reason: 'nothing is timed after stop');
    });

    test('duration 0…3 600 000 ms, progress 0…100', () {
      final story = _story('s', 1);
      timer.start(story, story.slides[0], () => 1.7);
      now += const Duration(hours: 2);
      timer.finish();
      timer.start(story, story.slides[0], () => double.nan);
      timer.finish();
      timer.start(story, story.slides[0], () => -1);
      timer.finish();
      expect(sent, <String>['s0 3600000 100', 's0 0 0', 's0 0 0']);
    });

    test('the background sends the slide at once and times it again', () {
      final story = _story('s', 1);
      timer.start(story, story.slides[0], () => progress);
      now += const Duration(seconds: 2);
      progress = 0.4;
      timer.suspend();
      expect(sent, <String>['s0 2000 40']);
      now += const Duration(minutes: 10);
      timer.suspend();
      timer.resume();
      now += const Duration(seconds: 1);
      progress = 0.6;
      timer.stop();
      expect(sent, <String>['s0 2000 40', 's0 1000 60']);
      timer.resume();
      expect(timer.running, isFalse, reason: 'stop forgets the suspended one');
    });
  });

  test('atLastSlide: the last shown slide of the campaign', () {
    final playback = StoriesPlayback(
      stories: <Story>[_story('a', 2), _story('b', 1)],
    );
    expect(playback.atLastSlide, isFalse, reason: 'not entered');
    playback.settle(0);
    expect(playback.atLastSlide, isFalse);
    playback.next();
    expect(playback.atLastSlide, isTrue);
  });

  group('the feed of API v3', () {
    Map<String, dynamic> feed({
      Map<String, dynamic>? settings,
      Map<String, dynamic> story = const <String, dynamic>{},
    }) => <String, dynamic>{
      'id': 35,
      'settings': ?settings,
      'saved_count': 3,
      'stories': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 5,
          'name': 'Story',
          'avatar': '',
          'slides': <Map<String, dynamic>>[],
          ...story,
        },
      ],
    };

    test('reaction and favorite of a campaign', () {
      Story parse(Map<String, dynamic> story) =>
          parseStoriesBlockV3(feed(story: story)).stories.single;
      expect(
        parse(<String, dynamic>{'reaction': 'like'}).reaction,
        StoryReaction.like,
      );
      expect(
        parse(<String, dynamic>{'reaction': 'dislike'}).reaction,
        StoryReaction.dislike,
      );
      expect(parse(<String, dynamic>{'reaction': null}).reaction, isNull);
      expect(parse(<String, dynamic>{'reaction': 'love'}).reaction, isNull);
      expect(parse(<String, dynamic>{'favorite': true}).favorite, isTrue);
      expect(parse(<String, dynamic>{'favorite': 'yes'}).favorite, isFalse);
      expect(parse(const <String, dynamic>{}).favorite, isFalse);
      // The old feed has none of them.
      final old = StoriesBlock.fromJson(
        feed(story: <String, dynamic>{'reaction': 'like', 'favorite': true}),
      ).stories.single;
      expect(old.reaction, isNull);
      expect(old.favorite, isFalse);
    });

    test(
      'the state set in this process wins over the feed, on this object',
      () {
        final story = parseStoriesBlockV3(
          feed(story: <String, dynamic>{'reaction': 'like', 'favorite': true}),
        ).stories.single;
        setStoryReaction(story, null);
        setStoryFavorite(story, false);
        expect(story.reaction, isNull);
        expect(story.favorite, isFalse);
        final fresh = parseStoriesBlockV3(
          feed(story: <String, dynamic>{'reaction': 'like', 'favorite': true}),
        ).stories.single;
        expect(fresh.reaction, StoryReaction.like, reason: 'a new feed');
      },
    );

    test('settings: the values of the theme', () {
      final block = parseStoriesBlockV3(
        feed(
          settings: <String, dynamic>{
            'like_button': 'visible',
            'dislike_button': 'hidden',
            'save_button': 'visible',
            'action_color': '#ff0000 ',
            'action_active_color': '#00ff00',
            'close_swipe': 'down',
            'slow_network_video': 'video',
            'viewed_order': 'end',
          },
        ),
      );
      final settings = block.settings;
      expect(settings.likeButton, isTrue);
      expect(settings.dislikeButton, isFalse);
      expect(settings.saveButton, isTrue);
      expect(settings.actionColor, '#ff0000');
      expect(settings.actionActiveColor, '#00ff00');
      expect(settings.closeSwipe, StoriesCloseSwipe.down);
      expect(settings.slowNetworkVideo, StoriesSlowNetworkVideo.video);
      expect(settings.viewedOrder, StoriesViewedOrder.end);
      expect(block.savedCount, 3);
    });

    test('settings: missing or unknown — the defaults; the old feed — too', () {
      for (final settings in <Map<String, dynamic>?>[
        null,
        <String, dynamic>{},
        <String, dynamic>{
          'like_button': true,
          'close_swipe': 'left',
          'slow_network_video': 1,
          'viewed_order': 'END',
          'action_color': 5,
        },
      ]) {
        final parsed = parseStoriesBlockV3(feed(settings: settings)).settings;
        expect(parsed.likeButton, isFalse);
        expect(parsed.dislikeButton, isFalse);
        expect(parsed.saveButton, isFalse);
        expect(parsed.actionColor, '');
        expect(parsed.closeSwipe, StoriesCloseSwipe.any);
        expect(parsed.slowNetworkVideo, StoriesSlowNetworkVideo.poster);
        expect(parsed.viewedOrder, StoriesViewedOrder.keep);
      }
      final old = StoriesBlock.fromJson(
        feed(settings: <String, dynamic>{'like_button': 'visible'}),
      );
      expect(old.settings.likeButton, isFalse);
      expect(old.savedCount, 0);
    });
  });
}
