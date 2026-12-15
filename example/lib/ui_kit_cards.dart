part of 'ui_kit_pane.dart';

/// "Cards" of the UI Kit tab: the cards of a cart, orders, messages, a profile, a product
/// and its reviews, by group. Everything here is invented and drawn from memory.
final List<_Exhibit> _cardExhibits = [
  // --- Cart and orders ------------------------------------------------------
  _Exhibit(
    'Cart and orders: Cart Item — selected, in favourites, quantity 1 to 9',
    (context) => const _CartItemExhibit(),
  ),
  _Exhibit(
    'Cart and orders: Cart Item — disabled quantity; without callbacks',
    (context) => _Column(
      children: [
        PersonalizationCartItem(
          image: _image('watch'),
          price: r'$199',
          oldPrice: r'$249',
          name: 'Smart watch with a long name that takes more than one line',
          quantityEnabled: false,
          onQuantityChanged: (_) {},
          onSelectedChanged: (_) {},
          onFavoriteChanged: (_) {},
          onRemove: () {},
          actionText: 'Buy now',
          onAction: () {},
          iconBuilder: _icon,
        ),
        const PersonalizationCartItem(
          price: r'$35',
          name: 'A part without its callback is not drawn',
          iconBuilder: _icon,
        ),
      ],
    ),
  ),
  _Exhibit(
    'Cart and orders: Cart Bar — dark in both themes',
    (context) => _Column(
      children: [
        PersonalizationCartBar(
          caption: '3 products for:',
          total: r'$374',
          oldTotal: r'$449',
          actionText: 'Check out',
          onAction: () {},
        ),
        PersonalizationCartBar(
          caption: 'Nothing is selected',
          total: r'$0',
          actionText: 'Check out',
          actionEnabled: false,
          onAction: () {},
        ),
      ],
    ),
  ),
  _Exhibit('Cart and orders: Order Product', (context) {
    return _Row(
      children: [
        PersonalizationOrderProduct(
          image: _image('backpack'),
          price: r'$89',
          quantityText: '2 pcs',
          onTap: () {},
        ),
        const PersonalizationOrderProduct(price: r'$12'),
      ],
    );
  }),
  _Exhibit(
    'Cart and orders: Order Card — five statuses, products under the border',
    (context) => _Column(
      children: [
        for (final (status, title, delivery, count) in [
          (PersonalizationOrderStatus.neutral, 'Being packed', 'Courier', 5),
          (
            PersonalizationOrderStatus.info,
            'Expected on 7 October',
            'Pickup point',
            1,
          ),
          (
            PersonalizationOrderStatus.success,
            'Received on 30 September',
            'Courier',
            2,
          ),
          (
            PersonalizationOrderStatus.warning,
            'Cancelled on 3 September',
            'Courier',
            0,
          ),
          (
            PersonalizationOrderStatus.danger,
            'Payment failed',
            'Pickup point',
            0,
          ),
        ])
          PersonalizationOrderCard(
            title: title,
            delivery: delivery,
            status: status,
            products: _orderProducts.take(count).toList(),
            onProductTap: (index) =>
                PersonalizationToast.show(context, 'Product ${index + 1}'),
            actionText: count > 0 ? 'Rate the products' : null,
            onAction: () => PersonalizationToast.show(context, 'Rate'),
            onTap: () => PersonalizationToast.show(context, title),
          ),
      ],
    ),
  ),
  _Exhibit('Cart and orders: Category Card', (context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        for (final (title, seed) in [
          ('Sneakers', 'sneakers'),
          ('Bags and backpacks for travel', 'backpack'),
        ])
          Expanded(
            child: PersonalizationCategoryCard(
              image: _image(seed),
              title: title,
              onTap: () {},
            ),
          ),
      ],
    );
  }),
  // --- Messages ---------------------------------------------------------------
  _Exhibit('Messages: Message Group — unread 5, 120, 0', (context) {
    return _Column(
      children: [
        PersonalizationMessageGroup(
          title: 'Orders',
          details: 'Changes in the status of orders and returns',
          time: 'Now',
          unreadCount: 5,
          initials: 'O',
          avatarView: PersonalizationAvatarView.info,
          onTap: () {},
        ),
        PersonalizationMessageGroup(
          title: 'Offers and discounts',
          details: 'New offers and discounts, new products and special deals',
          time: '9:00',
          unreadCount: 120,
          initials: 'D',
          avatarView: PersonalizationAvatarView.danger,
          onTap: () {},
        ),
        PersonalizationMessageGroup(
          title: 'Bonuses',
          details: 'Bonuses added and spent',
          time: 'Yesterday',
          initials: 'B',
          avatarView: PersonalizationAvatarView.warning,
          onTap: () {},
        ),
      ],
    );
  }),
  _Exhibit('Messages: Message — with a title and without', (context) {
    // The bubbles are cards: they stand on the screen's ground.
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: _Column(
          children: [
            PersonalizationMessageDate(label: '20 December 2026'),
            PersonalizationMessage(
              title: 'Order 120 is created',
              text:
                  'We have received your order and will pack it today. The '
                  'courier calls an hour before the delivery.',
              time: '9:00',
            ),
            PersonalizationMessage(
              title: 'Order 120 is delivered',
              text: 'Thank you!',
              time: '11:25',
            ),
            PersonalizationMessage(text: 'See you', time: '2 minutes ago'),
          ],
        ),
      ),
    );
  }),
  // --- Profile ----------------------------------------------------------------
  _Exhibit('Profile: Profile Card — with editing and without', (context) {
    return _Column(
      children: [
        PersonalizationProfileCard(
          name: 'User Name',
          details: '+7 (123) 123-45-67',
          initials: 'UN',
          onEdit: () {},
          iconBuilder: _icon,
        ),
        PersonalizationProfileCard(
          name: 'A user with a picture and a long name',
          image: _image('jacket'),
        ),
      ],
    );
  }),
  // --- Product gallery --------------------------------------------------------
  _Exhibit(
    'Product gallery — a badge, a heart; "Next" turns it from outside',
    (context) => const _ProductGalleryExhibit(),
  ),
  _Exhibit('Product gallery — one picture; none', (context) {
    return _Row(
      children: [
        SizedBox(
          width: 160,
          child: PersonalizationProductGallery(
            images: [_image('bottle')],
            badgeText: 'New',
            badgeView: PersonalizationBadgeView.success,
          ),
        ),
        const SizedBox(width: 160, child: PersonalizationProductGallery()),
      ],
    );
  }),
  // --- Reviews ----------------------------------------------------------------
  _Exhibit('Reviews: Rating Summary, Rating Bars', (context) {
    return _Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PersonalizationRatingSummary(
          value: '4.9',
          rating: 4.9,
          countText: '12 reviews',
          iconBuilder: _icon,
        ),
        PersonalizationRatingBars(
          counts: const [11, 0, 1, 0, 0],
          onRowTap: (stars) =>
              PersonalizationToast.show(context, '$stars stars'),
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Reviews: Reviewed Product', (context) {
    return PersonalizationReviewedProduct(
      image: _image('headphones'),
      brand: 'Sony',
      name: 'Wireless headphones with noise cancelling, 30 hours of music',
      onTap: () {},
    );
  }),
  _Exhibit('Reviews: User Review — everything; only a rating', (context) {
    return _Column(
      children: [
        PersonalizationUserReview(
          productImage: _image('headphones'),
          productBrand: 'Sony',
          productName: 'Wireless headphones with noise cancelling',
          onProductTap: () {},
          rating: 5,
          date: '19 September 2025',
          time: '10:35',
          recommendation: 'I recommend this product',
          sections: _reviewSections,
          photos: _reviewPhotos.take(3).toList(),
          onPhotoTap: (index) => _openPhotos(context, index),
          iconBuilder: _icon,
        ),
        const PersonalizationUserReview(
          rating: 2,
          date: '1 September 2025',
          iconBuilder: _icon,
        ),
      ],
    );
  }),
  _Exhibit('Reviews: Product Review — someone else\'s', (context) {
    return PersonalizationProductReview(
      author: 'Username',
      date: '25.09.2026 | 10:35',
      initials: 'UN',
      rating: 4,
      recommendation: 'I recommend this product',
      sections: _reviewSections,
      photos: _reviewPhotos.take(2).toList(),
      onPhotoTap: (index) => _openPhotos(context, index),
      iconBuilder: _icon,
    );
  }),
  _Exhibit(
    'Reviews: Review Photos — editable up to 5; a photo opens the viewer',
    (context) => const _ReviewPhotosExhibit(),
  ),
  _Exhibit('Reviews: Input Field with many lines — MD, danger, disabled', (
    context,
  ) {
    return _Column(
      children: [
        for (final (label, text, danger, enabled) in [
          ('Pros', 'Reliable and light', false, true),
          ('Cons', '', false, true),
          ('Comment', 'Too short', true, true),
          ('Closed', 'Not editable any more', false, false),
        ])
          PersonalizationInputField(
            size: PersonalizationInputFieldSize.md,
            type: PersonalizationInputFieldType.input,
            multiline: true,
            label: label,
            placeholder: 'Value',
            message: danger ? 'Write at least 20 letters' : null,
            danger: danger,
            enabled: enabled,
            controller: TextEditingController(text: text),
          ),
      ],
    );
  }),
];

