import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/events/sdk_events.dart';
import 'package:rees46_sdk/src/games/games.dart';
import 'package:rees46_sdk/src/games/games_protocol.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_hooks.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import '../popups_v3/harness.dart';
import '../ui/stories_v3_harness.dart';
import 'fake_webview.dart';

/// What the container asked of the device.
class _Device implements GameDevice {
  final List<String> calls = <String>[];
  void Function(double x, double y, double z)? motion;

  @override
  void vibrate(int ms) => calls.add('vibrate $ms');

  @override
  void share(String text, String? url) => calls.add('share $text|$url');

  @override
  void openLink(String url) => calls.add('link $url');

  @override
  void subscribeMotion(void Function(double x, double y, double z) onMotion) {
    calls.add('motion');
    motion = onMotion;
  }
}

String _msg(String type, [Map<String, Object?>? payload]) =>
    jsonEncode(gameMessage(type, payload));

/// The messages the container sent to the page.
List<Map<String, Object?>> _received(FakeWebController page) =>
    <Map<String, Object?>>[
      for (final script in page.scripts)
        jsonDecode(
              script.substring(
                script.indexOf('receive(') + 'receive('.length,
                script.length - 1,
              ),
            )
            as Map<String, Object?>,
    ];

void main() {
  group('protocol', () {
    test('messages of the page', () {
      expect(parseGameMessage(_msg('ready'))!.type, 'ready');
      expect(parseGameMessage(_msg('ready'))!.payload, isEmpty);
      final finished = parseGameMessage(
        _msg('finished', <String, Object?>{'won': true, 'score': 7}),
      )!;
      expect(finished.payload, <String, Object?>{'won': true, 'score': 7});
      expect(parseGameMessage('{"r46_game":2,"type":"ready"}'), isNull);
      expect(parseGameMessage('{"r46_game":1}'), isNull);
      expect(parseGameMessage('{r46_game: 1, type: ready}'), isNull);
      expect(parseGameMessage('[]'), isNull);
      expect(
        gameReceiveScript(gameMessage('init', <String, Object?>{'a': 1})),
        'window.r46GameHost && window.r46GameHost.receive('
        '{"r46_game":1,"type":"init","payload":{"a":1}})',
      );
      expect(gameMessage('ping'), <String, Object?>{
        'r46_game': 1,
        'type': 'ping',
      });
    });

    test('the page URL: the parameters in the hash', () {
      final url = gamePageUrl(
        cdnHost: 'cdn.rees46.ru',
        shopId: 'shop 1',
        did: 'd',
        sid: 's',
        code: 'wheel',
        apiHost: 'app.rees46.ru',
        source: PersonalizationGameSource.story,
        sourceId: 42,
        platform: 'ios',
        lang: 'ru',
        testMode: true,
      );
      expect(url.scheme, 'https');
      expect(url.host, 'cdn.rees46.ru');
      expect(url.path, '/games/index.html');
      expect(url.query, isEmpty);
      expect(Uri.splitQueryString(url.fragment), <String, String>{
        'shop_id': 'shop 1',
        'did': 'd',
        'sid': 's',
        'code': 'wheel',
        'api': 'https://app.rees46.ru',
        'source': 'story',
        'source_id': '42',
        'platform': 'ios',
        'lang': 'ru',
        'testmode': '1',
      });
      final plain = gamePageUrl(
        cdnHost: 'cdn.rees46.ru',
        shopId: 's',
        did: 'd',
        sid: 's',
        code: 'c',
        apiHost: 'app.rees46.ru',
        source: PersonalizationGameSource.sdk,
        platform: 'android',
        lang: 'en',
      );
      final fields = Uri.splitQueryString(plain.fragment);
      expect(fields.containsKey('source_id'), isFalse);
      expect(fields.containsKey('testmode'), isFalse);
      expect(fields['source'], 'sdk');
    });

    test('only http(s) links', () {
      expect(gameSafeLink('https://a.ru/x'), 'https://a.ru/x');
      expect(gameSafeLink('HTTP://a.ru'), 'http://a.ru');
      expect(gameSafeLink('javascript:alert(1)'), isNull);
      expect(gameSafeLink('tel:123'), isNull);
      expect(gameSafeLink('app://deeplink'), isNull);
      expect(gameSafeLink(5), isNull);
    });
  });

  group('bridge', () {
    late _Device device;
    late List<Map<String, Object?>> sent;
    late List<String> emitted;
    late int closes;
    late int readies;

    GameBridge bridge({bool motion = false}) => GameBridge(
      platform: 'android',
      locale: 'ru',
      capabilities: (
        vibrate: true,
        share: true,
        openLink: true,
        motion: motion,
      ),
      device: device,
      send: sent.add,
      emit: (type, params) => emitted.add('$type ${jsonEncode(params)}'),
      onClose: () => closes++,
      onReady: () => readies++,
    );

    setUp(() {
      device = _Device();
      sent = <Map<String, Object?>>[];
      emitted = <String>[];
      closes = 0;
      readies = 0;
    });

    test('ready: init with the platform, the capabilities and the locale', () {
      bridge().receive(_msg('ready'));
      expect(readies, 1);
      expect(sent.single, <String, Object?>{
        'r46_game': 1,
        'type': 'init',
        'payload': <String, Object?>{
          'platform': 'android',
          'capabilities': <String, Object?>{
            'vibrate': true,
            'share': true,
            'open_link': true,
            'motion': false,
          },
          'locale': 'ru',
        },
      });
    });

    test('started, finished and close', () {
      final game = bridge()
        ..receive(_msg('started', <String, Object?>{'session_id': 'u1'}))
        ..receive(
          _msg('finished', <String, Object?>{
            'session_id': 'u1',
            'won': true,
            'outcome': <String, Object?>{'id': 'p1', 'type': 'promo'},
            'value': 'SALE10',
            'score': 3,
            'extra': 'x',
          }),
        )
        ..receive(_msg('close'));
      expect(emitted, <String>[
        'game_start {"session_id":"u1"}',
        'game_finish {"session_id":"u1","won":true,'
            '"outcome":{"id":"p1","type":"promo"},"value":"SALE10","score":3}',
      ]);
      expect(closes, 1);
      // Garbage and other protocols do nothing.
      game
        ..receive('not json')
        ..receive('{"r46_game":2,"type":"close"}')
        ..receive(_msg('unknown'));
      expect(closes, 1);
      expect(sent, isEmpty);
    });

    test('the device: vibration within 1 s, share, http(s) links only', () {
      bridge()
        ..receive(_msg('vibrate', <String, Object?>{'ms': 200}))
        ..receive(_msg('vibrate', <String, Object?>{'ms': 5000}))
        ..receive(_msg('vibrate', <String, Object?>{'ms': '80'}))
        ..receive(_msg('vibrate', <String, Object?>{'ms': 0}))
        ..receive(_msg('vibrate'))
        // As the web reads `Number(ms) || 0`: no number is nothing, an endless
        // one is the limit, and none of them breaks the bridge.
        ..receive(_msg('vibrate', <String, Object?>{'ms': 'NaN'}))
        ..receive(_msg('vibrate', <String, Object?>{'ms': '-1e999'}))
        ..receive(_msg('vibrate', <String, Object?>{'ms': 'Infinity'}))
        ..receive(
          _msg('vibrate', <String, Object?>{
            'ms': 0,
          }).replaceFirst('"ms":0', '"ms":1e999'),
        )
        ..receive(
          _msg('share', <String, Object?>{
            'text': 'Мой приз',
            'url': 'https://shop.example/game',
          }),
        )
        ..receive(
          _msg('share', <String, Object?>{
            'text': 'Только текст',
            'url': 'javascript:x',
          }),
        )
        ..receive(_msg('share', <String, Object?>{'text': ' '}))
        ..receive(
          _msg('open_link', <String, Object?>{'url': 'https://shop.example/a'}),
        )
        ..receive(
          _msg('open_link', <String, Object?>{'url': 'intent://evil#Intent'}),
        );
      expect(device.calls, <String>[
        'vibrate 200',
        'vibrate 1000',
        'vibrate 80',
        'vibrate 1000',
        'vibrate 1000',
        'share Мой приз|https://shop.example/game',
        'share Только текст|null',
        'link https://shop.example/a',
      ]);
    });

    test('motion only with the capability, once', () {
      bridge().receive(_msg('motion_subscribe'));
      expect(device.calls, isEmpty);
      final game = bridge(motion: true)
        ..receive(_msg('motion_subscribe'))
        ..receive(_msg('motion_subscribe'));
      expect(device.calls, <String>['motion']);
      device.motion!(0.5, -1, 9.8);
      expect(sent.single, <String, Object?>{
        'r46_game': 1,
        'type': 'motion',
        'payload': <String, Object?>{'x': 0.5, 'y': -1.0, 'z': 9.8},
      });
      expect(game, isNotNull);
    });
  });

  group('PersonalizationGames.open', () {
    late FakeWebViewPlatform web;
    late _Device device;
    late HarnessHostApi host;
    late PersonalizationSdk sdk;
    late List<SdkEvent> heard;

    setUp(() {
      PersonalizationGames.reset();
      web = FakeWebViewPlatform();
      WebViewPlatform.instance = web;
      device = _Device();
      PersonalizationGames.debugDevice = (_) => device;
      host = HarnessHostApi();
      sdk = PersonalizationSdk(api: host, shopId: 'shop-1');
      heard = <SdkEvent>[];
      SdkEvents.debugReset();
      REES46.addEventListener(heard.add, source: SdkEventSource.game);
    });

    tearDown(() {
      PersonalizationGames.reset();
      SdkEvents.debugReset();
      StoriesApiV3.domain = null;
    });

    Future<BuildContext> app(WidgetTester tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold(body: Text('App'));
            },
          ),
        ),
      );
      return context;
    }

    List<String> events() => <String>[
      for (final event in heard)
        '${event.type} ${event.campaignId} ${jsonEncode(event.params)}',
    ];

    testWidgets('opens the page full screen with its parameters', (
      tester,
    ) async {
      final context = await app(tester);
      StoriesApiV3.domain = 'app.example';
      final opened = PersonalizationGames.open(
        ' wheel ',
        sdk: sdk,
        context: context,
        source: PersonalizationGameSource.popup,
        sourceId: 77,
      );
      await tester.pumpAndSettle();
      expect(await opened, isTrue);
      expect(PersonalizationGames.isOpen, isTrue);
      expect(PersonalizationGames.openCode, 'wheel');
      expect(
        find.byKey(const ValueKey<String>('fake-web-view')),
        findsOneWidget,
      );
      expect(find.text('App'), findsNothing);
      final page = web.last;
      expect(page.javaScriptMode, JavaScriptMode.unrestricted);
      expect(page.channels.keys, <String>['R46GameAndroid']);
      final url = page.request!;
      expect(
        '${url.scheme}://${url.host}${url.path}',
        'https://cdn.rees46.ru/games/index.html',
      );
      expect(Uri.splitQueryString(url.fragment), <String, String>{
        'shop_id': 'shop-1',
        'did': 'did-1',
        'sid': 'sid-1',
        'code': 'wheel',
        'api': 'https://app.example',
        'source': 'popup',
        'source_id': '77',
        'platform': 'android',
        'lang': 'en',
      });
      expect(events(), <String>[
        'game_open wheel {"source":"popup","source_id":77}',
      ]);
    });

    testWidgets('the CDN of the API host, own hosts and iOS', (tester) async {
      final context = await app(tester);
      PopupsV3Hooks.initialized(
        sdk.tracking,
        const SdkInitConfig(shopId: 'shop-1', apiDomain: 'api.rees46.ru'),
      );
      PersonalizationGames.debugPlatform = TargetPlatform.iOS;
      final first = PersonalizationGames.open(
        'wheel',
        sdk: sdk,
        context: context,
      );
      await tester.pumpAndSettle();
      expect(await first, isTrue);
      var url = web.last.request!;
      expect(url.host, 'cdn.rees46.ru');
      expect(Uri.splitQueryString(url.fragment)['platform'], 'ios');
      expect(
        Uri.splitQueryString(url.fragment)['api'],
        'https://app.rees46.ru',
      );
      expect(Uri.splitQueryString(url.fragment)['source'], 'sdk');

      // Hosts of their own, other than the SDK's cdn.rees46.ru and app.rees46.ru.
      PersonalizationGames.cdnHost = 'https://cdn.test.rees46.ru/';
      PersonalizationGames.apiHost = 'app.test.rees46.ru';
      final second = PersonalizationGames.open(
        'box',
        sdk: sdk,
        context: context,
      );
      await tester.pumpAndSettle();
      expect(await second, isTrue);
      url = web.last.request!;
      expect(url.host, 'cdn.test.rees46.ru');
      expect(
        Uri.splitQueryString(url.fragment)['api'],
        'https://app.test.rees46.ru',
      );
      // The new game closed the previous one.
      expect(PersonalizationGames.openCode, 'box');
      expect(
        events().where((event) => event.startsWith('game_close')).toList(),
        <String>['game_close wheel {"source":"sdk"}'],
      );
      expect(
        find.byKey(const ValueKey<String>('fake-web-view')),
        findsOneWidget,
      );

      // Another API host of the init: its CDN, not the default one.
      PersonalizationGames.cdnHost = null;
      PopupsV3Hooks.initialized(
        sdk.tracking,
        const SdkInitConfig(
          shopId: 'shop-1',
          apiDomain: 'https://api.test.rees46.ru/',
        ),
      );
      final third = PersonalizationGames.open(
        'quiz',
        sdk: sdk,
        context: context,
      );
      await tester.pumpAndSettle();
      expect(await third, isTrue);
      expect(web.last.request!.host, 'cdn.test.rees46.ru');
    });

    testWidgets('the bridge: ready → init, the game events, close', (
      tester,
    ) async {
      final context = await app(tester);
      var closed = 0;
      final opened = PersonalizationGames.open(
        'wheel',
        sdk: sdk,
        context: context,
        source: PersonalizationGameSource.story,
        sourceId: '5',
        onClose: () => closed++,
      );
      await tester.pumpAndSettle();
      expect(await opened, isTrue);
      final page = web.last;
      // Its own cross until the page is ready.
      expect(
        find.byKey(const ValueKey<String>('r46-game-close')),
        findsOneWidget,
      );
      page.post(_msg('ready'));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('r46-game-close')),
        findsNothing,
      );
      expect(_received(page).single['type'], 'init');
      expect(
        (_received(page).single['payload'] as Map)['capabilities'],
        <String, Object?>{
          'vibrate': true,
          'share': true,
          'open_link': true,
          'motion': false,
        },
      );
      page
        ..post(_msg('started', <String, Object?>{'session_id': 'u1'}))
        ..post(
          _msg('finished', <String, Object?>{
            'session_id': 'u1',
            'won': false,
            'outcome': <String, Object?>{'id': 'none', 'type': 'none'},
            'score': 0,
          }),
        )
        ..post(_msg('vibrate', <String, Object?>{'ms': 30}));
      expect(device.calls, <String>['vibrate 30']);
      page.post(_msg('close'));
      await tester.pumpAndSettle();
      expect(PersonalizationGames.isOpen, isFalse);
      expect(closed, 1);
      expect(find.text('App'), findsOneWidget);
      expect(events(), <String>[
        'game_open wheel {"source":"story","source_id":"5"}',
        'game_start wheel {"source":"story","source_id":"5","session_id":"u1"}',
        'game_finish wheel {"source":"story","source_id":"5","session_id":"u1",'
            '"won":false,"outcome":{"id":"none","type":"none"},"score":0}',
        'game_close wheel {"source":"story","source_id":"5"}',
      ]);
    });

    testWidgets(
      'system back, the fallback cross and PersonalizationGames.close close it once',
      (tester) async {
        final context = await app(tester);
        var closed = 0;
        Future<void> open() async {
          final opened = PersonalizationGames.open(
            'wheel',
            sdk: sdk,
            context: context,
            onClose: () => closed++,
          );
          await tester.pumpAndSettle();
          expect(await opened, isTrue);
        }

        await open();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(PersonalizationGames.isOpen, isFalse);
        expect(closed, 1);

        await open();
        await tester.tap(find.byKey(const ValueKey<String>('r46-game-close')));
        await tester.pumpAndSettle();
        expect(closed, 2);

        await open();
        PersonalizationGames.close();
        PersonalizationGames.close();
        await tester.pumpAndSettle();
        expect(closed, 3);
        expect(find.text('App'), findsOneWidget);
        expect(
          events().where((event) => event.startsWith('game_close')).length,
          3,
        );
      },
    );

    testWidgets('the page stays on its host', (tester) async {
      final context = await app(tester);
      final opened = PersonalizationGames.open(
        'wheel',
        sdk: sdk,
        context: context,
      );
      await tester.pumpAndSettle();
      expect(await opened, isTrue);
      final page = web.last;
      expect(
        await page.navigate('https://cdn.rees46.ru/games/index.html#x=1'),
        NavigationDecision.navigate,
      );
      expect(
        await page.navigate('https://evil.example/'),
        NavigationDecision.prevent,
      );
      expect(await page.navigate('app://deep'), NavigationDecision.prevent);
      expect(await page.navigate('about:blank'), NavigationDecision.navigate);
    });

    testWidgets('an empty code or an unknown shop open nothing', (
      tester,
    ) async {
      final context = await app(tester);
      expect(
        await PersonalizationGames.open('  ', sdk: sdk, context: context),
        isFalse,
      );
      expect(
        await PersonalizationGames.open(
          'wheel',
          shopId: 'nobody',
          context: context,
        ),
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(PersonalizationGames.isOpen, isFalse);
      expect(web.controllers, isEmpty);
      expect(heard, isEmpty);
    });

    testWidgets('a page address that cannot be built: false, nothing waits '
        'for the game', (tester) async {
      final context = await app(tester);
      // A host with a port is not a host of the page address.
      PersonalizationGames.cdnHost = 'cdn.example:8080';
      final opened = PersonalizationGames.open(
        'wheel',
        sdk: sdk,
        context: context,
      );
      expect(GameScreen.busy.value, isTrue);
      await tester.pumpAndSettle();
      expect(await opened, isFalse);
      expect(PersonalizationGames.isOpen, isFalse);
      expect(GameScreen.busy.value, isFalse);
      expect(GameScreen.covering.value, isFalse);
      expect(web.controllers, isEmpty);
      expect(heard, isEmpty);
    });
  });

  group('the game button of a popup', () {
    setUp(PopupsV3Slots.reset);

    test('opens the game with source popup and the popup id', () async {
      final harness = EngineHarness(
        server: FakeServer(
          popups: <Map<String, Object?>>[
            <String, Object?>{
              'id': 901,
              'layout': 'modal',
              'trigger_type': 'app_start',
              'design': <String, Object?>{},
            },
          ],
        ),
      );
      final games = <String>[];
      harness.engine.openGame = (code, popupId) async {
        games.add('$code $popupId');
        return true;
      };
      await harness.engine.start();
      await pumpEventQueue();
      final actions = harness.presenter.actions[901]!;
      expect(await actions.openGame('wheel'), isTrue);
      expect(games, <String>['wheel 901']);

      // The game is not shown, or opening it failed: the button falls back to its
      // link.
      harness.engine.openGame = (code, popupId) async => false;
      expect(await actions.openGame('wheel'), isFalse);
      harness.engine.openGame = (code, popupId) => throw StateError('no game');
      expect(await actions.openGame('wheel'), isFalse);

      // No games: the button is a link.
      harness.engine.openGame = null;
      expect(actions.openGame('wheel'), isNull);
    });
  });
}
