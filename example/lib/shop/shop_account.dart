import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_favorites.dart';
import 'shop_subscriptions.dart';

/// The account of the demo shop: the kit's account screen as it is, under the Header.
/// The demo has no sign-in, so there is no profile, no loyalty card and no Log out;
/// of the menu only the parts of the account there are: Favorites and Subscriptions,
/// each opening the kit's screen. Orders, Messages and Reviews have no handlers yet,
/// so the kit does not show them. The kit's screen reports `account` to popups v3
/// itself.
class ShopAccountScreen extends StatelessWidget {
  const ShopAccountScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the account on top of the current screen. The route has no name: the kit's
  /// screen reports its code itself, and the shop's navigator observer would report a
  /// named route a second time.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopAccountScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The account's own account button does nothing.
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its list above the home indicator.
      body: PersonalizationAccountScreen(
        shopId: shopId,
        onFavorites: () => ShopFavoritesScreen.open(context, shopId),
        onSubscriptions: () => ShopSubscriptionsScreen.open(context, shopId),
        iconBuilder: shopIcon,
      ),
    );
  }
}
