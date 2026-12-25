import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:rees46_sdk/rees46_sdk.dart'
    hide Product, ProductCategory, ProductsListResponse;
import 'package:rees46_sdk/models.dart';

import '../demo_app.dart';
import 'shop.dart';
import 'shop_account.dart';
import 'shop_cart.dart';
import 'shop_cart_store.dart';
import 'shop_category.dart';
import 'shop_product.dart';
import 'shop_products.dart';
import 'shop_search_field.dart';

/// "Shop" — a demo shop built from the kit and the public SDK methods: the way a
/// host would integrate them. It is the home of the "Shop" tab (see `DemoTabs`) and
/// the whole app of `main_shop.dart`.
/// Home has the kit's Header with the account (favorites, subscriptions) and the cart, a
/// row with the search field and the popups menu, the shop's banners, the stories bar, the
/// recommender block and the top-level categories; a tap on the field turns home into the
/// instant search. From there the category, product, search, account, favorites,
/// subscriptions, cart and order screens go on the tab's own navigator, so they open under
/// the tab bar and back walks them in reverse. Every screen of the shop has the Header
/// instead of an app bar. "Add to cart" puts the product into the shop's cart, a heart into
/// the shop's favorites.
///
/// The Android, iOS and React Native demos build the same shop.
class ShopPane extends StatefulWidget {
  const ShopPane({super.key, required this.shopId});

  final String shopId;

  @override
  State<ShopPane> createState() => _ShopPaneState();
}

/// Height of a row of the categories group.
const double _categoryRowHeight = 52;

class _ShopPaneState extends State<ShopPane> {
  /// The search mode leaves before the cart opens from the Header.
  final GlobalKey<ShopSearchFieldState> _search =
      GlobalKey<ShopSearchFieldState>();

  /// Top-level categories; `null` while they load.
  List<ProductCategory>? _categories;
  Object? _categoriesError;

  /// Products of the recommender block: hidden, it takes no room, so its gap goes too.
  int _popularCount = 0;

