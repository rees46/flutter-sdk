import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _card => find.byType(PersonalizationOrderCard);
Finder get _product => find.byType(PersonalizationOrderProduct);
Finder get _image => find.byType(PersonalizationProductImage);
Finder get _button => find.byType(PersonalizationButton);

const List<PersonalizationOrderCardProduct> _products = [
  PersonalizationOrderCardProduct(price: '500', quantityText: '2 x'),
  PersonalizationOrderCardProduct(price: '1500', quantityText: '1 x'),
  PersonalizationOrderCardProduct(price: '350'),
  PersonalizationOrderCardProduct(price: '1500', quantityText: '1 x'),
];

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 360,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    kitHost(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: SizedBox(width: width, child: child),
        ),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

/// The bar of the header.
Finder get _bar => find.descendant(
  of: find.byType(IntrinsicHeight),
  matching: find.byType(DecoratedBox),
);

void main() {
  group('product', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('100 x 128 with a badge and a price, ${brightness.name}', (
        tester,
      ) async {
        await _pump(
          tester,
          const Align(
            child: PersonalizationOrderProduct(
              price: '500',
              quantityText: '2 x',
            ),
          ),
          brightness: brightness,
        );
        final product = tester.getRect(_product);
        expect(product.size, const Size(100, 128));
        final image = tester.getRect(_image);
        expect(image, product.topLeft & const Size(100, 100));
        expect(
          tester
              .widget<ClipRRect>(
                find.descendant(of: _image, matching: find.byType(ClipRRect)),
              )
              .borderRadius,
          BorderRadius.circular(PersonalizationRadius.buttonSm),
        );
        final badge = find.byType(PersonalizationBadge);
        expect(
          tester.widget<PersonalizationBadge>(badge).view,
          PersonalizationBadgeView.secondary,
        );
        expect(
          tester.widget<PersonalizationBadge>(badge).size,
          PersonalizationBadgeSize.sm,
        );
        expect(
          tester.getRect(badge).bottomLeft,
          image.bottomLeft + const Offset(4, -4),
        );
        final price = kitTextStyle(tester, '500');
        expect(price.color, colors.textPrimary);
        expect(price.fontSize, 16);
        expect(kitLineHeight(price), 24);
        expect(price.fontWeight, FontWeight.w600);
      });
    }

    testWidgets('without a quantity there is no badge; a press', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        Align(
          child: PersonalizationOrderProduct(price: '500', onTap: () => taps++),
        ),
      );
      expect(find.byType(PersonalizationBadge), findsNothing);
      await tester.tap(_image);
      await tester.tap(find.text('500'));
      expect(taps, 2);
    });
  });

  group('card', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the bar, the texts and the border, ${brightness.name}', (
        tester,
      ) async {
        final bars = {
          PersonalizationOrderStatus.neutral: colors.neutralSubtle,
          PersonalizationOrderStatus.info: colors.semanticInfo,
          PersonalizationOrderStatus.success: colors.semanticSuccess,
          PersonalizationOrderStatus.warning: colors.semanticWarning,
          PersonalizationOrderStatus.danger: colors.semanticDanger,
        };
        expect(bars.keys, unorderedEquals(PersonalizationOrderStatus.values));
        for (final MapEntry(key: status, value: bar) in bars.entries) {
          await _pump(
            tester,
            PersonalizationOrderCard(
              title: 'Received',
              delivery: 'Courier',
              status: status,
            ),
            brightness: brightness,
          );
          final decoration =
              tester.widget<DecoratedBox>(_bar).decoration as BoxDecoration;
          expect(decoration.color, bar, reason: status.name);
          expect(
            decoration.borderRadius,
            BorderRadius.circular(PersonalizationRadius.rounded),
          );
        }
        final title = kitTextStyle(tester, 'Received');
        expect(title.color, colors.textPrimary);
        expect(title.fontSize, 20);
        expect(kitLineHeight(title), 28);
        expect(title.fontWeight, FontWeight.w600);
        final delivery = kitTextStyle(tester, 'Courier');
        expect(delivery.color, colors.textPrimary);
        expect(delivery.fontSize, 16);
        expect(kitLineHeight(delivery), 20);

        final frame = tester.widget<DecoratedBox>(
          find.descendant(of: _card, matching: find.byType(DecoratedBox)).first,
        );
        expect(frame.position, DecorationPosition.foreground);
        final decoration = frame.decoration as BoxDecoration;
        expect(decoration.color, isNull);
        expect(decoration.border, Border.all(color: colors.lineGeneric));
        expect(
          decoration.borderRadius,
          BorderRadius.circular(PersonalizationRadius.card),
        );
      });
    }

    testWidgets('geometry: 270 high as drawn', (tester) async {
      await _pump(
        tester,
        PersonalizationOrderCard(
          title: 'Received',
          delivery: 'Courier',
          products: _products,
          actionText: 'Rate',
          onAction: () {},
        ),
      );
      final card = tester.getRect(_card);
      expect(card.size, const Size(360, 270));
      // The border of 1 takes its place, then 16.
      final bar = tester.getRect(_bar);
      expect(bar, card.topLeft + const Offset(17, 13) & const Size(4, 48));
      expect(tester.getRect(find.text('Received')).left, bar.right + 12);
      final first = tester.getRect(_product.first);
      expect(first.topLeft, Offset(bar.left, bar.bottom + 12));
      expect(tester.getRect(_product.at(1)).left - first.right, 4);
      final button = tester.getRect(_button);
      expect(button.top, first.bottom + 12);
      expect(button.left, card.left + 17);
      expect(button.size, const Size(326, 40));
      expect(card.bottom - button.bottom, 17);
    });

    testWidgets('the products run under the border to the edge; the last one '
        'stops before it', (tester) async {
      await _pump(
        tester,
        const PersonalizationOrderCard(title: 'Received', products: _products),
      );
      final card = tester.getRect(_card);
      final list = find.byType(SingleChildScrollView).last;
      expect(tester.getRect(list).left, card.left);
      expect(tester.getRect(list).right, card.right);
      expect(tester.getRect(_product.last).left, lessThan(card.right));
      expect(tester.getRect(_product.last).right, greaterThan(card.right));
      await tester.drag(_product.first, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(_product.last).right, card.right - 17);
    });

    testWidgets('optional parts', (tester) async {
      await _pump(tester, const PersonalizationOrderCard(title: 'Received'));
      expect(_product, findsNothing);
      expect(_button, findsNothing);
      // 13 + 28 + 17.
      expect(tester.getSize(_card).height, 58);
      await _pump(
        tester,
        const PersonalizationOrderCard(title: 'Received', actionText: 'Rate'),
      );
      expect(_button, findsNothing);
    });

    testWidgets('presses', (tester) async {
      final log = <String>[];
      await _pump(
        tester,
        PersonalizationOrderCard(
          title: 'Received',
          products: _products,
          onProductTap: (index) => log.add('product $index'),
          actionText: 'Rate',
          onAction: () => log.add('action'),
          onTap: () => log.add('card'),
        ),
      );
      await tester.tap(_product.at(1));
      await tester.tap(find.text('Rate'));
      await tester.tap(find.text('Received'));
      expect(log, ['product 1', 'action', 'card']);
    });

    testWidgets('a long title wraps, the bar is as tall; large fonts', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await _pump(
          tester,
          PersonalizationOrderCard(
            title: 'Expected on the seventh of October',
            delivery: 'Courier',
            products: _products,
            actionText: 'Rate',
            onAction: () {},
          ),
          width: 320,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final title = tester.getRect(
          find.text('Expected on the seventh of October'),
        );
        expect(title.height, greaterThan(28 * scale));
        expect(
          tester.getRect(_bar).height,
          title.height + tester.getSize(find.text('Courier')).height,
        );
      }
    });

    testWidgets('for the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        PersonalizationOrderCard(
          title: 'Received',
          delivery: 'Courier',
          products: const [PersonalizationOrderCardProduct(price: '500')],
          onProductTap: (_) {},
          onTap: () {},
        ),
      );
      expect(
        tester.getSemantics(find.text('Received')),
        matchesSemantics(
          label: 'Received\nCourier',
          isButton: true,
          hasTapAction: true,
          children: [
            matchesSemantics(
              hasImplicitScrolling: true,
              children: [
                matchesSemantics(
                  label: '500',
                  isButton: true,
                  hasTapAction: true,
                ),
              ],
            ),
          ],
        ),
      );
      semantics.dispose();
    });
  });
}
