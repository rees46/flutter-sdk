import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:shared_preferences/shared_preferences.dart';

import 'showings_support.dart';

const String _block = 'favorites-block';

/// Host API that answers the favorites block from memory and records the favorites
/// events and sources; nothing goes to a server.
class _FakeHostApi extends pigeon.PersonalizationHostApi {
  /// Products of the block's answer.
  List<Map<String, Object>> products = <Map<String, Object>>[];
  final List<String> requests = <String>[];
  final List<String> wishes = <String>[];
  final List<String> removals = <String>[];
  int fullWishes = 0;
  int sources = 0;
  Completer<void>? hold;
  Object? failure;

  @override
  Future<String> legacyGetRecommendation(
    String code,
    String? paramsJson,
    String? shopId,
  ) async {
    requests.add(code);
    await hold?.future;
    if (failure != null) throw failure!;
    return jsonEncode(<String, Object>{
      'title': 'Избранное',
      'recommends': products,
    });
  }

  @override
  Future<void> trackAddToFavorites(
    String itemId,
    pigeon.TrackingSourceWire? source,
    String? shopId,
  ) async => wishes.add(itemId);

  @override
  Future<void> trackRemoveFromFavorites(String itemId, String? shopId) async =>
      removals.add(itemId);

  @override
  Future<void> trackSyncFavorites(List<String> itemIds, String? shopId) async =>
      fullWishes++;

  @override
  Future<void> trackSetSource(
    pigeon.TrackingSourceWire source,
    String? shopId,
  ) async => sources++;

  @override
  Future<pigeon.SdkSnapshotWire> deleteUserCredentials(String? shopId) async =>
      pigeon.SdkSnapshotWire(
        shopId: shopId ?? '',
        state: 'initializing',
        agentEnabled: false,
        pushTokens: <pigeon.PushTokenWire>[],
      );
}

Map<String, Object> _answer(String id, {num price = 10}) => <String, Object>{
  'id': id,
  'name': 'Server $id',
  'price': price,
  'price_formatted': '$price ₽',
  'currency': '₽',
};

PersonalizationProduct _product(String id) =>
    PersonalizationProduct(id: id, name: 'Item $id', price: '100 ₽');

Widget _host(Widget screen) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: 800, child: screen),
  ),
);

final Finder _cards = find.byType(PersonalizationProductCard);
final Finder _loader = find.byType(PersonalizationLoader);
final Finder _empty = find.text(
  PersonalizationFavoritesScreen.defaultEmptyText,
);

List<String> _names(WidgetTester tester) => [
  for (final card in tester.widgetList<PersonalizationProductCard>(_cards))
    card.name,
];

