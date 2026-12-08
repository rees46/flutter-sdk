// Events of the stories player: what goes to API v3 and what the listeners of SDK events
// (`REES46.addEventListener`) get — the names and the units of the web SDK.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/events/sdk_events.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_playback.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_seen_store.dart';

const String _code = 'block';

class _FakeHostApi extends pigeon.PersonalizationHostApi {
  /// What the old feed through the bridge answers.
  String? bridgeFeed;
  final List<String> bridge = <String>[];
  final List<String> shared = <String>[];

  @override
  Future<String?> getDid(String? shopId) async => 'did-1';

  @override
  Future<String> getSid(String? shopId) async => 'sid-1';

  @override
  Future<String> legacyGetStories(String code, String? shopId) async =>
      bridgeFeed!;

  @override
  Future<Map<String, List<String>>> getStoriesSeen(String shop) async =>
      <String, List<String>>{};

  @override
  Future<void> setStorySlideSeen(
    String shop,
    String story,
    String slide,
  ) async {}

  @override
  Future<void> trackStoryView(
    String storyId,
    String slideId,
    String? code,
    String? shopId,
  ) async => bridge.add('view $storyId/$slideId');

  @override
  Future<void> trackStoryClick(
    String storyId,
    String slideId,
    String? code,
    String? shopId,
  ) async => bridge.add('click $storyId/$slideId');

  @override
  Future<void> trackSetSource(
    pigeon.TrackingSourceWire source,
    String? shopId,
  ) async {}

  @override
  Future<void> shareUrl(
    String url,
    double anchorX,
    double anchorY,
    double anchorWidth,
    double anchorHeight,
  ) async => shared.add(url);
}

Widget _icon(BuildContext context, String asset, double size, Color color) =>
    SizedBox.square(key: ValueKey<String>(asset), dimension: size);

Map<String, dynamic> _story(
  int id,
  List<Map<String, dynamic>> slides, {
  int start = 0,
  Object? reaction,
  Object? favorite,
}) => <String, dynamic>{
  'id': id,
  'name': 'Story $id',
  'avatar': '',
  'start_position': start,
  'reaction': ?reaction,
  'favorite': ?favorite,
  'slides': slides,
};

/// A slide that runs at once: no media URL, a text naming it.
Map<String, dynamic> _slide(
  String id, {
  String type = 'image',
  int duration = 1,
  String? shareUrl,
  List<Map<String, dynamic>> elements = const <Map<String, dynamic>>[],
}) => <String, dynamic>{
  'id': id,
  'type': type,
  'background': '',
  'duration': duration,
  'share_url': ?shareUrl,
  'elements': <Map<String, dynamic>>[
    <String, dynamic>{
      'type': 'text_block',
      'text_input': 'Slide $id',
      'font_size': 20,
      'y_offset': 60,
    },
    ...elements,
  ],
};

Map<String, dynamic> _product(String id) => <String, dynamic>{
  'type': 'product',
  'item': <String, dynamic>{
    'id': id,
    'name': 'Product $id',
    'price': 1,
    'url': 'https://shop.example/p/$id',
  },
};

