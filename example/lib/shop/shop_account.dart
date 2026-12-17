import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import '../demo_app.dart';
import 'shop.dart';
import 'shop_favorites.dart';
import 'shop_subscriptions.dart';

/// The account of the demo shop, a stand-in until the kit has the account's home: the
/// kit's page title and its menu items for the parts of the account there are —
/// Favorites and Subscriptions.
class ShopAccountScreen extends StatelessWidget {
  const ShopAccountScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the account on top of the current screen; the shop's navigator observer
  /// reports it to popups v3 as `account`.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: DemoScreens.account),
        builder: (_) => ShopAccountScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The account's own account button does nothing.
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      body: ShopResultsPage(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            PersonalizationSpacing.paddingX,
            0,
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY,
          ),
          children: [
            PersonalizationPageTitle(
              title: 'Account',
              onBack: () => Navigator.of(context).maybePop(),
              iconBuilder: shopIcon,
            ),
            const SizedBox(height: PersonalizationSpacing.xl),
            PersonalizationMenuItem(
              label: 'Favorites',
              icon: PersonalizationIcons.heart,
              onPressed: () => ShopFavoritesScreen.open(context, shopId),
              iconBuilder: shopIcon,
            ),
            const SizedBox(height: PersonalizationSpacing.xl),
            PersonalizationMenuItem(
              label: 'Subscriptions',
              icon: PersonalizationIcons.envelope,
              onPressed: () => ShopSubscriptionsScreen.open(context, shopId),
              iconBuilder: shopIcon,
            ),
          ],
        ),
      ),
    );
  }
}
