import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'app_theme_mode.dart';
import 'demo_app.dart';
import 'shop/shop_auth.dart';
import 'shop/shop_inbox.dart';
import 'shop/shop_reviews_store.dart';
import 'stories_polls_demo.dart';

part 'ui_kit_cards.dart';

/// "UI Kit" tab (see `DemoTabs`) — the design system, one exhibit per component.
///
/// "Components" walks through the primitives in every size, view and state the
/// design file defines; "Blocks" shows the compositions built from them
/// (the live recommender block of the demo shop, product cards, products blocks,
/// instant search, the catalogue, the filters screen, in-app popups, the toast,
/// the loyalty card, the account screen, the orders, the messages on the demo's stub of
/// mailings, the reviews and the form of a new one on its stub, the sign-in and the registration on its stub of codes);
/// "Cards" shows the cards of a cart, orders, messages, a profile, a product and its
/// reviews, by group;
/// "Search" runs the two data-bound search widgets against the demo shop: the
/// instant search field, and the results screen it opens on submit;
/// "Stories" shows the Stories V2 components one by one, a sample viewer that runs
/// offline and the live stories block of the demo shop twice: on the old API, and on the
/// stories API v3 (its own `apiV3Domain`) with the "Share" button; a field opens a
/// "Share" link.
/// Mirror of the Android `UiKitPane` / iOS `UIKitShowcaseViewController` /
/// React Native `UiKitPane`.
///
/// The kit does not draw SVG itself: every icon comes back through an
/// `iconBuilder`, rendered here with flutter_svg. Product data is static and
/// images are plain [ImageProvider]s — the kit does not fetch or format
/// anything.
class UiKitPane extends StatelessWidget {
  const UiKitPane({super.key, required this.shopId});

  /// Shop the data-bound widgets of the Blocks, Search and Stories tabs resolve
  /// their SDK instance by.
  final String shopId;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('UI Kit'),
          actions: const <Widget>[_AppearanceSwitch()],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Components'),
              Tab(text: 'Blocks'),
              Tab(text: 'Cards'),
              Tab(text: 'Search'),
              Tab(text: 'Stories'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _Showcase(exhibits: _componentExhibits),
            _Showcase(exhibits: _blockExhibits(shopId)),
            _Showcase(exhibits: _cardExhibits),
            _SearchFlow(shopId: shopId),
            _Showcase(exhibits: _storyExhibits(shopId)),
          ],
        ),
      ),
    );
  }
}

/// Switch cycling the app between the system scheme, light and dark.
///
/// It writes to [appThemeMode], which [MaterialApp] listens to, so the whole
/// demo repaints — the kit's components included, since their palette comes
/// from the theme extension attached to each [ThemeData].
class _AppearanceSwitch extends StatelessWidget {
  const _AppearanceSwitch();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (context, mode, _) => TextButton(
        onPressed: () => appThemeMode.value = nextThemeMode(mode),
        child: Text(themeModeLabel(mode)),
      ),
    );
  }
}

/// The search flow as a host would wire it: the instant search field resolves the SDK by
/// shopId and searches on its own; submitting a phrase swaps it for the results screen,
/// whose back button returns. Taps on products and categories only show a snackbar —
/// navigation is the host's.
class _SearchFlow extends StatefulWidget {
  const _SearchFlow({required this.shopId});

  final String shopId;

  @override
  State<_SearchFlow> createState() => _SearchFlowState();
}

class _SearchFlowState extends State<_SearchFlow> {
  String? _query;
  String? _sortBy;
  String? _sortDir;

  void _say(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final query = _query;
    if (query == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: PersonalizationInstantSearchField(
          shopId: widget.shopId,
          placeholder: 'Search',
          cancelText: 'Cancel',
          recentLabel: 'Recent searches',
          clearText: 'Clear',
          moreText: 'more',
          categoriesLabel: 'Categories',
          productsLabel: 'Products',
          onSubmit: (text) => setState(() => _query = text),
          onProductTap: (product) => _say('Product: ${product.name}'),
          onCategoryTap: (category) => _say('Category: ${category.name}'),
          onError: (error) => _say('Search error: $error'),
          iconBuilder: _icon,
        ),
      );
    }
    return PersonalizationSearchResultsScreen(
      shopId: widget.shopId,
      query: query,
      sortBy: _sortBy,
      sortDir: _sortDir,
      productActionText: 'Add to cart',
      onBack: () => setState(() => _query = null),
      onProductTap: (product) => _say('Product: ${product.name}'),
      onProductAction: (product) => _say('Add to cart: ${product.name}'),
      // No sort picker in the design file: cycle relevance → price ↑ → price ↓ on tap.
      onSortTap: () => setState(() {
        if (_sortBy == null) {
          _sortBy = 'price';
          _sortDir = 'asc';
        } else if (_sortDir == 'asc') {
          _sortDir = 'desc';
        } else {
          _sortBy = null;
          _sortDir = null;
        }
      }),
      onError: (error) => _say('Search error: $error'),
      iconBuilder: _icon,
    );
  }
}

class _Exhibit {
  const _Exhibit(this.title, this.build) : wide = false;

  /// An exhibit across the whole width: blocks of products have their own margins.
  const _Exhibit.wide(this.title, this.build) : wide = true;

  final String title;
  final WidgetBuilder build;
  final bool wide;
}

class _Showcase extends StatelessWidget {
  const _Showcase({required this.exhibits});

  final List<_Exhibit> exhibits;

  @override
  Widget build(BuildContext context) {
    final caption = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    const side = EdgeInsets.symmetric(horizontal: 16);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
      itemCount: exhibits.length,
      separatorBuilder: (_, _) => const SizedBox(height: 24),
      itemBuilder: (context, index) {
        final exhibit = exhibits[index];
        final content = exhibit.build(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: side,
              child: Text(exhibit.title, style: caption),
            ),
            if (!exhibit.wide) const SizedBox(height: 8),
            if (exhibit.wide)
              content
            else
              Padding(
                padding: side,
                child: Align(alignment: Alignment.topLeft, child: content),
              ),
          ],
        );
      },
    );
  }
}

// --- Exhibits ---------------------------------------------------------------

