import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'kit_host.dart';
import 'showings_support.dart';

PersonalizationOrder _order(
  String id,
  String status, {
  bool finished = false,
  int items = 1,
  String? actionText,
  String? delivery = 'Courier',
}) => PersonalizationOrder(
  id: id,
  statusText: status,
  delivery: delivery,
  finished: finished,
  status: finished
      ? PersonalizationOrderStatus.success
      : PersonalizationOrderStatus.info,
  items: [
    for (var i = 0; i < items; i++)
      PersonalizationOrderItem(id: '$id-$i', price: '${i + 1}00', quantity: 2),
  ],
  actionText: actionText,
);

/// Two current orders and three finished ones, as in the mock-up.
final List<PersonalizationOrder> _mockUp = [
  _order('1', 'Being assembled', items: 4, actionText: 'Rate products'),
  _order('2', 'Expected on October 7', delivery: 'Pickup point'),
  _order('3', 'Received on September 30', finished: true, items: 2),
  _order('4', 'Received on September 15', finished: true, items: 4),
  _order('5', 'Cancelled on September 3', finished: true, items: 4),
];

/// A loader of the host: every call is answered by the next completer the test
/// completes.
class _Loader {
  final List<Completer<List<PersonalizationOrder>>> calls = [];

  Future<List<PersonalizationOrder>> call() {
    final completer = Completer<List<PersonalizationOrder>>();
    calls.add(completer);
    return completer.future;
  }

  Completer<List<PersonalizationOrder>> get last => calls.last;
}

/// The screen in a 400×600 box at the top of an app (the test window is 800×600).
Widget _host(
  Widget screen, {
  GlobalKey<NavigatorState>? navigator,
  EdgeInsets padding = EdgeInsets.zero,
}) => MaterialApp(
  navigatorKey: navigator,
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), padding: padding),
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 400, height: 600, child: screen),
    ),
  ),
);

/// The titles of the cards, those built past the bottom edge too.
List<String> _titles(WidgetTester tester) => [
  for (final card in tester.widgetList<PersonalizationOrderCard>(
    find.byType(PersonalizationOrderCard, skipOffstage: false),
  ))
    card.title,
];

PersonalizationButtonGroup _tabs(WidgetTester tester) =>
    tester.widget<PersonalizationButtonGroup>(
      find.byType(PersonalizationButtonGroup),
    );

/// A host whose loader marks the host loading with setState before its first await,
/// and the orders screen under its line; [withLoader] false — no loader yet.
class _LoadingHost extends StatefulWidget {
  const _LoadingHost({super.key, required this.withLoader, this.onError});

  final bool withLoader;
  final ValueChanged<Object>? onError;

  @override
  State<_LoadingHost> createState() => _LoadingHostState();
}

class _LoadingHostState extends State<_LoadingHost> {
  bool loading = false;

  Future<List<PersonalizationOrder>> _orders() async {
    setState(() => loading = true);
    await Future<void>.delayed(Duration.zero);
    if (mounted) setState(() => loading = false);
    return _mockUp;
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(loading ? 'host: loading' : 'host: idle'),
      Expanded(
        child: PersonalizationOrdersScreen(
          screenName: null,
          loader: widget.withLoader ? _orders : null,
          onError: widget.onError,
        ),
      ),
    ],
  );
}