  @override
  void initState() {
    super.initState();
    // Who is signed in is read at the start, so the account knows it when it opens.
    ShopStores.customer(widget.shopId);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      // The listing is only read for its categories, which come with it whatever
      // the page size: a few products are enough.
      final response = await REES46
          .getInstance(widget.shopId)
          .products
          .getList(request: const ProductsListRequest(limit: 10));
      if (mounted) setState(() => _categories = shopTopCategories(response));
    } catch (error) {
      if (mounted) setState(() => _categoriesError = error);
    }
  }

  void _retryCategories() {
    setState(() => _categoriesError = null);
    _loadCategories();
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return ShopScaffold(
      header: ShopHeader(
        shopId: widget.shopId,
        onCart: () {
          _search.currentState?.close();
          ShopCartScreen.open(context, widget.shopId);
        },
        onAccount: () {
          _search.currentState?.close();
          ShopAccountScreen.open(context, widget.shopId);
        },
      ),
      // Search mode puts the field with Cancel in place of the search row and the
      // panel under it; the Header stays.
      body: ShopSearchField(
        key: _search,
        shopId: widget.shopId,
        builder: (context, field, searching, search) => SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: safe.bottom + PersonalizationSpacing.xl4,
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PersonalizationSpacing.paddingX,
                ),
                child: searching
                    ? field
                    : Row(
                        children: [
                          // The field of the search mode, at rest: a tap starts
                          // the search there.
                          Expanded(
                            child: Semantics(
                              label: 'Search',
                              button: true,
                              excludeSemantics: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: search,
                                child: IgnorePointer(
                                  child: PersonalizationInputField(
                                    placeholder: 'Search',
                                    size: PersonalizationInputFieldSize.md,
                                    type: PersonalizationInputFieldType.search,
                                    iconBuilder: shopIcon,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: PersonalizationSpacing.md),
                          _ShopPopupsMenu(shopId: widget.shopId),
                        ],
                      ),
              ),
              // Offstage, not removed: the stories and the block keep what they loaded.
              Offstage(offstage: searching, child: _home(context, searching)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _home(BuildContext context, bool searching) {
    final shopId = widget.shopId;
    const side = EdgeInsets.symmetric(
      horizontal: PersonalizationSpacing.paddingX,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The shop's banner group: popups v3 as a part of the page, cards of the page's
        // width by their own design. The kit picks, draws and tracks them and handles the
        // taps. Its gaps come with the banners only: 12 above, and 12 more to the stories'
        // own 12 below. Offstage keeps the size of what it hides; the still tickers tell
        // the group that it is not on screen in the search mode, so no show is counted.
        TickerMode(
          enabled: !searching,
          child: _GapsWithContent(
            padding: side.copyWith(
              top: PersonalizationSpacing.lg,
              bottom: PersonalizationSpacing.xl3 - PersonalizationSpacing.lg,
            ),
            child: PersonalizationBannerGroup(
              code: shopBannerGroupCode,
              shopId: shopId,
            ),
          ),
        ),
        const SizedBox(height: PersonalizationSpacing.lg),
        // Collapses when the block is empty or fails. The bar runs edge to edge, its
        // covers start at the page's margin. A product of a story closes the viewer
        // and opens here. Over API v3: slides with a link have "Share", and the link
        // goes out in the demo scheme, which opens the campaign in the app. A button's
        // link to the game opens the game here.
        PersonalizationStoriesV3(
          apiV3Domain: demoStoriesApiV3Domain,
          shareUrlTransform: demoShareUrl,
          child: PersonalizationStories(
            code: shopStoriesCode,
            shopId: shopId,
            padding: side,
            promoCopiedText: shopPromoCopiedText,
            onLinkClick: demoStoriesLinkClick(shopId),
            onProductClick: (product) =>
                ShopProductScreen.open(context, shopId, product.id),
            iconBuilder: shopIcon,
          ),
        ),
        if (_popularCount > 0)
          const SizedBox(height: PersonalizationSpacing.xl3),
        // Title from the response; hidden until its products arrive. The card button
        // remembers the block as the source before the cart event goes out; the heart
        // goes to the shop's favorites. The block has its own margins of 16.
        ListenableBuilder(
          listenable: ShopStores.favorites(shopId),
          builder: (context, _) => PersonalizationRecommenderBlock(
            code: shopRecommenderCode,
            shopId: shopId,
            actionText: shopAddToCartText,
            onLoaded: (count) {
              if (mounted && _popularCount != count) {
                setState(() => _popularCount = count);
              }
            },
            onProductTap: (product) =>
                ShopProductScreen.open(context, shopId, product.id),
            onProductAction: (product) => addCardToShopCart(
              context,
              shopId,
              product,
              blockCode: shopRecommenderCode,
            ),
            favoriteIds: ShopStores.favorites(shopId).ids,
            onFavoriteChanged: ShopStores.favorites(shopId).set,
            iconBuilder: shopIcon,
          ),
        ),
        Padding(padding: side, child: _categoriesSection(context)),
      ],
    );
  }

  /// "Categories": the kit's title over a group of rows. Hidden whole while there
  /// are none; a failure shows the shop's retry in place of the group.
  Widget _categoriesSection(BuildContext context) {
    final categories = _categories;
    final Widget content;
    if (_categoriesError != null) {
      content = ShopRetry(onRetry: _retryCategories);
    } else if (categories == null) {
      content = const Center(child: PersonalizationLoader());
    } else if (categories.isEmpty) {
      return const SizedBox.shrink();
    } else {
      content = _ShopCategoryGroup(
        shopId: widget.shopId,
        categories: categories,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: PersonalizationSpacing.xl3),
        // The same title as the recommender block's.
        const PersonalizationTitle(title: 'Categories'),
        const SizedBox(height: PersonalizationSpacing.lg),
        content,
      ],
    );
  }
}

/// [padding] around [child] while the child has a height; an empty child takes no space
/// at all, its [padding] neither. The layout itself decides, so the gaps come and go in
/// the same frame as the content.
class _GapsWithContent extends SingleChildRenderObjectWidget {
  const _GapsWithContent({required this.padding, required super.child});

  final EdgeInsets padding;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGapsWithContent(padding);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGapsWithContent renderObject,
  ) => renderObject.padding = padding;
}

class _RenderGapsWithContent extends RenderShiftedBox {
  _RenderGapsWithContent(this._padding) : super(null);

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints.deflate(_padding), parentUsesSize: true);
    final empty = child.size.height == 0;
    (child.parentData! as BoxParentData).offset = empty
        ? Offset.zero
        : _padding.topLeft;
    size = constraints.constrain(
      empty ? Size.zero : _padding.inflateSize(child.size),
    );
  }
}