final List<_Exhibit> _componentExhibits = [
  _Exhibit('Button — LG / MD / SM, primary · secondary · ghost', (context) {
    return _Column(
      children: [
        for (final size in PersonalizationButtonSize.values)
          _ScrollRow(
            children: [
              PersonalizationButton(
                label: 'Primary',
                size: size,
                view: PersonalizationButtonView.primary,
                onPressed: () {},
              ),
              PersonalizationButton(
                label: 'Secondary',
                size: size,
                view: PersonalizationButtonView.secondary,
                onPressed: () {},
              ),
              PersonalizationButton(
                label: 'Ghost',
                size: size,
                view: PersonalizationButtonView.ghost,
                onPressed: () {},
              ),
            ],
          ),
      ],
    );
  }),
  _Exhibit('Button — icons and disabled', (context) {
    return _ScrollRow(
      children: [
        PersonalizationButton(
          label: 'Filters',
          size: PersonalizationButtonSize.md,
          iconStart: PersonalizationIcons.equalizerHorizontal,
          iconBuilder: _icon,
          onPressed: () {},
        ),
        PersonalizationButton(
          label: 'Sort',
          size: PersonalizationButtonSize.md,
          view: PersonalizationButtonView.secondary,
          iconEnd: PersonalizationIcons.arrowsUpDown,
          iconBuilder: _icon,
          onPressed: () {},
        ),
        PersonalizationButton(
          size: PersonalizationButtonSize.md,
          view: PersonalizationButtonView.ghost,
          iconStart: PersonalizationIcons.copy,
          iconBuilder: _icon,
          onPressed: () {},
        ),
        const PersonalizationButton(
          label: 'Disabled',
          size: PersonalizationButtonSize.md,
        ),
      ],
    );
  }),
  _Exhibit('Button — icon only: 48, 40 and 32, every view, rounded', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final size in PersonalizationButtonSize.values)
          _Row(
            children: [
              for (final view in PersonalizationButtonView.values)
                PersonalizationButton(
                  size: size,
                  view: view,
                  iconStart: PersonalizationIcons.copy,
                  iconBuilder: _icon,
                  onPressed: () {},
                ),
              PersonalizationButton(
                size: size,
                view: PersonalizationButtonView.secondary,
                rounded: true,
                iconStart: PersonalizationIcons.crossLarge,
                iconBuilder: _icon,
                onPressed: () {},
              ),
              PersonalizationButton(
                size: size,
                iconStart: PersonalizationIcons.copy,
                iconBuilder: _icon,
              ),
            ],
          ),
      ],
    );
  }),
  _Exhibit('Button Group — icons and text, MD and SM, primary and secondary', (
    context,
  ) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final view in PersonalizationButtonGroupView.values)
          for (final size in PersonalizationButtonGroupSize.values)
            _ScrollRow(
              children: [
                _ButtonGroupExhibit(size: size, view: view),
                _ButtonGroupExhibit(size: size, view: view, text: true),
              ],
            ),
      ],
    );
  }),
  _Exhibit('Input Field — search LG, input MD, select SM, disabled', (context) {
    return _Column(
      children: [
        PersonalizationInputField(
          size: PersonalizationInputFieldSize.lg,
          type: PersonalizationInputFieldType.search,
          placeholder: 'Search',
          iconBuilder: _icon,
        ),
        PersonalizationInputField(
          size: PersonalizationInputFieldSize.md,
          type: PersonalizationInputFieldType.input,
          controller: TextEditingController(text: 'Running shoes'),
          iconBuilder: _icon,
        ),
        PersonalizationInputField(
          size: PersonalizationInputFieldSize.sm,
          type: PersonalizationInputFieldType.select,
          controller: TextEditingController(text: 'Size 42'),
          iconBuilder: _icon,
          onSelectTap: () {},
        ),
        for (final type in PersonalizationInputFieldType.values)
          PersonalizationInputField(
            size: PersonalizationInputFieldSize.md,
            type: type,
            controller: TextEditingController(
              text: type == PersonalizationInputFieldType.number
                  ? '1'
                  : 'Disabled',
            ),
            enabled: false,
            iconBuilder: _icon,
          ),
      ],
    );
  }),
  _Exhibit('Input Field — number (1 to 10) and password, LG / MD / SM', (
    context,
  ) {
    return _Column(
      children: [
        for (final size in PersonalizationInputFieldSize.values) ...[
          PersonalizationInputField(
            size: size,
            type: PersonalizationInputFieldType.number,
            controller: TextEditingController(text: '1'),
            min: 1,
            max: 10,
            iconBuilder: _icon,
          ),
          PersonalizationInputField(
            size: size,
            type: PersonalizationInputFieldType.password,
            controller: TextEditingController(text: 'password'),
            iconBuilder: _icon,
          ),
        ],
      ],
    );
  }),
  _Exhibit('Input Field — label and message: default, danger, disabled', (
    context,
  ) {
    return _Column(
      children: [
        for (final size in PersonalizationInputFieldSize.values)
          PersonalizationInputField(
            size: size,
            type: PersonalizationInputFieldType.input,
            label: 'Email',
            message: 'We send the code here',
            placeholder: 'name@shop.com',
            iconBuilder: _icon,
          ),
        for (final type in PersonalizationInputFieldType.values)
          PersonalizationInputField(
            size: PersonalizationInputFieldSize.md,
            type: type,
            label: 'Danger, ${type.name}',
            message: 'Check the value',
            danger: true,
            controller: TextEditingController(text: '1'),
            iconBuilder: _icon,
          ),
        PersonalizationInputField(
          size: PersonalizationInputFieldSize.md,
          type: PersonalizationInputFieldType.input,
          label: 'Disabled',
          message: 'Not available now',
          placeholder: 'Value',
          enabled: false,
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit(
    'Code Field — empty; typed; with the error; 4 digits in one group (a full '
    'code shows a toast)',
    (context) => const _CodeFieldExhibit(),
  ),
  _Exhibit('Field Label, Field Message — LG / MD / SM', (context) {
    return _Column(
      children: [
        for (final state in PersonalizationFieldState.values)
          _ScrollRow(
            children: [
              for (final size in PersonalizationInputFieldSize.values) ...[
                PersonalizationFieldLabel(
                  text: 'Label',
                  size: size,
                  state: state,
                ),
                PersonalizationFieldMessage(
                  text: 'Message',
                  size: size,
                  state: state,
                ),
              ],
            ],
          ),
      ],
    );
  }),
  _Exhibit(
    'Toggle — MD and SM: on, off, disabled',
    (context) => _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final size in PersonalizationToggleSize.values)
          _Row(
            children: [
              for (final checked in [true, false])
                _Keep<bool>(
                  initial: checked,
                  builder: (value, set) => PersonalizationToggle(
                    checked: value,
                    size: size,
                    semanticLabel: 'Notifications',
                    onChanged: set,
                  ),
                ),
              for (final checked in [true, false])
                PersonalizationToggle(
                  checked: checked,
                  size: size,
                  disabled: true,
                ),
            ],
          ),
      ],
    ),
  ),
  _Exhibit('Radio — off, on, disabled', (context) {
    return const _Row(
      children: [
        PersonalizationRadio(),
        PersonalizationRadio(checked: true),
        PersonalizationRadio(disabled: true),
        PersonalizationRadio(checked: true, disabled: true),
      ],
    );
  }),
  _Exhibit('Radio with Label — MD and SM: off, on, disabled', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final size in PersonalizationRadioWithLabelSize.values)
          for (final disabled in [false, true])
            _Row(
              children: [
                for (final checked in [false, true])
                  PersonalizationRadioWithLabel(
                    label: disabled ? 'Disabled' : 'Label',
                    size: size,
                    checked: checked,
                    disabled: disabled,
                  ),
              ],
            ),
      ],
    );
  }),
  _Exhibit('Radio Group — one choice, MD and SM, with a disabled item', (
    context,
  ) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final size in PersonalizationRadioWithLabelSize.values)
          _Keep<String>(
            initial: 'courier',
            builder: (value, set) => PersonalizationRadioGroup(
              size: size,
              semanticLabel: 'Delivery',
              value: value,
              onChanged: set,
              items: const [
                PersonalizationRadioGroupItem(id: 'courier', title: 'Courier'),
                PersonalizationRadioGroupItem(
                  id: 'pickup',
                  title: 'Pickup point',
                ),
                PersonalizationRadioGroupItem(
                  id: 'post',
                  title: 'Post',
                  disabled: true,
                ),
              ],
            ),
          ),
      ],
    );
  }),
  _Exhibit('Title — plain, with trailing action, with leading back', (context) {
    return _Column(
      children: [
        const PersonalizationTitle(title: 'Recommended for you'),
        PersonalizationTitle(
          title: 'Recently viewed',
          trailing: PersonalizationButton(
            label: 'Show all',
            size: PersonalizationButtonSize.sm,
            view: PersonalizationButtonView.ghost,
            iconEnd: PersonalizationIcons.angleLargeRight,
            iconBuilder: _icon,
            onPressed: () {},
          ),
        ),
        PersonalizationTitle(
          title: 'Sneakers',
          leading: PersonalizationButton(
            size: PersonalizationButtonSize.sm,
            view: PersonalizationButtonView.ghost,
            iconStart: PersonalizationIcons.arrowLeft,
            iconBuilder: _icon,
            onPressed: () {},
          ),
        ),
      ],
    );
  }),
  _Exhibit('Page Title — back, actions, close; with details', (context) {
    return _Column(
      children: [
        PersonalizationPageTitle(
          title: 'Orders',
          onBack: () {},
          onClose: () {},
          actions: const [_ButtonGroupExhibit()],
          iconBuilder: _icon,
        ),
        PersonalizationPageTitle(
          title: 'Subscriptions',
          onBack: () {},
          iconBuilder: _icon,
        ),
        PersonalizationPageTitle.details(
          title: 'Support',
          description: 'Online',
          initials: 'AV',
          onBack: () {},
          onClose: () {},
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Section Title — plain, with "Show all"', (context) {
    return _Column(
      children: [
        const PersonalizationSectionTitle(title: 'About the product'),
        PersonalizationSectionTitle(
          title: 'Reviews',
          showAllText: 'Show all',
          onShowAll: () {},
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit(
    'Message Date',
    (context) => const PersonalizationMessageDate(label: '20 December 2026'),
  ),
  _Exhibit('Header — with everything; without the cart', (context) {
    return _Column(
      children: [
        _Keep<int>(
          initial: 5,
          builder: (count, set) => PersonalizationHeader(
            title: 'Demo Store',
            cartCount: count,
            onMenu: () => set(0),
            onCart: () => set(count + 1),
            onAccount: () {},
            iconBuilder: _icon,
          ),
        ),
        PersonalizationHeader(
          title: 'Demo Store',
          showCart: false,
          onMenu: () {},
          onAccount: () {},
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit(
    'Drawer — the catalog menu; the same full screen',
    (context) => _Column(
      children: [
        SizedBox(height: 420, child: _drawer(() {})),
        PersonalizationButton(
          label: 'Open full screen',
          size: PersonalizationButtonSize.md,
          view: PersonalizationButtonView.secondary,
          onPressed: () => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (context) =>
                  Scaffold(body: _drawer(() => Navigator.of(context).pop())),
            ),
          ),
        ),
      ],
    ),
  ),
  _Exhibit('Menu Item — icon, badge, chevron', (context) {
    return _Column(
      children: [
        PersonalizationMenuItem(
          label: 'Orders',
          icon: PersonalizationIcons.bags,
          badge: '3',
          onPressed: () {},
          iconBuilder: _icon,
        ),
        PersonalizationMenuItem(
          label: 'Messages',
          icon: PersonalizationIcons.messageCenter,
          onPressed: () {},
          iconBuilder: _icon,
        ),
        PersonalizationMenuItem(
          label: 'Sign out',
          icon: PersonalizationIcons.logOut,
          showChevron: false,
          onPressed: () {},
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Dropdown — under a button; a long one; the menu itself', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ScrollRow(
          children: [
            _DropdownExhibit(items: _dropdownItems(5)),
            _DropdownExhibit(items: _dropdownItems(40), initial: 24),
          ],
        ),
        SizedBox(
          width: 173,
          child: PersonalizationDropdownMenu(
            items: const [
              PersonalizationDropdownItem(label: 'Selected'),
              PersonalizationDropdownItem(label: 'Menuitem'),
              PersonalizationDropdownItem(label: 'Disabled', enabled: false),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
            iconBuilder: _icon,
          ),
        ),
      ],
    );
  }),
  _Exhibit('Link — text action next to a field or a label', (context) {
    return _Row(
      children: [
        PersonalizationLink(label: 'Cancel', onTap: () {}),
        PersonalizationLink(label: 'Clear', onTap: () {}),
      ],
    );
  }),
  _Exhibit(
    'Search Results Title',
    (context) => const _SearchResultsTitleExhibit(),
  ),
  _Exhibit('Search Results Title — of a category, the arrow of subcategories', (
    context,
  ) {
    return _SearchResultsTitleExhibit(
      onSubcategories: () =>
          PersonalizationToast.show(context, 'Subcategories'),
    );
  }),
  _Exhibit('Accordion — collapsed with count, expanded', (context) {
    return _Column(
      children: [
        PersonalizationAccordion(label: 'Brand', count: 12, iconBuilder: _icon),
        PersonalizationAccordion(
          label: 'Size',
          expanded: true,
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit(
    'List Label',
    (context) => const PersonalizationListLabel(label: 'Popular categories'),
  ),
  _Exhibit('Badge — six views, LG / MD / SM', (context) {
    return _Column(
      children: [
        for (final size in PersonalizationBadgeSize.values.reversed)
          _ScrollRow(
            children: [
              for (final view in PersonalizationBadgeView.values)
                PersonalizationBadge(label: '5', size: size, view: view),
            ],
          ),
        const _ScrollRow(
          children: [
            PersonalizationBadge(label: 'New'),
            PersonalizationBadge(
              label: '-15%',
              size: PersonalizationBadgeSize.md,
              view: PersonalizationBadgeView.danger,
            ),
          ],
        ),
      ],
    );
  }),
  _Exhibit('Status — five views, LG / MD / SM; without a label', (context) {
    return _Column(
      children: [
        for (final size in PersonalizationStatusSize.values)
          _ScrollRow(
            children: [
              for (final view in PersonalizationStatusView.values)
                PersonalizationStatus(label: view.name, view: view, size: size),
            ],
          ),
        _Row(
          children: [
            for (final view in PersonalizationStatusView.values)
              PersonalizationStatus(
                label: view.name,
                view: view,
                showLabel: false,
              ),
          ],
        ),
      ],
    );
  }),
  _Exhibit('Avatar — initials and an image, LG / MD / SM; five views', (
    context,
  ) {
    return _Column(
      children: [
        _Row(
          children: [
            for (final view in PersonalizationAvatarView.values)
              PersonalizationAvatar(
                initials: 'AV',
                size: PersonalizationAvatarSize.sm,
                view: view,
              ),
          ],
        ),
        for (final image in [null, _image('pegasus')])
          _Row(
            children: [
              for (final size in PersonalizationAvatarSize.values)
                PersonalizationAvatar(initials: 'AV', image: image, size: size),
            ],
          ),
      ],
    );
  }),
  _Exhibit('Tag — primary with remove, secondary', (context) {
    return _Row(
      children: [
        PersonalizationTag(label: 'Nike', onRemove: () {}, iconBuilder: _icon),
        PersonalizationTag(
          label: 'Size 42',
          view: PersonalizationTagView.secondary,
          onRemove: () {},
          iconBuilder: _icon,
        ),
        const PersonalizationTag(
          label: 'Running',
          view: PersonalizationTagView.secondary,
        ),
      ],
    );
  }),
  _Exhibit(
    'Checkbox — unchecked, checked, indeterminate, disabled; with label',
    (context) {
      return _Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Row(
            children: [
              for (final disabled in [false, true])
                for (final state in PersonalizationCheckboxState.values)
                  PersonalizationCheckbox(state: state, disabled: disabled),
            ],
          ),
          for (final size in PersonalizationCheckboxWithLabelSize.values) ...[
            _Keep<PersonalizationCheckboxState>(
              initial: PersonalizationCheckboxState.checked,
              builder: (state, set) => PersonalizationCheckboxWithLabel(
                label: 'In stock only, ${size.name.toUpperCase()}',
                state: state,
                size: size,
                onChanged: set,
              ),
            ),
            for (final state in [
              PersonalizationCheckboxState.unchecked,
              PersonalizationCheckboxState.checked,
            ])
              PersonalizationCheckboxWithLabel(
                label: 'Disabled',
                state: state,
                size: size,
                disabled: true,
              ),
          ],
        ],
      );
    },
  ),
  _Exhibit('Dots — bar and round (on dark too), Count, Rating', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PersonalizationDots(count: 5, selectedIndex: 1),
        const PersonalizationDots(
          count: 5,
          selectedIndex: 1,
          view: PersonalizationDotsView.round,
        ),
        const ColoredBox(
          color: Colors.black,
          child: PersonalizationDots(count: 5, selectedIndex: 1, onDark: true),
        ),
        const ColoredBox(
          color: Colors.black,
          child: PersonalizationDots(
            count: 5,
            selectedIndex: 1,
            onDark: true,
            view: PersonalizationDotsView.round,
          ),
        ),
        const PersonalizationCount(
          prefix: 'Showing',
          shown: 12,
          separator: 'of',
          total: 128,
        ),
        PersonalizationRating(value: '4.7', reviews: 128, iconBuilder: _icon),
        PersonalizationRating(value: '0', reviews: 0, iconBuilder: _icon),
      ],
    );
  }),
  _Exhibit('Rating Full — with reviews and without', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PersonalizationRatingFull(
          value: '4.7',
          stars: 4.7,
          reviews: 257,
          iconBuilder: _icon,
        ),
        PersonalizationRatingFull(
          value: '0',
          stars: 0,
          reviews: 0,
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Review Stars — LG / MD / SM, 0 to 5; editable by tap and drag', (
    context,
  ) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final size in PersonalizationReviewStarsSize.values)
          _ScrollRow(
            children: [
              for (final value in [5.0, 3.0, 0.0])
                PersonalizationReviewStars(
                  value: value,
                  size: size,
                  iconBuilder: _icon,
                ),
            ],
          ),
        _Keep<int>(
          initial: 3,
          builder: (value, set) => PersonalizationReviewStars(
            value: value.toDouble(),
            size: PersonalizationReviewStarsSize.lg,
            semanticLabel: 'Your rating',
            onChanged: set,
            iconBuilder: _icon,
          ),
        ),
      ],
    );
  }),
  _Exhibit('Loader, Pinned Badge, Heart Badge (empty, checked, MD, LG)', (
    context,
  ) {
    return _Row(
      children: [
        const PersonalizationLoader(),
        PersonalizationPinnedBadge(iconBuilder: _icon),
        for (final size in PersonalizationHeartBadgeSize.values)
          for (final checked in [false, true])
            _Keep<bool>(
              initial: checked,
              builder: (value, set) => PersonalizationHeartBadge(
                size: size,
                checked: value,
                onChanged: set,
              ),
            ),
      ],
    );
  }),
  _Exhibit('Progress Bar — 0, 25, 50 and 100 %', (context) {
    return const _Column(
      children: [
        PersonalizationProgressBar(value: 0),
        PersonalizationProgressBar(value: 0.25),
        PersonalizationProgressBar(value: 0.5),
        PersonalizationProgressBar(value: 1),
      ],
    );
  }),
  _Exhibit('Product Image — 1:1, 4:3, 3:4', (context) {
    return _Row(
      children: [
        for (final (index, aspect)
            in PersonalizationProductImageAspect.values.indexed)
          SizedBox(
            width: 104,
            child: PersonalizationProductImage(
              aspect: aspect,
              image: _products[index].image,
            ),
          ),
      ],
    );
  }),
  _Exhibit(
    'Empty State — with the magnifier of empty results',
    (context) => const PersonalizationEmptyState(
      message: 'No results for your request.',
      showIcon: true,
      iconBuilder: _icon,
    ),
  ),
  _Exhibit('State — success with an action; neutral', (context) {
    return _Column(
      children: [
        PersonalizationState(
          icon: PersonalizationIcons.checkCircle,
          view: PersonalizationStateView.success,
          title: 'Order placed',
          message: 'We will call you to confirm it',
          actionText: 'My orders',
          onAction: () {},
          iconBuilder: _icon,
        ),
        const PersonalizationState(
          icon: PersonalizationIcons.star,
          title: 'No reviews yet',
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Modal Bar, Alert Bar — dark in both themes', (context) {
    return _Column(
      children: [
        PersonalizationModalBar(
          children: [
            Expanded(
              child: Builder(
                builder: (context) => Text(
                  '3 filters',
                  style: PersonalizationTypography.baseDefault.copyWith(
                    color: PersonalizationTheme.of(
                      context,
                    ).colors.textSecondary,
                  ),
                ),
              ),
            ),
            PersonalizationButton(
              label: 'Reset',
              size: PersonalizationButtonSize.md,
              view: PersonalizationButtonView.secondary,
              onPressed: () {},
            ),
          ],
        ),
        PersonalizationAlertBar(
          text:
              'Leave at least one channel, or we will not be able to tell you '
              'about the delivery',
          onClose: () {},
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Barcode — Code 128', (context) {
    // The barcode brings no background of its own: scanners want white in
    // either theme, so it sits on a white box, as it does on the loyalty card.
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(PersonalizationRadius.lg),
        ),
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: PersonalizationBarcode(code: _loyaltyCardNumber),
        ),
      ),
    );
  }),
  _Exhibit('Icons — the full set, 24 dp', (context) {
    final color = PersonalizationTheme.of(context).colors.textPrimary;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final asset in PersonalizationIcons.all)
          _icon(context, asset, 24, color),
      ],
    );
  }),
];

List<_Exhibit> _blockExhibits(String shopId) => [
  _Exhibit.wide(
    'Recommender Block — live block $_recommenderCode (demo shop), carousel; '
    'Reload goes past the cache',
    (context) => _LiveRecommender(
      shopId: shopId,
      layout: PersonalizationProductsLayout.carousel,
    ),
  ),
  _Exhibit.wide(
    'Recommender Block — the same code as a grid of four: one request serves '
    'both blocks',
    (context) => _LiveRecommender(
      shopId: shopId,
      layout: PersonalizationProductsLayout.grid,
      limit: 4,
    ),
  ),
  _Exhibit('Product Card — carousel, grid, list', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 220,
          child: _card(PersonalizationProductCardType.carousel, _products[0]),
        ),
        SizedBox(
          width: 161,
          child: _card(PersonalizationProductCardType.grid, _products[1]),
        ),
        _card(PersonalizationProductCardType.list, _products[2]),
      ],
    );
  }),
  _Exhibit('Product Card — with a heart: carousel, grid, list', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, (type, width)) in [
          (PersonalizationProductCardType.carousel, 220.0),
          (PersonalizationProductCardType.grid, 161.0),
          (PersonalizationProductCardType.list, null),
        ].indexed)
          _Keep<bool>(
            initial: index == 1,
            builder: (favorite, set) => SizedBox(
              width: width,
              child: _card(
                type,
                _products[index],
                isFavorite: favorite,
                onFavoriteChanged: set,
              ),
            ),
          ),
      ],
    );
  }),
  _Exhibit.wide('Products Block — hearts of the host\'s set', (context) {
    return _Keep<Set<String>>(
      initial: const {'2'},
      builder: (ids, set) => PersonalizationProductsBlock(
        title: 'Favourites',
        products: _products,
        favoriteIds: ids,
        onFavoriteChanged: (product, isFavorite) => set(
          isFavorite ? {...ids, product.id} : ids.difference({product.id}),
        ),
        onProductTap: (product) =>
            PersonalizationToast.show(context, product.name),
        iconBuilder: _icon,
      ),
    );
  }),
  _Exhibit('Product Card — image 4:3, 1:1, 3:4 (carousel and list)', (context) {
    const aspects = [
      PersonalizationProductImageAspect.landscape,
      PersonalizationProductImageAspect.square,
      PersonalizationProductImageAspect.portrait,
    ];
    return _Column(
      children: [
        _ScrollRow(
          children: [
            for (final (index, aspect) in aspects.indexed)
              SizedBox(
                width: 220,
                child: _card(
                  PersonalizationProductCardType.carousel,
                  _products[index + 3],
                  aspect: aspect,
                ),
              ),
          ],
        ),
        for (final (index, aspect) in aspects.indexed)
          _card(
            PersonalizationProductCardType.list,
            _products[index + 3],
            aspect: aspect,
          ),
      ],
    );
  }),
  _Exhibit.wide('Products Block — carousel, products from the host', (context) {
    return _productsBlock(
      PersonalizationProductsLayout.carousel,
      'Recommended for you',
      _products,
    );
  }),
  _Exhibit.wide('Products Block — grid, products from the host', (context) {
    return _productsBlock(
      PersonalizationProductsLayout.grid,
      'Similar products',
      _products.take(4).toList(),
    );
  }),
  _Exhibit.wide('Products Block — list, products from the host', (context) {
    return _productsBlock(
      PersonalizationProductsLayout.list,
      'Recently viewed',
      _products.take(3).toList(),
    );
  }),
  _Exhibit(
    'Instant Search — recent searches',
    (context) => const _InstantSearchExhibit(),
  ),
  _Exhibit(
    'Instant Search — typing, matches in bold',
    (context) => const _InstantSearchExhibit(typing: true),
  ),
  _Exhibit(
    'Instant Search — with images',
    (context) => const _InstantSearchExhibit(images: true),
  ),
  _Exhibit(
    'Catalog — header, grid ⇄ list, count, load more',
    (context) => const _CatalogExhibit(),
  ),
  _Exhibit(
    'Catalog — empty state, kit default: no icon builder, the kit draws the magnifier',
    (context) => const PersonalizationCatalog(
      header: _SearchResultsTitleExhibit(count: 0),
      products: [],
      emptyText: 'No results for your request.',
      // Inside the showcase's scroll: laid out whole, no scrolling of its own.
      scrollable: false,
    ),
  ),
  _Exhibit(
    'Filters — range, checkbox lists with show more, reset / apply',
    (context) => _filters(),
  ),
  _Exhibit(
    'In App Popup — image, one button',
    (context) => _inAppPopup(context, PersonalizationInAppPopupView.image),
  ),
  _Exhibit(
    'In App Popup — image background, both buttons',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.imageBackground,
      closeText: 'Not now',
    ),
  ),
  _Exhibit(
    'In App Popup — text only, close button with text',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.text,
      closeText: 'Maybe later',
    ),
  ),
  _Exhibit(
    'In App Popup — icon, no buttons (cross only)',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.icon,
      actionText: null,
    ),
  ),
  _Exhibit(
    'In App Popup — icon, kit default: no icon builder, the kit draws the shield',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.icon,
      kitIcons: true,
    ),
  ),
  _Exhibit(
    'In App Popup, fullscreen — image',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.image,
      fullscreen: true,
    ),
  ),
  _Exhibit(
    'In App Popup, fullscreen — image background, both buttons',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.imageBackground,
      closeText: 'Not now',
      fullscreen: true,
    ),
  ),
  _Exhibit(
    'In App Popup, fullscreen — text only',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.text,
      fullscreen: true,
    ),
  ),
  _Exhibit(
    'In App Popup, fullscreen — icon',
    (context) => _inAppPopup(
      context,
      PersonalizationInAppPopupView.icon,
      fullscreen: true,
    ),
  ),
  _Exhibit('Toast — top and bottom', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PersonalizationToast(text: 'Copied'),
        _ScrollRow(
          children: [
            PersonalizationButton(
              label: 'Show at the bottom',
              size: PersonalizationButtonSize.md,
              view: PersonalizationButtonView.secondary,
              onPressed: () => PersonalizationToast.show(context, 'Copied'),
            ),
            PersonalizationButton(
              label: 'Show at the top',
              size: PersonalizationButtonSize.md,
              view: PersonalizationButtonView.secondary,
              onPressed: () => PersonalizationToast.show(
                context,
                'Code copied to clipboard',
                position: PersonalizationToastPosition.top,
              ),
            ),
          ],
        ),
      ],
    );
  }),
  _Exhibit(
    'Loyalty Card — light, stamps 0 of 5',
    (context) => _loyaltyCard(context, stamps: 0),
  ),
  _Exhibit(
    'Loyalty Card — brand colour, stamps 4 of 5',
    (context) => _loyaltyCard(context, stamps: 4, brand: true),
  ),
  _Exhibit.wide(
    'Account screen — the mock-up: profile, loyalty card, every item, badges '
    '2 and 33 (a tap shows a toast)',
    _accountScreen,
  ),
  _Exhibit.wide(
    'Orders screen — the mock-up: 2 current and 3 finished orders, Rate '
    'products (a tap shows a toast)',
    _ordersScreen,
  ),
  _Exhibit.wide(
    'Login screen — the demo\'s stub of codes, no network: any 6 digits sign '
    'in, 000000 is a wrong code (the result shows a toast)',
    _loginScreen,
  ),
  _Exhibit.wide(
    'Registration screen — the same stub; Continue of the success shows the '
    'form in a toast',
    _registrationScreen,
  ),
  _Exhibit.wide(
    'Personal info screen — the mock-up: the phone verified, the e-mail not, '
    'Confirm e-mail shows a toast; Save answers ok in half a second',
    _profileScreen,
  ),
  _Exhibit.wide(
    'Order screen — finished: totals with Paid, Repeat and Return (a tap shows '
    'a toast)',
    (context) => _orderScreen(context, _receivedOrder, cancel: false),
  ),
  _Exhibit.wide(
    'Order screen — current: totals with To pay, Repeat and Cancel (a tap '
    'shows a toast)',
    (context) => _orderScreen(context, _expectedOrder, cancel: true),
  ),
  _Exhibit.wide(
    'Messages — the demo\'s stub of mailings, no network: the button in the '
    'title marks all as read (a tap shows a toast)',
    (_) => const _MessagesExhibit(),
  ),
  _Exhibit.wide(
    'Message group — 48 messages by pages of 20, the newest at the bottom; '
    'scroll up for the older ones',
    (_) => const _MessageGroupExhibit(),
  ),
  _Exhibit.wide(
    'Reviews — the demo\'s stub, no network: 12 reviews by pages of 10, 3 products '
    'waiting for one',
    (_) => const _ReviewsExhibit(),
  ),
  _Exhibit.wide(
    'New review — from product to product, with up to 5 photos; nothing is sent',
    (_) => const _NewReviewExhibit(),
  ),
];