/// Two items of a cart whose state the exhibit keeps.
class _CartItemExhibit extends StatefulWidget {
  const _CartItemExhibit();

  @override
  State<_CartItemExhibit> createState() => _CartItemExhibitState();
}

class _CartItemExhibitState extends State<_CartItemExhibit> {
  final Map<String, (String, String, String?)> _goods = {
    'pegasus': ('Air Zoom Pegasus 41 running shoes', r'$140', r'$165'),
    'headphones': ('Wireless headphones', r'$299', null),
  };
  final Set<String> _selected = {'headphones'};
  final Set<String> _favorites = {'pegasus'};
  final Map<String, int> _quantities = {};

  void _toggle(Set<String> set, String id, bool on) =>
      setState(() => on ? set.add(id) : set.remove(id));

  @override
  Widget build(BuildContext context) {
    return _Column(
      children: [
        for (final MapEntry(key: id, value: (name, price, oldPrice))
            in _goods.entries)
          PersonalizationCartItem(
            image: _image(id),
            price: price,
            oldPrice: oldPrice,
            name: name,
            selected: _selected.contains(id),
            onSelectedChanged: (on) => _toggle(_selected, id, on),
            isFavorite: _favorites.contains(id),
            onFavoriteChanged: (on) => _toggle(_favorites, id, on),
            onRemove: () => PersonalizationToast.show(context, 'Remove $name'),
            quantity: _quantities[id] ?? 1,
            maxQuantity: 9,
            onQuantityChanged: (value) =>
                setState(() => _quantities[id] = value),
            actionText: 'Buy now',
            onAction: () => PersonalizationToast.show(context, 'Buy $name'),
            onTap: () => PersonalizationToast.show(context, name),
            iconBuilder: _icon,
          ),
      ],
    );
  }
}