void main() {
  late _FakeHostApi api;
  late PersonalizationSdk sdk;
  var shops = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    api = _FakeHostApi();
    // A shop of its own per test: popups v3 live per shop for the whole process.
    sdk = PersonalizationSdk(api: api, shopId: 'favorites-shop-${shops++}');
  });

  tearDown(PersonalizationFavorites.resetForTesting);

  /// The device is read and the block answered.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<PersonalizationFavorites> favoritesOf(
    WidgetTester tester,
    List<String> ids,
  ) async {
    final favorites = PersonalizationFavorites.of(sdk);
    await tester.runAsync(() async {
      await favorites.ready;
      for (final id in ids.reversed) {
        await favorites.add(_product(id));
      }
    });
    api.wishes.clear();
    return favorites;
  }

  testWidgets('draws the device\'s favorites at once, newest first, in two '
      'columns with every heart filled', (tester) async {
    await favoritesOf(tester, ['1', '2', '3']);
    await tester.pumpWidget(
      _host(
        PersonalizationFavoritesScreen(
          sdk: sdk,
          productActionText: 'Buy',
          onProductAction: (_) {},
        ),
      ),
    );
    expect(find.text('Favorites'), findsOneWidget);
    expect(_names(tester), ['Item 1', 'Item 2', 'Item 3']);
    expect(
      tester.getTopLeft(_cards.at(0)).dy,
      tester.getTopLeft(_cards.at(1)).dy,
    );
    expect(
      tester.getTopLeft(_cards.at(2)).dy,
      greaterThan(tester.getTopLeft(_cards.at(0)).dy),
    );
    // The odd last card keeps its column's width.
    expect(
      tester.getSize(_cards.at(2)).width,
      tester.getSize(_cards.at(0)).width,
    );
    expect(
      [
        for (final heart in tester.widgetList<PersonalizationHeartBadge>(
          find.byType(PersonalizationHeartBadge),
        ))
          heart.checked,
      ],
      [true, true, true],
    );
    expect(
      tester
          .widgetList<PersonalizationProductCard>(_cards)
          .map((card) => card.actionText),
      ['Buy', 'Buy', 'Buy'],
    );
    expect(_loader, findsNothing);
    expect(api.requests, isEmpty);
  });

  testWidgets('a press on a heart removes the product: remove_wish goes and '
      'the card leaves', (tester) async {
    final favorites = await favoritesOf(tester, ['1', '2']);
    await tester.pumpWidget(_host(PersonalizationFavoritesScreen(sdk: sdk)));
    await tester.tap(find.byType(PersonalizationHeartBadge).first);
    await tester.pump();
    expect(api.removals, ['1']);
    expect(api.wishes, isEmpty);
    expect(api.fullWishes, 0);
    expect(favorites.ids, {'2'});
    expect(_names(tester), ['Item 2']);

    await tester.tap(find.byType(PersonalizationHeartBadge).first);
    await tester.pump();
    expect(_cards, findsNothing);
    expect(_empty, findsOneWidget);
  });

  testWidgets('follows the store: a change made elsewhere shows at once', (
    tester,
  ) async {
    final favorites = await favoritesOf(tester, ['1']);
    await tester.pumpWidget(_host(PersonalizationFavoritesScreen(sdk: sdk)));
    await favorites.add(_product('2'));
    await tester.pump();
    expect(_names(tester), ['Item 2', 'Item 1']);
    await favorites.remove('1');
    await tester.pump();
    expect(_names(tester), ['Item 2']);
  });

  group('without a block code', () {
    testWidgets('the server is not asked; empty favorites show the empty '
        'state with the way back to shopping', (tester) async {
      var shopping = 0;
      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(
            sdk: sdk,
            blockCode: '  ',
            onContinueShopping: () => shopping++,
          ),
        ),
      );
      await settle(tester);
      expect(api.requests, isEmpty);
      expect(_loader, findsNothing);
      expect(_empty, findsOneWidget);
      expect(find.text('Favorites'), findsOneWidget);
      await tester.tap(find.text('Continue shopping'));
      expect(shopping, 1);
    });

    testWidgets('no button without its handler', (tester) async {
      await tester.pumpWidget(_host(PersonalizationFavoritesScreen(sdk: sdk)));
      await settle(tester);
      expect(_empty, findsOneWidget);
      expect(find.byType(PersonalizationButton), findsNothing);
    });

    testWidgets('the empty state carries the kit\'s outline heart', (
      tester,
    ) async {
      final drawn = <String>[];
      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(
            sdk: sdk,
            iconBuilder: (context, asset, size, color) {
              if (size == 80) drawn.add(asset);
              return const SizedBox();
            },
          ),
        ),
      );
      await settle(tester);
      expect(
        tester
            .widget<PersonalizationState>(find.byType(PersonalizationState))
            .icon,
        PersonalizationIcons.heart,
      );
      expect(drawn, contains(PersonalizationIcons.heart));
    });

    testWidgets('the default texts: Favorites, the empty text, Continue '
        'shopping', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(sdk: sdk, onContinueShopping: () {}),
        ),
      );
      await settle(tester);
      expect(find.text('Favorites'), findsOneWidget);
      expect(
        find.text('You have not added any products to favorites yet.'),
        findsOneWidget,
      );
      expect(find.text('Continue shopping'), findsOneWidget);
    });

    testWidgets('the card button shows only with its handler: none without '
        'onProductAction, Add to cart by default with it, none for a null '
        'text', (tester) async {
      await favoritesOf(tester, ['1']);
      String? button() =>
          tester.widget<PersonalizationProductCard>(_cards).actionText;

      await tester.pumpWidget(_host(PersonalizationFavoritesScreen(sdk: sdk)));
      expect(button(), isNull);
      expect(find.text('Add to cart'), findsNothing);

      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(sdk: sdk, onProductAction: (_) {}),
        ),
      );
      expect(button(), 'Add to cart');
      expect(find.text('Add to cart'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(
            sdk: sdk,
            onProductAction: (_) {},
            productActionText: null,
          ),
        ),
      );
      expect(button(), isNull);
      expect(find.text('Add to cart'), findsNothing);
    });

    testWidgets('the texts are the host\'s', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(
            sdk: sdk,
            titleText: 'Избранное',
            emptyText: 'Вы еще не добавляли товары в избранное.',
            continueShoppingText: 'К покупкам',
            onContinueShopping: () {},
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Избранное'), findsOneWidget);
      expect(
        find.text('Вы еще не добавляли товары в избранное.'),
        findsOneWidget,
      );
      expect(find.text('К покупкам'), findsOneWidget);
    });
  });

  group('with a block code', () {
    testWidgets('a loader, not the empty state, while the first answer is on '
        'its way and the device has nothing', (tester) async {
      api
        ..hold = Completer<void>()
        ..products = [_answer('s1'), _answer('s2')];
      await tester.pumpWidget(
        _host(PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block)),
      );
      await settle(tester);
      expect(api.requests, [_block]);
      expect(_loader, findsOneWidget);
      expect(_empty, findsNothing);

      api.hold!.complete();
      await settle(tester);
      expect(_loader, findsNothing);
      expect(_names(tester), ['Server s1', 'Server s2']);
      expect(
        PersonalizationFavorites.of(sdk).items.map((item) => item.origin),
        everyElement(PersonalizationFavoriteOrigin.server),
      );
      // The merge sends nothing.
      expect(api.wishes, isEmpty);
      expect(api.removals, isEmpty);
      expect(api.fullWishes, 0);
    });

    testWidgets('an empty answer ends in the empty state', (tester) async {
      await tester.pumpWidget(
        _host(PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block)),
      );
      await settle(tester);
      expect(_loader, findsNothing);
      expect(_empty, findsOneWidget);
    });

    testWidgets('the device\'s favorites show while the answer is on its way; '
        'the answer merges in without cutting them', (tester) async {
      await favoritesOf(tester, ['1', 'gone']);
      await tester.runAsync(
        () => PersonalizationFavorites.of(sdk).remove('gone'),
      );
      api
        ..hold = Completer<void>()
        ..products = [_answer('s1'), _answer('gone'), _answer('1', price: 77)];
      await tester.pumpWidget(
        _host(PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block)),
      );
      expect(_names(tester), ['Item 1']);
      expect(_loader, findsNothing);

      api.hold!.complete();
      await settle(tester);
      // Kept in place with the fresh price; the removed one stays out; the new one
      // goes last.
      expect(_names(tester), ['Server 1', 'Server s1']);
      expect(
        tester.widget<PersonalizationProductCard>(_cards.first).price,
        '77 ₽',
      );
      expect(api.requests, [_block]);
    });

    testWidgets('a failed answer leaves the list as it is, without an error '
        'screen', (tester) async {
      await favoritesOf(tester, ['1']);
      api.failure = StateError('offline');
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationFavoritesScreen(
            sdk: sdk,
            blockCode: _block,
            onError: errors.add,
          ),
        ),
      );
      await settle(tester);
      expect(_names(tester), ['Item 1']);
      expect(errors, hasLength(1));
      expect(find.text('Retry'), findsNothing);

      // With nothing on the device a failure is the empty state, not a loader.
      await tester.runAsync(() => PersonalizationFavorites.of(sdk).remove('1'));
      await tester.pump();
      expect(_empty, findsOneWidget);
      expect(_loader, findsNothing);
    });

    testWidgets('the block is asked again each time a page over the screen is '
        'closed, not after a dialog; with nothing on the device the empty '
        'state stays, no loader', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block),
        ),
      );
      await settle(tester);
      expect(api.requests, [_block]);
      expect(_empty, findsOneWidget);

      api.hold = Completer<void>();
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      expect(api.requests, [_block]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(api.requests, [_block, _block]);
      expect(_empty, findsOneWidget);
      expect(_loader, findsNothing);

      // The second answer merges in like the first.
      api.products = [_answer('s1')];
      api.hold!.complete();
      await settle(tester);
      expect(_names(tester), ['Server s1']);

      showDialog<void>(
        context: key.currentContext!,
        builder: (_) => const SizedBox(),
      );
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(api.requests, [_block, _block]);
    });

    testWidgets('one request per showing: rebuilds do not ask again, a new '
        'code does', (tester) async {
      Widget screen(String code) =>
          _host(PersonalizationFavoritesScreen(sdk: sdk, blockCode: code));
      await tester.pumpWidget(screen(_block));
      await settle(tester);
      await tester.pumpWidget(screen(_block));
      await settle(tester);
      expect(api.requests, [_block]);
      await tester.pumpWidget(screen('other'));
      await settle(tester);
      expect(api.requests, [_block, 'other']);
    });
  });

  testWidgets('deleteUserCredentials empties a live screen: the empty state '
      'shows', (tester) async {
    await favoritesOf(tester, ['1', '2']);
    await tester.pumpWidget(_host(PersonalizationFavoritesScreen(sdk: sdk)));
    expect(_names(tester), ['Item 1', 'Item 2']);

    await tester.runAsync(sdk.deleteUserCredentials);
    await tester.pump();
    expect(_cards, findsNothing);
    expect(_empty, findsOneWidget);
    expect(api.removals, isEmpty);
  });

  testWidgets('an answer of the block asked before deleteUserCredentials is '
      'the earlier customer\'s: it is not merged into the wiped favorites; '
      'the next showing asks again and merges', (tester) async {
    final key = GlobalKey<NavigatorState>();
    api
      ..products = [_answer('old-1')]
      ..hold = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block),
      ),
    );
    await tester.pump();
    expect(api.requests, [_block]);

    await tester.runAsync(sdk.deleteUserCredentials);
    api.hold!.complete();
    await settle(tester);
    final favorites = PersonalizationFavorites.of(sdk);
    expect(favorites.ids, isEmpty);
    expect(_cards, findsNothing);
    expect(_empty, findsOneWidget);
    final stored = await tester.runAsync(SharedPreferences.getInstance);
    expect(
      stored!.getKeys().where((key) => key.startsWith('personalization.ui.')),
      isEmpty,
    );

    api
      ..hold = null
      ..products = [_answer('new-1')];
    await openAndClose(tester, key.currentState!, pagesOver.values.first());
    await settle(tester);
    expect(api.requests, [_block, _block]);
    expect(favorites.ids, {'new-1'});
  });

  testWidgets('a tap on a card hands the product over and sets no source; '
      'the card button goes to its handler', (tester) async {
    await favoritesOf(tester, ['1']);
    final taps = <String>[];
    final actions = <String>[];
    await tester.pumpWidget(
      _host(
        PersonalizationFavoritesScreen(
          sdk: sdk,
          productActionText: 'Buy',
          onProductTap: (product) => taps.add(product.id),
          onProductAction: (product) => actions.add(product.id),
        ),
      ),
    );
    await tester.tap(find.text('Item 1'));
    await tester.tap(find.text('Buy'));
    await tester.pump();
    expect(taps, ['1']);
    expect(actions, ['1']);
    expect(api.sources, 0);
  });

  group('popups v3', () {
    testWidgets('the screen reports "favorites" when shown and again when a '
        'page over it is closed', (tester) async {
      final engine = PopupsV3.of(sdk).engine;
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationFavoritesScreen(sdk: sdk),
        ),
      );
      // After the first frame, so a popup it calls never comes mid-build.
      expect(engine.screen, 'favorites');

      engine.screenOpened('product');
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      expect(engine.screen, 'product');
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(engine.screen, 'favorites');

      // A dialog over it is not a page: closing it reports nothing.
      engine.screenOpened('elsewhere');
      showDialog<void>(
        context: key.currentContext!,
        builder: (_) => const SizedBox(),
      );
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(engine.screen, 'elsewhere');
    });

    testWidgets('a code of the host\'s', (tester) async {
      await tester.pumpWidget(
        _host(PersonalizationFavoritesScreen(sdk: sdk, screenName: 'wishlist')),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, 'wishlist');
    });

    testWidgets('null reports nothing', (tester) async {
      await tester.pumpWidget(
        _host(PersonalizationFavoritesScreen(sdk: sdk, screenName: null)),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, isNull);
    });
  });

  group('showings', () {
    Future<GlobalKey<NavigatorState>> pumpApp(WidgetTester tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block),
        ),
      );
      await settle(tester);
      expect(api.requests, [_block]);
      expect(PopupsV3.of(sdk).engine.screen, 'favorites');
      return key;
    }

    for (final MapEntry(key: kind, value: page) in pagesOver.entries) {
      testWidgets('closing a $kind page over it is a showing: the screen is '
          'reported and the block asked again', (tester) async {
        final engine = PopupsV3.of(sdk).engine;
        final key = await pumpApp(tester);
        engine.screenOpened('product');
        await openAndClose(
          tester,
          key.currentState!,
          page(),
          whileOpen: () {
            expect(api.requests, [_block]);
            expect(engine.screen, 'product');
          },
        );
        expect(engine.screen, 'favorites');
        expect(api.requests, [_block, _block]);
      });
    }

    for (final MapEntry(key: kind, value: open) in notPagesOver.entries) {
      testWidgets('closing $kind over it is not a showing', (tester) async {
        final engine = PopupsV3.of(sdk).engine;
        final key = await pumpApp(tester);
        engine.screenOpened('elsewhere');
        await showAndClose(tester, key.currentState!, open);
        expect(engine.screen, 'elsewhere');
        expect(api.requests, [_block]);
      });
    }

    testWidgets('a page of the root navigator over a nested one is a page '
        'too', (tester) async {
      final engine = PopupsV3.of(sdk).engine;
      final root = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) =>
                  PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block),
            ),
          ),
        ),
      );
      await settle(tester);
      engine.screenOpened('product');
      await openAndClose(tester, root.currentState!, pagesOver.values.first());
      expect(engine.screen, 'favorites');
      expect(api.requests, [_block, _block]);
    });

    testWidgets('a back swipe let go halfway is not a showing; one all the '
        'way is', (tester) async {
      final engine = PopupsV3.of(sdk).engine;
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        iosApp(
          key,
          PersonalizationFavoritesScreen(sdk: sdk, blockCode: _block),
        ),
      );
      await settle(tester);
      key.currentState!.push(iosPage());
      await tester.pumpAndSettle();
      engine.screenOpened('product');

      await swipeBack(tester, all: false);
      expect(key.currentState!.canPop(), isTrue);
      expect(engine.screen, 'product');
      expect(api.requests, [_block]);

      await swipeBack(tester, all: true);
      expect(key.currentState!.canPop(), isFalse);
      expect(engine.screen, 'favorites');
      expect(api.requests, [_block, _block]);
    });
  });
}
