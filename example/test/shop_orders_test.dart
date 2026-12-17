import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_cart.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_orders.dart';
import 'package:rees46_sdk_example/shop/shop_orders_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'orders-test';

/// The SDK as the cart sees it, from memory: the events are written down in order.
class _FakeBackend implements ShopCartBackend {
  final List<String> calls = <String>[];

  static String _items(List<TrackingItem> items) =>
      items.map((i) => '${i.id}x${i.quantity}').join(',');

  @override
  Future<void> addToCart(TrackingItem item, {TrackingSource? source}) async =>
      calls.add('addToCart ${_items([item])}');

  @override
  Future<void> syncCart(List<TrackingItem> items) async =>
      calls.add('syncCart [${_items(items)}]');

  @override
  Future<void> removeFromCart(String itemId) async =>
      calls.add('removeFromCart $itemId');

  @override
  Future<void> purchase(PurchaseTrackingRequest request) async =>
      calls.add('purchase ${request.orderId}');

  @override
  Future<List<CartItem>> serverCart() async => const <CartItem>[];

  @override
  Future<catalog.Product?> productInfo(String itemId) async => null;
}

ShopCartLine _line(String id, {double price = 100, int quantity = 1}) =>
    ShopCartLine(
      id: id,
      name: 'Product $id',
      price: price,
      priceText: formatShopPrice(price, '₽'),
      currency: '₽',
      quantity: quantity,
    );