/// The recommender block the demo shop serves (api.rees46.ru).
const String _recommenderCode = 'e6249bb15043644bf25b135006149962';

/// A live [PersonalizationRecommenderBlock] of the demo shop with a caption of what it
/// reported: how many products it shows, or the error. The block takes no space
/// until its products arrive; "Reload" asks for them again past the cache.
class _LiveRecommender extends StatefulWidget {
  const _LiveRecommender({
    required this.shopId,
    required this.layout,
    this.limit,
  });

  final String shopId;
  final PersonalizationProductsLayout layout;
  final int? limit;

  @override
  State<_LiveRecommender> createState() => _LiveRecommenderState();
}

class _LiveRecommenderState extends State<_LiveRecommender> {
  final PersonalizationRecommenderBlockController _controller =
      PersonalizationRecommenderBlockController();
  String _status = 'Loading…';

  void _report(String status) {
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final caption = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 16),
            Expanded(child: Text(_status, style: caption)),
            PersonalizationButton(
              label: 'Reload',
              size: PersonalizationButtonSize.sm,
              view: PersonalizationButtonView.secondary,
              onPressed: () {
                _report('Reloading…');
                _controller.reload();
              },
            ),
            const SizedBox(width: 16),
          ],
        ),
        PersonalizationRecommenderBlock(
          code: _recommenderCode,
          shopId: widget.shopId,
          controller: _controller,
          layout: widget.layout,
          limit: widget.limit,
          actionText: 'Add to cart',
          showAllText: 'Show all',
          onShowAll: () => PersonalizationToast.show(context, 'Show all'),
          onProductTap: (product) => PersonalizationToast.show(
            context,
            'Product: ${product.name} — ${product.deeplink ?? product.url}',
          ),
          onProductAction: (product) => PersonalizationToast.show(
            context,
            'Add to cart: ${product.name}',
          ),
          onLoaded: (count) => _report(
            count == 0
                ? 'onLoaded(0): the block is hidden'
                : 'onLoaded($count)',
          ),
          onError: (error) => _report('onError: $error'),
          iconBuilder: _icon,
        ),
      ],
    );
  }
}