void main() {
  late _FakeHostApi api;
  late PersonalizationSdk sdk;
  late List<Map<String, dynamic>> events;
  late List<Map<String, dynamic>> stories;
  late List<SdkEvent> got;
  late PersonalizationStoriesController controller;

  /// The clock of view_time: [wait] moves it with the frames.
  var now = Duration.zero;

  setUp(() {
    now = Duration.zero;
    StoriesViewTimer.clock = () => now;
    controller = PersonalizationStoriesController();
    StoriesSeenStore.instance = StoriesSeenStore();
    api = _FakeHostApi();
    sdk = PersonalizationSdk(api: api, shopId: 'shop');
    events = <Map<String, dynamic>>[];
    stories = <Map<String, dynamic>>[];
    got = <SdkEvent>[];
    SdkEvents.debugReset();
    REES46.addEventListener(got.add, source: SdkEventSource.stories);
    StoriesApiV3.domain = 'app.example';
    StoriesApiV3.send = (method, uri, body) async {
      if (method == 'POST') {
        events.add(jsonDecode(body!) as Map<String, dynamic>);
        return (status: 200, body: '{"status":"success"}');
      }
      return (
        status: 200,
        body: jsonEncode(<String, dynamic>{
          'status': 'success',
          'payload': <String, dynamic>{'id': 35, 'stories': stories},
        }),
      );
    };
  });

  tearDown(() {
    StoriesApiV3.domain = null;
    SdkEvents.debugReset();
  });

  /// Events sent to API v3: `event story/slide`.
  List<String> sent() => <String>[
    for (final event in events)
      '${event['event']} ${event['story_id']}/${event['slide_id']}',
  ];

  /// Events the listener got: `type campaign/slide`.
  List<String> heard() => <String>[
    for (final event in got)
      '${event.type} ${event.campaignId}/${event.slideId}',
  ];

  Future<void> bar(WidgetTester tester, {bool v3 = true}) async {
    await tester.pumpWidget(const SizedBox());
    if (!v3) {
      StoriesApiV3.domain = null;
      api.bridgeFeed = jsonEncode(<String, dynamic>{
        'id': 35,
        'stories': stories,
      });
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              child: PersonalizationStories(
                code: _code,
                sdk: sdk,
                controller: controller,
                iconBuilder: _icon,
                onLinkClick: (_) {},
                onProductClick: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Lets [time] pass in 100 ms frames, the clock of view_time too.
  Future<void> wait(WidgetTester tester, Duration time) async {
    const frame = Duration(milliseconds: 100);
    for (var left = time; left > Duration.zero; left -= frame) {
      final step = left < frame ? left : frame;
      now += step;
      await tester.pump(step);
    }
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await wait(tester, const Duration(milliseconds: 300));
    await tester.pump();
  }

  Future<void> tapForward(WidgetTester tester) async {
    final viewer = tester.getRect(find.byType(PersonalizationStoryViewer));
    await tester.tapAt(Offset(viewer.right - 10, viewer.center.dy));
    await tester.pump();
  }

  Future<void> tapCross(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey<String>(PersonalizationIcons.cross)),
      warnIfMissed: false,
    );
    await settle(tester);
  }

  Future<void> open(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await settle(tester);
  }

  group('the listener of SDK events', () {
    testWidgets('slide_view of every slide, with the block and the ids', (
      tester,
    ) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 30),
          _slide('102', duration: 30),
        ]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      final view = got.firstWhere((event) => event.type == 'slide_view');
      expect(view.toJson(), <String, Object?>{
        'source': 'stories',
        'type': 'slide_view',
        'block_id': _code,
        'campaign_id': 5,
        'slide_id': 101,
        'params': <String, Object?>{},
      });
    });

    testWidgets('click: the url it goes to and the product', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide(
            '101',
            duration: 30,
            elements: <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'button',
                'title': 'Buy',
                'link': 'https://shop.example/sale',
              },
            ],
          ),
        ]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      await tester.tap(find.text('Buy'));
      await settle(tester);
      final click = got.singleWhere((event) => event.type == 'click');
      expect(click.params, <String, Object>{
        'url': 'https://shop.example/sale',
      });

      // The old feed: a button of a product slide without a link goes to the product.
      got.clear();
      stories
        ..clear()
        ..add(
          _story(6, <Map<String, dynamic>>[
            _slide(
              '201',
              type: '',
              duration: 30,
              elements: <Map<String, dynamic>>[
                _product('p1'),
                <String, dynamic>{'type': 'button', 'title': 'Buy'},
              ],
            ),
          ]),
        );
      await bar(tester, v3: false);
      await open(tester, 'Story 6');
      await tester.tap(find.text('Buy'));
      await settle(tester);
      expect(api.bridge, contains('click 6/201'));
      expect(
        got.singleWhere((event) => event.type == 'click').params,
        <String, Object>{
          'url': 'https://shop.example/p/p1',
          'product_id': 'p1',
        },
      );
    });

    testWidgets('share', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide(
            '101',
            duration: 30,
            shareUrl: 'https://shop.example/?r46_story=5&r46_slide=101',
          ),
        ]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      await tester.tap(
        find.byKey(const ValueKey<String>(PersonalizationIcons.share)),
        warnIfMissed: false,
      );
      await settle(tester);
      expect(sent(), contains('share 5/101'));
      expect(heard(), contains('share 5/101'));
    });

    testWidgets('shared_open of a link', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 30),
          _slide('102', duration: 30),
        ], start: 1),
      );
      await tester.pumpWidget(const MaterialApp(home: Placeholder()));
      expect(
        PersonalizationStories.handleLink(
          tester.element(find.byType(Placeholder)),
          'https://shop.example/?r46_stories=$_code&r46_story=5&r46_slide=102',
          sdk: sdk,
          iconBuilder: _icon,
        ),
        isTrue,
      );
      await settle(tester);
      expect(heard(), containsAllInOrder(<String>['shared_open 5/102']));
      expect(got.map((event) => event.type), isNot(contains('campaign_open')));
    });

    testWidgets('the events reach a listener without API v3 too', (
      tester,
    ) async {
      stories.add(_story(5, <Map<String, dynamic>>[_slide('101')]));
      await bar(tester, v3: false);
      await open(tester, 'Story 5');
      expect(api.bridge, <String>['view 5/101']);
      expect(heard(), contains('slide_view 5/101'));
      expect(events, isEmpty);
    });
  });

  group('the events of the player (DEV-4921)', () {
    testWidgets('preview_click: a tap on the preview, from its opening slide, '
        'before view', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 30),
          _slide('102', duration: 30),
        ], start: 1),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      expect(sent(), <String>['preview_click 5/102', 'view 5/102']);
      expect(heard(), <String>['campaign_open 5/102', 'slide_view 5/102']);
    });

    testWidgets(
      'preview_click: show() and the controller open a campaign too',
      (tester) async {
        stories.addAll(<Map<String, dynamic>>[
          _story(5, <Map<String, dynamic>>[_slide('101', duration: 30)]),
          _story(6, <Map<String, dynamic>>[_slide('201', duration: 30)]),
        ]);
        await bar(tester);
        unawaited(controller.openStory('6'));
        await settle(tester);
        expect(sent().first, 'preview_click 6/201');
        await tapCross(tester);
        events.clear();
        unawaited(
          PersonalizationStories.show(
            tester.element(find.byType(PersonalizationStories)),
            code: _code,
            sdk: sdk,
            iconBuilder: _icon,
          ),
        );
        await settle(tester);
        expect(sent().take(2), <String>['preview_click 5/101', 'view 5/101']);
        await tapCross(tester);
      },
    );

    testWidgets('complete: the timer or a tap ends the last slide; '
        'a swipe to the next campaign is not one', (tester) async {
      stories.addAll(<Map<String, dynamic>>[
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 1),
          _slide('102', duration: 1),
        ]),
        _story(6, <Map<String, dynamic>>[
          _slide('201', duration: 30),
          _slide('202', duration: 30),
        ]),
        _story(7, <Map<String, dynamic>>[_slide('301', duration: 30)]),
      ]);
      await bar(tester);
      await open(tester, 'Story 5');
      // Both slides of 5 by the timer: 5 is complete, 6 opens.
      await wait(tester, const Duration(milliseconds: 2500));
      await settle(tester);
      expect(find.text('Slide 201'), findsOneWidget);
      expect(sent().where((event) => event.startsWith('complete')), <String>[
        'complete 5/102',
      ]);
      // A swipe from 6 to 7: not complete.
      await tester.fling(
        find.byType(PersonalizationStoryViewer),
        const Offset(-500, 0),
        1500,
      );
      await wait(tester, const Duration(seconds: 1));
      expect(find.text('Slide 301'), findsOneWidget);
      expect(sent().where((event) => event == 'complete 6/202'), isEmpty);
      // A tap forward on the last slide of the last campaign: complete, then close.
      await tapForward(tester);
      await settle(tester);
      expect(find.byType(PersonalizationStoryViewer), findsNothing);
      expect(sent().where((event) => event.startsWith('complete')), <String>[
        'complete 5/102',
        'complete 7/301',
      ]);
      expect(sent().last, 'close 7/301');
      expect(heard(), contains('campaign_complete 7/301'));
    });

    testWidgets('close: the cross, with the slide on screen', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 30),
          _slide('102', duration: 30),
        ]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      await tapForward(tester);
      await tapCross(tester);
      expect(find.byType(PersonalizationStoryViewer), findsNothing);
      expect(sent().where((event) => event.startsWith('close')), <String>[
        'close 5/102',
      ]);
      expect(sent(), isNot(contains(startsWith('complete'))));
      expect(heard().last, 'close 5/102');

      // The system "back" pops the route past the viewer: close all the same, once.
      events.clear();
      await open(tester, 'Story 5');
      Navigator.of(
        tester.element(find.byType(PersonalizationStoryViewer)),
      ).pop();
      await settle(tester);
      expect(sent().where((event) => event.startsWith('close')), hasLength(1));
    });

    testWidgets('view_time: duration in ms and progress in %, when the slide '
        'is left and when the player closes', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[
          _slide('101', duration: 10),
          _slide('102', duration: 10),
        ]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      await wait(tester, const Duration(seconds: 4));
      await tapForward(tester);
      await wait(tester, const Duration(seconds: 1));
      await tapCross(tester);
      final times = <Map<String, dynamic>>[
        for (final event in events)
          if (event['event'] == 'view_time') event,
      ];
      expect(times, hasLength(2));
      expect(times.first['slide_id'], '101');
      // 4 s on the slide plus the 300 ms the route took to come in; the slide's clock
      // ran 4.2 s of 10 of them.
      expect(times.first['duration'], 4300);
      expect(times.first['progress'], 42);
      expect(times.last['slide_id'], '102');
      // 1 s till the cross.
      expect(times.last['duration'], 1000);
      expect(times.last['progress'], 10);
      final slideTime = got.firstWhere((event) => event.type == 'slide_time');
      expect(slideTime.params, <String, Object>{
        'duration': 4300,
        'progress': 42,
      });
      expect(slideTime.slideId, 101);
    });

    testWidgets('view_time: sent at once when the app goes to the background, '
        'timed again after it is back', (tester) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[_slide('101', duration: 10)]),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      await wait(tester, const Duration(seconds: 2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      List<Object?> durations() => <Object?>[
        for (final event in events)
          if (event['event'] == 'view_time') event['duration'],
      ];
      expect(durations(), <Object?>[2300]);
      // In the background the time does not count.
      now += const Duration(minutes: 5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(durations(), <Object?>[2300]);
      await wait(tester, const Duration(seconds: 1));
      await tapCross(tester);
      expect(durations(), <Object?>[2300, 1000]);
    });

    testWidgets('like, dislike, unlike, favorite, unfavorite: the state of the '
        'campaign and the events with the slide on screen', (tester) async {
      stories.add(
        _story(
          5,
          <Map<String, dynamic>>[
            _slide('101', duration: 30),
            _slide('102', duration: 30),
          ],
          reaction: 'dislike',
          favorite: true,
        ),
      );
      await bar(tester);
      await open(tester, 'Story 5');
      final story = controller.currentStory!;
      expect(story.reaction, StoryReaction.dislike, reason: 'from the feed');
      expect(story.favorite, isTrue);
      await tapForward(tester);
      await tester.pump();
      await controller.setReaction(StoryReaction.like);
      expect(story.reaction, StoryReaction.like);
      await controller.setReaction(null);
      expect(story.reaction, isNull);
      await controller.setReaction(StoryReaction.dislike);
      await controller.setFavorite(false);
      expect(story.favorite, isFalse);
      await controller.setFavorite(true);
      expect(
        sent().where((event) => !event.startsWith('view')).skip(1),
        <String>[
          'like 5/102',
          'unlike 5/102',
          'dislike 5/102',
          'unfavorite 5/102',
          'favorite 5/102',
        ],
      );
      expect(
        heard().where(
          (event) => event.contains('like') || event.contains('favorite'),
        ),
        <String>[
          'like 5/102',
          'unlike 5/102',
          'dislike 5/102',
          'unfavorite 5/102',
          'favorite 5/102',
        ],
      );
      await tapCross(tester);
      // Without an open viewer: nothing.
      events.clear();
      await controller.setReaction(StoryReaction.like);
      expect(events, isEmpty);
      expect(controller.currentStory, isNull);
    });

    testWidgets('the old feed: the listener gets them, API v3 does not', (
      tester,
    ) async {
      stories.add(
        _story(5, <Map<String, dynamic>>[_slide('101', duration: 1)]),
      );
      await bar(tester, v3: false);
      await open(tester, 'Story 5');
      await wait(tester, const Duration(milliseconds: 1500));
      await settle(tester);
      expect(find.byType(PersonalizationStoryViewer), findsNothing);
      expect(events, isEmpty);
      expect(got.map((event) => event.type), <String>[
        'campaign_open',
        'slide_view',
        'campaign_complete',
        'slide_time',
        'close',
      ]);
    });
  });
}
