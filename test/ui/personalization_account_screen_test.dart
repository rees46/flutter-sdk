import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'kit_host.dart';
import 'showings_support.dart';

/// The screen in a 400×600 box at the top of an app (the test window is 800×600).
Widget _host(Widget screen, {double height = 600}) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: height, child: screen),
  ),
);

/// Every handler of the menu, each writing its own name into [taps].
PersonalizationAccountScreen _full(
  List<String> taps, {
  PersonalizationSdk? sdk,
  String? screenName = PersonalizationAccountScreen.defaultScreenName,
  PersonalizationAccountProfile? profile,
  PersonalizationAccountLoyalty? loyalty,
  int? ordersBadge,
  int? favoritesBadge,
  int? messagesBadge,
  int? reviewsBadge,
  int? subscriptionsBadge,
}) => PersonalizationAccountScreen(
  sdk: sdk,
  screenName: screenName,
  profile: profile,
  loyalty: loyalty,
  onOrders: () => taps.add('orders'),
  onFavorites: () => taps.add('favorites'),
  onMessages: () => taps.add('messages'),
  onReviews: () => taps.add('reviews'),
  onSubscriptions: () => taps.add('subscriptions'),
  onLogout: () => taps.add('logout'),
  ordersBadge: ordersBadge,
  favoritesBadge: favoritesBadge,
  messagesBadge: messagesBadge,
  reviewsBadge: reviewsBadge,
  subscriptionsBadge: subscriptionsBadge,
  iconBuilder: kitIcon,
);

final Finder _items = find.byType(PersonalizationMenuItem);

List<PersonalizationMenuItem> _menu(WidgetTester tester) =>
    tester.widgetList<PersonalizationMenuItem>(_items).toList();

List<String> _labels(WidgetTester tester) => [
  for (final item in _menu(tester)) item.label,
];

PersonalizationMenuItem _item(WidgetTester tester, String label) =>
    _menu(tester).singleWhere((item) => item.label == label);

const PersonalizationAccountProfile _profile = PersonalizationAccountProfile(
  name: 'User Name',
  details: '+7 (123) 123-45-67',
);

/// A transparent 1×1 PNG.
const String _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

const PersonalizationAccountLoyalty _loyalty = PersonalizationAccountLoyalty(
  balance: '50 550',
  level: 'Basic',
  code: '2000012345678',
  stamps: 2,
  stampsTotal: 5,
);