void main() {
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side: popups v3 live per
  /// shop for the whole process. Nothing goes to a server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'orders-shop-${shops++}');

  Future<void> pumpOrders(
    WidgetTester tester,
    List<PersonalizationOrder> orders, {
    ValueChanged<PersonalizationOrder>? onOrderClick,
    void Function(PersonalizationOrder, PersonalizationOrderItem)?
    onProductClick,
    ValueChanged<PersonalizationOrder>? onOrderAction,
    VoidCallback? onStartShopping,
    String Function(int) quantityText =
        PersonalizationOrdersScreen.defaultQuantityText,
  }) async {
    await tester.pumpWidget(
      _host(
        PersonalizationOrdersScreen(
          // A new screen each time: the screen asks its loader on showings only.
          key: UniqueKey(),
          screenName: null,
          loader: () async => orders,
          onOrderClick: onOrderClick,
          onProductClick: onProductClick,
          onOrderAction: onOrderAction,
          onStartShopping: onStartShopping,
          quantityText: quantityText,
          iconBuilder: kitIcon,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('tabs', () {
    testWidgets('Current and Finished: Secondary MD, text, the whole width; '
        'the orders go by finished, in the host\'s order', (tester) async {
      await pumpOrders(tester, _mockUp);
      expect(tester.takeException(), isNull);
      final tabs = _tabs(tester);
      expect(
        [for (final item in tabs.items) item.label],
        ['Current', 'Finished'],
      );
      expect(tabs.view, PersonalizationButtonGroupView.secondary);
      expect(tabs.size, PersonalizationButtonGroupSize.md);
      expect(tabs.expanded, isTrue);
      expect(tabs.selectedIndex, 0);
      // The page title, then the tabs 16 under it and 16 from the sides.
      expect(find.text('Orders'), findsOneWidget);
      final group = tester.getRect(find.byType(PersonalizationButtonGroup));
      expect(group.left, 16);
      expect(group.width, 400 - 32);
      expect(group.top, PersonalizationPageTitle.height + 16);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
      final cards = find.byType(PersonalizationOrderCard);
      expect(tester.getTopLeft(cards.first).dy - group.bottom, 16);

      await tester.tap(find.text('Finished'));
      await tester.pumpAndSettle();
      expect(_tabs(tester).selectedIndex, 1);
      expect(_titles(tester), [
        'Received on September 30',
        'Received on September 15',
        'Cancelled on September 3',
      ]);

      await tester.tap(find.text('Current'));
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('a card carries the order: status, delivery, colour, '
        'products with "2 pcs"', (tester) async {
      await pumpOrders(tester, _mockUp);
      final card = tester.widget<PersonalizationOrderCard>(
        find.byType(PersonalizationOrderCard).at(1),
      );
      expect(card.title, 'Expected on October 7');
      expect(card.delivery, 'Pickup point');
      expect(card.status, PersonalizationOrderStatus.info);
      expect(card.products, hasLength(1));
      expect(card.products.single.price, '100');
      expect(card.products.single.quantityText, '2 pcs');
      expect(find.text('2 pcs'), findsWidgets);
    });

    const quantities = PersonalizationOrder(
      id: '1',
      statusText: 'Placed',
      items: [
        PersonalizationOrderItem(id: 'a', price: '1', quantity: 1),
        PersonalizationOrderItem(id: 'b', price: '2', quantity: 3),
        PersonalizationOrderItem(id: 'c', price: '3', quantity: 0),
        PersonalizationOrderItem(id: 'd', price: '4', quantity: -1),
      ],
    );
    List<String?> badges(WidgetTester tester) => [
      for (final product
          in tester
              .widget<PersonalizationOrderCard>(
                find.byType(PersonalizationOrderCard),
              )
              .products)
        product.quantityText,
    ];

    testWidgets('the badge by default: "1 pc", "3 pcs"; no quantity, no '
        'badge', (tester) async {
      await pumpOrders(tester, [quantities]);
      expect(badges(tester), ['1 pc', '3 pcs', null, null]);
      expect(PersonalizationOrdersScreen.defaultQuantityText(1), '1 pc');
      expect(PersonalizationOrdersScreen.defaultQuantityText(2), '2 pcs');
    });

    testWidgets('the badge takes the host\'s text, asked for a quantity above '
        '0 only; an empty text is no badge', (tester) async {
      final asked = <int>[];
      await pumpOrders(
        tester,
        [quantities],
        quantityText: (quantity) {
          asked.add(quantity);
          return quantity == 1 ? '' : '$quantity шт.';
        },
      );
      expect(badges(tester), [null, '3 шт.', null, null]);
      expect(asked.toSet(), {1, 3});
    });

    for (final (name, orders, selected) in [
      ('both kinds: Current', _mockUp, 0),
      ('current only: Current', _mockUp.take(2).toList(), 0),
      ('finished only: Finished', _mockUp.skip(2).toList(), 1),
    ]) {
      testWidgets('the tab at first — $name', (tester) async {
        await pumpOrders(tester, orders);
        expect(_tabs(tester).selectedIndex, selected);
      });
    }

    testWidgets('an empty tab: a short text in the middle of the place under '
        'the tabs, LG Default Text/Hint, no icon or button; the tabs stay', (
      tester,
    ) async {
      await pumpOrders(tester, _mockUp.take(2).toList());
      await tester.tap(find.text('Finished'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(PersonalizationOrderCard), findsNothing);
      expect(find.byType(PersonalizationButtonGroup), findsOneWidget);
      expect(find.byType(PersonalizationEmptyState), findsNothing);
      expect(find.byType(PersonalizationState), findsNothing);
      expect(find.byType(PersonalizationButton), findsNothing);
      expect(find.text('No finished orders'), findsOneWidget);
      final style = kitTextStyle(tester, 'No finished orders');
      expect(style.fontSize, 18);
      expect(kitLineHeight(style), moreOrLessEquals(28));
      expect(style.fontWeight, FontWeight.w400);
      expect(style.color, PersonalizationColors.light.textHint);
      // In the middle of the place between the tabs (+16) and the bottom (−16).
      final tabs = tester.getRect(find.byType(PersonalizationButtonGroup));
      final text = tester.getCenter(find.text('No finished orders'));
      expect(text.dx, moreOrLessEquals(200, epsilon: 0.5));
      expect(
        text.dy,
        moreOrLessEquals((tabs.bottom + 16 + 600 - 16) / 2, epsilon: 0.5),
      );

      await pumpOrders(tester, _mockUp.skip(2).toList());
      await tester.tap(find.text('Current'));
      await tester.pumpAndSettle();
      expect(find.text('No current orders'), findsOneWidget);
    });
  });

  group('no orders', () {
    testWidgets('no tabs: the kit\'s state with the bags, the text and "Place '
        'an order" with its handler', (tester) async {
      var starts = 0;
      await pumpOrders(tester, const [], onStartShopping: () => starts++);
      expect(find.byType(PersonalizationButtonGroup), findsNothing);
      final state = tester.widget<PersonalizationState>(
        find.byType(PersonalizationState),
      );
      expect(state.icon, PersonalizationIcons.bags);
      expect(state.message, "You haven't ordered anything yet.");
      expect(state.actionText, 'Place an order');
      expect(kitIconOf(tester, PersonalizationIcons.bags).size, 80);
      await tester.tap(find.text('Place an order'));
      expect(starts, 1);
    });

    testWidgets('without onStartShopping there is no button', (tester) async {
      await pumpOrders(tester, const []);
      expect(find.byType(PersonalizationState), findsOneWidget);
      expect(find.text('Place an order'), findsNothing);
      expect(find.byType(PersonalizationButton), findsNothing);
    });

    testWidgets('without a loader nothing is loaded: the kit\'s loader, not '
        '"no orders", on every showing', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: const PersonalizationOrdersScreen(screenName: null),
        ),
      );
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.byType(PersonalizationState), findsNothing);
      expect(find.text("You haven't ordered anything yet."), findsNothing);

      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      key.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.byType(PersonalizationState), findsNothing);
    });

    testWidgets('a loader taken away keeps what it loaded: no "no orders" on '
        'the next showing', (tester) async {
      final key = GlobalKey<NavigatorState>();
      Widget app(Future<List<PersonalizationOrder>> Function()? loader) =>
          MaterialApp(
            navigatorKey: key,
            home: PersonalizationOrdersScreen(screenName: null, loader: loader),
          );
      await tester.pumpWidget(app(() async => _mockUp));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(null));
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(find.byType(PersonalizationState), findsNothing);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });
  });

  group('loading', () {
    testWidgets('the loader in the middle, then an error with Retry and '
        'onError, then the orders', (tester) async {
      final loader = _Loader();
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            loader: loader.call,
            onError: errors.add,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      expect(loader.calls, hasLength(1));
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.byType(PersonalizationButtonGroup), findsNothing);
      final loaderCenter = tester.getCenter(find.byType(PersonalizationLoader));
      expect(loaderCenter.dx, moreOrLessEquals(200, epsilon: 0.5));
      // In the middle of what is under the title.
      expect(
        loaderCenter.dy,
        moreOrLessEquals(
          PersonalizationPageTitle.height +
              (600 - PersonalizationPageTitle.height) / 2,
          epsilon: 0.5,
        ),
      );

      loader.last.completeError(StateError('offline'));
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsNothing);
      expect(find.text('Could not load the orders.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(errors, [isA<StateError>()]);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(loader.calls, hasLength(2));
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.text('Retry'), findsNothing);

      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
      expect(errors, hasLength(1));
    });

    testWidgets('a loader that throws at once is a failed load', (
      tester,
    ) async {
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            loader: () => throw StateError('no backend'),
            onError: errors.add,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Could not load the orders.'), findsOneWidget);
      expect(errors, [isA<StateError>()]);
    });

    testWidgets('a loader given to a screen already shown with nothing loaded '
        'starts a load at once', (tester) async {
      await tester.pumpWidget(
        _host(const PersonalizationOrdersScreen(screenName: null)),
      );
      await tester.pump();
      expect(find.byType(PersonalizationLoader), findsOneWidget);

      final loader = _Loader();
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(screenName: null, loader: loader.call),
        ),
      );
      expect(loader.calls, hasLength(1));
      // Nothing was loaded: the loader, not "no orders", while it loads.
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.byType(PersonalizationState), findsNothing);

      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('the first load of a loader given later is a first load: its '
        'failure is the error with Retry, not "no orders"', (tester) async {
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(screenName: null, onError: errors.add),
        ),
      );
      await tester.pump();

      final loader = _Loader();
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            loader: loader.call,
            onError: errors.add,
            iconBuilder: kitIcon,
          ),
        ),
      );
      loader.last.completeError(StateError('offline'));
      await tester.pump();
      expect(errors, [isA<StateError>()]);
      expect(find.text('Could not load the orders.'), findsOneWidget);
      expect(find.byType(PersonalizationState), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(loader.calls, hasLength(2));
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('a new loader of a screen that has loaded, or has a loader '
        'already, waits for the next showing', (tester) async {
      final first = _Loader();
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(screenName: null, loader: first.call),
        ),
      );
      first.last.complete(_mockUp);
      await tester.pumpAndSettle();
      final second = _Loader();
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(screenName: null, loader: second.call),
        ),
      );
      await tester.pump();
      expect(second.calls, isEmpty);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);

      // A failed first load: a host that builds a new closure each time (say,
      // in its onError) does not load it again and again.
      var builds = 0;
      Widget failing() => _host(
        PersonalizationOrdersScreen(
          key: const ValueKey('failing'),
          screenName: null,
          loader: () async {
            builds++;
            throw StateError('offline');
          },
        ),
      );
      await tester.pumpWidget(failing());
      await tester.pumpAndSettle();
      await tester.pumpWidget(failing());
      await tester.pumpAndSettle();
      expect(builds, 1);
      expect(find.text('Could not load the orders.'), findsOneWidget);
    });

    testWidgets('the loader is not called while the screen builds: it may '
        'notify a listener of the host before its first await', (tester) async {
      final store = ValueNotifier<int>(0);
      addTearDown(store.dispose);
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              ValueListenableBuilder<int>(
                valueListenable: store,
                builder: (_, loads, _) => Text('loads $loads'),
              ),
              Expanded(
                child: PersonalizationOrdersScreen(
                  screenName: null,
                  // The host's store.refresh(): it marks the store loading first.
                  loader: () async {
                    store.value++;
                    return _mockUp;
                  },
                  onError: errors.add,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(errors, isEmpty);
      expect(find.text('loads 1'), findsOneWidget);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('the loader is not called while the screen builds: it may call '
        'setState of the host before its first await, given at once or '
        'later', (tester) async {
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(_LoadingHost(withLoader: true, onError: errors.add)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(errors, isEmpty);
      expect(find.text('host: idle'), findsOneWidget);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);

      // A loader given to the screen already shown with nothing loaded.
      const later = ValueKey('later');
      await tester.pumpWidget(
        _host(_LoadingHost(key: later, withLoader: false, onError: errors.add)),
      );
      await tester.pump();
      await tester.pumpWidget(
        _host(_LoadingHost(key: later, withLoader: true, onError: errors.add)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(errors, isEmpty);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('the host\'s texts of the error', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            loader: () async => throw StateError('offline'),
            errorText: 'Заказы не загрузились',
            retryText: 'Ещё раз',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Заказы не загрузились'), findsOneWidget);
      expect(find.text('Ещё раз'), findsOneWidget);
    });
  });

  group('showings', () {
    Future<(_Loader, GlobalKey<NavigatorState>, List<Object>)> pumpLive(
      WidgetTester tester, {
      PersonalizationSdk? sdk,
    }) async {
      final loader = _Loader();
      final key = GlobalKey<NavigatorState>();
      final errors = <Object>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationOrdersScreen(
            sdk: sdk,
            screenName: sdk == null ? null : 'orders',
            loader: loader.call,
            onError: errors.add,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(loader.calls, hasLength(1));
      return (loader, key, errors);
    }

    for (final MapEntry(key: kind, value: page) in pagesOver.entries) {
      testWidgets('closing a $kind page over it loads again; the list stays '
          'meanwhile and then takes the new one', (tester) async {
        final (loader, key, _) = await pumpLive(tester);
        await openAndClose(tester, key.currentState!, page());
        expect(loader.calls, hasLength(2));
        // Still the list, no loader.
        expect(find.byType(PersonalizationLoader), findsNothing);
        expect(_titles(tester), ['Being assembled', 'Expected on October 7']);

        loader.last.complete([_order('6', 'Being packed'), ..._mockUp.skip(1)]);
        await tester.pumpAndSettle();
        expect(_titles(tester), ['Being packed', 'Expected on October 7']);
      });
    }

    for (final MapEntry(key: kind, value: open) in notPagesOver.entries) {
      testWidgets('closing $kind over it does not load again', (tester) async {
        final (loader, key, _) = await pumpLive(tester);
        await showAndClose(tester, key.currentState!, open);
        expect(loader.calls, hasLength(1));
      });
    }

    testWidgets('a showing after a failed first load is a Retry: the loader '
        'while it loads, not the error', (tester) async {
      final loader = _Loader();
      final key = GlobalKey<NavigatorState>();
      final errors = <Object>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationOrdersScreen(
            screenName: null,
            loader: loader.call,
            onError: errors.add,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      loader.last.completeError(StateError('offline'));
      await tester.pump();
      expect(find.text('Retry'), findsOneWidget);

      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(loader.calls, hasLength(2));
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      expect(find.text('Could not load the orders.'), findsNothing);
      expect(find.text('Retry'), findsNothing);

      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
      expect(errors, hasLength(1));
    });

    testWidgets('a failed reload keeps the list: onError only, no error '
        'state', (tester) async {
      final (loader, key, errors) = await pumpLive(tester);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(errors, [isA<StateError>()]);
      expect(find.text('Could not load the orders.'), findsNothing);
      expect(_titles(tester), ['Being assembled', 'Expected on October 7']);
    });

    testWidgets('until the customer taps a tab, every load opens the tab by '
        'default: no current orders left — Finished; a new current one — '
        'Current', (tester) async {
      final (loader, key, _) = await pumpLive(tester);
      expect(_tabs(tester).selectedIndex, 0);

      // Every current order was delivered.
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_mockUp.skip(2).toList());
      await tester.pumpAndSettle();
      expect(_tabs(tester).selectedIndex, 1);
      expect(_titles(tester), hasLength(3));
      expect(find.text('No current orders'), findsNothing);

      // A new order was placed (say, by Repeat) and the customer came back.
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete([_order('6', 'Being packed'), ..._mockUp.skip(2)]);
      await tester.pumpAndSettle();
      expect(_tabs(tester).selectedIndex, 0);
      expect(_titles(tester), ['Being packed']);
    });

    testWidgets('the chosen tab stays through a reload', (tester) async {
      final (loader, key, _) = await pumpLive(tester);
      await tester.tap(find.text('Finished'));
      await tester.pumpAndSettle();
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_mockUp);
      await tester.pumpAndSettle();
      expect(_tabs(tester).selectedIndex, 1);
      expect(_titles(tester), hasLength(3));

      // Chosen, it stays even where the default would be another one.
      await tester.tap(find.text('Current'));
      await tester.pumpAndSettle();
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      loader.last.complete(_mockUp.skip(2).toList());
      await tester.pumpAndSettle();
      expect(_tabs(tester).selectedIndex, 0);
      expect(find.text('No current orders'), findsOneWidget);
    });

    testWidgets('an answer overtaken by a newer load is dropped', (
      tester,
    ) async {
      final loader = _Loader();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationOrdersScreen(
            screenName: null,
            loader: loader.call,
          ),
        ),
      );
      await tester.pump();
      final first = loader.last;
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(loader.calls, hasLength(2));
      loader.last.complete([_order('new', 'Newer')]);
      await tester.pump();
      first.complete([_order('old', 'Older')]);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['Newer']);
    });

    testWidgets('the screen reports "orders" when shown and again when a page '
        'over it is closed', (tester) async {
      final sdk = newSdk();
      final engine = PopupsV3.of(sdk).engine;
      final (_, key, _) = await pumpLive(tester, sdk: sdk);
      expect(engine.screen, 'orders');
      engine.screenOpened('order');
      await openAndClose(
        tester,
        key.currentState!,
        pagesOver.values.first(),
        whileOpen: () => expect(engine.screen, 'order'),
      );
      expect(engine.screen, 'orders');

      engine.screenOpened('elsewhere');
      await showAndClose(tester, key.currentState!, notPagesOver.values.first);
      expect(engine.screen, 'elsewhere');
    });

    testWidgets('a code of the host\'s; null reports nothing', (tester) async {
      final sdk = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationOrdersScreen(sdk: sdk, screenName: 'my_orders')),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, 'my_orders');

      final other = newSdk();
      await tester.pumpWidget(
        _host(PersonalizationOrdersScreen(sdk: other, screenName: null)),
      );
      await tester.pump();
      expect(PopupsV3.of(other).engine.screen, isNull);
    });

    testWidgets('no SDK: the screen works and says so once', (tester) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: key,
            home: PersonalizationOrdersScreen(
              shopId: 'no-such-shop',
              loader: () async => _mockUp,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await openAndClose(tester, key.currentState!, pagesOver.values.first());
        expect(tester.takeException(), isNull);
        expect(_titles(tester), hasLength(2));
        expect(
          logs.where((log) => log!.contains('the screen is not reported')),
          hasLength(1),
        );
      } finally {
        debugPrint = print;
      }
    });
  });

  group('callbacks', () {
    testWidgets('a card, a product and the card\'s button give the order', (
      tester,
    ) async {
      final taps = <String>[];
      await pumpOrders(
        tester,
        _mockUp,
        onOrderClick: (order) => taps.add('order ${order.id}'),
        onProductClick: (order, item) =>
            taps.add('product ${order.id}/${item.id}'),
        onOrderAction: (order) => taps.add('action ${order.id}'),
      );
      await tester.tap(find.text('Expected on October 7'));
      await tester.tap(
        find.byType(PersonalizationOrderProduct).at(1),
        warnIfMissed: false,
      );
      await tester.tap(find.text('Rate products'));
      expect(taps, ['order 2', 'product 1/1-1', 'action 1']);
    });

    testWidgets('actionText without onOrderAction: no button; onOrderAction '
        'without actionText: no button either', (tester) async {
      await pumpOrders(tester, _mockUp);
      expect(find.text('Rate products'), findsNothing);
      expect(find.byType(PersonalizationButton), findsNothing);

      await pumpOrders(tester, _mockUp, onOrderAction: (_) {});
      expect(find.text('Rate products'), findsOneWidget);
      expect(find.byType(PersonalizationButton), findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('the list keeps its end above the bottom safe area', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            loader: () async => _mockUp.skip(2).toList(),
          ),
          padding: const EdgeInsets.only(bottom: 34),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byType(PersonalizationOrderCard).last).dy,
        600 - 34 - 16,
      );
    });

    testWidgets(
      'with no bound on the height (in a list) it takes its content',
      (tester) async {
        for (final orders in [_mockUp, <PersonalizationOrder>[]]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ListView(
                  children: [
                    PersonalizationOrdersScreen(
                      key: UniqueKey(),
                      screenName: null,
                      loader: () async => orders,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(find.byType(PersonalizationState), findsOneWidget);
      },
    );

    testWidgets('an empty tab with no bound on the height: the text under '
        'the tabs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                PersonalizationOrdersScreen(
                  screenName: null,
                  loader: () async => _mockUp.take(2).toList(),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finished'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.text('No finished orders')).dy -
            tester.getRect(find.byType(PersonalizationButtonGroup)).bottom,
        16 + 32,
      );
    });

    testWidgets('the title and its back', (tester) async {
      var backs = 0;
      await tester.pumpWidget(
        _host(
          PersonalizationOrdersScreen(
            screenName: null,
            titleText: 'Мои заказы',
            onBack: () => backs++,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Мои заказы'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);
    });
  });
}
