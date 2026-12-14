// The public listener of SDK events (DEV-4950): the format and the names of the web
// SDK's `sdk-events.ts`, a filter by source, no double listeners, unsubscribing, a
// listener's exception breaks nothing, the event is immutable.

import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/events/sdk_events.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_polls_api.dart';

class _Transport implements StoryPollsTransport {
  bool fail = false;

  @override
  Future<StoryPollReply> answerMiniPoll(
    String code,
    Map<String, Object> body,
  ) async {
    if (fail) throw StateError('offline');
    return const StoryPollReply();
  }

  @override
  Future<StoryPollReply> review(
    StoryPollType kind,
    Map<String, Object> body,
  ) async {
    if (fail) throw StateError('offline');
    return const StoryPollReply();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<SdkEvent> got;
  void collect(SdkEvent event) => got.add(event);

  setUp(() {
    SdkEvents.debugReset();
    got = <SdkEvent>[];
  });

  tearDown(SdkEvents.debugReset);

  group('the format', () {
    test('as the web: numeric ids are numbers, empty ones null', () {
      final event = sdkEvent(
        source: SdkEventSource.stories,
        type: 'slide_view',
        blockId: 'a1b2c3',
        campaignId: '5',
        slideId: '101',
      );
      expect(event.toJson(), <String, Object?>{
        'source': 'stories',
        'type': 'slide_view',
        'block_id': 'a1b2c3',
        'campaign_id': 5,
        'slide_id': 101,
        'params': <String, Object?>{},
      });
      final product = sdkEvent(
        source: SdkEventSource.stories,
        type: 'click',
        blockId: '',
        campaignId: '39',
        slideId: '39_0',
      );
      expect(product.blockId, isNull);
      expect(product.slideId, '39_0');
      final popup = sdkEvent(
        source: SdkEventSource.popup,
        type: 'show',
        campaignId: 9101,
      );
      expect(popup.toJson(), <String, Object?>{
        'source': 'popup',
        'type': 'show',
        'block_id': null,
        'campaign_id': 9101,
        'slide_id': null,
        'params': <String, Object?>{},
      });
    });

    test('params: empty values are dropped', () {
      final event = sdkEvent(
        source: SdkEventSource.stories,
        type: 'click',
        params: <String, Object?>{
          'url': 'https://shop.example/',
          'product_id': null,
          'text': '',
          'rate': 0,
          'flag': false,
        },
      );
      expect(event.params, <String, Object>{
        'url': 'https://shop.example/',
        'rate': 0,
        'flag': false,
      });
    });

    test('the internal stories events have the public names of the web', () {
      expect(storiesEventType('preview_click'), 'campaign_open');
      expect(storiesEventType('view'), 'slide_view');
      expect(storiesEventType('view_time'), 'slide_time');
      expect(storiesEventType('complete'), 'campaign_complete');
      for (final same in <String>[
        'close',
        'click',
        'like',
        'dislike',
        'unlike',
        'favorite',
        'unfavorite',
        'share',
        'shared_open',
        'widget_answer',
      ]) {
        expect(storiesEventType(same), same);
      }
    });

    test('the event and its params, arrays included, are immutable', () {
      final ids = <int>[1, 2];
      final event = sdkEvent(
        source: SdkEventSource.stories,
        type: 'widget_answer',
        params: <String, Object?>{
          'option_ids': ids,
          'nested': <String, Object?>{
            'list': <int>[3],
          },
        },
      );
      ids.add(3);
      expect(event.params['option_ids'], <int>[1, 2], reason: 'a copy');
      expect(() => event.params['x'] = 1, throwsUnsupportedError);
      expect(
        () => (event.params['option_ids']! as List<Object?>).add(4),
        throwsUnsupportedError,
      );
      final nested = event.params['nested']! as Map<Object?, Object?>;
      expect(
        () => (nested['list']! as List<Object?>).add(4),
        throwsUnsupportedError,
      );
      // toJson is a copy of its own each time: changing it changes nothing.
      final json = event.toJson();
      (json['params']! as Map<String, Object?>)['x'] = 1;
      ((json['params']! as Map<String, Object?>)['option_ids']!
              as List<Object?>)
          .add(9);
      expect(event.params.containsKey('x'), isFalse);
      expect(event.params['option_ids'], <int>[1, 2]);
    });
  });

  group('listeners', () {
    SdkEvent stories([String type = 'slide_view']) =>
        sdkEvent(source: SdkEventSource.stories, type: type, blockId: 'b');
    SdkEvent popup() =>
        sdkEvent(source: SdkEventSource.popup, type: 'show', campaignId: 1);

    test('a filter by source; no source — all of them', () {
      final all = <SdkEvent>[];
      REES46.addEventListener(collect, source: SdkEventSource.stories);
      REES46.addEventListener(all.add);
      SdkEvents.emit(stories());
      SdkEvents.emit(popup());
      expect(got.map((event) => event.source), <SdkEventSource>[
        SdkEventSource.stories,
      ]);
      expect(all, hasLength(2));
    });

    test('the same listener of the same source is added once', () {
      REES46.addEventListener(collect, source: SdkEventSource.stories);
      REES46.addEventListener(collect, source: SdkEventSource.stories);
      SdkEvents.emit(stories());
      expect(got, hasLength(1));
      // Another source is another subscription.
      REES46.addEventListener(collect);
      SdkEvents.emit(stories());
      expect(got, hasLength(3));
    });

    test('unsubscribing: removeEventListener and the returned callback', () {
      final off = REES46.addEventListener(collect);
      REES46.addEventListener(collect, source: SdkEventSource.popup);
      SdkEvents.emit(popup());
      expect(got, hasLength(2));
      off();
      SdkEvents.emit(popup());
      expect(got, hasLength(3));
      REES46.removeEventListener(collect, source: SdkEventSource.popup);
      SdkEvents.emit(popup());
      expect(got, hasLength(3));
    });

    test('a listener that throws breaks neither the SDK nor the others', () {
      REES46.addEventListener((_) => throw StateError('client bug'));
      REES46.addEventListener(collect);
      expect(() => SdkEvents.emit(stories()), returnsNormally);
      expect(got, hasLength(1));
    });

    test('a listener added before the init hears the events', () {
      REES46.reset();
      addTearDown(REES46.reset);
      REES46.addEventListener(collect);
      expect(REES46.liveShopIds, isEmpty);
      emitSdkEvent(source: SdkEventSource.stories, type: 'slide_view');
      expect(got.single.type, 'slide_view');
    });

    test('the stream: filtered by source, ends with cancel', () async {
      final popups = <SdkEvent>[];
      final all = <SdkEvent>[];
      final popupsOnly = REES46.events(SdkEventSource.popup).listen(popups.add);
      final everything = REES46.events().listen(all.add);
      SdkEvents.emit(stories());
      SdkEvents.emit(popup());
      await pumpEventQueue();
      expect(popups.single.type, 'show');
      expect(all, hasLength(2));
      await popupsOnly.cancel();
      SdkEvents.emit(popup());
      await pumpEventQueue();
      expect(popups, hasLength(1));
      expect(all, hasLength(3));
      await everything.cancel();
    });
  });

  group('widget_answer', () {
    late _Transport transport;
    late StoryPollAnswerEvents events;

    setUp(() {
      transport = _Transport();
      events = StoryPollAnswerEvents(transport, code: 'block');
      REES46.addEventListener(collect);
    });

    test('a mini poll accepted by the server', () async {
      await events.answerMiniPoll(
        'poll-1',
        storyPollAnswerBody(
          optionIds: <int>[2, 3],
          storyId: '5',
          slideId: '101',
        ),
      );
      expect(got.single.toJson(), <String, Object?>{
        'source': 'stories',
        'type': 'widget_answer',
        'block_id': 'block',
        'campaign_id': 5,
        'slide_id': 101,
        'params': <String, Object?>{
          'widget_type': 'mini_poll',
          'widget_code': 'poll-1',
          'option_ids': <int>[2, 3],
        },
      });
    });

    test('a scale with a comment; NPS by category, CSAT by campaign', () async {
      const nps = StoryPollElement(pollType: StoryPollType.nps, code: 'nps-1');
      await events.review(
        StoryPollType.nps,
        storyPollReviewBody(
          nps,
          9,
          comment: 'Good',
          storyId: '5',
          slideId: '39_0',
        ),
      );
      await events.review(StoryPollType.csat, <String, Object>{
        'campaign': 'csat-1',
        'rate': 4,
        'source_id': '5',
      });
      expect(got.map((event) => event.params), <Map<String, Object>>[
        <String, Object>{
          'widget_type': 'nps',
          'widget_code': 'nps-1',
          'rate': 9,
          'comment': 'Good',
        },
        <String, Object>{
          'widget_type': 'csat',
          'widget_code': 'csat-1',
          'rate': 4,
        },
      ]);
      expect(got.first.slideId, '39_0');
      expect(got.last.slideId, isNull);
    });

    test('a failed answer is not passed', () async {
      transport.fail = true;
      await expectLater(
        events.answerMiniPoll('poll-1', <String, Object>{'text': 'Hi'}),
        throwsStateError,
      );
      expect(got, isEmpty);
    });
  });
}