/// The Stories V2 block the demo shop serves.
const String _storiesCode = '115bd0b67cf5989a1b60c841790b2af6';

/// Opens a stories "Share" link over API v3 ([demoStoriesApiV3Domain]) — from the link
/// field and from the demo's deep links; a button's link to the game opens the game.
/// `false` — not a stories link (no `r46_stories`).
bool openStoriesLink(
  BuildContext context,
  String url, {
  required String shopId,
}) => PersonalizationStories.handleLink(
  context,
  url,
  shopId: shopId,
  promoCopiedText: 'Code copied to clipboard',
  onLinkClick: demoStoriesLinkClick(shopId),
  onProductClick: (product) =>
      PersonalizationToast.show(context, 'Product: ${product.name}'),
  onError: (error) => _snack(context, 'Stories link error: $error'),
  iconBuilder: _icon,
  shareUrlTransform: demoShareUrl,
  apiV3Domain: demoStoriesApiV3Domain,
);

/// A "Share" link of the live block: campaign 40 from its second slide (37). The link
/// field starts empty, so a pasted link is never mixed up with it; "Sample link" puts
/// it in.
const String _storiesSampleLink =
    'https://demo.rees46.ru/?r46_stories=$_storiesCode&r46_story=40&r46_slide=37';

/// End of the timer exhibits: fixed on first use, so a rebuild does not restart them.
final DateTime _timerEnd = DateTime.now().add(
  const Duration(days: 2, hours: 18, minutes: 33, seconds: 24),
);

/// Drives the live block from the buttons under it.
final PersonalizationStoriesController _storiesController =
    PersonalizationStoriesController();

