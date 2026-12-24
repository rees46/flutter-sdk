import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_cart.dart';
import 'shop_cart_store.dart';
import 'shop_orders_store.dart';
import 'shop_product.dart';

/// The orders of [history] as the kit's order screens take them, newest first: the
/// demo's "shop backend" (see [ShopOrderHistory]).
Future<List<PersonalizationOrder>> Function() shopOrdersLoader(
  ShopOrderHistory history,
) =>
    () async => [for (final order in await history.load()) order.kitOrder];

/// Orders of the demo shop: the kit's orders screen as it is, under the Header. It
/// shows the orders placed in the demo's cart ([ShopStores.orders]), asked again on
/// every showing; a card opens the order, a product its page, "Place an order" returns
/// home. The cards have no button: the products are rated in the reviews of the
/// account. The kit's screen reports `orders` to popups v3 itself.
class ShopOrdersScreen extends StatelessWidget {
  const ShopOrdersScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the orders on top of the current screen. The route has no name: the kit's
  /// screen reports its code itself, and the shop's navigator observer would report a
  /// named route a second time.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ShopOrdersScreen(shopId: shopId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The account button of the orders' own Header does nothing.
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its list above the home indicator.
      body: PersonalizationOrdersScreen(
        shopId: shopId,
        loader: shopOrdersLoader(ShopStores.orders(shopId)),
        onOrderClick: (order) => ShopOrderScreen.open(context, shopId, order),
        onProductClick: (_, item) =>
            ShopProductScreen.open(context, shopId, item.id),
        onStartShopping: () => openShopHome(context),
        onBack: () => Navigator.of(context).maybePop(),
        onError: (error) => debugPrint('Shop: orders not loaded — $error'),
        iconBuilder: shopIcon,
      ),
    );
  }
}

/// An order of the demo shop: the kit's order screen as it is, under the Header.
/// "Repeat" puts the order's lines into the cart, each with its quantity, and opens
/// the cart; a product opens its page. The demo has no API to return or cancel an
/// order, so those buttons are not there. The kit's screen reports `order` to popups v3
/// itself.
class ShopOrderScreen extends StatelessWidget {
  const ShopOrderScreen({super.key, required this.shopId, required this.order});

  final String shopId;
  final PersonalizationOrder order;

  /// Opens [order] on top of the current screen, unnamed as the orders.
  static void open(
    BuildContext context,
    String shopId,
    PersonalizationOrder order,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopOrderScreen(shopId: shopId, order: order),
      ),
    );
  }

  /// "Repeat": the lines into the cart, then the cart.
  static Future<void> repeat(
    BuildContext context,
    String shopId,
    PersonalizationOrder order,
  ) async {
    final lines = shopRepeatLines(order, ShopStores.orders(shopId));
    await ShopStores.cart(shopId).addAll(lines);
    if (!context.mounted) return;
    ShopCartScreen.open(context, shopId);
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its buttons above the home
      // indicator.
      body: PersonalizationOrderScreen(
        order: order,
        shopId: shopId,
        onRepeat: (order) => unawaited(repeat(context, shopId, order)),
        onProductClick: (_, item) =>
            ShopProductScreen.open(context, shopId, item.id),
        onBack: () => Navigator.of(context).maybePop(),
        iconBuilder: shopIcon,
      ),
    );
  }
}