/// "Show popup" of the header: a menu of the demo's popups v3 ([demoManualPopups]) on
/// the kit's floating surface, under the button and level with its right edge. The
/// picked one is shown by hand — no trigger, screens or frequency, and with the
/// automatic presentation off too.
class _ShopPopupsMenu extends StatelessWidget {
  const _ShopPopupsMenu({required this.shopId});

  final String shopId;

  /// The menu's surface over the page.
  static const double _elevation = 8;

  Future<void> _open(BuildContext context) async {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final left = button.localToGlobal(Offset.zero, ancestor: overlay).dx;
    final top =
        button
            .localToGlobal(
              button.size.bottomLeft(Offset.zero),
              ancestor: overlay,
            )
            .dy +
        PersonalizationSpacing.md;
    // A line under the button: the menu opens below it, on the side with more room.
    final under = Rect.fromLTWH(left, top, button.size.width, 0);
    final id = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(under, Offset.zero & overlay.size),
      color: colors.backgroundFloat,
      shadowColor: colors.shadowHeavy,
      elevation: _elevation,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(theme.radius.xl2),
      ),
      items: [
        for (final popup in demoManualPopups)
          PopupMenuItem<int>(
            value: popup.id,
            child: Text(
              popup.label,
              style: shopTextStyle(
                context,
                PersonalizationTypography.baseDefault,
                colors.textPrimary,
              ),
            ),
          ),
      ],
    );
    if (id == null) return;
    try {
      await REES46.getInstance(shopId).popups.show(id);
    } catch (error) {
      debugPrint('Shop: popup $id not shown — $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShopRoundButton(
      icon: PersonalizationIcons.rosette,
      label: 'Show popup',
      onPressed: () => _open(context),
    );
  }
}

/// Categories as one group on the kit's card: the kit's category rows, a hairline
/// between them, the whole row opens its category.
class _ShopCategoryGroup extends StatelessWidget {
  const _ShopCategoryGroup({required this.shopId, required this.categories});

  final String shopId;
  final List<ProductCategory> categories;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(theme.radius.card),
      child: ColoredBox(
        color: colors.backgroundCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, category) in categories.indexed) ...[
              if (index > 0)
                SizedBox(
                  height: 1,
                  child: ColoredBox(color: colors.lineGenericSubtle),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => ShopCategoryScreen.open(
                  context,
                  shopId,
                  category.id,
                  category.name ?? '',
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: _categoryRowHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PersonalizationSpacing.paddingX,
                    ),
                    child: Center(
                      child: PersonalizationSuggestionRow(
                        kind: PersonalizationSuggestionKind.category,
                        title: category.name ?? '',
                        iconBuilder: shopIcon,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens a stories "Share" link over the shop, as its home stories would: over API v3,
/// a story's product opens on the product page, a button's link to the game the game.
/// `false` — not a stories link.
bool openShopStoriesLink(BuildContext context, String url, String shopId) =>
    PersonalizationStories.handleLink(
      context,
      url,
      shopId: shopId,
      promoCopiedText: shopPromoCopiedText,
      onLinkClick: demoStoriesLinkClick(shopId),
      onProductClick: (product) =>
          ShopProductScreen.open(context, shopId, product.id),
      onError: (error) =>
          PersonalizationToast.show(context, 'Stories link error: $error'),
      iconBuilder: shopIcon,
      apiV3Domain: demoStoriesApiV3Domain,
      shareUrlTransform: demoShareUrl,
    );