List<_Exhibit> _storyExhibits(String shopId) => [
  _Exhibit(
    'Stories V2 — live block $_storiesCode (demo shop) on the old API: no '
    '"Share" button; links open in the system browser. Seen slides survive a '
    'restart.',
    (context) => PersonalizationStories(
      code: _storiesCode,
      shopId: shopId,
      controller: _storiesController,
      padding: EdgeInsets.zero,
      promoCopiedText: 'Code copied to clipboard',
      onProductClick: (product) =>
          PersonalizationToast.show(context, 'Product: ${product.name}'),
      onError: (error) => _snack(context, 'Stories error: $error'),
      iconBuilder: _icon,
    ),
  ),
  _Exhibit(
    'Stories V2 with Sharing — the same block over API v3 '
    '($demoStoriesApiV3Domain): slides with a link have "Share" left of the cross; '
    'the link is shared with the demo scheme ($demoLinkScheme://), which opens '
    'the slide in this app',
    (context) => PersonalizationStoriesV3(
      apiV3Domain: demoStoriesApiV3Domain,
      shareUrlTransform: demoShareUrl,
      child: PersonalizationStories(
        code: _storiesCode,
        shopId: shopId,
        padding: EdgeInsets.zero,
        promoCopiedText: 'Code copied to clipboard',
        onProductClick: (product) =>
            PersonalizationToast.show(context, 'Product: ${product.name}'),
        onError: (error) => _snack(context, 'Stories error: $error'),
        iconBuilder: _icon,
      ),
    ),
  ),
  _Exhibit(
    'Stories link — paste a "Share" link (https:// or $demoLinkScheme://) and open '
    'it with PersonalizationStories.handleLink; "Sample link" fills in campaign 40 '
    'from its second slide. Links in the $demoLinkScheme:// scheme open the app '
    'too; App Links / Universal Links are not set up',
    (context) => _StoriesLinkExhibit(shopId: shopId),
  ),
  _Exhibit(
    'Stories V2 — programmatic control of the first block: open the second story, pause and '
    'resume it after 3 s, reload the block, show the block without the bar',
    (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        PersonalizationButton(
          label: 'Open #2, pause at 3 s',
          size: PersonalizationButtonSize.sm,
          onPressed: () {
            _storiesController.open(1);
            Future<void>.delayed(const Duration(seconds: 3), () {
              _storiesController.pause();
              Future<void>.delayed(
                const Duration(seconds: 3),
                _storiesController.resume,
              );
            });
          },
        ),
        PersonalizationButton(
          label: 'Reload',
          size: PersonalizationButtonSize.sm,
          view: PersonalizationButtonView.secondary,
          onPressed: _storiesController.reload,
        ),
        PersonalizationButton(
          label: 'Show without bar',
          size: PersonalizationButtonSize.sm,
          view: PersonalizationButtonView.secondary,
          onPressed: () => PersonalizationStories.show(
            context,
            code: _storiesCode,
            shopId: shopId,
            promoCopiedText: 'Code copied to clipboard',
            onError: (error) => _snack(context, 'Stories error: $error'),
            iconBuilder: _icon,
          ),
        ),
      ],
    ),
  ),
  _Exhibit(
    'Story Viewer — sample block, offline: price, promo code, discount, a product '
    'with the promo code of its text block (SOUND10), a product video with buttons, carousel and sound, a fitted photo on its letterbox, '
    'text blocks with a promo code, a failed photo with Retry, and a GIF: an 8 s '
    'dial on a 5 s slide plays its whole loop and stops while held, its cover '
    'stays on the first frame',
    (context) {
      final stories = _sampleStories((file) => 'assets/uikit/$file');
      return PersonalizationStoriesBar(
        padding: EdgeInsets.zero,
        items: [
          for (final story in stories)
            PersonalizationStoryItem(
              id: story.id,
              label: story.name,
              image: _FirstFrameAsset(story.avatar),
              segments: story.slides.length,
            ),
        ],
        onItemTap: (item) => _openSampleStories(
          context,
          index: stories.indexWhere((story) => story.id == item.id),
        ),
        iconBuilder: _icon,
      );
    },
  ),
  _Exhibit(
    'Stories V2 polls (offline) — every poll kind on its slide over API v3 with a fake '
    'transport: answers take 0.6 s, the text poll fails once, choices get results',
    (context) => Align(
      alignment: Alignment.centerLeft,
      child: PersonalizationButton(
        key: const Key('stories-polls-open'),
        label: 'Open',
        size: PersonalizationButtonSize.sm,
        onPressed: () => openStoriesPollsDemo(context, iconBuilder: _icon),
      ),
    ),
  ),
  _Exhibit('Story Cover — default, pinned, viewed, skeleton', (context) {
    return _ScrollRow(
      children: [
        PersonalizationStoryCover(image: _image('jacket')),
        PersonalizationStoryCover(
          image: _image('jacket'),
          pinned: true,
          iconBuilder: _icon,
        ),
        PersonalizationStoryCover(
          image: _image('jacket'),
          state: PersonalizationStoryCoverState.viewed,
        ),
        const PersonalizationStoryCover(
          state: PersonalizationStoryCoverState.skeleton,
        ),
      ],
    );
  }),
  _Exhibit(
    'Story Cover — segments lit by index: slides 1, 2 / 2, 4 seen; pinned with '
    '1 seen; viewed; pinned and viewed (a plain warning ring)',
    (context) {
      return _ScrollRow(
        children: [
          PersonalizationStoryCover(
            image: _image('sneakers'),
            segments: 5,
            seenSegments: const {0, 1},
          ),
          PersonalizationStoryCover(
            image: _image('sneakers'),
            segments: 5,
            seenSegments: const {1, 3},
          ),
          PersonalizationStoryCover(
            image: _image('sneakers'),
            pinned: true,
            segments: 5,
            seenSegments: const {0},
            iconBuilder: _icon,
          ),
          PersonalizationStoryCover(
            image: _image('sneakers'),
            state: PersonalizationStoryCoverState.viewed,
            segments: 5,
            seenSegments: const {0, 1, 2, 3, 4},
          ),
          PersonalizationStoryCover(
            image: _image('sneakers'),
            state: PersonalizationStoryCoverState.viewed,
            pinned: true,
            segments: 5,
            seenSegments: const {0, 1, 2, 3, 4},
            iconBuilder: _icon,
          ),
        ],
      );
    },
  ),
  _Exhibit('Story Preview and Stories Bar — pinned, default, viewed', (
    context,
  ) {
    return PersonalizationStoriesBar(
      padding: EdgeInsets.zero,
      items: [
        PersonalizationStoryItem(
          id: '1',
          label: 'Pinned',
          image: _image('watch'),
          pinned: true,
          segments: 3,
        ),
        PersonalizationStoryItem(
          id: '2',
          label: 'Default',
          image: _image('headphones'),
          segments: 4,
          seenSegments: const {0},
        ),
        PersonalizationStoryItem(
          id: '3',
          label: 'Viewed',
          image: _image('backpack'),
          viewed: true,
        ),
        PersonalizationStoryItem(
          id: '4',
          label: 'A label too long for one line takes two, then an ellipsis',
          image: _image('bottle'),
        ),
      ],
      onItemTap: (item) => _snack(context, 'Story: ${item.label}'),
      iconBuilder: _icon,
    );
  }),
  _Exhibit(
    'Stories Bar — loading',
    (context) => const PersonalizationStoriesBar(
      loading: true,
      padding: EdgeInsets.zero,
    ),
  ),
  _Exhibit(
    'Story Progress — 5 slides, the second at 40%',
    (context) =>
        const PersonalizationStoryProgress(count: 5, current: 1, progress: 0.4),
  ),
  _Exhibit('Story Navigation — progress and the cross', (context) {
    return PersonalizationStoryNavigation(
      count: 5,
      current: 1,
      progress: 0.4,
      onClose: () => _snack(context, 'Close'),
      iconBuilder: _icon,
    );
  }),
  _Exhibit('Story Price — price, discount, promo code, long promo code', (
    context,
  ) {
    return _Column(
      children: [
        const PersonalizationStoryPrice(
          price: '1 190 900 ₽',
          oldPrice: '245 000 ₽',
        ),
        const PersonalizationStoryPrice(
          type: PersonalizationStoryPriceType.discount,
          price: '1 190 900 ₽',
          oldPrice: '245 000 ₽',
          discount: '10%',
        ),
        PersonalizationStoryPrice(
          type: PersonalizationStoryPriceType.promoCode,
          price: '1 190 900 ₽',
          oldPrice: '245 000 ₽',
          promoCode: 'PROMO',
          iconBuilder: _icon,
        ),
        PersonalizationStoryPrice(
          type: PersonalizationStoryPriceType.promoCode,
          price: '1 190 900 ₽',
          oldPrice: '245 000 ₽',
          promoCode: 'YAGODA-MALINA',
          copiedText: 'Code copied to clipboard',
          onPromoCopied: (code) => _snack(context, 'Copied: $code'),
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Story Timer — merged and separate', (context) {
    return _Column(
      children: [
        PersonalizationStoryTimer(endTime: _timerEnd),
        PersonalizationStoryTimer(
          endTime: _timerEnd,
          view: PersonalizationStoryTimerView.separate,
        ),
      ],
    );
  }),
  _Exhibit(
    'Story Text Block — solid large / medium / small, transparent; '
    'on a media slide (dark tokens)',
    (context) => _OnMediaSlide(
      child: _Column(
        children: [
          const PersonalizationStoryTextBlock(
            text: 'Open eat dear winding belonging.',
            size: PersonalizationStoryTextSize.large,
            background: Color(0xFF16AE13),
          ),
          PersonalizationStoryTextBlock(
            text: 'Open eat dear winding belonging though differed stand left.',
            background: PersonalizationColors.light.semanticWarning,
          ),
          PersonalizationStoryTextBlock(
            text: 'Open eat dear winding belonging though differed stand left.',
            size: PersonalizationStoryTextSize.small,
            background: PersonalizationColors.light.semanticInfo,
          ),
          const PersonalizationStoryTextBlock(
            text: 'Open eat dear winding belonging.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  ),
  _Exhibit(
    'Story Used Products — collapsed with the sound button, expanded',
    (context) => _OnMediaSlide(
      padding: EdgeInsets.zero,
      child: _Column(
        children: [
          const _SoundedUsedProducts(),
          PersonalizationStoryUsedProducts(
            products: _products.take(4).toList(),
            showText: 'Used products',
            hideText: 'Hide products',
            initiallyExpanded: true,
            onProductTap: (product) =>
                _snack(context, 'Product: ${product.name}'),
            iconBuilder: _icon,
          ),
        ],
      ),
    ),
  ),
  _Exhibit('Badge "Sale!" — LG warning, as on the Action slides', (context) {
    return const _Row(children: [PersonalizationBadge(label: 'Sale!')]);
  }),
];

/// A stand-in for a media slide: a photo under the kit's dark tokens, the way the
/// viewer renders image and video slides.
class _OnMediaSlide extends StatelessWidget {
  const _OnMediaSlide({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return PersonalizationBrightness(
      brightness: Brightness.dark,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PersonalizationRadius.xl2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: _image('jacket'),
              fit: BoxFit.cover,
              colorFilter: const ColorFilter.mode(
                Color(0x66000000),
                BlendMode.darken,
              ),
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Collapsed used products with a working mute toggle at the start of the row.
class _SoundedUsedProducts extends StatefulWidget {
  const _SoundedUsedProducts();

  @override
  State<_SoundedUsedProducts> createState() => _SoundedUsedProductsState();
}

class _SoundedUsedProductsState extends State<_SoundedUsedProducts> {
  bool _muted = true;

  @override
  Widget build(BuildContext context) {
    return PersonalizationStoryUsedProducts(
      products: _products.take(4).toList(),
      showText: 'Used products',
      hideText: 'Hide products',
      leading: PersonalizationStorySoundButton(
        muted: _muted,
        onPressed: () => setState(() => _muted = !_muted),
        iconBuilder: _icon,
      ),
      iconBuilder: _icon,
    );
  }
}

/// Where a picture of the sample block lives: its file under `assets/uikit/`.
typedef _SampleUrl = String Function(String file);

/// The pictures of the sample stories ship with the app and reach the viewer over a
/// loopback HTTP server: the viewer takes no imageProvider, so they go through the
/// SDK's own loader. Only that loader plays a GIF slide and stretches the slide to one
/// loop of it — a host imageProvider takes a GIF over, and its slide keeps the server
/// duration.
final Future<String> _sampleServer = _serveSampleAssets();

Future<String> _serveSampleAssets() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final response = request.response;
    try {
      final data = await rootBundle.load('assets/uikit${request.uri.path}');
      response.add(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  });
  return 'http://${server.address.address}:${server.port}';
}

/// A sample bar cover the way the SDK draws covers by default: a GIF stays on its
/// first frame. The sample bar is the host here, so the host draws its covers.
@immutable
class _FirstFrameAsset extends ImageProvider<_FirstFrameAsset> {
  const _FirstFrameAsset(this.asset);

  final String asset;

  @override
  Future<_FirstFrameAsset> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_FirstFrameAsset>(this);

  @override
  ImageStreamCompleter loadImage(
    _FirstFrameAsset key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    final codec = await decode(await rootBundle.loadBuffer(asset));
    final frame = await codec.getNextFrame();
    codec.dispose();
    return ImageInfo(image: frame.image);
  }

  @override
  bool operator ==(Object other) =>
      other is _FirstFrameAsset && other.asset == asset;

  @override
  int get hashCode => asset.hashCode;
}

Map<String, dynamic> _sampleProductSlide(
  String id,
  Map<String, dynamic> product, {
  Map<String, dynamic>? textBlock,
}) => {
  'id': id,
  'duration': 6,
  'type': '',
  'elements': [
    ?textBlock,
    {'type': 'button', 'title': 'More info', 'link': 'https://example.com'},
    {'type': 'product', 'item': product},
  ],
};

/// Stories in the server's shape, so the sample runs through the same parsing as
/// the live block: product slides of every price kind, a media slide with text
/// blocks, a button and used products, and a GIF slide.
List<Story> _sampleStories(_SampleUrl url) => StoriesBlock.fromJson({
  'id': 'sample',
  'stories': [
    {
      'id': 'products',
      'name': 'Products',
      'avatar': url('headphones.jpg'),
      'slides': [
        _sampleProductSlide('price', {
          'id': 'h1',
          'brand': 'Sony',
          'name': 'Wireless over-ear headphones, noise cancelling',
          'picture': url('headphones.jpg'),
          'price': 299,
          'price_formatted': r'299 $',
          'oldprice': 349,
          'oldprice_formatted': r'349 $',
          'url': 'https://example.com/headphones',
        }),
        _sampleProductSlide('promo', {
          'id': 'w1',
          'brand': 'Garmin',
          'name': 'GPS running watch',
          'picture': url('watch.jpg'),
          'price': 449,
          'price_formatted': r'449 $',
          'oldprice': 499,
          'oldprice_formatted': r'499 $',
          'promocode': 'YAGODA-MALINA',
          'price_with_promocode_formatted': r'399 $',
          'url': 'https://example.com/watch',
        }),
        _sampleProductSlide('discount', {
          'id': 's1',
          'brand': 'Nike',
          'name': 'Air Zoom Pegasus 41 running shoes',
          'picture': url('pegasus.jpg'),
          'price': 140,
          'price_formatted': r'140 $',
          'oldprice': 165,
          'oldprice_formatted': r'165 $',
          'discount_percent': 12.5,
          'url': 'https://example.com/pegasus',
        }),
        // The product has no promo code of its own: the card shows the code of the
        // slide's text block, and the text block itself is not drawn.
        _sampleProductSlide(
          'text-promo',
          {
            'id': 'g1',
            'brand': 'Ray-Ban',
            'name': 'Wayfarer sunglasses',
            'picture': url('sunglasses.jpg'),
            'price': 159,
            'price_formatted': r'159 $',
            'url': 'https://example.com/sunglasses',
          },
          textBlock: {
            'type': 'text_block',
            'text_input': 'Your promo code SOUND10',
            'promocode': 'SOUND10',
            'font_size': 20,
            'y_offset': 10,
          },
        ),
        // A product over a video: every slide button, the used products and the
        // sound toggle; the video streams once and then plays from the disk cache.
        {
          'id': 'video',
          'duration': 10,
          'type': 'video',
          'background': _sampleVideo,
          'background_color': '#1E3A5F',
          'elements': [
            {
              'type': 'button',
              'title': 'Buy now',
              'link': 'https://example.com',
            },
            {'type': 'button', 'title': 'Open the product'},
            {
              'type': 'product',
              'title': 'Your code',
              'item': {
                'id': 'b1',
                'brand': 'Osprey',
                'name': 'Daylite backpack',
                'picture': url('backpack.jpg'),
                'price': 80,
                'price_formatted': r'80 $',
                'promocode': 'BUTTERFLY',
                'price_with_promocode_formatted': r'64 $',
                'url': 'https://example.com/backpack',
              },
            },
            _sampleUsedProducts(url),
          ],
        },
      ],
    },
    {
      'id': 'media',
      'name': 'Media',
      'avatar': url('jacket.jpg'),
      'slides': [
        // A square photo fitted whole: the rest of the screen is its letterbox
        // colour, and a bare photo takes the 50% scrim.
        {
          'id': 'fitted',
          'duration': 5,
          'type': 'image',
          'background': url('sneakers.jpg'),
          'background_color': '#1E3A5F',
        },
        {
          'id': 'text',
          'duration': 8,
          'type': 'image',
          'background': url('jacket.jpg'),
          'background_color': '#3B2A1E',
          'elements': [
            {
              'type': 'text_block',
              'text_input': 'Open eat dear winding belonging.',
              'font_size': 36,
              'text_background_color': '#16AE13',
              'text_background_color_opacity': '100%',
              'y_offset': 9,
            },
            {
              'type': 'text_block',
              'text_input': 'Tap to copy the code SALE10',
              'font_size': 20,
              'text_align': 'center',
              'text_background_color': '#0087E8',
              'text_background_color_opacity': '100%',
              'y_offset': 30,
              'promocode': 'SALE10',
            },
            {
              'type': 'text_block',
              'text_input': 'Open eat dear winding belonging though differed.',
              'font_size': 24,
              'y_offset': 45,
            },
            {
              'type': 'button',
              'title': 'Go shopping',
              'link': 'https://example.com',
            },
            _sampleUsedProducts(url),
          ],
        },
        // The photo cannot load: the slide stops and offers Retry.
        {
          'id': 'retry',
          'duration': 5,
          'type': 'image',
          'background': url('missing.jpg'),
        },
      ],
    },
    // An 8 s dial GIF on a 5 s slide: the slide lasts the whole loop, the hand stops
    // while the slide is held, and the cover stays on the first frame.
    {
      'id': 'gif',
      'name': 'GIF',
      'avatar': url('story_clock.gif'),
      'slides': [
        {
          'id': 'gif',
          'duration': 5,
          'type': 'image',
          'background': url('story_clock.gif'),
          'background_color': '#1B2A41',
        },
      ],
    },
  ],
}).stories;

/// A short public clip (the Flutter docs' butterfly).
const String _sampleVideo =
    'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4';

/// The "Used products" carousel of the sample slides.
Map<String, dynamic> _sampleUsedProducts(_SampleUrl url) => {
  'type': 'products',
  'labels': {
    'show_carousel': 'Used products',
    'hide_carousel': 'Hide products',
  },
  'products': [
    for (final (index, name) in ['backpack', 'bottle', 'sunglasses'].indexed)
      {
        'id': 'm$index',
        'brand': 'Brand',
        'name': 'Product ${index + 1}',
        'picture': url('$name.jpg'),
        'price': 99,
        'price_formatted': r'99 $',
        'oldprice': 120,
        'oldprice_formatted': r'120 $',
        'discount_percent': 17.5,
      },
  ],
};

Future<void> _openSampleStories(BuildContext context, {int index = 0}) async {
  final base = await _sampleServer;
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    PersonalizationStoryViewer.route(
      PersonalizationStoryViewer(
        stories: _sampleStories((file) => '$base/$file'),
        initialStory: index,
        // No SDK: the sample does not track; links and products come back here.
        onLinkClick: (url) => PersonalizationToast.show(context, 'Link: $url'),
        onProductClick: (product) =>
            PersonalizationToast.show(context, 'Product: ${product.name}'),
        promoCopiedText: 'Code copied to clipboard',
        iconBuilder: _icon,
      ),
    ),
  );
}

void _snack(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));

/// The popup as the SDK will hand it over: the host supplies the image and wires the
/// two callbacks. Fixed height here only because the showcase is a scrolling column —
/// on screen the popup is sized by whoever presents it.
Widget _inAppPopup(
  BuildContext context,
  PersonalizationInAppPopupView view, {
  String? actionText = 'Action',
  String? closeText,
  bool fullscreen = false,
  bool kitIcons = false,
}) {
  return SizedBox(
    // Полноэкранному нужно больше места: отступы и кегли там на ступень крупнее.
    height: fullscreen ? 620 : 460,
    child: PersonalizationInAppPopup(
      view: view,
      presentation: fullscreen
          ? PersonalizationInAppPopupPresentation.fullscreen
          : PersonalizationInAppPopupPresentation.modal,
      title: 'Pizza ipsum dolor meat lovers',
      text: 'Cheese ranch Philly roll pepperoni hand thin garlic bacon.',
      actionText: actionText,
      closeText: closeText,
      image:
          view == PersonalizationInAppPopupView.text ||
              view == PersonalizationInAppPopupView.icon
          ? null
          : _image('jacket'),
      // The icon view draws the kit's check-shield through the icon builder; with
      // kitIcons the kit draws the shield and the cross itself.
      iconBuilder: kitIcons ? null : _icon,
      onAction: () => _snack(context, 'Popup action'),
      onClose: () => _snack(context, 'Popup closed'),
    ),
  );
}

/// The card number the loyalty exhibits encode.
const String _loyaltyCardNumber = '2000012345678';

/// The loyalty card as a host fills it. The SDK's loyalty status carries only
/// membership and the level, so the balance, the stamps and the card number
/// are the host's own data; the logo, stripe and emblem are demo art bundled
/// with the example — brand art does not ship in the SDK.
Widget _loyaltyCard(
  BuildContext context, {
  required int stamps,
  bool brand = false,
}) {
  // Semantic/Info, as in the design file's dark example.
  final brandBlue = PersonalizationTheme.of(context).colors.semanticInfo;
  const white = Color(0xFFFFFFFF);
  // The kit never tints the host's logo, so the demo tints it itself to the
  // content colour: Text/Primary by default, white on the brand card.
  final content = brand
      ? white
      : PersonalizationTheme.of(context).colors.textPrimary;
  return PersonalizationLoyaltyCard(
    logo: Image.asset('assets/uikit/loyalty_logo.png', color: content),
    balanceLabel: 'Бонусы',
    balanceValue: '50 550',
    stripe: const AssetImage('assets/uikit/loyalty_stripe.jpg'),
    emblem: const AssetImage('assets/uikit/loyalty_emblem.png'),
    stamps: stamps,
    stampsTotal: 5,
    fields: const [
      PersonalizationLoyaltyCardField(label: 'Владелец', value: 'Олег'),
      PersonalizationLoyaltyCardField(label: 'Уровень', value: 'Базовый'),
    ],
    code: _loyaltyCardNumber,
    cardColor: brand ? brandBlue : null,
    contentColor: brand ? white : null,
    iconBuilder: _icon,
  );
}

/// The kit's account screen with the mock-up's data, as a host with a sign-in would
/// fill it: the profile and the loyalty card are the host's own data (the API gives
/// neither the name and phone nor the bonuses without the shop's secret). Every item
/// has a handler, so all six show; a tap only shows a toast. No screen code: nothing
/// goes to popups v3 from the showcase.
Widget _accountScreen(BuildContext context) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationAccountScreen(
    screenName: null,
    profile: PersonalizationAccountProfile(
      name: 'User Name',
      details: '+7 (123) 123-45-67',
      onEdit: () => toast('Edit the profile'),
    ),
    loyalty: PersonalizationAccountLoyalty(
      balance: '50 550',
      level: 'Basic',
      code: _loyaltyCardNumber,
      stamps: 2,
      stampsTotal: 5,
      // The kit never tints the host's logo: the demo tints it to Text/Primary.
      logo: Image.asset(
        'assets/uikit/loyalty_logo.png',
        color: PersonalizationTheme.of(context).colors.textPrimary,
      ),
      stripe: const AssetImage('assets/uikit/loyalty_stripe.jpg'),
      emblem: const AssetImage('assets/uikit/loyalty_emblem.png'),
    ),
    onOrders: () => toast('Orders'),
    onFavorites: () => toast('Favorites'),
    onMessages: () => toast('Messages'),
    onReviews: () => toast('Reviews'),
    onSubscriptions: () => toast('Subscriptions'),
    onLogout: () => toast('Log out'),
    ordersBadge: 2,
    reviewsBadge: 33,
    iconBuilder: _icon,
  );
}

/// A product of the mock-up's orders: a picture of the showcase, a price, the units.
PersonalizationOrderItem _orderItem(String seed, String price, int quantity) =>
    PersonalizationOrderItem(
      id: seed,
      price: price,
      image: _image(seed),
      quantity: quantity,
    );

/// The four products the mock-up's orders show.
final List<PersonalizationOrderItem> _orderItems = [
  _orderItem('pegasus', '500 ₽', 2),
  _orderItem('watch', '1 500 ₽', 1),
  _orderItem('backpack', '350 ₽', 5),
  _orderItem('bottle', '1 500 ₽', 1),
];

/// The finished order of the mock-up's details (686:7267): the discount in success,
/// the bonuses in warning, as there.
final PersonalizationOrder _receivedOrder = PersonalizationOrder(
  id: 'o-345',
  number: '345',
  statusText: 'Received on September 30',
  delivery: 'Courier',
  status: PersonalizationOrderStatus.success,
  finished: true,
  items: _orderItems.take(2).toList(),
  totals: const PersonalizationOrderTotals(
    title: '2 items',
    rows: [
      PersonalizationOrderTotalsRow(label: 'Subtotal', value: '2 000 ₽'),
      PersonalizationOrderTotalsRow(
        label: 'Discount',
        value: '−500 ₽',
        tone: PersonalizationOrderTotalsTone.success,
      ),
      PersonalizationOrderTotalsRow(
        label: 'Bonuses',
        value: '−500',
        tone: PersonalizationOrderTotalsTone.warning,
      ),
      PersonalizationOrderTotalsRow(
        label: 'Delivery',
        note: 'Courier:',
        value: '250 ₽',
      ),
    ],
    total: PersonalizationOrderTotalsRow(label: 'Paid', value: '1 250 ₽'),
  ),
  actionText: 'Rate products',
);

/// The current order of the mock-up's details (686:7568): the discount and the free
/// delivery in success, the bonuses in warning, as there.
final PersonalizationOrder _expectedOrder = PersonalizationOrder(
  id: 'o-348',
  number: '348',
  statusText: 'Expected on October 5',
  delivery: 'Pickup point',
  status: PersonalizationOrderStatus.info,
  items: _orderItems,
  totals: const PersonalizationOrderTotals(
    title: '5 items',
    rows: [
      PersonalizationOrderTotalsRow(label: 'Subtotal', value: '27 350 ₽'),
      PersonalizationOrderTotalsRow(
        label: 'Discount',
        value: '−500 ₽',
        tone: PersonalizationOrderTotalsTone.success,
      ),
      PersonalizationOrderTotalsRow(
        label: 'Bonuses',
        value: '−500',
        tone: PersonalizationOrderTotalsTone.warning,
      ),
      PersonalizationOrderTotalsRow(
        label: 'Delivery',
        note: 'Pickup point:',
        value: 'Free',
        tone: PersonalizationOrderTotalsTone.success,
      ),
    ],
    total: PersonalizationOrderTotalsRow(label: 'To pay', value: '25 000 ₽'),
  ),
);

/// The orders of the mock-up's list (672:20183, 667:16275): two current, three
/// finished, the colours of their bars as there.
final List<PersonalizationOrder> _mockUpOrders = [
  PersonalizationOrder(
    id: 'o-347',
    number: '347',
    statusText: 'Being assembled',
    delivery: 'Courier',
    items: _orderItems,
    actionText: 'Rate products',
  ),
  PersonalizationOrder(
    id: 'o-346',
    number: '346',
    statusText: 'Expected on October 7',
    delivery: 'Pickup point',
    status: PersonalizationOrderStatus.info,
    items: _orderItems.take(1).toList(),
    actionText: 'Rate products',
  ),
  _receivedOrder,
  PersonalizationOrder(
    id: 'o-344',
    number: '344',
    statusText: 'Received on September 15',
    delivery: 'Pickup point',
    status: PersonalizationOrderStatus.success,
    finished: true,
    items: _orderItems,
    actionText: 'Rate products',
  ),
  PersonalizationOrder(
    id: 'o-343',
    number: '343',
    statusText: 'Cancelled on September 3',
    delivery: 'Courier',
    status: PersonalizationOrderStatus.warning,
    finished: true,
    items: _orderItems,
    actionText: 'Rate products',
  ),
];

/// The kit's orders screen with the mock-up's orders, as a host gives them from its
/// backend; a tap only shows a toast. No screen code: nothing goes to popups v3 from
/// the showcase.
Widget _ordersScreen(BuildContext context) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationOrdersScreen(
    screenName: null,
    loader: () async => _mockUpOrders,
    onOrderClick: (order) => toast('Order #${order.number}'),
    onProductClick: (order, item) =>
        toast('Order #${order.number}: ${item.id}'),
    onOrderAction: (order) => toast('Rate the products of #${order.number}'),
    onBack: () => toast('Back'),
    iconBuilder: _icon,
  );
}

/// The kit's login screen with the demo's stub of codes ([ShopAuth.stub]) — always the
/// stub, also with the shop's secret in the local config: the showcase sends no SMS.
/// What a host gives it, its check and look of a phone, the demo's note. No screen
/// code: nothing goes to popups v3 from the showcase.
Widget _loginScreen(BuildContext context) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationLoginScreen(
    screenName: null,
    source: ShopAuth.stub.source,
    onSignedIn: (phone) => toast('Signed in: ${shopPhoneText(phone)}'),
    onRegister: () => toast('Create an account'),
    onBack: () => toast('Back'),
    validatePhone: shopValidatePhone,
    formatPhone: shopPhoneText,
    noteText: shopAuthNote,
    iconBuilder: _icon,
  );
}

/// The kit's registration screen with the same stub; Continue shows the form.
Widget _registrationScreen(BuildContext context) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationRegistrationScreen(
    screenName: null,
    source: ShopAuth.stub.source,
    onRegistered: (form) => toast(
      'Registered: ${form.name}, ${shopPhoneText(form.phone)}'
      '${form.email == null ? '' : ', ${form.email}'}'
      '${form.newsletter ? ', news on' : ''}',
    ),
    onBack: () => toast('Back'),
    validatePhone: shopValidatePhone,
    formatPhone: shopPhoneText,
    noteText: shopAuthNote,
    iconBuilder: _icon,
  );
}

/// The customer of the mock-up of "Personal info".
const PersonalizationProfileForm _mockUpProfile = PersonalizationProfileForm(
  firstName: 'User',
  lastName: 'Name',
  phone: '+71231234568',
  email: 'username@mail.ru',
);

/// The kit's "Personal info" with the mock-up's customer: the phone verified, the
/// e-mail not and a confirmation of the host, so "Confirm e-mail" is there (a tap shows
/// a toast); Save is a stub with no network that answers ok in half a second. The
/// phone is checked and shown as at the sign-in. No screen code: nothing goes to
/// popups v3 from the showcase.
Widget _profileScreen(BuildContext context) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationProfileEditScreen(
    screenName: null,
    profile: _mockUpProfile,
    phoneVerified: true,
    save: (form) async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return PersonalizationProfileSaveResult.ok;
    },
    onConfirmEmail: (email) => toast('Confirm $email'),
    onBack: () => toast('Back'),
    validatePhone: shopValidatePhone,
    formatPhone: shopPhoneText,
    iconBuilder: _icon,
  );
}

/// The kit's order screen with [order] of the mock-up: Repeat and, for a finished
/// order, Return, for a current one Cancel — the host decides what an order allows.
Widget _orderScreen(
  BuildContext context,
  PersonalizationOrder order, {
  required bool cancel,
}) {
  void toast(String text) => PersonalizationToast.show(context, text);
  return PersonalizationOrderScreen(
    order: order,
    screenName: null,
    onRepeat: (order) => toast('Repeat #${order.number}'),
    onReturn: cancel ? null : (order) => toast('Return #${order.number}'),
    onCancel: cancel ? (order) => toast('Cancel #${order.number}') : null,
    onProductClick: (order, item) => toast(item.id),
    onBack: () => toast('Back'),
    iconBuilder: _icon,
  );
}

// --- Stateful exhibits ------------------------------------------------------

/// The demo's messages with no sign-in: always the stub, also with the shop's secret in
/// the local config; what is read is forgotten with the exhibit.
ShopInbox _stubInbox() => ShopInbox(
  backend: ShopInboxStub(),
  phone: '',
  reads: ShopInboxReads.memory(),
);

/// The kit's messages screen as the demo shop has it. No screen code: nothing goes to
/// popups v3 from the showcase.
class _MessagesExhibit extends StatefulWidget {
  const _MessagesExhibit();

  @override
  State<_MessagesExhibit> createState() => _MessagesExhibitState();
}

class _MessagesExhibitState extends State<_MessagesExhibit> {
  final ShopInbox _inbox = _stubInbox();

  @override
  Widget build(BuildContext context) => PersonalizationMessagesScreen(
    screenName: null,
    loader: _inbox.groups,
    onGroupClick: (group) => PersonalizationToast.show(context, group.title),
    onReadAll: _inbox.readAll,
    onBack: () => PersonalizationToast.show(context, 'Back'),
    iconBuilder: _icon,
  );
}

/// The kit's feed of the group Orders; of a height of its own, so it scrolls inside
/// the showcase and loads by pages.
class _MessageGroupExhibit extends StatefulWidget {
  const _MessageGroupExhibit();

  @override
  State<_MessageGroupExhibit> createState() => _MessageGroupExhibitState();
}

class _MessageGroupExhibitState extends State<_MessageGroupExhibit> {
  static const PersonalizationInboxGroup _group = PersonalizationInboxGroup(
    id: 'orders',
    title: 'Orders',
    details: 'Order and return status updates',
    avatarView: PersonalizationAvatarView.info,
  );

  final ShopInbox _inbox = _stubInbox();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 640,
    child: PersonalizationMessageGroupScreen(
      screenName: null,
      group: _group,
      loader: (page) => _inbox.page(_group.id, page),
      onBack: () => PersonalizationToast.show(context, 'Back'),
      iconBuilder: _icon,
    ),
  );
}

/// The demo's reviews with no sign-in: always the stub; what is sent is forgotten with
/// the exhibit.
ShopReviews _stubReviews() =>
    ShopReviews(ShopReviewsStub(kept: ShopSentReviews.memory()));

/// The kit's reviews screen as the demo shop has it. No screen code, as the messages.
class _ReviewsExhibit extends StatefulWidget {
  const _ReviewsExhibit();

  @override
  State<_ReviewsExhibit> createState() => _ReviewsExhibitState();
}

class _ReviewsExhibitState extends State<_ReviewsExhibit> {
  final ShopReviews _reviews = _stubReviews();

  @override
  Widget build(BuildContext context) => PersonalizationReviewsScreen(
    screenName: null,
    loader: _reviews.page,
    onWaitingClick: () =>
        PersonalizationToast.show(context, 'Products waiting for a review'),
    onProductClick: (review) => PersonalizationToast.show(context, review.name),
    onBack: () => PersonalizationToast.show(context, 'Back'),
    iconBuilder: _icon,
  );
}

/// The kit's form for the stub's products, with photos: "Add photo" gives the next of
/// the showcase's own pictures.
class _NewReviewExhibit extends StatefulWidget {
  const _NewReviewExhibit();

  @override
  State<_NewReviewExhibit> createState() => _NewReviewExhibitState();
}

class _NewReviewExhibitState extends State<_NewReviewExhibit> {
  static final List<PersonalizationReviewItem> _items = [
    for (final product in ShopReviewsStub.products)
      PersonalizationReviewItem(
        id: product.pair,
        name: product.card.name,
        brand: product.card.brand,
        image: product.card.image,
      ),
  ];

  int _added = 0;

  Future<PersonalizationReviewSubmitResult> _submit(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return PersonalizationReviewSubmitResult.ok;
  }

  @override
  Widget build(BuildContext context) => PersonalizationNewReviewScreen(
    screenName: null,
    items: _items,
    submit: _submit,
    onAddPhotos: (_) async => [_reviewPhotos[_added++ % _reviewPhotos.length]],
    onBack: () => PersonalizationToast.show(context, 'Back'),
    iconBuilder: _icon,
  );
}

/// The code field in its states, each with its own controller: empty; typed and in
/// focus; with the error "Wrong code" (the next digit takes it off); 4 digits.
class _CodeFieldExhibit extends StatefulWidget {
  const _CodeFieldExhibit();

  @override
  State<_CodeFieldExhibit> createState() => _CodeFieldExhibitState();
}

class _CodeFieldExhibitState extends State<_CodeFieldExhibit> {
  final PersonalizationCodeFieldController _empty =
      PersonalizationCodeFieldController();
  final PersonalizationCodeFieldController _typed =
      PersonalizationCodeFieldController(code: '123');
  final PersonalizationCodeFieldController _wrong =
      PersonalizationCodeFieldController(code: '123455')..showError();
  final PersonalizationCodeFieldController _four =
      PersonalizationCodeFieldController(code: '12');

  @override
  void dispose() {
    for (final controller in [_empty, _typed, _wrong, _four]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void complete(String code) =>
        PersonalizationToast.show(context, 'onComplete: $code');
    return _Column(
      children: [
        PersonalizationCodeField(controller: _empty, onComplete: complete),
        PersonalizationCodeField(controller: _typed, onComplete: complete),
        PersonalizationCodeField(controller: _wrong, onComplete: complete),
        PersonalizationCodeField(
          controller: _four,
          length: 4,
          onComplete: complete,
        ),
      ],
    );
  }
}

/// A value the exhibit keeps: the kit's controls draw what the host gives them.
class _Keep<T> extends StatefulWidget {
  const _Keep({required this.initial, required this.builder});

  final T initial;
  final Widget Function(T value, ValueChanged<T> set) builder;

  @override
  State<_Keep<T>> createState() => _KeepState<T>();
}

class _KeepState<T> extends State<_Keep<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (value) => setState(() => _value = value));
}