/// 17 December 2026, 10:00 on the device.
final int _placedAt = DateTime(2026, 12, 17, 10).millisecondsSinceEpoch;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    ShopStores.reset();
    // A handle of the shop that sends nothing: the channel has no native side here.
    REES46.debugFactory = (config) => PersonalizationSdk(shopId: config.shopId);
    REES46.initialize(const REES46Config(shopId: _shop));
  });

  tearDown(() {
    REES46.reset();
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  /// A cart of [backend] whose purchases go into the shop's history, as the app
  /// wires it, with [lines] in it.
  Future<ShopCartStore> cartWith(
    _FakeBackend backend,
    List<ShopCartLine> lines, {
    int? now,
  }) async {
    final cart = ShopCartStore(
      backend: backend,
      preferences: SharedPreferences.getInstance(),
      now: () => now ?? _placedAt,
      onPurchase: (purchase) => ShopStores.orders(_shop).add(purchase),
    );
    ShopStores.use(_shop, cart: cart);
    await cart.addAll(lines);
    return cart;
  }

  group('history', () {
    test('a purchase of the cart goes into the history, newest first, and is '
        'kept on the device', () async {
      final backend = _FakeBackend();
      final cart = await cartWith(backend, [
        _line('a', quantity: 2),
        _line('b', price: 250),
      ]);
      await cart.buy(['a']);
      await cart.addAll([_line('c')]);
      final later = ShopCartStore(
        backend: backend,
        preferences: SharedPreferences.getInstance(),
        now: () => _placedAt + 1000,
        onPurchase: (purchase) => ShopStores.orders(_shop).add(purchase),
      );
      await later.ready;
      await later.buy(['b', 'c']);
      await pumpEventQueue();

      final history = ShopStores.orders(_shop);
      expect(
        [for (final order in history.orders) order.id],
        ['demo-${_placedAt + 1000}', 'demo-$_placedAt'],
      );
      final first = history.orders.last;
      expect(first.placedAt, _placedAt);
      expect(first.total, 200);
      expect(
        [for (final line in first.lines) '${line.id}x${line.quantity}'],
        ['ax2'],
      );

      // Read back on the next launch.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(shopOrdersKey), isNotNull);
      final relaunched = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      final read = await relaunched.load();
      expect(
        [for (final order in read) order.id],
        ['demo-${_placedAt + 1000}', 'demo-$_placedAt'],
      );
      expect(read.last.lines.single.priceText, formatShopPrice(100, '₽'));
      expect(read.last.delivery, 'Courier');
    });

    test('the same id replaces its order', () async {
      final history = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      await history.add(
        ShopPurchase(orderId: 'x', total: 1, lines: [_line('a')]),
      );
      await history.add(
        ShopPurchase(orderId: 'x', total: 2, lines: [_line('b')]),
      );
      expect(history.orders.single.total, 2);
    });

    test('a stored history that cannot be read is dropped; an unreadable '
        'order alone too', () async {
      SharedPreferences.setMockInitialValues({shopOrdersKey: 'not json'});
      SharedPreferences.resetStatic();
      var history = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      expect(await history.load(), isEmpty);
      expect(
        (await SharedPreferences.getInstance()).containsKey(shopOrdersKey),
        isFalse,
      );

      final good = ShopOrder.fromPurchase(
        ShopPurchase(orderId: 'good', total: 1, lines: [_line('a')]),
      );
      SharedPreferences.setMockInitialValues({
        shopOrdersKey: jsonEncode([
          {'id': 'bad'},
          good.toJson(),
        ]),
      });
      SharedPreferences.resetStatic();
      history = ShopOrderHistory(preferences: SharedPreferences.getInstance());
      expect([for (final order in await history.load()) order.id], ['good']);
    });

    test('a history that could not be read is not written over: the orders '
        'of the launch live in memory only', () async {
      final stored = [
        for (final id in ['demo-1', 'demo-2'])
          ShopOrder.fromPurchase(
            ShopPurchase(orderId: id, total: 1, lines: [_line('a')]),
          ).toJson(),
      ];
      SharedPreferences.setMockInitialValues({
        shopOrdersKey: jsonEncode(stored),
      });
      SharedPreferences.resetStatic();
      final history = ShopOrderHistory(
        preferences: Future<SharedPreferences>.error(StateError('no disk')),
      );
      expect(await history.load(), isEmpty);
      await history.add(
        ShopPurchase(orderId: 'demo-3', total: 1, lines: [_line('b')]),
      );
      await history.clear();
      await history.add(
        ShopPurchase(orderId: 'demo-4', total: 1, lines: [_line('c')]),
      );
      await pumpEventQueue();
      expect([for (final order in history.orders) order.id], ['demo-4']);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(shopOrdersKey)!), stored);
    });

    test('clear wipes the orders, on the device too', () async {
      final history = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      await history.add(
        ShopPurchase(orderId: 'x', total: 1, lines: [_line('a')]),
      );
      await pumpEventQueue();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(shopOrdersKey), isTrue);
      await history.clear();
      expect(history.orders, isEmpty);
      expect(prefs.containsKey(shopOrdersKey), isFalse);
      final relaunched = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      expect(await relaunched.load(), isEmpty);
    });
  });

  group('the kit\'s order', () {
    test('placed on its day, current, info, by courier; the lines as the '
        'products; the totals: units, subtotal, free delivery, to pay', () {
      final order = ShopOrder(
        id: 'demo-$_placedAt',
        placedAt: _placedAt,
        lines: [
          _line('a', quantity: 2).copyWith(),
          ShopCartLine(
            id: 'b',
            name: 'Product b',
            image: 'https://shop/b.jpg',
            price: 1500,
            priceText: '1 500 ₽',
            currency: '₽',
          ),
        ],
        total: 1700,
      ).kitOrder;
      expect(order.id, 'demo-$_placedAt');
      // Short: the last 6 characters of the id.
      expect(order.number, '$_placedAt'.substring('$_placedAt'.length - 6));
      expect(order.statusText, 'Placed on December 17');
      expect(order.delivery, 'Courier');
      expect(order.status, PersonalizationOrderStatus.info);
      expect(order.finished, isFalse);
      expect(order.actionText, isNull);
      expect(
        [
          for (final item in order.items)
            (item.id, item.name, item.price, item.imageUrl, item.quantity),
        ],
        [
          ('a', 'Product a', formatShopPrice(100, '₽'), null, 2),
          ('b', 'Product b', '1 500 ₽', 'https://shop/b.jpg', 1),
        ],
      );
      final totals = order.totals!;
      expect(totals.title, '3 items');
      expect(
        [
          for (final row in totals.rows)
            (row.label, row.note, row.value, row.tone),
        ],
        [
          (
            'Subtotal',
            null,
            formatShopPrice(1700, '₽'),
            PersonalizationOrderTotalsTone.neutral,
          ),
          (
            'Delivery',
            'Courier:',
            'Free',
            PersonalizationOrderTotalsTone.success,
          ),
        ],
      );
      expect(totals.total!.label, 'To pay');
      expect(totals.total!.value, formatShopPrice(1700, '₽'));
    });

    test(
      'the number: the last 6 characters of the id; a short id as it is',
      () {
        expect(shopOrderNumber('demo-1797521430826'), '430826');
        expect(shopOrderNumber('demo-1'), 'demo-1');
        expect(shopOrderNumber('12345'), '12345');
      },
    );

    test('one unit is "1 item"', () {
      expect(shopItemsText(1), '1 item');
      expect(shopItemsText(0), '0 items');
    });

    test(
      'the loader of the kit\'s screen gives the history newest first',
      () async {
        final history = ShopOrderHistory(
          preferences: SharedPreferences.getInstance(),
        );
        await history.add(
          ShopPurchase(
            orderId: 'demo-1',
            total: 1,
            lines: [_line('a')],
            placedAt: _placedAt,
          ),
        );
        await history.add(
          ShopPurchase(
            orderId: 'demo-2',
            total: 1,
            lines: [_line('b')],
            placedAt: _placedAt,
          ),
        );
        final orders = await shopOrdersLoader(history)();
        expect([for (final order in orders) order.id], ['demo-2', 'demo-1']);
      },
    );
  });

  group('repeat', () {
    test('the lines go into the cart with their quantities, on top of what is '
        'there, with one cart sync', () async {
      final backend = _FakeBackend();
      final cart = await cartWith(backend, [_line('a')]);
      backend.calls.clear();
      await cart.setSelected('a', false);
      await cart.addAll([_line('a', quantity: 2), _line('b', quantity: 3)]);
      expect(
        [
          for (final line in cart.lines)
            '${line.id}x${line.quantity}${line.selected ? '' : ' off'}',
        ],
        ['ax3', 'bx3'],
      );
      expect(backend.calls, ['syncCart [ax3,bx3]']);
    });

    test('the kept lines of the order, else the items with their prices read '
        'from the texts', () async {
      final history = ShopOrderHistory(
        preferences: SharedPreferences.getInstance(),
      );
      await history.add(
        ShopPurchase(
          orderId: 'kept',
          total: 1,
          lines: [_line('a', price: 70, quantity: 4)],
        ),
      );
      final kept = shopRepeatLines(
        const PersonalizationOrder(id: 'kept', statusText: 'Placed'),
        history,
      );
      expect(kept.single.price, 70);
      expect(kept.single.quantity, 4);

      final read = shopRepeatLines(
        const PersonalizationOrder(
          id: 'elsewhere',
          statusText: 'Received',
          items: [
            PersonalizationOrderItem(
              id: 'x',
              name: 'X',
              price: '1 250 ₽',
              imageUrl: 'https://shop/x.jpg',
              quantity: 2,
            ),
            PersonalizationOrderItem(id: 'y', price: 'Free'),
          ],
        ),
        history,
      );
      expect(
        [
          for (final line in read)
            (line.id, line.price, line.currency, line.quantity, line.image),
        ],
        [('x', 1250, '₽', 2, 'https://shop/x.jpg')],
      );
    });
  });

  group('screens', () {
    Future<void> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: demoTheme(Brightness.light),
          home: const Scaffold(
            body: SafeArea(child: ShopHeader(shopId: _shop)),
          ),
        ),
      );
    }

    Future<void> openOrders(WidgetTester tester) async {
      await tester.tap(find.bySemanticsLabel('Account'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopAccountScreen), findsOneWidget);
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
    }

    testWidgets('Orders of the account open the kit\'s orders, which report '
        '"orders" themselves; no orders: "Place an order" returns home', (
      tester,
    ) async {
      await pumpHome(tester);
      await openOrders(tester);
      expect(find.byType(ShopOrdersScreen), findsOneWidget);
      final screen = tester.widget<PersonalizationOrdersScreen>(
        find.byType(PersonalizationOrdersScreen),
      );
      expect(screen.shopId, _shop);
      expect(screen.screenName, 'orders');
      expect(screen.onOrderAction, isNull);
      expect(
        find.text(PersonalizationOrdersScreen.defaultEmptyText),
        findsOneWidget,
      );
      expect(REES46.getInstance(_shop).popups.engine.screen, 'orders');
      // Unnamed: the shop's navigator observer does not report it a second time.
      expect(
        ModalRoute.of(
          tester.element(find.byType(PersonalizationOrdersScreen)),
        )!.settings.name,
        isNull,
      );

      await tester.tap(find.text('Place an order'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopOrdersScreen), findsNothing);
      expect(find.byType(ShopAccountScreen), findsNothing);
    });

    testWidgets('an order placed in the cart shows; its card opens it with '
        'Repeat only, which puts its lines into the cart and opens it', (
      tester,
    ) async {
      final backend = _FakeBackend();
      final cart = await cartWith(backend, [
        _line('a', quantity: 2),
        _line('b', price: 250),
      ]);
      await cart.buy(['a', 'b']);
      expect(cart.lines, isEmpty);

      await pumpHome(tester);
      await openOrders(tester);
      expect(find.text('Placed on December 17'), findsOneWidget);
      expect(find.text('Courier'), findsOneWidget);
      expect(find.text('2 pcs'), findsOneWidget);
      expect(find.text('1 pc'), findsOneWidget);
      expect(find.byType(PersonalizationButtonGroup), findsOneWidget);

      await tester.tap(find.text('Placed on December 17'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopOrderScreen), findsOneWidget);
      expect(
        find.text('Order #${'$_placedAt'.substring('$_placedAt'.length - 6)}'),
        findsOneWidget,
      );
      expect(find.text('3 items'), findsOneWidget);
      expect(find.text('To pay'), findsOneWidget);
      expect(find.text('Courier:'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Repeat'), findsOneWidget);
      expect(find.text('Return'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(REES46.getInstance(_shop).popups.engine.screen, 'order');

      backend.calls.clear();
      await tester.tap(find.text('Repeat'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopCartScreen), findsOneWidget);
      expect(
        [for (final line in cart.lines) '${line.id}x${line.quantity}'],
        ['ax2', 'bx1'],
      );
      expect(backend.calls, ['syncCart [ax2,bx1]']);

      // Back from the cart: the order, then the orders, asked again.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ShopOrderScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ShopOrdersScreen), findsOneWidget);
      expect(find.text('Placed on December 17'), findsOneWidget);
    });
  });
}
