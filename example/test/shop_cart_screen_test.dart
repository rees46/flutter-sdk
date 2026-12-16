import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  Future<void> purchase(PurchaseTrackingRequest request) async => calls.add(
    'purchase ${request.items.map((i) => '${i.id}x${i.amount}').join(',')}',
  );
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

/// The favorites events the kit's favorites send through the SDK's channel: the
/// native calls of `tracking.addToFavorites` / `removeFromFavorites` written down,
/// nothing sent.
List<String> _favoritesEvents() {
  final events = <String>[];
  const codec = StandardMessageCodec();
  for (final (method, name) in [
    ('trackAddToFavorites', 'wish'),
    ('trackRemoveFromFavorites', 'remove_wish'),
    ('trackSyncFavorites', 'full_wish'),
  ]) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('dev.flutter.pigeon.personalization_flutter_sdk.'
            'PersonalizationHostApi.$method', (message) async {
          final args = codec.decodeMessage(message) as List<Object?>;
          events.add('$name ${args.first}');
          return codec.encodeMessage(<Object?>[null]);
        });
  }
  return events;
}

/// The store's futures run on real time, and a widget test's body on fake time: after
/// a tap the store finishes on real time, then the result is drawn.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  late _FakeBackend backend;
  late ShopCartStore cart;
  late PersonalizationFavorites favorites;
  late List<String> favoritesEvents;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PersonalizationFavorites.resetForTesting();
    backend = _FakeBackend();
    favoritesEvents = _favoritesEvents();
    cart = ShopCartStore(
      backend: backend,
      preferences: SharedPreferences.getInstance(),
    );
    favorites = PersonalizationFavorites.of(PersonalizationSdk(shopId: _shop));
    ShopStores.use(_shop, cart: cart, favorites: favorites);
    await cart.ready;
    await favorites.ready;
  });

  tearDown(() {
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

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
    expect(backend.calls, contains('purchase 1x1'));
    expect(backend.calls.last, 'sync 2');

    // The cart is gone from the stack: back goes home.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(ShopCartScreen), findsNothing);
    expect(find.byType(ShopOrderPlacedScreen), findsNothing);
  });

  testWidgets(
    'back from Order placed lands on Home past the pages under the cart, '
    'the iOS swipe too',
    (tester) async {
      await tester.runAsync(() => cart.add(_line('1', 100)));
      await tester.pumpWidget(
        MaterialApp(
          theme: demoTheme(Brightness.light),
          home: Builder(
            builder: (home) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(home).push(
                    MaterialPageRoute<void>(
                      builder: (page) => Scaffold(
                        body: Center(
                          child: TextButton(
                            onPressed: () => ShopCartScreen.open(page, _shop),
                            child: const Text('Product'),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Home'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Product'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check out'));
      await settle(tester);
      expect(find.text('Thank you for your order!'), findsOneWidget);

      // The back swipe from the left edge.
      final swipe = await tester.startGesture(const Offset(4, 300));
      for (var i = 0; i < 8; i++) {
        await swipe.moveBy(const Offset(60, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await swipe.up();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Product'), findsNothing);
      expect(find.byType(ShopCartScreen), findsNothing);
      expect(find.byType(ShopOrderPlacedScreen), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    '"Check out" of every line: Order placed comes in over the lines, '
    'the empty cart never shows',
    (tester) async {
      await tester.runAsync(() => cart.add(_line('1', 100)));
      await pumpCart(tester);
      await tester.tap(find.text('Check out'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 30));
        expect(
          find.text('There are no products in your cart yet.'),
          findsNothing,
        );
      }
      await settle(tester);
      expect(find.text('Thank you for your order!'), findsOneWidget);
      expect(cart.lines, isEmpty);
    },
  );

  testWidgets(
    'a typed quantity: held while the keyboard is up, the bar hidden; '
    'one sync when the typing ends, clamped to 999; "Buy" takes the typed one',
    (tester) async {
      await tester.runAsync(() => cart.add(_line('1', 100)));
      await tester.runAsync(() => cart.add(_line('2', 40)));
      await pumpCart(tester);
      backend.calls.clear();
      final fields = find.descendant(
        of: find.byType(PersonalizationCartItem),
        matching: find.byType(EditableText),
      );

      await tester.tap(fields.last);
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.enterText(fields.last, '12');
      await settle(tester);
      expect(find.byType(PersonalizationCartBar), findsNothing);
      expect(cart.lines.last.quantity, 1);
      expect(backend.calls, isEmpty);

      // A tap outside ends the typing: one cart event with the typed number.
      await tester.tapAt(tester.getTopLeft(find.text('Cart')));
      tester.view.resetViewInsets();
      await settle(tester);
      expect(cart.lines.last.quantity, 12);
      expect(backend.calls, ['sync 1,2']);
      expect(find.byType(PersonalizationCartBar), findsOneWidget);

      await tester.tap(fields.first);
      await tester.pump();
      await tester.enterText(fields.first, '1500');
      await tester.tapAt(tester.getTopLeft(find.text('Cart')));
      await settle(tester);
      expect(cart.lines.first.quantity, shopMaxQuantity);

      // Type 3 and buy that row straight away: the purchase carries 3.
      backend.calls.clear();
      await tester.tap(fields.last);
      await tester.pump();
      await tester.enterText(fields.last, '3');
      await tester.pump();
      await tester.tap(find.text('Buy').last);
      await settle(tester);
      expect(find.text('Thank you for your order!'), findsOneWidget);
      expect(backend.calls, contains('purchase 2x3'));
    },
  );

  testWidgets('rows are keyed by their line; without the bar the list keeps '
      'clear of the bottom safe area', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 102);
    addTearDown(tester.view.resetPadding);
    await tester.runAsync(() => cart.add(_line('1', 100)));
    await tester.runAsync(() => cart.add(_line('2', 40)));
    await tester.runAsync(() => cart.toggleAll());
    await pumpCart(tester);
    expect(find.byKey(const ValueKey<String>('1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('2')), findsOneWidget);
    expect(find.byType(PersonalizationCartBar), findsNothing);
    final list = tester.widget<ListView>(find.byType(ListView));
    final dpr = tester.view.devicePixelRatio;
    expect(
      (list.padding! as EdgeInsets).bottom,
      PersonalizationSpacing.paddingY + 102 / dpr,
    );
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
    // The kit's favorites keep the line and send one `wish`; the demo sends nothing.
    expect(favorites.ids, {'1'});
    expect(favorites.items.single.product.name, 'Product 1');
    expect(favoritesEvents, ['wish 1']);
    expect(backend.calls, isEmpty);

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
    expect(backend.calls, ['remove 1', 'sync 3']);
    expect(favoritesEvents, ['wish 1']);
  });

  testWidgets(
    'the trash of the title reads as disabled with nothing selected',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.runAsync(() async {
        await cart.add(_line('1', 10));
        await cart.add(_line('2', 10));
      });
      await pumpCart(tester);
      final trash = find.bySemanticsLabel('Remove the selected products');
      expect(
        tester.getSemantics(trash),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );

      await tester.runAsync(() => cart.toggleAll());
      await tester.pumpAndSettle();
      expect(cart.lines.where((l) => l.selected), isEmpty);
      expect(
        tester.getSemantics(trash),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      semantics.dispose();
    },
  );
}