class _ButtonGroupExhibit extends StatefulWidget {
  const _ButtonGroupExhibit({
    this.size = PersonalizationButtonGroupSize.md,
    this.view = PersonalizationButtonGroupView.primary,
    this.text = false,
  });

  final PersonalizationButtonGroupSize size;
  final PersonalizationButtonGroupView view;

  /// Text segments instead of icons.
  final bool text;

  @override
  State<_ButtonGroupExhibit> createState() => _ButtonGroupExhibitState();
}

class _ButtonGroupExhibitState extends State<_ButtonGroupExhibit> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return PersonalizationButtonGroup(
      size: widget.size,
      view: widget.view,
      selectedIndex: _selected,
      onSelected: (index) => setState(() => _selected = index),
      iconBuilder: _icon,
      items: widget.text
          ? const [
              PersonalizationButtonGroupItem.text('Current'),
              PersonalizationButtonGroupItem.text('Finished'),
            ]
          : const [
              PersonalizationButtonGroupItem(
                icon: PersonalizationIcons.grid2x2,
                semanticLabel: 'Grid',
              ),
              PersonalizationButtonGroupItem(
                icon: PersonalizationIcons.list,
                semanticLabel: 'List',
              ),
            ],
    );
  }
}

/// A dropdown under a button that shows the choice.
class _DropdownExhibit extends StatelessWidget {
  const _DropdownExhibit({required this.items, this.initial = 0});

