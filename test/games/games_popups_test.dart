// Popups v3 and a game of the SDK on the screen: the popups wait for the game, and the
// game lies over the popups shown before it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/games/games_protocol.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_api.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_frequency.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_host.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_texts.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import '../popups_v3/harness.dart';
import 'fake_webview.dart';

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

Map<String, Object?> _popup(
  int id, {
  String layout = 'modal',
  String placement = 'center',
  String trigger = 'manual',
  List<String> screens = const <String>[],
  String? image,
  bool game = false,
}) => <String, Object?>{
  'id': id,
  'layout': layout,
  'placement': placement,
  'trigger_type': trigger,
  'frequency': 'every_page',
  'cooldown_minutes': 0,
  'target_screens': screens,
  'design': <String, Object?>{
    'frameStyle': <String, Object?>{'bgColor': '#ffffff', 'bgImageUrl': ?image},
    'rows': <Object?>[
      <String, Object?>{
        'id': 'row-1',
        'columns': <Object?>[100],
        'cells': <Object?>[<String, Object?>{}],
      },
    ],
    'elements': <Object?>[
      <String, Object?>{
        'id': 'el-text',
        'type': 'text',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{'message': 'Попап $id'},
      },
      if (game)
        <String, Object?>{
          'id': 'el-game',
          'type': 'button',
          'rowId': 'row-1',
          'partIndex': 0,
          'style': <String, Object?>{
            'buttonText': 'Играть',
            'buttonAction': 'game',
            'gameCode': 'wheel',
            'linkHref': 'https://demo.rees46.ru/fallback',
          },
        },
    ],
  },
};

/// The engine of [server] that draws with the real host.
PopupsV3Engine _hostEngine(EngineHarness harness) {
  final engine = PopupsV3Engine(
    sdk: harness.sdk,
    platform: harness.platform,
    presenter: PopupV3Host(texts: PopupV3Texts.ru),
    api: PopupsV3Api(send: harness.server.send, now: harness.clock.now),
    storage: PopupsV3MemoryStorage(),
    clock: harness.clock,
  );
  engine.loadImages = (_) async {};
  engine.loadImagesAhead = (_) {};
  return engine;
}

/// The bridge whose `did` for the game ([gameDid]) comes apart from the engine's.
class _GameDidHost extends FakeHostApi {
  String? gameDid = 'DID123';

  @override
  Future<String?> getDid(String? shopId) async => gameDid;
}

EngineHarness _harness(List<Map<String, Object?>> popups) {
  final harness = EngineHarness(
    server: FakeServer(popups: popups),
    host: _GameDidHost(),
  );
  harness.engine.loadImages = (_) async {};
  harness.engine.loadImagesAhead = (_) {};
  return harness;
}

