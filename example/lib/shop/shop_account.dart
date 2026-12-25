import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart_store.dart';
import 'shop_favorites.dart';
import 'shop_inbox.dart';
import 'shop_messages.dart';
import 'shop_orders.dart';
import 'shop_profile.dart';
import 'shop_reviews.dart';
import 'shop_subscriptions.dart';

/// The account of the demo shop: the kit's account screen as it is, under the Header.
///
/// Signed out, a "Log in" button stands where the profile card goes and opens the
/// sign-in ([ShopLoginScreen]); signed in ([ShopStores.customer]), the kit's profile
/// card shows the first and the last name — the phone when there is none — with the
/// phone under it, its pencil opens "Personal info" ([ShopProfileScreen]), and
/// Log out signs the demo out: only its own state, the favorites and the orders stay
/// and `deleteUserCredentials` is not called. There is no loyalty card. Of the menu
/// only the parts of the account there are: Orders, Favorites, Messages and Reviews of a
/// signed-in customer and Subscriptions, each opening the kit's screen. Messages have the
/// number of the unread, Reviews that of the products waiting for one, both asked again on
/// every showing of the account. The kit's screen reports `account` to popups v3 itself.
/// Until the stored customer is read ([ShopCustomerStore.loaded]) the account is
/// empty.
///
/// The kit's screen has no title of its own; the demo puts the kit's page title
/// "Account" with "back" over it, as the other account screens have it, so the screen
/// can be left where there is no system back (iOS).
class ShopAccountScreen extends StatefulWidget {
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
  State<ShopAccountScreen> createState() => _ShopAccountScreenState();
}

class _ShopAccountScreenState extends State<ShopAccountScreen> {
  late final ShopCustomerStore _store = ShopStores.customer(widget.shopId);

  /// On the top of the stack.
  bool _current = false;

  /// Whose badges were asked for last.
  ShopInbox? _asked;

  String get shopId => widget.shopId;

  @override
  void initState() {
    super.initState();
    _store.addListener(_customerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A showing: the account opened, or the page over it is going.
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && !_current) _askBadges();
    _current = current;
  }

  @override
  void dispose() {
    _store.removeListener(_customerChanged);
    super.dispose();
  }

  /// The stored customer is read, or another one is signed in.
  void _customerChanged() {
    if (_current && ShopStores.inbox(shopId) != _asked) _askBadges();
  }

  /// The badges of Messages and Reviews; what did not load leaves its own as it was.
  void _askBadges() {
    final inbox = _asked = ShopStores.inbox(shopId);
    if (inbox == null) return;
    inbox.groups().then<void>(
      (_) {},
      onError: (Object error) =>
          debugPrint('Shop: unread messages not known — ${error.runtimeType}'),
    );
    ShopStores.reviews(shopId)!.refresh().then<void>(
      (_) {},
      onError: (Object error) => debugPrint(
        'Shop: products to review not known — ${error.runtimeType}',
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
              title: ShopAccountScreen.titleText,
              onBack: () => Navigator.of(context).maybePop(),
              iconBuilder: shopIcon,
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) {
                final inbox = ShopStores.inbox(shopId);
                final reviews = ShopStores.reviews(shopId);
                return inbox == null || reviews == null
                    ? _account(context)
                    : ListenableBuilder(
                        listenable: Listenable.merge([inbox, reviews]),
                        builder: (context, _) => _account(
                          context,
                          unread: inbox.unread,
                          toReview: reviews.waiting.length,
                        ),
                      );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _account(BuildContext context, {int? unread, int? toReview}) {
    final store = _store;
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
              onEdit: () => ShopProfileScreen.open(context, shopId),
            ),
      onOrders: () => ShopOrdersScreen.open(context, shopId),
      onFavorites: () => ShopFavoritesScreen.open(context, shopId),
      onMessages: customer == null
          ? null
          : () => ShopMessagesScreen.open(context, shopId),
      messagesBadge: unread,
      onReviews: customer == null
          ? null
          : () => ShopReviewsScreen.open(context, shopId),
      reviewsBadge: toReview,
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
            label: ShopAccountScreen.logInText,
            onPressed: () => ShopLoginScreen.open(context, shopId),
          ),
        ),
        Expanded(child: screen),
      ],
    );
  }
}
