import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart_store.dart';
import 'shop_favorites.dart';
import 'shop_orders.dart';
import 'shop_profile.dart';
import 'shop_subscriptions.dart';

/// The account of the demo shop: the kit's account screen as it is, under the Header.
///
/// Signed out, a "Log in" button stands where the profile card goes and opens the
/// sign-in ([ShopLoginScreen]); signed in ([ShopStores.customer]), the kit's profile
/// card shows the first and the last name — the phone when there is none — with the
/// phone under it, its pencil opens "Personal info" ([ShopProfileScreen]), and
/// Log out signs the demo out: only its own state, the favorites and the orders stay
/// and `deleteUserCredentials` is not called. There is no loyalty card. Of the menu
/// only the parts of the account there are: Orders, Favorites and Subscriptions, each
/// opening the kit's screen. Messages and Reviews have no handlers yet, so the kit does
/// not show them. The kit's screen reports `account` to popups v3 itself. Until the
/// stored customer is read ([ShopCustomerStore.loaded]) the account is empty.
///
/// The kit's screen has no title of its own; the demo puts the kit's page title
/// "Account" with "back" over it, as the other account screens have it, so the screen
/// can be left where there is no system back (iOS).
class ShopAccountScreen extends StatelessWidget {
  const ShopAccountScreen({super.key, required this.shopId});

  final String shopId;

  /// The page title over the kit's screen.
  static const String titleText = 'Account';

  /// The button of a signed-out customer.
  static const String logInText = 'Log in';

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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PersonalizationSpacing.paddingX,
            ),
            child: PersonalizationPageTitle(
              title: titleText,
              onBack: () => Navigator.of(context).maybePop(),
              iconBuilder: shopIcon,
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: ShopStores.customer(shopId),
              builder: (context, _) => _account(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _account(BuildContext context) {
    final store = ShopStores.customer(shopId);
    // Until the stored customer is read, neither "Log in" nor the profile: an empty
    // space rather than "Log in" swapped for the card a moment later.
    if (!store.loaded) return const SizedBox.shrink();
    final customer = store.customer;
    final name = customer?.name;
    final phone = customer == null || customer.phone.isEmpty
        ? null
        : shopPhoneText(customer.phone);
    final screen = PersonalizationAccountScreen(
      shopId: shopId,
      profile: customer == null
          ? null
          : PersonalizationAccountProfile(
              name: name ?? phone ?? '',
              details: name == null ? null : phone,
              onEdit: () => ShopProfileScreen.open(context, shopId, customer),
            ),
      onOrders: () => ShopOrdersScreen.open(context, shopId),
      onFavorites: () => ShopFavoritesScreen.open(context, shopId),
      onSubscriptions: () => ShopSubscriptionsScreen.open(context, shopId),
      onLogout: customer == null ? null : () => unawaited(store.signOut()),
      iconBuilder: shopIcon,
    );
    if (customer != null) return screen;
    // Where the profile card goes: the kit's button, the kit's side margins.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY,
            PersonalizationSpacing.paddingX,
            0,
          ),
          child: PersonalizationButton(
            label: logInText,
            onPressed: () => ShopLoginScreen.open(context, shopId),
          ),
        ),
        Expanded(child: screen),
      ],
    );
  }
}