void main() {
  late FakeWebViewPlatform web;

  setUp(() {
    PersonalizationGames.reset();
    PopupsV3Slots.reset();
    web = FakeWebViewPlatform();
    WebViewPlatform.instance = web;
    PersonalizationGames.debugDevice = (_) => _Device();
  });

  tearDown(() {
    PersonalizationGames.reset();
    PopupsV3Slots.reset();
  });

  Future<BuildContext> app(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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

  Future<void> openGame(
    WidgetTester tester,
    BuildContext context,
    PersonalizationSdk sdk,
  ) async {
    final opened = PersonalizationGames.open(
      'wheel',
      sdk: sdk,
      context: context,
    );
    await tester.pumpAndSettle();
    expect(await opened, isTrue);
    expect(find.text('App').hitTestable(), findsNothing);
  }

  Future<void> closeGame(WidgetTester tester) async {
    PersonalizationGames.close();
    await tester.pumpAndSettle();
    expect(PersonalizationGames.isOpen, isFalse);
  }

  testWidgets('a popup of a trigger that comes while a game is on the screen '
      'waits for it and shows after it, sending show then', (tester) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(7, trigger: 'screen_open', screens: <String>['home']),
    ]);
    final engine = _hostEngine(harness);
    await engine.start();
    await openGame(tester, context, harness.sdk);

    engine.screenOpened('home');
    await tester.pumpAndSettle();
    expect(find.text('Попап 7'), findsNothing);
    expect(engine.openIds, isEmpty);
    expect(harness.server.events, isEmpty);

    await closeGame(tester);
    expect(find.text('Попап 7').hitTestable(), findsOneWidget);
    expect(harness.server.events, <String>['7:show']);
  });

  testWidgets('show(id) waits for the game; a banner shown before the game '
      'stays under it, untouchable, and comes back after it', (tester) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(1, layout: 'banner', placement: 'bottom'),
      _popup(2),
    ]);
    final engine = _hostEngine(harness);
    await engine.start();
    await engine.show(1);
    await tester.pumpAndSettle();
    expect(find.text('Попап 1').hitTestable(), findsOneWidget);

    await openGame(tester, context, harness.sdk);
    expect(find.text('Попап 1'), findsNothing);
    expect(find.text('Попап 1', skipOffstage: false), findsOneWidget);

    await engine.show(2);
    await tester.pumpAndSettle();
    expect(find.text('Попап 2'), findsNothing);
    expect(harness.server.events, <String>['1:show']);

    await closeGame(tester);
    // The banner is on the screen again, under the window that waited for the game.
    expect(find.text('Попап 1'), findsOneWidget);
    expect(find.text('Попап 2').hitTestable(), findsOneWidget);
    expect(harness.server.events, <String>['1:show', '2:show']);
  });

  testWidgets('a popup shown while a game is open is drawn under the game', (
    tester,
  ) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[_popup(3)]);
    await harness.engine.start();
    final popup = harness.engine.popups.single;
    await openGame(tester, context, harness.sdk);
    // The host itself, past the engine: the game still covers it.
    final shown = await PopupV3Host(
      texts: PopupV3Texts.ru,
    ).present(popup, const <String, String>{}, harness.engine.actionsOf(popup));
    await tester.pumpAndSettle();
    expect(shown, isNotNull);
    expect(find.text('Попап 3'), findsNothing);
    expect(find.text('Попап 3', skipOffstage: false), findsOneWidget);

    await closeGame(tester);
    expect(find.text('Попап 3').hitTestable(), findsOneWidget);
  });

  testWidgets('the screen changes while a game is on the screen: the popups '
      'that waited for it are dropped', (tester) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(7, trigger: 'screen_open', screens: <String>['home']),
      _popup(8),
    ]);
    await harness.engine.start();
    await openGame(tester, context, harness.sdk);
    harness.engine.screenOpened('home');
    await harness.engine.show(8);
    await tester.pump();
    expect(harness.engine.afterGameIds, unorderedEquals(<int>[7, 8]));

    harness.engine.screenOpened('cart');
    expect(harness.engine.afterGameIds, isEmpty);
    await closeGame(tester);
    expect(harness.presenter.shown, isEmpty);
    expect(harness.server.events, isEmpty);
  });

  testWidgets('the game closes while the app is in the background: the popups '
      'that waited for it are dropped', (tester) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(7, trigger: 'screen_open', screens: <String>['home']),
    ]);
    await harness.engine.start();
    await openGame(tester, context, harness.sdk);
    harness.engine.screenOpened('home');
    await tester.pump();
    expect(harness.engine.afterGameIds, <int>[7]);

    harness.engine.onBackground();
    await closeGame(tester);
    expect(harness.engine.afterGameIds, isEmpty);
    expect(harness.presenter.shown, isEmpty);
  });

  testWidgets('a popup that left the list while the game was on the screen '
      'is not shown after it', (tester) async {
    final context = await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(7, trigger: 'screen_open', screens: <String>['home']),
    ]);
    await harness.engine.start();
    await openGame(tester, context, harness.sdk);
    harness.engine.screenOpened('home');
    await tester.pump();
    harness.server.popups = <Map<String, Object?>>[];
    await harness.engine.refresh(force: true);

    await closeGame(tester);
    expect(harness.presenter.shown, isEmpty);
  });

  testWidgets(
    'a game that is opening — waiting for did — holds the popups too',
    (tester) async {
      final context = await app(tester);
      final harness = _harness(<Map<String, Object?>>[
        _popup(7, trigger: 'screen_open', screens: <String>['home']),
      ]);
      await harness.engine.start();
      (harness.host as _GameDidHost).gameDid = null;
      final opened = PersonalizationGames.open(
        'wheel',
        sdk: harness.sdk,
        context: context,
      );
      await tester.pump();
      harness.engine.screenOpened('home');
      await tester.pump();
      expect(harness.presenter.shown, isEmpty);
      expect(harness.engine.afterGameIds, <int>[7]);

      (harness.host as _GameDidHost).gameDid = 'DID123';
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(await opened, isTrue);
      expect(harness.presenter.shown, isEmpty);

      await closeGame(tester);
      expect(harness.presenter.shown, <int>[7]);
    },
  );

  testWidgets('a game that could not open lets the popups go', (tester) async {
    await app(tester);
    final harness = _harness(<Map<String, Object?>>[
      _popup(7, trigger: 'screen_open', screens: <String>['home']),
    ]);
    await harness.engine.start();
    (harness.host as _GameDidHost).gameDid = null;
    final opened = PersonalizationGames.open('wheel', sdk: harness.sdk);
    await tester.pump();
    harness.engine.screenOpened('home');
    await tester.pump();
    expect(harness.engine.afterGameIds, <int>[7]);

    // No did for 15 s: the game is not opened.
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(await opened, isFalse);
    expect(harness.presenter.shown, <int>[7]);
  });

  testWidgets(
    'a popup whose images load while a game opens waits for the game',
    (tester) async {
      final context = await app(tester);
      final harness = _harness(<Map<String, Object?>>[
        _popup(
          7,
          trigger: 'screen_open',
          screens: <String>['home'],
          image: 'https://cdn.rees46.ru/a.png',
        ),
      ]);
      final images = Completer<void>();
      harness.engine.loadImages = (_) => images.future;
      await harness.engine.start();
      harness.engine.screenOpened('home');
      await tester.pump();

      await openGame(tester, context, harness.sdk);
      images.complete();
      await tester.pump();
      expect(harness.presenter.shown, isEmpty);
      expect(harness.engine.afterGameIds, <int>[7]);

      await closeGame(tester);
      expect(harness.presenter.shown, <int>[7]);
    },
  );

  testWidgets('the game button of a popup closes the popup once the game is on '
      'the screen, not while it is opening', (tester) async {
    await app(tester);
    final harness = _harness(<Map<String, Object?>>[_popup(5, game: true)]);
    final engine = _hostEngine(harness);
    await engine.start();
    await engine.show(5);
    await tester.pumpAndSettle();
    (harness.host as _GameDidHost).gameDid = null;
    await tester.tap(find.text('Играть'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(engine.openIds, <int>[5]);
    expect(harness.server.events, <String>['5:show', '5:click']);

    (harness.host as _GameDidHost).gameDid = 'DID123';
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(PersonalizationGames.isOpen, isTrue);
    expect(engine.openIds, isEmpty);
    expect(harness.server.events, <String>['5:show', '5:click', '5:close']);

    await closeGame(tester);
    expect(find.text('Попап 5', skipOffstage: false), findsNothing);
  });

  testWidgets('a game that cannot be shown leaves the popup of its button and '
      'opens the fallback link', (tester) async {
    await app(tester);
    final harness = _harness(<Map<String, Object?>>[_popup(5, game: true)]);
    final engine = _hostEngine(harness);
    await engine.start();
    await engine.show(5);
    await tester.pumpAndSettle();
    (harness.host as _GameDidHost).gameDid = null;
    await tester.tap(find.text('Играть'));
    // No did for 15 s: the game is not opened.
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(PersonalizationGames.isOpen, isFalse);
    expect(engine.openIds, <int>[5]);
    expect(find.text('Попап 5').hitTestable(), findsOneWidget);
    expect(
      harness.host.opened.single,
      startsWith('https://demo.rees46.ru/fallback'),
    );
    expect(harness.server.events, <String>['5:show', '5:click']);
  });
}
