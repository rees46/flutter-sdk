import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'shop.dart';
import 'shop_auth.dart';
import 'shop_cart.dart';
import 'shop_cart_store.dart';
import 'shop_product.dart';
import 'shop_reviews_store.dart';

/// Reviews of the demo shop: the kit's reviews screen as it is, under the Header — the
/// reviews of the signed-in customer (`ShopReviews`), asked again on every showing. The
/// row of the products waiting for a review opens the form — with none left it only
/// loads the list anew — and "Start shopping" returns home; the product of a review
/// opens its page when it is the shop's, the stub's are not. It leaves the stack with its
/// customer ([ShopCustomerPage]). The kit's screen reports `reviews` to popups v3 itself.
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
        builder: (context, _) =>
            _Reviews(shopId: shopId, reviews: ShopStores.reviews(shopId)!),
      ),
    );
  }
}

class _Reviews extends StatefulWidget {
  const _Reviews({required this.shopId, required this.reviews});

  final String shopId;
  final ShopReviews reviews;

  @override
  State<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends State<_Reviews> {
  /// Another one is another kit's screen: the list loads anew.
  int _list = 0;

  @override
  void initState() {
    super.initState();
    widget.reviews.addListener(_sent);
  }

  @override
  void dispose() {
    widget.reviews.removeListener(_sent);
    super.dispose();
  }

  /// A review is sent, or is not, with the form left already: no showing is to come to
  /// list it.
  void _sent() {
    if (!mounted || !widget.reviews.outdated) return;
    if (ModalRoute.of(context)?.isCurrent ?? true) setState(() => _list++);
  }

  void _openForm() {
    if (widget.reviews.waiting.isEmpty) {
      setState(() => _list++);
    } else {
      ShopNewReviewScreen.open(context, widget.shopId);
    }
  }

  void _openProduct(PersonalizationReviewRecord review) {
    final product = widget.reviews.productOf(review.id);
    if (product == null) return;
    ShopProductScreen.open(context, widget.shopId, product);
  }

  @override
  Widget build(BuildContext context) => PersonalizationReviewsScreen(
    key: ValueKey<int>(_list),
    shopId: widget.shopId,
    loader: widget.reviews.page,
    onWaitingClick: _openForm,
    onProductClick: widget.reviews.backend.productsInShop ? _openProduct : null,
    onStartShopping: () => openShopHome(context),
    onBack: () => Navigator.of(context).maybePop(),
    onError: (error) =>
        debugPrint('Shop: reviews not loaded — ${error.runtimeType}'),
    iconBuilder: shopIcon,
  );
}

/// A new review of the demo shop: the kit's form as it is, under the Header, for the
/// products waiting for one. There are no photos: the server's reviews have none. With
/// no product left to review the page closes, the review on its way sent first. It leaves
/// the stack with its customer. The kit's screen reports `new_review` to popups v3
/// itself.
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
        builder: (context, _) =>
            _NewReview(shopId: shopId, reviews: ShopStores.reviews(shopId)!),
      ),
    );
  }
}

class _NewReview extends StatefulWidget {
  const _NewReview({required this.shopId, required this.reviews});

  final String shopId;
  final ShopReviews reviews;

  @override
  State<_NewReview> createState() => _NewReviewState();
}

class _NewReviewState extends State<_NewReview> {
  /// The products while a review of this form is on its way: its own is still on the
  /// screen, the others have it as not waiting. `null` — none is.
  List<PersonalizationReviewItem>? _sending;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    widget.reviews.addListener(_closeWithNone);
    _closeWithNone();
  }

  @override
  void dispose() {
    widget.reviews.removeListener(_closeWithNone);
    super.dispose();
  }

  Future<PersonalizationReviewSubmitResult> _submit(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  ) async {
    _sending = widget.reviews.waiting;
    try {
      return await widget.reviews.submit(item, form);
    } finally {
      _sending = null;
      _closeWithNone();
    }
  }

  /// Nothing is left to review: the page closes, after the frame — the kit's screen
  /// says how the send ended first.
  void _closeWithNone() {
    if (_sending != null || !mounted) return;
    if (widget.reviews.waiting.isNotEmpty) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _close())
      ..scheduleFrame();
  }

  /// This page only: another one may be over it by the time of the answer.
  void _close() {
    if (_closed || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    _closed = true;
    final navigator = Navigator.of(context);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.reviews,
    builder: (context, _) => PersonalizationNewReviewScreen(
      shopId: widget.shopId,
      items: _sending ?? widget.reviews.waiting,
      submit: _submit,
      onBack: () => Navigator.of(context).maybePop(),
      iconBuilder: shopIcon,
    ),
  );
}
