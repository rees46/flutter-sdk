import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

const PersonalizationProductRating _rating = PersonalizationProductRating(
  value: '0',
  reviews: 0,
);

/// A card of the design file: a one-line name, an old price, a badge and a button.
Widget _card(
  PersonalizationProductCardType type, {
  PersonalizationProductRating? rating = _rating,
  bool isFavorite = false,
  ValueChanged<bool>? onFavoriteChanged,
  VoidCallback? onTap,
  String favoriteLabel = 'Favorites',
}) => SizedBox(
  width: switch (type) {
    PersonalizationProductCardType.carousel => 220,
    PersonalizationProductCardType.grid => 161,
    PersonalizationProductCardType.list => 391,
  },
  child: PersonalizationProductCard(
    type: type,
    brand: 'Brand',
    name: 'Product',
    price: 'Price',
    oldPrice: 'Old',
    discount: '-5%',
    actionText: 'Buy',
    rating: rating,
    onAction: () {},
    onTap: onTap,
    isFavorite: isFavorite,
    onFavoriteChanged: onFavoriteChanged,
    favoriteLabel: favoriteLabel,
    iconBuilder: kitIcon,
  ),
);

Finder get _cardFinder => find.byType(PersonalizationProductCard);
Finder get _image => find.byType(PersonalizationProductImage);
Finder get _heart => find.byType(PersonalizationHeartBadge);

