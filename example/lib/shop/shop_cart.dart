import 'dart:async';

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
  PersonalizationFavorites get _favorites =>
      ShopStores.favorites(widget.shopId);

  /// The line whose quantity is being typed, and what is in its field so far: the
  /// cart takes it when the editing ends, in one go.
  String? _editing;
  final Map<String, int> _typed = <String, int>{};

  /// Order placed is on its way in: the cart keeps what it showed, so the bought lines
  /// leaving never show an empty cart under it.
  bool _leaving = false;
  Widget? _shown;

  /// Ends the typing of a quantity: the keyboard goes and the typed number goes into
  /// the cart (clamped there to 1…999), with one cart event.
  void _endEditing() {
    FocusManager.instance.primaryFocus?.unfocus();
    _commitTyped();
  }

  void _commitTyped() {
    final typed = Map<String, int>.of(_typed);
    _typed.clear();
    _editing = null;
    for (final MapEntry(key: id, value: quantity) in typed.entries) {
      _cart.setQuantity(id, quantity);
    }
  }

  /// A tap outside the field being typed in ends the typing.
  void _onPointerDown(PointerDownEvent event) {
    if (_editing == null) return;
    final field = FocusManager.instance.primaryFocus?.context
        ?.findRenderObject();
    if (field is RenderBox && field.attached) {
      final rect = field.localToGlobal(Offset.zero) & field.size;
      if (rect.contains(event.position)) return;
    }
    _endEditing();
  }

  void _measureBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = _bar.currentContext?.size?.height ?? 0;
      if (height != _barHeight) setState(() => _barHeight = height);
    });
  }

  /// "Buy" and "Check out": the typing ends first, so the typed quantity is bought;
  /// then Order placed comes in and only after it the bought lines leave the cart.
  void _buy(Iterable<String> Function() ids) {
    _endEditing();
    final bought = ids().toList();
    if (bought.isEmpty) return;
    setState(() => _leaving = true);
    ShopOrderPlacedScreen.replace(context, widget.shopId);
    unawaited(_cart.buy(bought));
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
      // The cart button of the cart's own Header does nothing.
      header: ShopHeader(shopId: widget.shopId, onCart: () {}),
      body: Listener(
        onPointerDown: _onPointerDown,
        child: ListenableBuilder(
          listenable: Listenable.merge([_cart, _favorites]),
          builder: (context, _) {
            final shown = _shown;
            if (_leaving && shown != null) return shown;
            return _shown = _content(context);
          },
        ),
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
    // The bar goes while the keyboard is up: the row being typed in stays in view.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showBar = _cart.selectedLines.isNotEmpty && !keyboard;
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
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  // The bar covers the safe area itself; without it the list keeps
                  // its last row clear of the home indicator.
                  padding: EdgeInsets.fromLTRB(
                    PersonalizationSpacing.paddingX,
                    PersonalizationSpacing.paddingY,
                    PersonalizationSpacing.paddingX,
                    PersonalizationSpacing.paddingY +
                        (showBar
                            ? _barHeight
                            : MediaQuery.paddingOf(context).bottom),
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
            enabled: anySelected,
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
    // Hears the focus of the row's quantity field: typing is held until it ends.
    return Focus(
      key: ValueKey<String>(line.id),
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) {
          setState(() => _editing = line.id);
        } else if (_editing == line.id) {
          setState(_commitTyped);
        }
      },
      child: _row(context, line, image),
    );
  }

  Widget _row(BuildContext context, ShopCartLine line, String? image) {
    return PersonalizationCartItem(
      image: image == null ? null : NetworkImage(image),
      price: line.priceText,
      oldPrice: line.oldPriceText,
      name: line.name,
      selected: line.selected,
      onSelectedChanged: (selected) => _cart.setSelected(line.id, selected),
      isFavorite: _favorites.contains(line.id),
      onFavoriteChanged: (favorite) => _favorites.set(line.card, favorite),
      onRemove: () => _cart.remove(line.id),
      // No maximum on the field: a typed number reaches the cart, which clamps it
      // to 1…999 when the typing ends (the field would drop it otherwise).
      quantity: _typed[line.id] ?? line.quantity,
      onQuantityChanged: (quantity) {
        if (_editing == line.id) {
          setState(() => _typed[line.id] = quantity);
        } else {
          _cart.setQuantity(line.id, quantity);
        }
      },
      actionText: 'Buy',
      onAction: () => _buy(() => [line.id]),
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
      onAction: () =>
          _buy(() => [for (final line in cart.selectedLines) line.id]),
    );
  }
}

/// "Thank you for your order": the kit's state under the Header. It comes in over the
/// cart and sits right above Home; its button and back (the system back, the iOS
/// swipe) return home.
class ShopOrderPlacedScreen extends StatelessWidget {
  const ShopOrderPlacedScreen({super.key, required this.shopId});

  final String shopId;

  /// Puts the screen over the cart and drops every page between it and Home: the
  /// cart stays drawn under it until it is in, then goes with the rest.
  static void replace(BuildContext context, String shopId) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: DemoScreens.orderPlaced),
        builder: (_) => ShopOrderPlacedScreen(shopId: shopId),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopScaffold(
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
    );
  }
}
