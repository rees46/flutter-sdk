import 'dart:async';
import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The SDK as the cart sees it, from memory: every call is written down in order.
class _FakeBackend implements ShopCartBackend {
  final List<String> calls = <String>[];
  final List<CartItem> server = <CartItem>[];
  final Map<String, catalog.Product?> products = <String, catalog.Product?>{};
  final Set<String> failing = <String>{};
  bool serverFails = false;
  PurchaseTrackingRequest? purchased;

  static String _items(List<TrackingItem> items) =>
      items.map((i) => '${i.id}x${i.quantity}@${i.price}').join(',');

  @override
  Future<void> addToCart(TrackingItem item, {TrackingSource? source}) async =>
      calls.add(
        'addToCart ${_items([item])}'
        '${source == null ? '' : ' from ${source.code}'}',
      );

  @override
  Future<void> syncCart(List<TrackingItem> items) async =>
      calls.add('syncCart [${_items(items)}]');

  @override
  Future<void> removeFromCart(String itemId) async =>
      calls.add('removeFromCart $itemId');

  @override
  Future<void> purchase(PurchaseTrackingRequest request) async {
    purchased = request;
    calls.add('purchase ${request.orderId}');
  }

  @override
  Future<List<CartItem>> serverCart() async {
    calls.add('cart.get');
    if (serverFails) throw StateError('offline');
    return server;
  }

  @override
  Future<catalog.Product?> productInfo(String itemId) async {
    calls.add('getInfo $itemId');
    if (failing.contains(itemId)) throw StateError('offline');
    return products[itemId];
  }
}

catalog.Product _product(
  String id, {
  double price = 100,
  String? priceFormatted,
  double? oldPrice,
}) => catalog.Product(
  id: id,
  name: 'Product $id',
  url: 'https://shop/$id',
  price: price,
  priceFormatted: priceFormatted,
  oldPrice: oldPrice,
  currency: '₽',
  picture: 'https://shop/$id.jpg',
);

