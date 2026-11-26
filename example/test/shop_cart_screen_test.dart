import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop_cart.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'cart-test';

/// The SDK as the cart sees it: every call written down, nothing sent.
class _FakeBackend implements ShopCartBackend {
  final List<String> calls = <String>[];

  @override
  Future<void> addToCart(TrackingItem item, {TrackingSource? source}) async =>
      calls.add('add ${item.id}');
  @override
  Future<void> syncCart(List<TrackingItem> items) async =>
      calls.add('sync ${items.map((i) => i.id).join(',')}');
  @override
  Future<void> removeFromCart(String itemId) async =>
      calls.add('remove $itemId');
  @override
  Future<void> purchase(PurchaseTrackingRequest request) async =>
      calls.add('purchase ${request.items.map((i) => i.id).join(',')}');
  @override
  Future<void> addToFavorites(String itemId) async =>
      calls.add('favorite $itemId');
  @override
  Future<void> removeFromFavorites(String itemId) async =>
      calls.add('unfavorite $itemId');
  @override
  Future<List<CartItem>> serverCart() async => const <CartItem>[];
  @override
  Future<catalog.Product?> productInfo(String itemId) async => null;
}

ShopCartLine _line(String id, double price, {double? oldPrice}) => ShopCartLine(
  id: id,
  name: 'Product $id',
  price: price,
  priceText: formatShopPrice(price, '₽'),
  oldPrice: oldPrice,
  oldPriceText: oldPrice == null ? null : formatShopPrice(oldPrice, '₽'),
  currency: '₽',
);

/// The store's futures run on real time, and a widget test's body on fake time: after
/// a tap the store finishes on real time, then the result is drawn.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  late _FakeBackend backend;
  late ShopCartStore cart;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    backend = _FakeBackend();
    cart = ShopCartStore(
      backend: backend,
      preferences: SharedPreferences.getInstance(),
    );
    ShopStores.use(
      _shop,
      cart: cart,
      favorites: ShopFavoritesStore(
        backend: backend,
        preferences: SharedPreferences.getInstance(),
      ),
    );
    await cart.ready;
  });

  tearDown(ShopStores.reset);

  /// Calls on the store from a test go through `tester.runAsync`: the store's futures
  /// run on real time, and a widget test's body runs on fake time.

  /// Home under the cart, as in the shop's own navigator.
  Future<void> pumpCart(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: demoTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => ShopCartScreen.open(context, _shop),
                child: const Text('Home'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
  }

  PersonalizationCheckboxState selectAll(WidgetTester tester) => tester
      .widget<PersonalizationCheckboxWithLabel>(
        find.byType(PersonalizationCheckboxWithLabel),
      )
      .state;

  testWidgets('lines, the Header counter, select all and the bar follow the '
      'cart', (tester) async {
    await tester.runAsync(() => cart.add(_line('1', 100, oldPrice: 150)));
    await tester.runAsync(() => cart.add(_line('2', 40)));
    await tester.runAsync(() => cart.setQuantity('2', 3));
    await pumpCart(tester);

    expect(find.byType(PersonalizationCartItem), findsNWidgets(2));
    expect(
      tester
          .widget<PersonalizationHeader>(find.byType(PersonalizationHeader))
          .cartCount,
      4,
    );
    expect(selectAll(tester), PersonalizationCheckboxState.checked);
    final bar = tester.widget<PersonalizationCartBar>(
      find.byType(PersonalizationCartBar),
    );
    expect(bar.caption, 'Total for 4 items:');
    expect(bar.total, '220\u00A0₽');
    expect(bar.oldTotal, '270\u00A0₽');

    // One line off: indeterminate, the bar counts the other one.
    await tester.runAsync(() => cart.setSelected('2', false));
    await tester.pump();
    expect(selectAll(tester), PersonalizationCheckboxState.indeterminate);
    final one = tester.widget<PersonalizationCartBar>(
      find.byType(PersonalizationCartBar),
    );
    expect(one.caption, 'Total for 1 item:');
    expect(one.total, '100\u00A0₽');

    // Nothing selected: no bar, the title trash is off.
    await tester.runAsync(() => cart.setSelected('1', false));
    await tester.pump();
    expect(selectAll(tester), PersonalizationCheckboxState.unchecked);
    expect(find.byType(PersonalizationCartBar), findsNothing);

    // A tap on "Select all" selects everything.
    await tester.tap(find.text('Select all'));
    await settle(tester);
    expect(selectAll(tester), PersonalizationCheckboxState.checked);
  });

  testWidgets('"Check out" buys the selected lines and puts "Thank you" in the '
      'cart\'s place; its button goes home', (tester) async {
    await tester.runAsync(() => cart.add(_line('1', 100)));
    await tester.runAsync(() => cart.add(_line('2', 40)));
    await tester.runAsync(() => cart.setSelected('2', false));
    await pumpCart(tester);

    await tester.tap(find.text('Check out'));
    await settle(tester);
    expect(find.text('Thank you for your order!'), findsOneWidget);
    expect(cart.lines.single.id, '2');
    expect(backend.calls, contains('purchase 1'));
    expect(backend.calls.last, 'sync 2');

    // The cart is gone from the stack: back goes home.
    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('an empty cart: the title without "Select all", the state and '
      'a way back home', (tester) async {
    await pumpCart(tester);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Select all'), findsNothing);
    expect(
      find.text('There are no products in your cart yet.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('the trash of a row and of the title, the heart', (tester) async {
    await tester.runAsync(() async {
      for (final id in ['1', '2', '3']) {
        await cart.add(_line(id, 10));
      }
    });
    await tester.runAsync(() => cart.setSelected('3', false));
    await pumpCart(tester);
    backend.calls.clear();

    await tester.tap(
      find.descendant(
        of: find.byType(PersonalizationCartItem).first,
        matching: find.bySemanticsLabel('Favorites'),
      ),
    );
    await settle(tester);
    expect(backend.calls, ['favorite 1']);

    await tester.tap(
      find.descendant(
        of: find.byType(PersonalizationCartItem).first,
        matching: find.bySemanticsLabel('Remove'),
      ),
    );
    await settle(tester);
    expect(cart.lines.map((l) => l.id), ['2', '3']);

    await tester.tap(find.bySemanticsLabel('Remove the selected products'));
    await settle(tester);
    expect(cart.lines.map((l) => l.id), ['3']);
    expect(backend.calls, ['favorite 1', 'remove 1', 'sync 3']);
  });
}
