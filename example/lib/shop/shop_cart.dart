import 'package:flutter/material.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import '../demo_app.dart';
import 'shop.dart';
import 'shop_cart_store.dart';
import 'shop_product.dart';

/// Opens the shop's home: everything above it leaves the stack.
void openShopHome(BuildContext context) =>
    Navigator.of(context).popUntil((route) => route.isFirst);

/// The kit's state in the middle of what is left of the screen; it scrolls when the
/// room is short.
Widget shopFillState(Widget state) => LayoutBuilder(
  builder: (context, constraints) => SingleChildScrollView(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: constraints.maxHeight),
      child: Center(child: state),
    ),
  ),
);

/// "Total for N items:" over the cart's sum.
String shopCartCaption(int units) =>
    'Total for $units ${units == 1 ? 'item' : 'items'}:';

/// The cart of the demo shop, built from the kit: the Header, the title with "Select
/// all", the kit's cart items and its cart bar while something is selected. Everything
/// it shows comes from the shop's cart ([ShopStores.cart]); it never asks the server
/// for products. An empty cart shows the kit's state with a way back to shopping.
class ShopCartScreen extends StatefulWidget {
  const ShopCartScreen({super.key, required this.shopId});

  final String shopId;

  /// Opens the cart on top of the current screen.
  static void open(BuildContext context, String shopId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: DemoScreens.cart),
        builder: (_) => ShopCartScreen(shopId: shopId),
      ),
    );
  }

  @override
  State<ShopCartScreen> createState() => _ShopCartScreenState();
}

class _ShopCartScreenState extends State<ShopCartScreen> {
  /// Height of the rows of the title.
  static const double _rowHeight = 40;

  /// Measures the cart bar, so the list can scroll its last row up above it.
  final GlobalKey _bar = GlobalKey();
  double _barHeight = 0;

  ShopCartStore get _cart => ShopStores.cart(widget.shopId);
  ShopFavoritesStore get _favorites => ShopStores.favorites(widget.shopId);

  void _measureBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = _bar.currentContext?.size?.height ?? 0;
      if (height != _barHeight) setState(() => _barHeight = height);
    });
  }

  Future<void> _buy(Future<ShopPurchase?> purchase) async {
    final bought = await purchase;
    if (bought == null || !mounted) return;
    ShopOrderPlacedScreen.replace(context, widget.shopId);
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The cart button of the cart's own Header does nothing.
      header: ShopHeader(shopId: widget.shopId, onCart: () {}),
      body: ListenableBuilder(
        listenable: Listenable.merge([_cart, _favorites]),
        builder: (context, _) => _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final lines = _cart.lines;
    final title = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PersonalizationSpacing.paddingX,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PersonalizationSpacing.sm,
        children: [
          PersonalizationTitle(
            title: 'Cart',
            leading: Semantics(
              label: 'Back',
              button: true,
              excludeSemantics: true,
              child: PersonalizationButton(
                size: PersonalizationButtonSize.md,
                view: PersonalizationButtonView.ghost,
                iconStart: PersonalizationIcons.angleLargeLeft,
                iconBuilder: shopIcon,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          if (lines.isNotEmpty) _selectAllRow(),
        ],
      ),
    );
    if (lines.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          Expanded(
            child: shopFillState(
              PersonalizationState(
                icon: PersonalizationIcons.shoppingCart,
                message: 'There are no products in your cart yet.',
                actionText: 'Continue shopping',
                onAction: () => openShopHome(context),
                iconBuilder: shopIcon,
              ),
            ),
          ),
        ],
      );
    }
    final showBar = _cart.selectedLines.isNotEmpty;
    if (showBar) _measureBar();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title,
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    PersonalizationSpacing.paddingX,
                    PersonalizationSpacing.paddingY,
                    PersonalizationSpacing.paddingX,
                    PersonalizationSpacing.paddingY +
                        (showBar ? _barHeight : 0),
                  ),
                  itemCount: lines.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: PersonalizationSpacing.xl),
                  itemBuilder: (context, index) => _item(context, lines[index]),
                ),
              ),
              if (showBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: KeyedSubtree(key: _bar, child: _cartBar()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Select all" over the width, the trash of the selected lines at the end.
  Widget _selectAllRow() {
    final state = switch (_cart.selection) {
      ShopCartSelection.all => PersonalizationCheckboxState.checked,
      ShopCartSelection.some => PersonalizationCheckboxState.indeterminate,
      ShopCartSelection.none => PersonalizationCheckboxState.unchecked,
    };
    final anySelected = _cart.selection != ShopCartSelection.none;
    return SizedBox(
      height: _rowHeight,
      child: Row(
        spacing: PersonalizationSpacing.sm,
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: PersonalizationCheckboxWithLabel(
                label: 'Select all',
                state: state,
                onChanged: (_) => _cart.toggleAll(),
              ),
            ),
          ),
          Semantics(
            label: 'Remove the selected products',
            button: true,
            excludeSemantics: true,
            child: PersonalizationButton(
              size: PersonalizationButtonSize.md,
              view: PersonalizationButtonView.ghost,
              iconStart: PersonalizationIcons.trashCanAlt,
              iconBuilder: shopIcon,
              onPressed: anySelected ? _cart.removeSelected : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, ShopCartLine line) {
    final image = line.image;
    return PersonalizationCartItem(
      image: image == null ? null : NetworkImage(image),
      price: line.priceText,
      oldPrice: line.oldPriceText,
      name: line.name,
      selected: line.selected,
      onSelectedChanged: (selected) => _cart.setSelected(line.id, selected),
      isFavorite: _favorites.contains(line.id),
      onFavoriteChanged: (favorite) => _favorites.set(line.id, favorite),
      onRemove: () => _cart.remove(line.id),
      quantity: line.quantity,
      onQuantityChanged: (quantity) => _cart.setQuantity(line.id, quantity),
      actionText: 'Buy',
      onAction: () => _buy(_cart.buy([line.id])),
      onTap: () => ShopProductScreen.open(context, widget.shopId, line.id),
      iconBuilder: shopIcon,
    );
  }

  Widget _cartBar() {
    final cart = _cart;
    final total = cart.selectedTotal;
    final oldTotal = cart.selectedOldTotal;
    return PersonalizationCartBar(
      caption: shopCartCaption(cart.selectedUnits),
      total: formatShopPrice(total, cart.currency),
      oldTotal: oldTotal > total
          ? formatShopPrice(oldTotal, cart.currency)
          : null,
      actionText: 'Check out',
      onAction: () => _buy(cart.buySelected()),
    );
  }
}

/// "Thank you for your order": the kit's state under the Header. It takes the cart's
/// place in the stack; its button and back return home.
class ShopOrderPlacedScreen extends StatelessWidget {
  const ShopOrderPlacedScreen({super.key, required this.shopId});

  final String shopId;

  /// Puts the screen in place of the current one (the cart).
  static void replace(BuildContext context, String shopId) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: DemoScreens.orderPlaced),
        builder: (_) => ShopOrderPlacedScreen(shopId: shopId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) openShopHome(context);
      },
      child: ShopScaffold(
        header: ShopHeader(shopId: shopId),
        body: shopFillState(
          PersonalizationState(
            icon: PersonalizationIcons.checkCircle,
            view: PersonalizationStateView.success,
            title: 'Thank you for your order!',
            message:
                'Your order has been placed. We will check availability, '
                'pack it and hand it over for delivery.',
            actionText: 'Continue shopping',
            onAction: () => openShopHome(context),
            iconBuilder: shopIcon,
          ),
        ),
      ),
    );
  }
}