  final List<PersonalizationDropdownItem> items;
  final int initial;

  @override
  Widget build(BuildContext context) => _Keep<int>(
    initial: initial,
    builder: (selected, set) => PersonalizationDropdown(
      items: items,
      selectedIndex: selected,
      onSelected: set,
      iconBuilder: _icon,
      builder: (context, open) => PersonalizationButton(
        label: items[selected].label,
        size: PersonalizationButtonSize.md,
        view: PersonalizationButtonView.secondary,
        iconEnd: PersonalizationIcons.angleDown,
        iconBuilder: _icon,
        onPressed: open,
      ),
    ),
  );
}

class _SearchResultsTitleExhibit extends StatefulWidget {
  const _SearchResultsTitleExhibit({this.count = 128, this.onSubcategories});

  final int count;
  final VoidCallback? onSubcategories;

  @override
  State<_SearchResultsTitleExhibit> createState() =>
      _SearchResultsTitleExhibitState();
}

class _SearchResultsTitleExhibitState
    extends State<_SearchResultsTitleExhibit> {
  int _view = 0;

  @override
  Widget build(BuildContext context) {
    return PersonalizationSearchResultsTitle(
      title: 'Sneakers',
      selectedViewIndex: _view,
      onViewChanged: (index) => setState(() => _view = index),
      onBack: () {},
      onFilters: () {},
      onSort: () {},
      results: PersonalizationSearchResults(
        prefix: 'Found',
        count: widget.count,
        suffix: 'products',
      ),
      filters: [
        PersonalizationSearchFilter(label: 'Nike', onRemove: () {}),
        PersonalizationSearchFilter(label: 'Size 42', onRemove: () {}),
      ],
      onSubcategories: widget.onSubcategories,
      iconBuilder: _icon,
    );
  }
}

/// The catalogue as a host would wire it: the results title in the header slot
/// drives the grid/list switch, "load more" appends a page after a short
/// simulated delay.
/// Instant search in its three states: recent searches before typing, suggestions with the
/// query highlighted while typing, and rows with images. The host owns the data; the kit only
/// renders what it is given and reports the taps.
class _InstantSearchExhibit extends StatefulWidget {
  const _InstantSearchExhibit({this.typing = false, this.images = false});

  final bool typing;
  final bool images;

  @override
  State<_InstantSearchExhibit> createState() => _InstantSearchExhibitState();
}

class _InstantSearchExhibitState extends State<_InstantSearchExhibit> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.typing ? 'boots' : '',
  );
  List<String> _recent = [
    'mens winter boots',
    'kids shoes',
    'bag',
    'accessories',
    'black boots',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typing = widget.typing;
    return PersonalizationInstantSearch(
      controller: _controller,
      placeholder: 'want to buy...',
      cancelText: 'Cancel',
      onCancel: () {},
      showImages: widget.images,
      recentLabel: typing ? null : 'Recent searches',
      clearText: 'Clear',
      onClearRecent: () => setState(() => _recent = []),
      recentSearches: typing ? const [] : _recent,
      moreText: 'more',
      onMoreRecent: () {},
      onRecentRemove: (item) =>
          setState(() => _recent = _recent.where((it) => it != item).toList()),
      suggestions: typing
          ? const [
              'winter',
              'mens',
              'kids',
              'for outdoor',
              'womens',
              'low',
              'black',
              'orange',
            ]
          : const [],
      categoriesLabel: typing ? 'Category' : 'Popular category',
      categories: typing
          ? const [
              PersonalizationSuggestion(id: 'c1', title: 'Womens boots'),
              PersonalizationSuggestion(id: 'c2', title: 'Mens boots'),
              PersonalizationSuggestion(id: 'c3', title: 'Kids boots'),
            ]
          : [
              // The design gives categories pictures too. Photos other than the
              // three products below, so the two sections do not repeat each other.
              PersonalizationSuggestion(
                id: 'c1',
                title: 'Running shoes',
                subtitle: 'Shoes',
                image: _image('sneakers'),
              ),
              PersonalizationSuggestion(
                id: 'c2',
                title: 'Running apparel',
                subtitle: 'Clothing',
                image: _image('jacket'),
              ),
              PersonalizationSuggestion(
                id: 'c3',
                title: 'Trail gear',
                subtitle: 'Outdoor',
                image: _image('watch'),
              ),
            ],
      productsLabel: typing ? 'Products' : 'Frequently searched',
      products: typing
          ? const [
              PersonalizationSuggestion(id: 'p1', title: 'winter womens boots'),
              PersonalizationSuggestion(id: 'p2', title: 'boots for mens'),
              PersonalizationSuggestion(
                id: 'p3',
                title: 'winter boots for mens',
              ),
              PersonalizationSuggestion(id: 'p4', title: 'kids winter boots'),
            ]
          : [
              for (final p in _products.take(widget.images ? 3 : 5))
                PersonalizationSuggestion(
                  id: p.id,
                  title: p.name,
                  subtitle: p.price,
                  image: p.image,
                ),
            ],
      onCategoryTap: (_) {},
      onProductTap: (_) {},
      iconBuilder: _icon,
    );
  }
}

class _CatalogExhibit extends StatefulWidget {
  const _CatalogExhibit();

  @override
  State<_CatalogExhibit> createState() => _CatalogExhibitState();
}

/// The catalogue as a host would wire it: the category title (title + view switch, as on
/// the CatalogGrid page) sits in the header slot and drives the grid/list switch. The
/// search results title with back, filters and sort belongs to the search flow.
class _CatalogExhibitState extends State<_CatalogExhibit> {
  PersonalizationProductsLayout _layout = PersonalizationProductsLayout.grid;
  int _view = 0;
  List<PersonalizationProduct> _shown = _products.take(4).toList();
  bool _loading = false;