void main() {
  testWidgets('heights of the cards against the design file, with a rating and '
      'without it', (tester) async {
    for (final (type, rated, unrated) in [
      (PersonalizationProductCardType.carousel, 390.0, 358.0),
      (PersonalizationProductCardType.grid, 327.0, 295.0),
      (PersonalizationProductCardType.list, 120.0, 120.0),
    ]) {
      for (final (rating, height) in [(_rating, rated), (null, unrated)]) {
        await tester.pumpWidget(
          kitHost(
            UnconstrainedBox(
              constrainedAxis: Axis.horizontal,
              child: _card(type, rating: rating),
            ),
          ),
        );
        expect(
          tester.getSize(_cardFinder).height,
          height,
          reason:
              '${type.name} ${rating == null ? 'without' : 'with'} a rating',
        );
      }
    }
  });

  testWidgets('without the callback there is no heart and nothing moves', (
    tester,
  ) async {
    for (final type in PersonalizationProductCardType.values) {
      await tester.pumpWidget(kitHost(_card(type, isFavorite: true)));
      expect(_heart, findsNothing);
      final badge = tester.getRect(find.byType(PersonalizationBadge));
      final image = tester.getRect(_image);
      switch (type) {
        case PersonalizationProductCardType.carousel:
          expect(badge.topRight, image.topRight + const Offset(-8, 8));
        case PersonalizationProductCardType.grid:
          expect(badge.topRight, image.topRight + const Offset(-4, 4));
        case PersonalizationProductCardType.list:
          expect(badge.left, greaterThan(image.right));
      }
    }
  });

  testWidgets('the heart is in the top right corner of the image, 4 from its '
      'edges; the badge of the image makes room for it', (tester) async {
    for (final type in PersonalizationProductCardType.values) {
      await tester.pumpWidget(kitHost(_card(type)));
      final height = tester.getSize(_cardFinder).height;
      await tester.pumpWidget(kitHost(_card(type, onFavoriteChanged: (_) {})));
      final image = tester.getRect(_image);
      final heart = tester.getRect(_heart);
      expect(heart.size, const Size(24, 24), reason: type.name);
      expect(heart.topRight, image.topRight + const Offset(-4, 4));
      expect(tester.getSize(_cardFinder).height, height);

      final badge = tester.getRect(find.byType(PersonalizationBadge));
      if (type == PersonalizationProductCardType.list) {
        expect(badge.left, greaterThan(image.right));
      } else {
        expect(badge.bottomLeft, image.bottomLeft + const Offset(4, -4));
        expect(badge.overlaps(heart), isFalse);
      }
    }
  });

  testWidgets('the state of the heart is the host\'s', (tester) async {
    for (final favorite in [false, true]) {
      await tester.pumpWidget(
        kitHost(
          _card(
            PersonalizationProductCardType.grid,
            isFavorite: favorite,
            onFavoriteChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.widget<PersonalizationHeartBadge>(_heart).checked,
        favorite,
      );
    }
  });

  testWidgets('a press on the heart, anywhere in its corner of 44, does not '
      'press the card', (tester) async {
    for (final type in PersonalizationProductCardType.values) {
      var taps = 0;
      final changes = <bool>[];
      await tester.pumpWidget(
        kitHost(
          _card(
            type,
            isFavorite: true,
            onFavoriteChanged: changes.add,
            onTap: () => taps++,
          ),
        ),
      );
      final image = tester.getRect(_image);
      await tester.tap(_heart);
      await tester.tapAt(image.topRight + const Offset(-1, 1));
      await tester.tapAt(image.topRight + const Offset(-43, 43));
      expect(changes, [false, false, false], reason: type.name);
      expect(taps, 0);
      await tester.tapAt(image.topRight + const Offset(-46, 10));
      await tester.tap(find.text('Product'));
      expect(taps, 2, reason: type.name);
      expect(changes, hasLength(3));
    }
  });

  testWidgets('right to left the heart is on the left', (tester) async {
    await tester.pumpWidget(
      kitHost(
        Directionality(
          textDirection: TextDirection.rtl,
          child: _card(
            PersonalizationProductCardType.grid,
            onFavoriteChanged: (_) {},
          ),
        ),
      ),
    );
    expect(
      tester.getRect(_heart).topLeft,
      tester.getRect(_image).topLeft + const Offset(4, 4),
    );
  });

  testWidgets('the reader gets a switch with its label and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      kitHost(
        _card(
          PersonalizationProductCardType.carousel,
          isFavorite: true,
          onFavoriteChanged: (_) {},
          favoriteLabel: 'Wish list',
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Wish list'));
    expect(node.rect.size, const Size(44, 44));
    expect(
      node,
      matchesSemantics(
        label: 'Wish list',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  group('lists', () {
    const products = [
      PersonalizationProduct(id: '1', name: 'One', price: '1'),
      PersonalizationProduct(id: '2', name: 'Two', price: '2'),
      PersonalizationProduct(id: '3', name: 'Three', price: '3'),
    ];
    final changes = <(String, bool)>[];

    /// Every list of cards of the kit, with hearts or without.
    List<Widget> lists({Set<String> ids = const {}, bool hearts = true}) {
      final void Function(PersonalizationProduct, bool)? onFavorite = hearts
          ? (product, isFavorite) => changes.add((product.id, isFavorite))
          : null;
      return [
        for (final layout in PersonalizationProductsLayout.values) ...[
          PersonalizationProductsList(
            layout: layout,
            products: products,
            favoriteIds: ids,
            onFavoriteChanged: onFavorite,
          ),
          PersonalizationProductsBlock(
            layout: layout,
            products: products,
            favoriteIds: ids,
            onFavoriteChanged: onFavorite,
          ),
          PersonalizationCatalog(
            layout: layout,
            products: products,
            scrollable: false,
            favoriteIds: ids,
            onFavoriteChanged: onFavorite,
          ),
        ],
      ];
    }

    List<bool> checked(WidgetTester tester) => [
      for (final heart in tester.widgetList<PersonalizationHeartBadge>(_heart))
        heart.checked,
    ];

    Future<void> pump(WidgetTester tester, Widget list) => tester.pumpWidget(
      kitHost(SingleChildScrollView(child: SizedBox(width: 760, child: list))),
    );

    testWidgets('no callback, no hearts', (tester) async {
      for (final list in lists(ids: {'1'}, hearts: false)) {
        await pump(tester, list);
        expect(_heart, findsNothing, reason: '$list');
      }
    });

    testWidgets('the hearts are the host\'s set, a press goes to the host', (
      tester,
    ) async {
      for (final list in lists(ids: {'2'})) {
        changes.clear();
        await pump(tester, list);
        expect(checked(tester), [false, true, false], reason: '$list');
        await tester.tap(_heart.first);
        await tester.tap(_heart.at(1));
        expect(changes, [('1', true), ('2', false)], reason: '$list');
        // Controlled: nothing turns until the host says so.
        await tester.pump();
        expect(checked(tester), [false, true, false]);
      }
      final all = lists(ids: {'1', '2', '3'});
      await pump(tester, all.first);
      expect(checked(tester), [true, true, true]);
    });
  });
}
