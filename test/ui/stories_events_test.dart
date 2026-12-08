// Events of the stories player: what goes to API v3 and what the listeners of SDK events
// (`REES46.addEventListener`) get — the names and the units of the web SDK.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/events/sdk_events.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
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

  setUp(() {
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

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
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
}