  Future<void> _loadMore() async {
    setState(() => _loading = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() {
      final page = _products.skip(_shown.length % _products.length).take(4);
      _shown = [
        ..._shown,
        for (final p in page) p.copyWith(id: '${p.id}-${_shown.length}'),
      ];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PersonalizationCatalog(
      header: PersonalizationTitle(
        title: 'Sneakers',
        trailing: PersonalizationButtonGroup(
          size: PersonalizationButtonGroupSize.md,
          selectedIndex: _view,
          onSelected: (index) => setState(() {
            _view = index;
            _layout = index == 0
                ? PersonalizationProductsLayout.grid
                : PersonalizationProductsLayout.list;
          }),
          iconBuilder: _icon,
          items: const [
            PersonalizationButtonGroupItem(icon: PersonalizationIcons.grid2x2),
            PersonalizationButtonGroupItem(icon: PersonalizationIcons.list),
          ],
        ),
      ),
      layout: _layout,
      products: _shown,
      loading: _loading,
      count: PersonalizationCatalogCount(
        prefix: 'Showing',
        shown: _shown.length,
        separator: 'of',
        total: _totalProducts,
      ),
      loadMoreText: 'Load more',
      onLoadMore: _loadMore,
      onProductAction: (_) {},
      iconBuilder: _icon,
      // Inside the showcase's scroll: laid out whole, no scrolling of its own.
      scrollable: false,
    );
  }
}

// --- Layout helpers ---------------------------------------------------------

class _Row extends StatelessWidget {
  const _Row({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          child,
        ],
      ],
    );
  }
}

class _ScrollRow extends StatelessWidget {
  const _ScrollRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: _Row(children: children),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: 12),
          child,
        ],
      ],
    );
  }
}

/// The kit hands over the asset and the colour it wants; the host picks the renderer.
Widget _icon(BuildContext context, String asset, double size, Color color) {
  return SvgPicture.asset(
    asset,
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

List<PersonalizationDropdownItem> _dropdownItems(int count) => [
  for (int index = 1; index <= count; index++)
    PersonalizationDropdownItem(
      label: 'Size ${34 + index}',
      enabled: index != 3,
    ),
];

Widget _drawer(VoidCallback onClose) => _Keep<String>(
  initial: 'playstation-4',
  builder: (active, set) => PersonalizationDrawer(
    title: 'Catalog',
    items: _catalog,
    activeId: active,
    onSelect: (item) => set(item.id),
    onClose: onClose,
    iconBuilder: _icon,
  ),
);

/// The filters screen with the sections from the design file; toggles and ranges update its own state.
Widget _filters() {
  const colors = [
    'All',
    'Black',
    'White',
    'Red',
    'Light blue',
    'Green',
    'Yellow',
    'Brown',
    'Grey',
    'Pink',
  ];
  const ratings = ['All', '5 stars', '4+ stars', '3+ stars'];
  return PersonalizationFilters(
    title: 'Filters',
    onClose: () {},
    resetText: 'Reset',
    applyText: 'Apply',
    onReset: () {},
    onApply: (_) {},
    sections: [
      const PersonalizationFilterRange(
        id: 'size',
        title: 'Size',
        fromLabel: 'From',
        toLabel: 'to',
        from: '42',
        to: '43',
        select: true,
      ),
      PersonalizationFilterOptions(
        id: 'colors',
        title: 'Colors',
        options: [
          for (final (index, label) in colors.indexed)
            PersonalizationFilterOption(
              id: label.toLowerCase(),
              label: label,
              checked: index == 1,
            ),
        ],
        showMoreText: 'Show more',
        showLessText: 'Show less',
      ),
      const PersonalizationFilterRange(
        id: 'price',
        title: 'Price (USD)',
        fromLabel: 'From',
        toLabel: 'to',
        from: '50',
        to: '500',
      ),
      PersonalizationFilterOptions(
        id: 'rating',
        title: 'Rating',
        options: [
          for (final (index, label) in ratings.indexed)
            PersonalizationFilterOption(
              id: label,
              label: label,
              checked: index == 1,
            ),
        ],
      ),
    ],
    iconBuilder: _icon,
  );
}

Widget _card(
  PersonalizationProductCardType type,
  PersonalizationProduct product, {
  PersonalizationProductImageAspect aspect =
      PersonalizationProductImageAspect.square,
  bool isFavorite = false,
  ValueChanged<bool>? onFavoriteChanged,
}) {
  return PersonalizationProductCard(
    type: type,
    image: product.image,
    imageAspect: aspect,
    brand: product.brand,
    name: product.name,
    rating: product.rating,
    price: product.price,
    oldPrice: product.oldPrice,
    discount: product.discount,
    actionText: product.actionText,
    onAction: () {},
    isFavorite: isFavorite,
    onFavoriteChanged: onFavoriteChanged,
    iconBuilder: _icon,
  );
}

Widget _productsBlock(
  PersonalizationProductsLayout layout,
  String title,
  List<PersonalizationProduct> products,
) {
  return PersonalizationProductsBlock(
    layout: layout,
    title: title,
    showAllText: 'Show all',
    onShowAll: () {},
    showDots: layout == PersonalizationProductsLayout.carousel,
    products: products,
    onProductAction: (_) {},
    iconBuilder: _icon,
  );
}

// --- Fixtures ---------------------------------------------------------------

const int _totalProducts = 128;

/// A catalog of four levels for the drawer.
const List<PersonalizationDrawerItem> _catalog = [
  PersonalizationDrawerItem(
    id: 'games',
    title: 'Everything for gamers',
    children: [
      PersonalizationDrawerItem(
        id: 'console-games',
        title: 'Console games',
        children: [
          PersonalizationDrawerItem(
            id: 'playstation-4',
            title: 'PlayStation 4 games',
          ),
          PersonalizationDrawerItem(
            id: 'playstation-5',
            title: 'PlayStation 5 games',
            children: [
              PersonalizationDrawerItem(id: 'ps5-action', title: 'Action'),
              PersonalizationDrawerItem(id: 'ps5-sport', title: 'Sport'),
            ],
          ),
          PersonalizationDrawerItem(id: 'nintendo', title: 'Nintendo games'),
          PersonalizationDrawerItem(id: 'xbox', title: 'Xbox games'),
        ],
      ),
      PersonalizationDrawerItem(
        id: 'game-accessories',
        title: 'Gaming accessories',
        children: [
          PersonalizationDrawerItem(id: 'wheels', title: 'Steering wheels'),
          PersonalizationDrawerItem(id: 'joysticks', title: 'Joysticks'),
          PersonalizationDrawerItem(id: 'headsets', title: 'Headsets'),
        ],
      ),
      PersonalizationDrawerItem(
        id: 'game-furniture',
        title: 'Gaming furniture',
        children: [
          PersonalizationDrawerItem(id: 'tables', title: 'Tables'),
          PersonalizationDrawerItem(id: 'chairs', title: 'Chairs'),
        ],
      ),
      PersonalizationDrawerItem(id: 'souvenirs', title: 'Souvenirs for fans'),
    ],
  ),
  PersonalizationDrawerItem(
    id: 'garden',
    title: 'Garden',
    children: [
      PersonalizationDrawerItem(id: 'tools', title: 'Tools'),
      PersonalizationDrawerItem(id: 'plants', title: 'Plants'),
    ],
  ),
  PersonalizationDrawerItem(id: 'tv', title: 'TV, audio, photo, video'),
  PersonalizationDrawerItem(id: 'sport', title: 'Sport and travel'),
  PersonalizationDrawerItem(id: 'cars', title: 'Cars and transport'),
  PersonalizationDrawerItem(id: 'kids', title: 'For children'),
  PersonalizationDrawerItem(id: 'plumbing', title: 'Plumbing and heating'),
  PersonalizationDrawerItem(id: 'laptops', title: 'Laptops and computers'),
  PersonalizationDrawerItem(id: 'kitchen', title: 'Kitchen appliances'),
  PersonalizationDrawerItem(id: 'beauty', title: 'Beauty and health'),
  PersonalizationDrawerItem(id: 'furniture', title: 'Furniture and interior'),
  PersonalizationDrawerItem(id: 'phones', title: 'Smartphones and gadgets'),
];

/// Photos ship with the app: the showcase must not depend on the network.
ImageProvider _image(String seed) => AssetImage('assets/uikit/$seed.jpg');

/// Static products for the exhibits. Strings arrive formatted — that is the kit's contract.
final List<PersonalizationProduct> _products = [
  PersonalizationProduct(
    id: '1',
    name: 'Air Zoom Pegasus 41 running shoes',
    price: r'$140',
    image: _image('pegasus'),
    brand: 'Nike',
    rating: const PersonalizationProductRating(value: '4.7', reviews: 128),
    oldPrice: r'$165',
    discount: '-15%',
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '2',
    name: 'Wireless over-ear headphones',
    price: r'$299',
    image: _image('headphones'),
    brand: 'Sony',
    rating: const PersonalizationProductRating(value: '4.8', reviews: 2140),
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '3',
    name: 'Everyday backpack 20 L',
    price: r'$89',
    image: _image('backpack'),
    brand: 'Peak Design',
    rating: const PersonalizationProductRating(value: '4.6', reviews: 412),
    oldPrice: r'$110',
    discount: '-19%',
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '4',
    name: 'Trail running jacket',
    price: r'$175',
    image: _image('jacket'),
    brand: 'Salomon',
    rating: const PersonalizationProductRating(value: '4.5', reviews: 77),
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '5',
    name: 'Polarized sunglasses',
    price: r'$120',
    image: _image('sunglasses'),
    brand: 'Oakley',
    rating: const PersonalizationProductRating(value: '4.4', reviews: 305),
    oldPrice: r'$150',
    discount: '-20%',
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '6',
    name: 'Insulated bottle 750 ml',
    price: r'$35',
    image: _image('bottle'),
    brand: 'Hydro Flask',
    rating: const PersonalizationProductRating(value: '4.9', reviews: 980),
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '7',
    name: 'GPS running watch',
    price: r'$449',
    image: _image('watch'),
    brand: 'Garmin',
    rating: const PersonalizationProductRating(value: '4.7', reviews: 1532),
    actionText: 'Add to cart',
  ),
  PersonalizationProduct(
    id: '8',
    name: 'Court sneakers',
    price: r'$95',
    image: _image('sneakers'),
    brand: 'Adidas',
    rating: const PersonalizationProductRating(value: '4.3', reviews: 64),
    oldPrice: r'$120',
    discount: '-21%',
    actionText: 'Add to cart',
  ),
];

extension on PersonalizationProduct {
  PersonalizationProduct copyWith({required String id}) {
    return PersonalizationProduct(
      id: id,
      name: name,
      price: price,
      image: image,
      brand: brand,
      rating: rating,
      oldPrice: oldPrice,
      discount: discount,
      actionText: actionText,
    );
  }
}

/// A "Share" link field: [PersonalizationStories.handleLink] opens the campaign of the
/// link over API v3 ([demoStoriesApiV3Domain]); `false` — not a stories link.
class _StoriesLinkExhibit extends StatefulWidget {
  const _StoriesLinkExhibit({required this.shopId});

  final String shopId;

  @override
  State<_StoriesLinkExhibit> createState() => _StoriesLinkExhibitState();
}

class _StoriesLinkExhibitState extends State<_StoriesLinkExhibit> {
  final TextEditingController _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _open() {
    final handled = openStoriesLink(context, _link.text, shopId: widget.shopId);
    if (!handled) _snack(context, 'Not a stories link');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PersonalizationInputField(
          key: const Key('stories-link-field'),
          controller: _link,
          type: PersonalizationInputFieldType.input,
          size: PersonalizationInputFieldSize.md,
          placeholder: 'Stories link',
          onSubmitted: (_) => _open(),
          iconBuilder: _icon,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            PersonalizationButton(
              key: const Key('stories-link-open'),
              label: 'Open',
              size: PersonalizationButtonSize.sm,
              onPressed: _open,
            ),
            const SizedBox(width: 8),
            PersonalizationButton(
              key: const Key('stories-link-sample'),
              label: 'Sample link',
              size: PersonalizationButtonSize.sm,
              view: PersonalizationButtonView.secondary,
              onPressed: () => _link.text = _storiesSampleLink,
            ),
          ],
        ),
      ],
    );
  }
}