class _ProductGalleryExhibit extends StatefulWidget {
  const _ProductGalleryExhibit();

  @override
  State<_ProductGalleryExhibit> createState() => _ProductGalleryExhibitState();
}

class _ProductGalleryExhibitState extends State<_ProductGalleryExhibit> {
  int _index = 0;
  bool _favorite = false;

  @override
  Widget build(BuildContext context) {
    return _Column(
      children: [
        PersonalizationProductGallery(
          images: _reviewPhotos,
          selectedIndex: _index,
          onIndexChanged: (index) => setState(() => _index = index),
          badgeText: 'Offer 2+1',
          isFavorite: _favorite,
          onFavoriteChanged: (value) => setState(() => _favorite = value),
          onImageTap: (index) => _openPhotos(context, index),
        ),
        PersonalizationButton(
          label: 'Next',
          size: PersonalizationButtonSize.sm,
          view: PersonalizationButtonView.secondary,
          onPressed: () =>
              setState(() => _index = (_index + 1) % _reviewPhotos.length),
        ),
      ],
    );
  }
}

class _ReviewPhotosExhibit extends StatefulWidget {
  const _ReviewPhotosExhibit();

  @override
  State<_ReviewPhotosExhibit> createState() => _ReviewPhotosExhibitState();
}

class _ReviewPhotosExhibitState extends State<_ReviewPhotosExhibit> {
  final ValueNotifier<List<ImageProvider>> _photos =
      ValueNotifier<List<ImageProvider>>(_reviewPhotos.take(3).toList());

  @override
  void dispose() {
    _photos.dispose();
    super.dispose();
  }

  void _remove(int index) =>
      _photos.value = [..._photos.value]..removeAt(index);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ImageProvider>>(
      valueListenable: _photos,
      builder: (context, photos, _) => PersonalizationReviewPhotos(
        photos: photos,
        onPhotoTap: (index) => PersonalizationReviewPhotoViewer.show(
          context,
          photos: _photos,
          initialIndex: index,
          onRemove: _remove,
          iconBuilder: _icon,
        ),
        onRemove: _remove,
        onAdd: () => _photos.value = [
          ...photos,
          _reviewPhotos[photos.length % _reviewPhotos.length],
        ],
        iconBuilder: _icon,
      ),
    );
  }
}

/// The photos of a review on the full screen, without deleting.
void _openPhotos(BuildContext context, int index) =>
    PersonalizationReviewPhotoViewer.show(
      context,
      photos: ValueNotifier<List<ImageProvider>>(_reviewPhotos),
      initialIndex: index,
      iconBuilder: _icon,
    );

final List<ImageProvider> _reviewPhotos = [
  for (final seed in ['headphones', 'watch', 'sunglasses', 'bottle', 'jacket'])
    _image(seed),
];

final List<PersonalizationOrderCardProduct> _orderProducts = [
  for (final (seed, price, quantity) in [
    ('pegasus', r'$140', '2 pcs'),
    ('watch', r'$199', '1 pc'),
    ('backpack', r'$89', '5 pcs'),
    ('bottle', r'$12', '1 pc'),
    ('sunglasses', r'$65', '1 pc'),
  ])
    PersonalizationOrderCardProduct(
      image: _image(seed),
      price: price,
      quantityText: quantity,
    ),
];

const List<PersonalizationReviewSection> _reviewSections = [
  PersonalizationReviewSection(
    title: 'Pros',
    text: 'Light, the sound is clear, the battery lasts for a week of work.',
  ),
  PersonalizationReviewSection(title: 'Cons', text: 'None so far'),
];