void main() {
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side: popups v3 live per
  /// shop for the whole process. Nothing goes to a server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'account-shop-${shops++}');

  group('menu', () {
    testWidgets('every item with its handler, in the order of the layout, '
        'with the kit\'s icons and English texts', (tester) async {
      await tester.pumpWidget(_host(_full(<String>[], screenName: null)));
      expect(_labels(tester), [
        'Orders',
        'Favorites',
        'Messages',
        'Reviews',
        'Subscriptions',
        'Log out',
      ]);
      expect(
        [for (final item in _menu(tester)) item.icon],
        [
          PersonalizationIcons.bags,
          PersonalizationIcons.heart,
          PersonalizationIcons.messageCenter,
          PersonalizationIcons.star,
          PersonalizationIcons.envelope,
          PersonalizationIcons.logOut,
        ],
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('an item without its handler is not shown', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationAccountScreen(
            screenName: null,
            onFavorites: () {},
            onSubscriptions: () {},
            iconBuilder: kitIcon,
          ),
        ),
      );
      expect(_labels(tester), ['Favorites', 'Subscriptions']);
      expect(find.text('Orders'), findsNothing);
      expect(find.text('Log out'), findsNothing);
    });

    testWidgets('a tap calls the item\'s own handler only', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(_host(_full(taps, screenName: null)));
      for (final label in [
        'Orders',
        'Favorites',
        'Messages',
        'Reviews',
        'Subscriptions',
        'Log out',
      ]) {
        await tester.tap(find.text(label));
      }
      expect(taps, [
        'orders',
        'favorites',
        'messages',
        'reviews',
        'subscriptions',
        'logout',
      ]);
    });

    testWidgets('Log out has no arrow: it is an action, not a page', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_full(<String>[], screenName: null)));
      for (final item in _menu(tester)) {
        expect(item.showChevron, item.label != 'Log out', reason: item.label);
      }
      expect(kitIconFinder(PersonalizationIcons.angleRight), findsNWidgets(5));
    });

    testWidgets('a badge above zero is shown; null, 0 and below are not', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _full(
            <String>[],
            screenName: null,
            ordersBadge: 2,
            favoritesBadge: 0,
            messagesBadge: null,
            reviewsBadge: 33,
            subscriptionsBadge: -1,
          ),
        ),
      );
      expect(_item(tester, 'Orders').badge, '2');
      expect(_item(tester, 'Favorites').badge, isNull);
      expect(_item(tester, 'Messages').badge, isNull);
      expect(_item(tester, 'Reviews').badge, '33');
      expect(_item(tester, 'Subscriptions').badge, isNull);
      expect(_item(tester, 'Log out').badge, isNull);
      expect(find.byType(PersonalizationBadge), findsNWidgets(2));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('33'), findsOneWidget);
    });

    testWidgets('the host\'s texts', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationAccountScreen(
            screenName: null,
            onOrders: () {},
            onFavorites: () {},
            onMessages: () {},
            onReviews: () {},
            onSubscriptions: () {},
            onLogout: () {},
            ordersText: 'Заказы',
            favoritesText: 'Избранное',
            messagesText: 'Сообщения',
            reviewsText: 'Отзывы',
            subscriptionsText: 'Подписки',
            logoutText: 'Выход',
          ),
        ),
      );
      expect(_labels(tester), [
        'Заказы',
        'Избранное',
        'Сообщения',
        'Отзывы',
        'Подписки',
        'Выход',
      ]);
    });
  });

  group('profile', () {
    testWidgets('null — no card', (tester) async {
      await tester.pumpWidget(_host(_full(<String>[], screenName: null)));
      expect(find.byType(PersonalizationProfileCard), findsNothing);
      expect(find.byType(PersonalizationAvatar), findsNothing);
    });

    testWidgets('the name, the details under it and the initials of the '
        'avatar; no pencil without onEdit', (tester) async {
      await tester.pumpWidget(
        _host(_full(<String>[], screenName: null, profile: _profile)),
      );
      final card = tester.widget<PersonalizationProfileCard>(
        find.byType(PersonalizationProfileCard),
      );
      expect(card.name, 'User Name');
      expect(card.details, '+7 (123) 123-45-67');
      expect(card.initials, 'UN');
      expect(card.onEdit, isNull);
      expect(find.text('User Name'), findsOneWidget);
      expect(find.text('+7 (123) 123-45-67'), findsOneWidget);
      expect(find.text('UN'), findsOneWidget);
      expect(kitIconFinder(PersonalizationIcons.penPaper), findsNothing);
      expect(find.bySemanticsLabel('Edit'), findsNothing);
    });

    testWidgets('onEdit draws the pencil, which calls it', (tester) async {
      var edits = 0;
      await tester.pumpWidget(
        _host(
          _full(
            <String>[],
            screenName: null,
            profile: PersonalizationAccountProfile(
              name: 'User Name',
              onEdit: () => edits++,
            ),
          ),
        ),
      );
      expect(kitIconFinder(PersonalizationIcons.penPaper), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Edit'));
      expect(edits, 1);
    });

    testWidgets('an empty name — no card; empty details — none under the '
        'name', (tester) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationAccountScreen(
            screenName: null,
            profile: PersonalizationAccountProfile(name: '  '),
          ),
        ),
      );
      expect(find.byType(PersonalizationProfileCard), findsNothing);

      await tester.pumpWidget(
        _host(
          const PersonalizationAccountScreen(
            screenName: null,
            profile: PersonalizationAccountProfile(name: 'Oleg', details: ''),
          ),
        ),
      );
      final card = tester.widget<PersonalizationProfileCard>(
        find.byType(PersonalizationProfileCard),
      );
      expect(card.details, isNull);
      expect(card.initials, 'O');
    });

    test('initials: the first letters of the first two words, capital', () {
      expect(PersonalizationAccountScreen.initialsOf('User Name'), 'UN');
      expect(PersonalizationAccountScreen.initialsOf('oleg'), 'O');
      expect(
        PersonalizationAccountScreen.initialsOf('  anna   maria  smith '),
        'AM',
      );
      expect(PersonalizationAccountScreen.initialsOf('Олег Иванов'), 'ОИ');
      expect(PersonalizationAccountScreen.initialsOf(''), '');
      expect(PersonalizationAccountScreen.initialsOf('   '), '');
      // A letter outside the basic plane stays whole.
      expect(PersonalizationAccountScreen.initialsOf('𝒜lice Bob'), '𝒜B');
      // A phone as the name (signed in by phone): no letters, no initials.
      expect(PersonalizationAccountScreen.initialsOf('+7 (999) 123-45-67'), '');
      expect(PersonalizationAccountScreen.initialsOf('+7 Anna (Lee)'), 'AL');
    });
  });

  group('loyalty card', () {
    testWidgets('null — no card', (tester) async {
      await tester.pumpWidget(
        _host(_full(<String>[], screenName: null, profile: _profile)),
      );
      expect(find.byType(PersonalizationLoyaltyCard), findsNothing);
    });

    testWidgets('the balance under "bonuses", the level under "LEVEL", the '
        'stamps and the barcode', (tester) async {
      await tester.pumpWidget(
        _host(_full(<String>[], screenName: null, loyalty: _loyalty)),
      );
      final card = tester.widget<PersonalizationLoyaltyCard>(
        find.byType(PersonalizationLoyaltyCard),
      );
      expect(card.balanceLabel, 'bonuses');
      expect(card.balanceValue, '50 550');
      expect(card.fields.single.label, 'LEVEL');
      expect(card.fields.single.value, 'Basic');
      expect(card.code, '2000012345678');
      expect(card.stamps, 2);
      expect(card.stampsTotal, 5);
      expect(card.iconBuilder, isNotNull);
      // The card prints its labels in capitals.
      expect(find.text('BONUSES'), findsOneWidget);
      expect(find.text('50 550'), findsOneWidget);
      expect(find.text('LEVEL'), findsOneWidget);
      expect(find.text('Basic'), findsOneWidget);
      expect(find.byType(PersonalizationBarcode), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the host\'s labels, pictures and colours; no level and no '
        'code — no field and no barcode', (tester) async {
      final stripe = MemoryImage(base64Decode(_pixel));
      const logo = SizedBox(width: 40);
      await tester.pumpWidget(
        _host(
          PersonalizationAccountScreen(
            screenName: null,
            loyalty: PersonalizationAccountLoyalty(
              balance: '120',
              balanceLabel: 'Бонусы',
              levelLabel: 'Уровень',
              logo: logo,
              stripe: stripe,
              cardColor: Color(0xFF0000FF),
              contentColor: Color(0xFFFFFFFF),
            ),
          ),
        ),
      );
      final card = tester.widget<PersonalizationLoyaltyCard>(
        find.byType(PersonalizationLoyaltyCard),
      );
      expect(card.balanceLabel, 'Бонусы');
      expect(card.balanceValue, '120');
      expect(card.fields, isEmpty);
      expect(card.code, isNull);
      expect(card.logo, same(logo));
      expect(card.stripe, same(stripe));
      expect(card.cardColor, const Color(0xFF0000FF));
      expect(card.contentColor, const Color(0xFFFFFFFF));
      expect(find.byType(PersonalizationBarcode), findsNothing);
    });

    testWidgets('an empty balance — no balance and no label', (tester) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationAccountScreen(
            screenName: null,
            loyalty: PersonalizationAccountLoyalty(balance: '', level: 'Gold'),
          ),
        ),
      );
      final card = tester.widget<PersonalizationLoyaltyCard>(
        find.byType(PersonalizationLoyaltyCard),
      );
      expect(card.balanceLabel, isNull);
      expect(card.balanceValue, isNull);
      expect(card.fields.single.value, 'Gold');
    });

    testWidgets('loyaltyCardBuilder gets the card the screen built and draws '
        'what it returns', (tester) async {
      PersonalizationLoyaltyCard? given;
      await tester.pumpWidget(
        _host(
          PersonalizationAccountScreen(
            screenName: null,
            loyalty: _loyalty,
            loyaltyCardBuilder: (context, card) {
              given = card;
              return PersonalizationLoyaltyCard(
                balanceLabel: card.balanceLabel,
                balanceValue: card.balanceValue,
                fields: card.fields,
                cardColor: const Color(0xFF123456),
              );
            },
          ),
        ),
      );
      expect(given!.balanceValue, '50 550');
      final drawn = tester.widget<PersonalizationLoyaltyCard>(
        find.byType(PersonalizationLoyaltyCard),
      );
      expect(drawn.cardColor, const Color(0xFF123456));
      expect(drawn.code, isNull);
    });
  });

  group('layout', () {
    testWidgets('top to bottom: the profile, the card, the menu', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _full(
            <String>[],
            screenName: null,
            profile: _profile,
            loyalty: _loyalty,
          ),
        ),
      );
      final profile = tester.getRect(find.byType(PersonalizationProfileCard));
      final card = tester.getRect(find.byType(PersonalizationLoyaltyCard));
      final orders = tester.getRect(find.byWidget(_item(tester, 'Orders')));
      expect(profile.top, PersonalizationSpacing.paddingY);
      expect(profile.left, PersonalizationSpacing.paddingX);
      expect(profile.right, 400 - PersonalizationSpacing.paddingX);
      expect(card.top, profile.bottom + PersonalizationAccountScreen.gap);
      expect(orders.top, card.bottom + PersonalizationAccountScreen.gap);
      expect(tester.takeException(), isNull);
    });

    testWidgets('everything scrolls; the end of the menu stays above the '
        'system\'s bottom bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 600),
              padding: EdgeInsets.only(bottom: 34),
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 600,
                child: _full(
                  <String>[],
                  screenName: null,
                  profile: _profile,
                  loyalty: _loyalty,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      // Log out is below the fold at first.
      expect(tester.getRect(find.text('Log out')).top, greaterThan(600));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      final logout = tester.getRect(find.byWidget(_item(tester, 'Log out')));
      expect(
        logout.bottom,
        moreOrLessEquals(600 - 34 - PersonalizationSpacing.paddingY),
      );
    });

    testWidgets('without a bounded height (in a list) it takes its content\'s '
        'height and does not scroll itself', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ListView(
            children: [
              _full(
                <String>[],
                screenName: null,
                profile: _profile,
                loyalty: _loyalty,
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(PersonalizationAccountScreen),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      expect(_labels(tester), hasLength(6));
    });

    testWidgets('nothing at all — an empty screen, no failure', (tester) async {
      await tester.pumpWidget(
        _host(const PersonalizationAccountScreen(screenName: null)),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(PersonalizationProfileCard), findsNothing);
      expect(find.byType(PersonalizationLoyaltyCard), findsNothing);
      expect(_items, findsNothing);
      // The background still fills the screen.
      expect(
        tester.getSize(find.byType(PersonalizationAccountScreen)),
        const Size(400, 600),
      );
    });

    testWidgets('dark theme: no failure', (tester) async {
      await tester.pumpWidget(
        kitHost(
          SizedBox(
            width: 400,
            height: 800,
            child: _full(
              <String>[],
              screenName: null,
              profile: _profile,
              loyalty: _loyalty,
            ),
          ),
          brightness: Brightness.dark,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_labels(tester), hasLength(6));
    });
  });

  group('popups v3', () {
    testWidgets('the screen reports "account" when shown and again when a '
        'page over it is closed', (tester) async {
      final sdk = newSdk();
      final engine = PopupsV3.of(sdk).engine;
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: _full(<String>[], sdk: sdk),
        ),
      );
      // After the first frame, so a popup it calls never comes mid-build.
      expect(engine.screen, 'account');

      engine.screenOpened('favorites');
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      expect(engine.screen, 'favorites');
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(engine.screen, 'account');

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

    Future<GlobalKey<NavigatorState>> pumpApp(
      WidgetTester tester,
      PersonalizationSdk sdk,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: _full(<String>[], sdk: sdk),
        ),
      );
      expect(PopupsV3.of(sdk).engine.screen, 'account');
      return key;
    }

    for (final MapEntry(key: kind, value: page) in pagesOver.entries) {
      testWidgets('closing a $kind page over it is a showing', (tester) async {
        final sdk = newSdk();
        final engine = PopupsV3.of(sdk).engine;
        final key = await pumpApp(tester, sdk);
        engine.screenOpened('orders');
        await openAndClose(
          tester,
          key.currentState!,
          page(),
          whileOpen: () => expect(engine.screen, 'orders'),
        );
        expect(engine.screen, 'account');
      });
    }

    for (final MapEntry(key: kind, value: open) in notPagesOver.entries) {
      testWidgets('closing $kind over it is not a showing', (tester) async {
        final sdk = newSdk();
        final engine = PopupsV3.of(sdk).engine;
        final key = await pumpApp(tester, sdk);
        engine.screenOpened('elsewhere');
        await showAndClose(tester, key.currentState!, open);
        expect(engine.screen, 'elsewhere');
      });
    }

    testWidgets('a code of the host\'s', (tester) async {
      final sdk = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationAccountScreen(sdk: sdk, screenName: 'cabinet')),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, 'cabinet');
    });

    testWidgets('null reports nothing', (tester) async {
      final sdk = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationAccountScreen(sdk: sdk, screenName: null)),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, isNull);
    });

    testWidgets('no SDK: the screen works, reports nothing and says so once', (
      tester,
    ) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        final taps = <String>[];
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: key,
            home: PersonalizationAccountScreen(
              shopId: 'no-such-shop',
              profile: _profile,
              onFavorites: () => taps.add('favorites'),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Favorites'));
        expect(taps, ['favorites']);
        // Shown again after a page over it: no second line.
        key.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        );
        await tester.pumpAndSettle();
        key.currentState!.pop();
        await tester.pumpAndSettle();
        expect(
          logs.where(
            (line) => line!.startsWith('PersonalizationAccountScreen'),
          ),
          hasLength(1),
        );
      } finally {
        debugPrint = print;
      }
    });

    testWidgets('no SDK and no code: it is not even looked for', (
      tester,
    ) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        await tester.pumpWidget(
          _host(
            PersonalizationAccountScreen(
              shopId: 'no-such-shop',
              screenName: null,
              onLogout: () {},
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(logs, isEmpty);
      } finally {
        debugPrint = print;
      }
    });
  });
}
