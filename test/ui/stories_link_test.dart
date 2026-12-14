// Link campaigns of the feed of API v3 (DEV-4942): a tap on the preview follows the link,
// the player does not open them and skips them.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3;
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_support.dart';

import 'stories_v3_harness.dart';

Map<String, dynamic> _linkStory(
  int id, {
  String link = '',
  String ios = '',
  String android = '',
}) => harnessStory(
  id,
  const <Map<String, dynamic>>[],
  extra: <String, dynamic>{
    'type': 'link',
    'link': link,
    'link_ios': ios,
    'link_android': android,
  },
);

void main() {
  final h = StoriesV3Harness();
  setUp(h.setUp);
  tearDown(() {
    h.tearDown();
    debugDefaultTargetPlatformOverride = null;
  });

  group('the model', () {
    test('type and links of the feed of API v3', () {
      final block = parseStoriesBlockV3(<String, dynamic>{
        'id': 1,
        'stories': <Object>[
          _linkStory(7, link: 'https://shop.example/t', ios: 'app://t'),
          harnessStory(
            8,
            <Map<String, dynamic>>[harnessSlide('801')],
            extra: <String, dynamic>{'type': 'product'},
          ),
          harnessStory(
            9,
            <Map<String, dynamic>>[harnessSlide('901')],
            extra: <String, dynamic>{'type': 'something'},
          ),
        ],
      });
      final link = block.stories.first;
      expect(link.type, StoryCampaignType.link);
      expect(link.link, 'https://shop.example/t');
      expect(link.linkIos, 'app://t');
      expect(link.linkAndroid, '');
      expect(block.stories[1].type, StoryCampaignType.product);
      expect(block.stories[2].type, StoryCampaignType.regular);
    });

    test('the old feed knows no link campaigns', () {
      final story = Story.fromJson(_linkStory(7, link: 'https://x'));
      expect(story.type, StoryCampaignType.regular);
      expect(story.link, '');
    });

    test('the link of the platform: its deep link, else the website', () {
      Story story({String link = '', String ios = '', String android = ''}) =>
          parseStoriesBlockV3(<String, dynamic>{
            'stories': <Object>[
              _linkStory(7, link: link, ios: ios, android: android),
            ],
          }).stories.single;
      final all = story(
        link: 'https://site',
        ios: 'ios://a',
        android: 'and://a',
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(storyCampaignLink(all), 'and://a');
      expect(storyCampaignLink(story(link: 'https://site')), 'https://site');
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(storyCampaignLink(all), 'ios://a');
      expect(storyCampaignLink(story(android: 'and://a')), '');
      // No link for the platform: not in the feed.
      expect(playableStories(<Story>[story(android: 'and://a')]), isEmpty);
      expect(playableStories(<Story>[all]), hasLength(1));
      expect(storyLinkSlideId(all), '7_0');
    });
  });

  testWidgets('the feed asks for link campaigns', (tester) async {
    h.stories.add(harnessStory(5, <Map<String, dynamic>>[harnessSlide('101')]));
    await h.bar(tester);
    expect(h.gets.single.queryParameters['campaign_types'], 'link');
  });

  testWidgets('a campaign without a link of the platform is not shown', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    h.stories.addAll(<Map<String, dynamic>>[
      harnessStory(5, <Map<String, dynamic>>[harnessSlide('101')]),
      _linkStory(7, ios: 'ios://only'),
      _linkStory(8, android: 'and://8'),
    ]);
    await h.bar(tester);
    expect(h.barLabels(tester), <String>['Story 5', 'Story 8']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a tap on the preview: events of the slide {id}_0, link_open, '
      'the link, no player, the campaign viewed', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    h.stories.add(
      _linkStory(7, link: 'https://shop.example/t', android: 'app://tariff'),
    );
    final links = <String>[];
    await h.bar(tester, onLinkClick: links.add);
    await tester.tap(find.text('Story 7'));
    await h.settle(tester);
    expect(find.byType(PersonalizationStoryViewer), findsNothing);
    expect(h.sent(), <String>[
      'preview_click 7/7_0',
      'view 7/7_0',
      'click 7/7_0',
    ]);
    expect(h.heard(), <String>['link_open 7/7_0']);
    expect(h.got.single.params, <String, Object>{'url': 'app://tariff'});
    expect(links, <String>['app://tariff']);
    final preview = tester.widget<PersonalizationStoryPreview>(
      find.byType(PersonalizationStoryPreview),
    );
    expect(preview.state, PersonalizationStoryCoverState.viewed);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a second tap while the link waits for its events does nothing', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    h.stories.add(_linkStory(7, android: 'app://tariff'));
    final links = <String>[];
    await h.bar(tester, onLinkClick: links.add);
    final hold = Completer<void>();
    final send = StoriesApiV3.send;
    StoriesApiV3.send = (method, uri, body) async {
      if (method == 'POST') await hold.future;
      return send(method, uri, body);
    };
    await tester.tap(find.text('Story 7'));
    await tester.pump();
    await tester.tap(find.text('Story 7'));
    await tester.pump();
    hold.complete();
    await h.settle(tester);
    expect(h.sent(), <String>[
      'preview_click 7/7_0',
      'view 7/7_0',
      'click 7/7_0',
    ]);
    expect(h.heard(), <String>['link_open 7/7_0']);
    expect(links, <String>['app://tariff']);
    // Followed: the next tap follows it again.
    await tester.tap(find.text('Story 7'));
    await h.settle(tester);
    expect(links, <String>['app://tariff', 'app://tariff']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('without onLinkClick the system opens the link', (tester) async {
    h.stories.add(_linkStory(7, link: 'https://shop.example/t'));
    await h.bar(tester);
    await tester.tap(find.text('Story 7'));
    await h.settle(tester);
    expect(h.api.opened, <String>['https://shop.example/t']);
  });

  testWidgets('the player skips link campaigns both ways', (tester) async {
    h.stories.addAll(<Map<String, dynamic>>[
      harnessStory(5, <Map<String, dynamic>>[harnessSlide('101')]),
      _linkStory(7, link: 'https://shop.example/t'),
      harnessStory(8, <Map<String, dynamic>>[harnessSlide('801')]),
    ]);
    await h.bar(tester);
    await h.open(tester, 'Story 5');
    final viewer = tester.getRect(find.byType(PersonalizationStoryViewer));
    await tester.tapAt(Offset(viewer.right - 10, viewer.center.dy));
    await h.settle(tester);
    expect(find.text('Slide 801'), findsOneWidget);
    await h.wait(tester, const Duration(seconds: 1));
    await tester.tapAt(Offset(viewer.left + 10, viewer.center.dy));
    await h.settle(tester);
    expect(find.text('Slide 101'), findsOneWidget);
    expect(h.sent(), isNot(contains(startsWith('view 7/'))));
    expect(h.api.opened, isEmpty);
    await h.tapCross(tester);
    // The link campaign was passed over, not viewed.
    final previews = tester
        .widgetList<PersonalizationStoryPreview>(
          find.byType(PersonalizationStoryPreview),
        )
        .toList();
    expect(previews[1].state, PersonalizationStoryCoverState.unviewed);
  });
}
