import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_favorites.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'favorites-test';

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

  /// Home with the shop's Header, as every screen of the shop has it.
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

  /// The Header's account, then Favorites in the account's list.
  Future<void> openFavorites(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsOneWidget);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
  }

  testWidgets('Favorites of the account open the kit\'s favorites, which '
      'report "favorites" to popups v3 themselves', (tester) async {
    await pumpHome(tester);
    await openFavorites(tester);
    expect(find.byType(ShopFavoritesScreen), findsOneWidget);
    expect(find.byType(PersonalizationFavoritesScreen), findsOneWidget);
    expect(
      find.text(PersonalizationFavoritesScreen.defaultEmptyText),
      findsOneWidget,
    );
    expect(REES46.getInstance(_shop).popups.engine.screen, 'favorites');
    // Unnamed: the shop's navigator observer does not report it a second time.
    final route = ModalRoute.of(
      tester.element(find.byType(PersonalizationFavoritesScreen)),
    )!;
    expect(route.settings.name, isNull);

    // The favorites' own account button does nothing.
    await tester.tap(find.bySemanticsLabel('Account').last);
    await tester.pumpAndSettle();
    expect(find.byType(ShopFavoritesScreen), findsOneWidget);

    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopFavoritesScreen), findsNothing);
  });

  testWidgets(
    'shows the shop\'s favorites; a heart there removes the product',
    (tester) async {
      final favorites = ShopStores.favorites(_shop);
      await tester.runAsync(() async {
        await favorites.ready;
        await favorites.add(
          const PersonalizationProduct(
            id: '1',
            name: 'Product 1',
            price: '10 ₽',
          ),
        );
      });
      await pumpHome(tester);
      await openFavorites(tester);
      expect(find.text('Product 1'), findsOneWidget);
      expect(find.text(shopAddToCartText), findsOneWidget);

      await tester.tap(find.byType(PersonalizationHeartBadge));
      await tester.pumpAndSettle();
      expect(favorites.items, isEmpty);
      expect(
        find.text(PersonalizationFavoritesScreen.defaultEmptyText),
        findsOneWidget,
      );
    },
  );
}
