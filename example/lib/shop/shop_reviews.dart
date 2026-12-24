import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart.dart';
import 'shop_cart_store.dart';
import 'shop_product.dart';

/// Reviews of the demo shop: the kit's reviews screen as it is, under the Header — the
/// reviews of the signed-in customer (`ShopReviews`), asked again on every showing. The
/// row of the products waiting for a review opens the form, "Start shopping" returns
/// home; the product of a review opens its page when it is the shop's, the stub's are
/// not. It leaves the stack with its customer ([ShopCustomerPage]). The kit's screen
/// reports `reviews` to popups v3 itself.
class ShopReviewsScreen extends StatelessWidget {
  const ShopReviewsScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the reviews of the signed-in customer over [context]'s page. Unnamed: the
  /// kit's screen reports its code itself.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopReviewsScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its list above the home indicator.
      body: ShopCustomerPage(
        shopId: shopId,
        builder: (context, _) {
          final reviews = ShopStores.reviews(shopId)!;
          return PersonalizationReviewsScreen(
            shopId: shopId,
            loader: reviews.page,
            onWaitingClick: () => ShopNewReviewScreen.open(context, shopId),
            onProductClick: reviews.backend.productsInShop
                ? (review) {
                    final product = reviews.productOf(review.id);
                    if (product == null) return;
                    ShopProductScreen.open(context, shopId, product);
                  }
                : null,
            onStartShopping: () => openShopHome(context),
            onBack: () => Navigator.of(context).maybePop(),
            onError: (error) =>
                debugPrint('Shop: reviews not loaded — ${error.runtimeType}'),
            iconBuilder: shopIcon,
          );
        },
      ),
    );
  }
}

/// A new review of the demo shop: the kit's form as it is, under the Header, for the
/// products waiting for one. There are no photos: the server's reviews have none. With
/// the last product reviewed the page closes. It leaves the stack with its customer. The
/// kit's screen reports `new_review` to popups v3 itself.
class ShopNewReviewScreen extends StatelessWidget {
  const ShopNewReviewScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the form over [context]'s page, unnamed as the reviews.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopNewReviewScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      header: ShopHeader(shopId: shopId, onAccount: () {}),
      // No safe area around: the kit's screen keeps its buttons above the home
      // indicator.
      body: ShopCustomerPage(
        shopId: shopId,
        builder: (context, _) {
          final reviews = ShopStores.reviews(shopId)!;
          return ListenableBuilder(
            listenable: reviews,
            builder: (context, _) => PersonalizationNewReviewScreen(
              shopId: shopId,
              items: reviews.waiting,
              submit: reviews.submit,
              onFinished: () => _close(context),
              onBack: () => Navigator.of(context).maybePop(),
              iconBuilder: shopIcon,
            ),
          );
        },
      ),
    );
  }

  /// This page only: another one may be over it by the time of the answer.
  static void _close(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }
}
