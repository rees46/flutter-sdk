import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Widget _host(Widget child) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, child: child),
  ),
);

const List<PersonalizationProduct> _rated = <PersonalizationProduct>[
  PersonalizationProduct(
    id: '1',
    name: 'Rated',
    price: '1',
    rating: PersonalizationProductRating(value: '4,7', reviews: 12),
  ),
];

void main() {
  testWidgets('no title and no show-all button — no title row', (tester) async {
    for (final title in <String?>[null, '']) {
      await tester.pumpWidget(
        _host(
          PersonalizationProductsBlock(
            layout: PersonalizationProductsLayout.list,
            title: title,
            products: _rated,
          ),
        ),
      );
      expect(find.byType(PersonalizationTitle), findsNothing);
      expect(find.text('Rated'), findsOneWidget);
    }
  });

  testWidgets('the show-all button keeps the title row without a title', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        PersonalizationProductsBlock(showAllText: 'Show all', products: _rated),
      ),
    );
    expect(find.byType(PersonalizationTitle), findsOneWidget);
    expect(find.text('Show all'), findsOneWidget);
  });

  testWidgets('the rating shows only with showRating', (tester) async {
    Widget block({required bool showRating}) => _host(
      PersonalizationProductsBlock(
        title: 'Rated',
        layout: PersonalizationProductsLayout.grid,
        showRating: showRating,
        products: _rated,
      ),
    );

    await tester.pumpWidget(block(showRating: true));
    expect(find.byType(PersonalizationRating), findsOneWidget);

    await tester.pumpWidget(block(showRating: false));
    expect(find.byType(PersonalizationRating), findsNothing);
  });

  testWidgets('the carousel runs to the edges of the block: the cards scroll '
      'under them from an inset of 16', (tester) async {
    await tester.pumpWidget(
      kitHost(
        const SingleChildScrollView(
          child: SizedBox(
            width: 402,
            child: PersonalizationProductsBlock(
              title: 'We also recommend',
              products: [
                PersonalizationProduct(id: '1', name: 'One', price: '1'),
                PersonalizationProduct(id: '2', name: 'Two', price: '2'),
                PersonalizationProduct(id: '3', name: 'Three', price: '3'),
              ],
            ),
          ),
        ),
      ),
    );
    final block = tester.getRect(find.byType(PersonalizationProductsBlock));
    final strip = tester.getRect(
      find.descendant(
        of: find.byType(PersonalizationProductsList),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(strip.left, block.left);
    expect(strip.right, block.right);
    final cards = find.byType(PersonalizationProductCard);
    expect(tester.getRect(cards.first).left, block.left + 16);
    await tester.drag(find.text('One'), const Offset(-100, 0));
    await tester.pump();
    expect(tester.getRect(cards.first).left, lessThan(block.left + 16));
  });

  testWidgets('the title stands 16 over the cards in every layout', (
    tester,
  ) async {
    const products = [
      PersonalizationProduct(id: '1', name: 'One', price: '1'),
      PersonalizationProduct(id: '2', name: 'Two', price: '2'),
      PersonalizationProduct(id: '3', name: 'Three', price: '3'),
    ];
    for (final layout in PersonalizationProductsLayout.values) {
      await tester.pumpWidget(
        kitHost(
          SingleChildScrollView(
            child: SizedBox(
              width: 402,
              child: PersonalizationProductsBlock(
                layout: layout,
                title: 'We also recommend',
                products: products,
              ),
            ),
          ),
        ),
      );
      final block = tester.getRect(find.byType(PersonalizationProductsBlock));
      final title = tester.getRect(find.byType(PersonalizationTitle));
      final cards = find.byType(PersonalizationProductCard);
      expect(title.height, 32, reason: layout.name);
      // 16 inside the block on every side.
      expect(title.topLeft - block.topLeft, const Offset(16, 16));
      expect(title.right, block.right - 16);
      expect(tester.getRect(cards.first).left, block.left + 16);
      expect(tester.getRect(cards.first).top - title.bottom, 16);
      expect(block.bottom - tester.getRect(cards.last).bottom, 16);
      final second = tester.getRect(cards.at(1));
      final first = tester.getRect(cards.first);
      if (layout == PersonalizationProductsLayout.list) {
        expect(second.top - first.bottom, 16);
      } else {
        expect(second.left - first.right, 16, reason: layout.name);
      }
    }
  });
}
