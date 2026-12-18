import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_cart.dart';
import 'shop_product.dart';

/// The recommender block of the demo shop with the «Избранное» (favorites) algorithm.
/// Empty: the screen shows the favorites kept on the device only, until the block is
/// made in the shop's admin and its code goes here.
const String shopFavoritesBlockCode = '';

/// Favorites of the demo shop: the kit's favorites screen as it is, under the Header.
/// It draws the favorites kept on the device ([ShopStores.favorites]) and follows
/// them, so a heart pressed in the cart shows here at once; with
/// [shopFavoritesBlockCode] it merges in what the block returns. A heart removes the
/// product, "Add to cart" puts it into the cart with no source, "Continue shopping"
/// returns home. The kit's screen reports `favorites` to popups v3 itself.
class ShopFavoritesScreen extends StatelessWidget {
  const ShopFavoritesScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the favorites on top of the current screen. The route has no name: the
  /// kit's screen reports its code itself, and the shop's navigator observer would
  /// report a named route a second time.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopFavoritesScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The account button of the favorites' own Header does nothing.
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      body: ShopResultsPage(
        child: PersonalizationFavoritesScreen(
          shopId: shopId,
          blockCode: shopFavoritesBlockCode,
          productActionText: shopAddToCartText,
          onBack: () => Navigator.of(context).maybePop(),
          onProductTap: (product) =>
              ShopProductScreen.open(context, shopId, product.id),
          onProductAction: (product) =>
              addCardToShopCart(context, shopId, product),
          onContinueShopping: () => openShopHome(context),
          iconBuilder: shopIcon,
        ),
      ),
    );
  }
}
