import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import '../demo_app.dart';
import 'shop.dart';
import 'shop_cart_store.dart';
import 'shop_facets.dart';
import 'shop_product.dart';
import 'shop_products.dart';
import 'shop_sort.dart';

/// Category screen of the demo shop: the kit's category screen as it is — the search
/// is on home. The kit loads, pages, filters and tracks the category view itself; its
/// back button walks the shop's stack, "Add to cart" sends the cart event with a toast,
/// a heart goes to the shop's favorites. The sort comes from the shop's picker — on
/// Flutter the kit keeps the sort button hidden until the native SDKs sort a category.
class ShopCategoryScreen extends StatefulWidget {
  const ShopCategoryScreen({
    super.key,
    required this.shopId,
    required this.categoryId,
    required this.name,
  });

  final String shopId;
  final String categoryId;

  /// The title: the category response carries no name, the list it was picked
  /// from does.
  final String name;

  /// Opens the category on top of the current screen.
  static void open(
    BuildContext context,
    String shopId,
    String categoryId,
    String name,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: DemoScreens.category),
        builder: (_) => ShopCategoryScreen(
          shopId: shopId,
          categoryId: categoryId,
          name: name,
        ),
      ),
    );
  }

  @override
  State<ShopCategoryScreen> createState() => _ShopCategoryScreenState();
}

class _ShopCategoryScreenState extends State<ShopCategoryScreen> {
  ShopSort _sort = ShopSort.relevance;

  Future<void> _pickSort() async {
    final sort = await pickShopSort(context, _sort);
    if (sort != null && mounted) setState(() => _sort = sort);
  }

  @override
  Widget build(BuildContext context) {
    final shopId = widget.shopId;
    final favorites = ShopStores.favorites(shopId);
    return ShopScaffold(
      header: ShopHeader(shopId: shopId),
      body: ShopResultsPage(
        child: ListenableBuilder(
          listenable: favorites,
          builder: (context, _) => PersonalizationCategoryScreen(
            shopId: shopId,
            categoryId: widget.categoryId,
            titleText: widget.name,
            sortBy: _sort.sortBy,
            sortDir: _sort.sortDir,
            productActionText: shopAddToCartText,
            emptyText: 'No products in this category yet.',
            errorText: shopErrorText,
            retryText: shopRetryText,
            onBack: () => Navigator.of(context).maybePop(),
            onSortTap: _pickSort,
            onProductTap: (product) =>
                ShopProductScreen.open(context, shopId, product.id),
            onProductAction: (product) => addToShopCart(
              context,
              shopId,
              ShopCartLine.fromListed(product),
            ),
            favoriteIds: favorites.ids,
            onFavoriteChanged: (product, favorite) =>
                favorites.set(shopCardOfListed(product), favorite),
            facetTitle: shopFacetTitle,
            facetValueTitle: shopFacetValueTitle,
            iconBuilder: shopIcon,
          ),
        ),
      ),
    );
  }
}
