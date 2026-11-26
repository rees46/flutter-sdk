import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

List<Color?> _dots(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(PersonalizationDots),
      matching: find.byType(DecoratedBox),
    ),
  ))
    (box.decoration as BoxDecoration).color,
];

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('round dots, also on dark, ${brightness.name}', (tester) async {
      for (final (dots, idle) in [
        (
          const PersonalizationDots(
            count: 3,
            selectedIndex: 1,
            view: PersonalizationDotsView.round,
          ),
          colors.lineGeneric,
        ),
        (
          const PersonalizationDots(
            count: 3,
            selectedIndex: 1,
            onDark: true,
            view: PersonalizationDotsView.round,
          ),
          colors.textLightHint,
        ),
      ]) {
        await tester.pumpWidget(kitHost(dots, brightness: brightness));
        await tester.pumpAndSettle();
        expect(_dots(tester), [idle, colors.brandPrimary, idle]);
        // The geometry of the released dots.
        expect(
          tester.getSize(find.byType(PersonalizationDots)),
          const Size(3 * 16 + 2 * 12, 32),
        );
      }
    });

    testWidgets('bars, also on dark, ${brightness.name}', (tester) async {
      for (final (onDark, idle) in [
        (false, colors.neutralSubtle),
        (true, colors.textLightHint),
      ]) {
        await tester.pumpWidget(
          kitHost(
            // Bars are the default.
            PersonalizationDots(count: 3, selectedIndex: 1, onDark: onDark),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(_dots(tester), [idle, colors.brandPrimary, idle]);
        final drawn = tester.getRect(find.byType(PersonalizationDots));
        expect(drawn.size, const Size(3 * 24 + 2 * 4, 20));
        final bars = find.descendant(
          of: find.byType(PersonalizationDots),
          matching: find.byType(DecoratedBox),
        );
        for (int index = 0; index < 3; index++) {
          expect(
            tester.getRect(bars.at(index)),
            drawn.topLeft + Offset(index * 28, 8) & const Size(24, 4),
          );
          expect(
            (tester.widget<DecoratedBox>(bars.at(index)).decoration
                    as BoxDecoration)
                .borderRadius,
            BorderRadius.circular(999),
          );
        }
      }
    });
  }

  testWidgets('the carousel block: bars 16 under the cards, cards 16 apart, '
      'the title 16 over them', (tester) async {
    const products = [
      PersonalizationProduct(id: '1', name: 'One', price: '1'),
      PersonalizationProduct(id: '2', name: 'Two', price: '2'),
      PersonalizationProduct(id: '3', name: 'Three', price: '3'),
    ];
    await tester.pumpWidget(
      kitHost(
        const SingleChildScrollView(
          child: SizedBox(
            width: 402,
            child: PersonalizationProductsBlock(
              title: 'We also recommend',
              showDots: true,
              products: products,
            ),
          ),
        ),
      ),
    );
    final dots = find.byType(PersonalizationDots);
    expect(
      tester.widget<PersonalizationDots>(dots).view,
      PersonalizationDotsView.bar,
    );
    expect(tester.widget<PersonalizationDots>(dots).count, 3);
    final cards = find.byType(PersonalizationProductCard);
    final first = tester.getRect(cards.first);
    final second = tester.getRect(cards.at(1));
    expect(second.left - first.right, 16);
    expect(tester.getRect(dots).top - first.bottom, 16);
    expect(tester.getRect(dots).height, 20);
    expect(
      first.top - tester.getRect(find.byType(PersonalizationTitle)).bottom,
      16,
    );
  });
}