ShopCartLine _line(
  String id, {
  double price = 100,
  double? oldPrice,
  int quantity = 1,
  bool selected = true,
}) => ShopCartLine(
  id: id,
  name: 'Product $id',
  price: price,
  priceText: formatShopPrice(price, '₽'),
  oldPrice: oldPrice,
  oldPriceText: oldPrice == null ? null : formatShopPrice(oldPrice, '₽'),
  currency: '₽',
  quantity: quantity,
  selected: selected,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeBackend backend;

  ShopCartStore store() => ShopCartStore(
    backend: backend,
    preferences: SharedPreferences.getInstance(),
    now: () => 1700000000000,
  );

  /// Lets the events, sent without waiting, land.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    backend = _FakeBackend();
  });

  group('lines', () {
    test('a new product is a selected line of 1 with addToCart; the same '
        'product again adds 1 and syncs the cart', () async {
      final cart = store();
      await cart.add(_line('1', price: 250));
      await cart.add(_line('2'));
      await cart.add(_line('1', price: 250, quantity: 7, selected: false));
      await settle();
      expect(cart.lines.map((l) => '${l.id}x${l.quantity}${l.selected}'), [
        '1x2true',
        '2x1true',
      ]);
      expect(backend.calls, [
        'addToCart 1x1@250.0',
        'addToCart 2x1@100.0',
        'syncCart [1x2@250.0,2x1@100.0]',
      ]);
    });

    test(
      'the quantity is at least 1, with no maximum, and syncs the cart',
      () async {
        final cart = store();
        await cart.add(_line('1'));
        backend.calls.clear();
        await cart.setQuantity('1', 120);
        await cart.setQuantity('1', 0);
        await cart.setQuantity('1', 1);
        await settle();
        expect(cart.lines.single.quantity, 1);
        expect(backend.calls, [
          'syncCart [1x120@100.0]',
          'syncCart [1x1@100.0]',
        ]);
      },
    );

    test('the trash of a row sends removeFromCart; the trash of the title '
        'syncs what is left, and an empty cart as an empty list', () async {
      final cart = store();
      for (final id in ['1', '2', '3']) {
        await cart.add(_line(id));
      }
      backend.calls.clear();
      await cart.remove('2');
      await cart.setSelected('1', false);
      await cart.removeSelected();
      await cart.toggleAll();
      await cart.removeSelected();
      await settle();
      expect(cart.lines, isEmpty);
      expect(backend.calls, [
        'removeFromCart 2',
        'syncCart [1x1@100.0]',
        'syncCart []',
      ]);
    });

    test('select all: checked, indeterminate, unchecked; a tap selects all '
        'unless all are selected', () async {
      final cart = store();
      await cart.add(_line('1'));
      await cart.add(_line('2'));
      expect(cart.selection, ShopCartSelection.all);
      await cart.setSelected('2', false);
      expect(cart.selection, ShopCartSelection.some);
      await cart.toggleAll();
      expect(cart.selection, ShopCartSelection.all);
      await cart.toggleAll();
      expect(cart.selection, ShopCartSelection.none);
      await settle();
      // The checkboxes send nothing.
      expect(backend.calls, ['addToCart 1x1@100.0', 'addToCart 2x1@100.0']);
    });

    test('totals of the selected lines, the old total with the old prices; the '
        'counter counts every unit', () async {
      final cart = store();
      await cart.add(_line('1', price: 100, oldPrice: 150));
      await cart.setQuantity('1', 2);
      await cart.add(_line('2', price: 40));
      await cart.setQuantity('2', 3);
      await cart.add(_line('3', price: 1000));
      await cart.setSelected('3', false);
      expect(cart.units, 6);
      expect(cart.selectedUnits, 5);
      expect(cart.selectedTotal, 2 * 100 + 3 * 40);
      expect(cart.selectedOldTotal, 2 * 150 + 3 * 40);
      expect(cart.currency, '₽');
    });
  });

  group('storage', () {
    test('the cart outlives the store', () async {
      final cart = store();
      await cart.add(_line('1', price: 99.5, oldPrice: 120));
      await cart.setQuantity('1', 3);
      await cart.add(_line('2'));
      await cart.setSelected('2', false);
      final again = store();
      await again.ready;
      expect(
        again.lines.map((l) => l.toJson()),
        cart.lines.map((l) => l.toJson()),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(shopCartKey)!), hasLength(2));
    });

    test('a value it cannot read is dropped: an empty cart', () async {
      // A value that is not a list of lines goes whole.
      for (final value in ['not json', '{"a":1}']) {
        SharedPreferences.setMockInitialValues(<String, Object>{
          shopCartKey: value,
        });
        final cart = store();
        await cart.ready;
        expect(cart.lines, isEmpty, reason: value);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(shopCartKey), isNull);
      }
      // A list keeps its readable lines; this one has none.
      SharedPreferences.setMockInitialValues(<String, Object>{
        shopCartKey: '[{"id":1}]',
      });
      final cart = store();
      await cart.ready;
      expect(cart.lines, isEmpty);
    });
  });

  group('restore', () {
    test(
      'an empty cart takes the server cart: products asked for, the ones '
      'gone or failing skipped, quantities from the server, no events',
      () async {
        backend.server.addAll(const [
          CartItem(id: '1', quantity: 2),
          CartItem(id: 'gone', quantity: 1),
          CartItem(id: 'failing', quantity: 1),
          CartItem(id: '3', quantity: 4),
        ]);
        backend.products['1'] = _product(
          '1',
          price: 10,
          priceFormatted: '10 ₽',
        );
        backend.products['gone'] = null;
        backend.products['3'] = _product('3', price: 1500, oldPrice: 2000);
        backend.failing.add('failing');
        final cart = store();
        await cart.restoreFromServer();
        await cart.restoreFromServer();
        expect(cart.lines.map((l) => '${l.id}x${l.quantity}${l.selected}'), [
          '1x2true',
          '3x4true',
        ]);
        expect(cart.lines.first.priceText, '10 ₽');
        expect(cart.lines.last.priceText, '1\u00A0500\u00A0₽');
        expect(cart.lines.last.oldPriceText, '2\u00A0000\u00A0₽');
        // Once per launch; only the reads went out.
        expect(backend.calls.where((c) => c == 'cart.get'), hasLength(1));
        expect(
          backend.calls.where(
            (c) => !c.startsWith('getInfo') && c != 'cart.get',
          ),
          isEmpty,
        );
      },
    );

    test('a stored cart is not touched, a failure is ignored', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        shopCartKey: jsonEncode([_line('7').toJson()]),
      });
      final cart = store();
      await cart.restoreFromServer();
      expect(cart.lines.single.id, '7');
      expect(backend.calls, isEmpty);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      backend.serverFails = true;
      final empty = store();
      await empty.restoreFromServer();
      expect(empty.lines, isEmpty);
      // The server was asked, and its failure was swallowed.
      expect(backend.calls, ['cart.get']);
    });
  });

  group('purchase', () {
    test('buys the selected lines: the order of the demo, the lines and their '
        'sum; the rest stays and goes out as the cart', () async {
      final cart = store();
      await cart.add(_line('1', price: 100));
      await cart.setQuantity('1', 2);
      await cart.add(_line('2', price: 40));
      await cart.add(_line('3', price: 5));
      await cart.setSelected('3', false);
      backend.calls.clear();
      final purchase = await cart.buySelected();
      await settle();
      expect(purchase!.orderId, 'demo-1700000000000');
      expect(purchase.total, 240);
      final request = backend.purchased!;
      expect(request.orderId, 'demo-1700000000000');
      expect(request.orderPrice, 240);
      expect(request.items.map((i) => '${i.id}x${i.amount}@${i.price}'), [
        '1x2@100.0',
        '2x1@40.0',
      ]);
      expect(cart.lines.single.id, '3');
      expect(backend.calls, [
        'purchase demo-1700000000000',
        'syncCart [3x1@5.0]',
      ]);
    });

    test(
      'one line bought from its row; the last line leaves an empty cart',
      () async {
        final cart = store();
        await cart.add(_line('1', price: 100));
        backend.calls.clear();
        final purchase = await cart.buy(['1']);
        await settle();
        expect(purchase!.lines.single.id, '1');
        expect(cart.lines, isEmpty);
        expect(backend.calls, ['purchase demo-1700000000000', 'syncCart []']);
        expect(await cart.buy(['1']), isNull);
      },
    );
  });

  group('favorites', () {
    tearDown(PersonalizationFavorites.resetForTesting);

    test('are the kit\'s; the demo\'s own ids-only favorites are not carried '
        'over, their key goes', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        shopLegacyFavoritesKey: '["1","2"]',
      });
      SharedPreferences.resetStatic();
      final kit = PersonalizationFavorites.of(
        PersonalizationSdk(shopId: 'favorites-shop'),
      );
      ShopStores.use('favorites-shop', favorites: kit);
      final favorites = ShopStores.favorites('favorites-shop');
      expect(favorites, same(kit));
      await favorites.ready;
      await settle();
      expect(favorites.items, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(shopLegacyFavoritesKey), isFalse);
    });

    test('a cart line\'s heart keeps the line as it shows: name, price, old '
        'price and picture', () {
      final card = ShopCartLine.fromCatalog(
        _product('1', price: 100, oldPrice: 120),
      ).card;
      expect(card.id, '1');
      expect(card.price, '100\u00A0₽');
      expect(card.oldPrice, '120\u00A0₽');
      expect((card.image! as NetworkImage).url, 'https://shop/1.jpg');
      expect(card.actionText, isNull);
    });
  });

  test(
    'a price without its formatted text: grouped thousands and the currency',
    () {
      expect(formatShopPrice(1190900, '₽'), '1\u00A0190\u00A0900\u00A0₽');
      expect(formatShopPrice(203960, '₽'), '203\u00A0960\u00A0₽');
      expect(formatShopPrice(99.5, '₽'), '99.50\u00A0₽');
      expect(formatShopPrice(1234.005, '₽'), '1\u00A0234.01\u00A0₽');
      expect(formatShopPrice(99990.0, '₽'), '99\u00A0990\u00A0₽');
      expect(formatShopPrice(5, ''), '5');
    },
  );

  test('snapshots follow the card rules: formatted price first, an old price '
      'only above the price, the picture first', () {
    final line = ShopCartLine.fromCatalog(
      _product('1', price: 100, oldPrice: 90),
    );
    expect(line.priceText, '100\u00A0₽');
    expect(line.oldPrice, isNull);
    expect(line.image, 'https://shop/1.jpg');
    final sale = ShopCartLine.fromCatalog(
      _product('2', price: 100, priceFormatted: '100,00 ₽', oldPrice: 150),
    );
    expect(sale.priceText, '100,00 ₽');
    expect(sale.oldPrice, 150);
    expect(sale.oldPriceText, '150\u00A0₽');
  });

  test(
    'a card price text: the first run of digits, the decimal mark before one '
    'or two digits at its end, the currency after or before it',
    () {
      for (final (text, value, currency) in [
        ('1 299,50 руб.', 1299.5, 'руб.'),
        ('12,5 kr.', 12.5, 'kr.'),
        (r'$1,299', 1299.0, r'$'),
        ('от 990 ₽', 990.0, '₽'),
        ('69 990 ₽', 69990.0, '₽'),
        ('1 234 567 ₸', 1234567.0, '₸'),
        ('69\u00A0990\u00A0₽', 69990.0, '₽'),
        ('1\u202F234\u2009567,05 €', 1234567.05, '€'),
        ('1.190.900 ₸', 1190900.0, '₸'),
        ('from 12.99', 12.99, ''),
      ]) {
        final price = parseShopPriceText(text)!;
        expect(price.value, value, reason: text);
        expect(price.currency, currency, reason: text);
      }
      expect(parseShopPriceText('Free'), isNull);
      expect(parseShopPriceText(''), isNull);
      expect(parseShopPrice('12,50 р.'), 12.5);
    },
  );

  group('a kit card into the cart', () {
    const card = PersonalizationProduct(
      id: '284730',
      name: 'AirPods 4',
      price: '69 990 ₽',
      oldPrice: '99 990 ₽',
      image: NetworkImage('https://shop/284730.jpg'),
    );

    test('the product info when it comes', () async {
      final line = (await shopLineForCard(
        card,
        (id) async => _product(id, price: 69990, oldPrice: 99990),
      ))!;
      expect(line.name, 'Product 284730');
      expect(line.price, 69990);
      expect(line.oldPrice, 99990);
      expect(line.oldPriceText, '99\u00A0990\u00A0₽');
      expect(line.image, 'https://shop/284730.jpg');
    });

    test('the card when the info is null or fails: its texts, the numbers '
        'parsed, the currency left in the text', () async {
      for (final info in <Future<catalog.Product?> Function(String)>[
        (id) async => null,
        (id) async => throw StateError('offline'),
      ]) {
        final line = (await shopLineForCard(card, info))!;
        expect(line.id, '284730');
        expect(line.name, 'AirPods 4');
        expect(line.priceText, '69 990 ₽');
        expect(line.price, 69990);
        expect(line.oldPriceText, '99 990 ₽');
        expect(line.oldPrice, 99990);
        expect(line.currency, '₽');
        expect(line.image, 'https://shop/284730.jpg');
      }
    });

    test('a card without a number in its price gives no line', () async {
      final line = await shopLineForCard(
        const PersonalizationProduct(id: '1', name: 'One', price: 'On request'),
        (id) async => null,
      );
      expect(line, isNull);
    });

    test('a card old price that is not above the price is dropped', () {
      final line = ShopCartLine.fromCard(
        const PersonalizationProduct(
          id: '1',
          name: 'One',
          price: '100 ₽',
          oldPrice: '90 ₽',
        ),
      )!;
      expect(line.oldPrice, isNull);
      expect(line.oldPriceText, isNull);
      expect(line.image, isNull);
    });
  });

  group('ids, restore and storage', () {
    test('no line without an id; one line per id; quantities 1…999', () async {
      final cart = store();
      await cart.add(_line(''));
      await cart.add(_line('1'));
      await cart.setQuantity('1', 5000);
      expect(cart.lines.single.quantity, shopMaxQuantity);
      await cart.add(_line('1'));
      expect(cart.lines.single.quantity, shopMaxQuantity);
      await cart.setQuantity('1', -3);
      expect(cart.lines.single.quantity, 1);
    });

    test(
      'stored lines: a repeated id is merged, a line without an id or with a '
      'wrong field is dropped, the rest stays',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          shopCartKey: jsonEncode([
            _line('1', quantity: 2).toJson(),
            _line('1', quantity: 3).toJson(),
            _line('').toJson(),
            {..._line('2').toJson(), 'quantity': 'two'},
            _line('3').toJson(),
          ]),
        });
        final cart = store();
        await cart.ready;
        expect(cart.lines.map((l) => '${l.id}x${l.quantity}'), ['1x5', '3x1']);
      },
    );

    test(
      'a stored value of another type is dropped and the cart works on',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          shopCartKey: 42,
        });
        final cart = store();
        await cart.ready;
        expect(cart.lines, isEmpty);
        await cart.add(_line('1'));
        expect(cart.lines.single.id, '1');
      },
    );

    test('no storage at all: the cart works for the launch', () async {
      final cart = ShopCartStore(
        backend: backend,
        preferences: Future<SharedPreferences>.error(StateError('no disk')),
      );
      await cart.ready;
      await cart.add(_line('1'));
      await cart.restoreFromServer();
      expect(cart.lines.single.id, '1');
    });

    test(
      'the server cart: one line per id with the quantities summed; what '
      'was added meanwhile keeps its line, the rest is appended, no events',
      () async {
        backend.server.addAll(const [
          CartItem(id: '1', quantity: 2),
          CartItem(id: '1', quantity: 3),
          CartItem(id: '', quantity: 1),
          CartItem(id: '2', quantity: 1),
        ]);
        backend.products['1'] = _product('1');
        backend.products['2'] = _product('2');
        final cart = store();
        // The restore starts, the user adds 2 before the answers land.
        final restore = cart.restoreFromServer();
        await cart.add(_line('2', price: 77));
        await restore;
        await settle();
        expect(cart.lines.map((l) => '${l.id}x${l.quantity}@${l.price}'), [
          '2x1@77.0',
          '1x5@100.0',
        ]);
        expect(
          backend.calls.where(
            (c) => !c.startsWith('getInfo') && c != 'cart.get',
          ),
          ['addToCart 2x1@77.0'],
        );
      },
    );

    test('the purchase sum is rounded to two decimals', () async {
      final cart = store();
      await cart.add(_line('1', price: 0.1));
      await cart.setQuantity('1', 3);
      final purchase = await cart.buySelected();
      expect(purchase!.total, 0.3);
      await settle();
      expect(backend.purchased!.orderPrice, 0.3);
    });
  });

  group('a kit card while its info is on the way', () {
    const card = PersonalizationProduct(
      id: '284730',
      name: 'AirPods 4',
      price: '69 990 ₽',
    );
    const block = TrackingSource(
      type: TrackingSourceType.dynamicBlock,
      code: 'popular',
    );

    test('a repeat tap is ignored: one request, one unit; the source is the '
        'tapped block\'s', () async {
      final cart = store();
      final answer = Completer<catalog.Product?>();
      var requests = 0;
      Future<catalog.Product?> info(String id) {
        requests++;
        return answer.future;
      }

      final first = cart.addCard(card, info, source: block);
      final second = await cart.addCard(card, info, source: block);
      expect(second, ShopCardAdd.pending);
      answer.complete(_product('284730', price: 69990));
      expect(await first, ShopCardAdd.added);
      await settle();
      expect(requests, 1);
      expect(cart.lines.single.quantity, 1);
      expect(backend.calls, ['addToCart 284730x1@69990.0 from popular']);

      // Once it is in, the next tap adds again.
      expect(
        await cart.addCard(card, (id) async => null, source: block),
        ShopCardAdd.added,
      );
      expect(cart.lines.single.quantity, 2);
    });

    test('a card without a price is not added', () async {
      final cart = store();
      expect(
        await cart.addCard(
          const PersonalizationProduct(id: '1', name: 'One', price: 'Soon'),
          (id) async => null,
        ),
        ShopCardAdd.noPrice,
      );
      expect(cart.lines, isEmpty);
    });
  });

  test('the event log names every line with its quantity and price', () {
    expect(
      shopCartEventLog(
        const TrackingItem(id: '284730', quantity: 1, price: 69990),
        source: const TrackingSource(
          type: TrackingSourceType.dynamicBlock,
          code: 'popular',
        ),
      ),
      'cart [284730 x1 @ 69990] from dynamic:popular',
    );
    expect(
      shopCartEventLog(const TrackingItem(id: '7', quantity: 2)),
      'cart [7 x2]',
    );
    expect(
      shopFullCartEventLog(const [
        TrackingItem(id: '284730', quantity: 12, price: 53390),
        TrackingItem(id: '297885', quantity: 1, price: 12.5),
      ]),
      'cart full_cart [284730 x12 @ 53390, 297885 x1 @ 12.5]',
    );
    expect(shopFullCartEventLog(const []), 'cart full_cart []');
    expect(
      shopPurchaseEventLog(
        const PurchaseTrackingRequest(
          orderId: 'demo-1',
          orderPrice: 160170,
          items: [PurchaseItem(id: '284730', amount: 3, price: 53390)],
        ),
      ),
      'purchase demo-1 160170 [284730 x3 @ 53390]',
    );
  });
}
