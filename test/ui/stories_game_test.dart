import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/games/games_protocol.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import '../games/fake_webview.dart';
import 'stories_v3_harness.dart';

class _Device implements GameDevice {
  @override
  void vibrate(int ms) {}

  @override
  void share(String text, String? url) {}

  @override
  void openLink(String url) {}

  @override
  void subscribeMotion(void Function(double x, double y, double z) onMotion) {}
}

Map<String, dynamic> _gameSlide(String id, Map<String, dynamic> button) {
  final slide = harnessSlide(id, duration: 2);
  (slide['elements'] as List).add(<String, dynamic>{
    'type': 'button',
    'title': 'Play',
    ...button,
  });
  return slide;
}

void main() {
  final harness = StoriesV3Harness();
  late FakeWebViewPlatform web;
  late List<SdkEvent> games;

  setUp(() {
    harness.setUp();
    PersonalizationGames.reset();
    PersonalizationGames.debugDevice = (_) => _Device();
    web = FakeWebViewPlatform();
    WebViewPlatform.instance = web;
    games = <SdkEvent>[];
    REES46.addEventListener(games.add, source: SdkEventSource.game);
  });

  tearDown(() {
    PersonalizationGames.reset();
    harness.tearDown();
  });

  test('the button: action and game_code of the feed', () {
    final game = StoryButtonElement.fromJson(<String, dynamic>{
      'title': 'Play',
      'action': 'game',
      'game_code': ' wheel ',
      'link': 'https://shop.example',
    });
    expect(game.action, StoryButtonAction.game);
    expect(game.gameCode, 'wheel');
    expect(game.opensGame, isTrue);
    final link = StoryButtonElement.fromJson(<String, dynamic>{
      'title': 'Go',
      'link': 'https://shop.example',
    });
    expect(link.action, StoryButtonAction.link);
    expect(link.opensGame, isFalse);
    expect(
      StoryButtonElement.fromJson(<String, dynamic>{
        'title': 'Play',
        'action': 'game',
      }).opensGame,
      isFalse,
    );
    expect(
      StoryButtonElement.fromJson(<String, dynamic>{
        'title': 'Play',
        'action': 'quiz',
        'game_code': 'x',
      }).action,
      StoryButtonAction.link,
    );
  });

  testWidgets('the game button pauses the player, tracks the click, opens the '
      'game and the player goes on after it', (tester) async {
    harness.stories.add(
      harnessStory(5, <Map<String, dynamic>>[
        _gameSlide('101', <String, dynamic>{
          'action': 'game',
          'game_code': 'wheel',
          'link': 'https://shop.example/fallback',
        }),
        harnessSlide('102'),
      ]),
    );
    await harness.bar(tester);
    await harness.open(tester, 'Story 5');
    await tester.tap(find.text('Play'));
    await harness.settle(tester);

    expect(harness.sent(), contains('click 5/101'));
    final click = harness.got.singleWhere((event) => event.type == 'click');
    expect(click.params['url'], 'https://shop.example/fallback');
    // The game is open over the player, the link is not followed.
    expect(PersonalizationGames.openCode, 'wheel');
    expect(harness.api.opened, isEmpty);
    final url = web.last.request!;
    final fields = Uri.splitQueryString(url.fragment);
    expect(fields['source'], 'story');
    expect(fields['source_id'], '5');
    expect(fields['api'], 'https://app.example');
    expect(games.single.type, 'game_open');

    // The slide stands while the game is open.
    await harness.wait(tester, const Duration(seconds: 5));
    expect(harness.sent(), isNot(contains('view 5/102')));

    web.last.post(jsonEncode(gameMessage('close')));
    await harness.settle(tester);
    expect(PersonalizationGames.isOpen, isFalse);
    expect(games.map((event) => event.type), <String>[
      'game_open',
      'game_close',
    ]);
    // The player is back and goes on.
    expect(find.text('Slide 101'), findsOneWidget);
    await harness.wait(tester, const Duration(seconds: 3));
    expect(harness.sent(), contains('view 5/102'));
  });

  testWidgets('a game that cannot be opened: the player goes on and the '
      'button link opens', (tester) async {
    // A host with a port is not a host of the page address.
    PersonalizationGames.cdnHost = 'cdn.example:8080';
    harness.stories.add(
      harnessStory(5, <Map<String, dynamic>>[
        _gameSlide('101', <String, dynamic>{
          'action': 'game',
          'game_code': 'wheel',
          'link': 'https://shop.example/fallback',
        }),
      ]),
    );
    await harness.bar(tester);
    await harness.open(tester, 'Story 5');
    await tester.tap(find.text('Play'));
    await harness.settle(tester);
    expect(PersonalizationGames.isOpen, isFalse);
    expect(harness.sent(), contains('click 5/101'));
    expect(harness.api.opened, <String>['https://shop.example/fallback']);
  });

  testWidgets('a game button without a code is a link', (tester) async {
    harness.stories.add(
      harnessStory(6, <Map<String, dynamic>>[
        _gameSlide('201', <String, dynamic>{
          'action': 'game',
          'link': 'https://shop.example/fallback',
        }),
      ]),
    );
    await harness.bar(tester);
    await harness.open(tester, 'Story 6');
    await tester.tap(find.text('Play'));
    await harness.settle(tester);
    expect(PersonalizationGames.isOpen, isFalse);
    expect(harness.api.opened, <String>['https://shop.example/fallback']);
  });
}
