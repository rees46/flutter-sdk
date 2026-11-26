import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _card => find.byType(PersonalizationCartItem);
Finder get _image => find.byType(PersonalizationProductImage);
Finder get _field => find.byType(PersonalizationInputField);
Finder get _checkbox => find.byType(PersonalizationCheckbox);
Finder _icon(String asset) => kitIconFinder(asset);

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  Brightness brightness = Brightness.light,
  double width = 391,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    kitHost(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: SizedBox(width: width, child: card),
        ),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

/// A card with every part.
PersonalizationCartItem _full({
  bool selected = true,
  bool isFavorite = true,
  bool quantityEnabled = true,
  String name = 'Product',
  String action = 'Buy',
  int quantity = 1,
  void Function(String)? log,
}) {
  final call = log ?? (_) {};
  return PersonalizationCartItem(
    price: '100',
    oldPrice: '150',
    name: name,
    selected: selected,
    onSelectedChanged: (value) => call('selected $value'),
    isFavorite: isFavorite,
    onFavoriteChanged: (value) => call('favorite $value'),
    onRemove: () => call('remove'),
    quantity: quantity,
    quantityEnabled: quantityEnabled,
    onQuantityChanged: (value) => call('quantity $value'),
    actionText: action,
    onAction: () => call('action'),
    onTap: () => call('tap'),
    iconBuilder: kitIcon,
  );
}

/// The quantity is the host's, with what it accepts.
class _Cart extends StatefulWidget {
  const _Cart({super.key, this.accept = true, this.max});

  final bool accept;
  final int? max;

  @override
  State<_Cart> createState() => _CartState();
}

class _CartState extends State<_Cart> {
  int quantity = 2;
  final List<int> asked = <int>[];

  @override
  Widget build(BuildContext context) => PersonalizationCartItem(
    price: '100',
    name: 'Product',
    quantity: quantity,
    maxQuantity: widget.max,
    onQuantityChanged: (value) {
      asked.add(value);
      if (widget.accept) setState(() => quantity = value);
    },
    iconBuilder: kitIcon,
  );
}

String _value(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('colours and texts, ${brightness.name}', (tester) async {
      await _pump(tester, _full(), brightness: brightness);
      final price = kitTextStyle(tester, '100');
      expect(price.color, colors.textPrimary);
      expect(price.fontSize, 16);
      expect(kitLineHeight(price), 24);
      expect(price.fontWeight, FontWeight.w600);
      final old = kitTextStyle(tester, '150');
      expect(old.color, colors.textHint);
      expect(old.fontSize, 14);
      expect(kitLineHeight(old), closeTo(20, 0.001));
      expect(old.decoration, isNull);
      final name = kitTextStyle(tester, 'Product');
      expect(name.color, colors.textPrimary);
      expect(name.fontSize, 14);
      expect(kitLineHeight(name), closeTo(20, 0.001));

      expect(
        kitIconOf(tester, PersonalizationIcons.heartFill).color,
        colors.semanticDanger,
      );
      expect(
        kitIconOf(tester, PersonalizationIcons.trashCanAlt).color,
        colors.textSecondary,
      );
      final plate = tester
          .widget<DecoratedBox>(
            find
                .ancestor(of: _checkbox, matching: find.byType(DecoratedBox))
                .first,
          )
          .decoration;
      expect((plate as BoxDecoration).color, colors.brandBackground);

      await _pump(tester, _full(isFavorite: false), brightness: brightness);
      expect(
        kitIconOf(tester, PersonalizationIcons.heart).color,
        colors.textSecondary,
      );
    });
  }

  testWidgets('geometry: 391 x 156 as drawn', (tester) async {
    await _pump(tester, _full());
    final card = tester.getRect(_card);
    expect(card.size, const Size(391, 156));
    final image = tester.getRect(_image);
    expect(image.topLeft, card.topLeft);
    expect(image.size, const Size(120, 120));
    expect(
      tester
          .widget<ClipRRect>(
            find.descendant(of: _image, matching: find.byType(ClipRRect)),
          )
          .borderRadius,
      BorderRadius.circular(PersonalizationRadius.buttonSm),
    );
    final price = tester.getRect(find.text('100'));
    final old = tester.getRect(find.text('150'));
    final name = tester.getRect(find.text('Product'));
    expect(price.topLeft, image.topRight + const Offset(12, 0));
    expect(old.left - price.right, 4);
    expect(name.left, price.left);
    expect(name.top - price.bottom, 4);

    // The check in the corner of the image, on a plate of 24.
    expect(tester.getRect(_checkbox).topLeft, image.topLeft);
    final plate = find
        .ancestor(of: _checkbox, matching: find.byType(DecoratedBox))
        .first;
    expect(tester.getRect(plate), image.topLeft & const Size(24, 24));
    expect(
      (tester.widget<DecoratedBox>(plate).decoration as BoxDecoration)
          .borderRadius,
      const BorderRadiusDirectional.only(bottomEnd: Radius.circular(6)),
    );

    final bottom = image.bottom + 4;
    final heart = tester.getRect(
      find.ancestor(
        of: _icon(PersonalizationIcons.heartFill),
        matching: find.byType(PersonalizationButton),
      ),
    );
    final trash = tester.getRect(
      find.ancestor(
        of: _icon(PersonalizationIcons.trashCanAlt),
        matching: find.byType(PersonalizationButton),
      ),
    );
    expect(heart, Offset(card.left, bottom) & const Size(32, 32));
    expect(trash.size, const Size(32, 32));
    expect(trash.left - heart.right, 8);
    final action = tester.getRect(
      find.ancestor(
        of: find.text('Buy'),
        matching: find.byType(PersonalizationButton),
      ),
    );
    final field = tester.getRect(_field);
    expect(action.right, card.right);
    expect(action.height, 32);
    expect(field.size, const Size(110, 32));
    expect(action.left - field.right, 16);
    expect(field.top, bottom);
  });

  testWidgets('prices share a baseline', (tester) async {
    await _pump(tester, _full());
    double baseline(String text) {
      final box = tester.renderObject<RenderBox>(find.text(text));
      return box.localToGlobal(Offset.zero).dy +
          box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
    }

    expect(baseline('150'), closeTo(baseline('100'), 0.01));
  });

  testWidgets('a part without its callback is not drawn; the quantity stays, '
      'disabled', (tester) async {
    await _pump(
      tester,
      const PersonalizationCartItem(
        price: '100',
        name: 'Product',
        selected: true,
        isFavorite: true,
        actionText: 'Buy',
        iconBuilder: kitIcon,
      ),
    );
    expect(_checkbox, findsNothing);
    expect(_icon(PersonalizationIcons.heartFill), findsNothing);
    expect(_icon(PersonalizationIcons.trashCanAlt), findsNothing);
    expect(find.text('Buy'), findsNothing);
    expect(find.text('150'), findsNothing);
    final field = tester.widget<PersonalizationInputField>(_field);
    expect(field.enabled, isFalse);
    expect(tester.getRect(_field).right, tester.getRect(_card).right);
    expect(tester.getSize(_card).height, 156);

    await _pump(tester, _full(quantityEnabled: false));
    expect(tester.widget<PersonalizationInputField>(_field).enabled, isFalse);
    expect(
      kitIconOf(tester, PersonalizationIcons.plusLarge).color,
      PersonalizationColors.light.textHint,
    );
  });

  testWidgets('presses go where they belong', (tester) async {
    final log = <String>[];
    await _pump(tester, _full(log: log.add));
    final image = tester.getRect(_image);
    await tester.tapAt(image.center);
    await tester.tap(find.text('Product'));
    // The corner of 44 is the check's, what is beside it is the card's.
    await tester.tapAt(image.topLeft + const Offset(43, 43));
    await tester.tapAt(image.topLeft + const Offset(46, 10));
    await tester.tap(_icon(PersonalizationIcons.heartFill));
    await tester.tap(_icon(PersonalizationIcons.trashCanAlt));
    await tester.tap(_icon(PersonalizationIcons.plusLarge));
    await tester.tap(find.text('Buy'));
    expect(log, [
      'tap',
      'tap',
      'selected false',
      'tap',
      'favorite false',
      'remove',
      'quantity 2',
      'action',
    ]);
  });

  testWidgets('the quantity is the host\'s: accepted, refused, bounded', (
    tester,
  ) async {
    await _pump(tester, const _Cart(max: 4));
    final cart = tester.state<_CartState>(find.byType(_Cart));
    await tester.tap(_icon(PersonalizationIcons.plusLarge));
    await tester.pump();
    expect(cart.quantity, 3);
    expect(_value(tester), '3');
    await tester.tap(_icon(PersonalizationIcons.plusLarge));
    await tester.pump();
    await tester.tap(_icon(PersonalizationIcons.plusLarge));
    await tester.pump();
    expect(cart.asked, [3, 4]);

    await tester.enterText(find.byType(TextField), '2');
    await tester.pump();
    expect(cart.quantity, 2);
    // An emptied field goes back to the host's number.
    await tester.enterText(find.byType(TextField), '');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(_value(tester), '2');

    await _pump(tester, const _Cart(key: Key('refuses'), accept: false));
    final refusing = tester.state<_CartState>(find.byType(_Cart));
    await tester.tap(_icon(PersonalizationIcons.plusLarge));
    await tester.pumpAndSettle();
    expect(refusing.asked, [3]);
    expect(_value(tester), '2');
  });

  testWidgets('a long name stops at four lines', (tester) async {
    await _pump(tester, _full(name: 'Word ' * 80));
    expect(tester.getSize(find.text('Word ' * 80)).height, 80);
    expect(tester.getSize(_card).height, 156);
  });

  testWidgets('narrow screens and large fonts: the bottom row wraps and '
      'nothing overlaps', (tester) async {
    for (final (width, scale, action, wraps) in [
      (320.0, 1.0, 'Buy', false),
      (320.0, 1.0, 'Buy it right now', true),
      (320.0, 2.0, 'Buy', true),
      (391.0, 2.0, 'Buy', false),
      // The field and the button stand one over the other, beside the heart.
      (288.0, 3.0, 'Buy', false),
    ]) {
      await _pump(
        tester,
        _full(action: action),
        width: width,
        textScale: scale,
      );
      expect(tester.takeException(), isNull, reason: '$width $scale');
      final card = tester.getRect(_card);
      final parts = [
        tester.getRect(
          find.ancestor(
            of: _icon(PersonalizationIcons.heartFill),
            matching: find.byType(PersonalizationButton),
          ),
        ),
        tester.getRect(_field),
        tester.getRect(
          find.ancestor(
            of: find.text(action),
            matching: find.byType(PersonalizationButton),
          ),
        ),
      ];
      expect(
        parts[1].top >= parts[0].bottom,
        wraps,
        reason: '$width $scale $action',
      );
      // The second line stands at the end.
      if (wraps) expect(parts[2].right, card.right);
      for (final part in parts) {
        expect(part.left, greaterThanOrEqualTo(card.left - 0.01));
        expect(part.right, lessThanOrEqualTo(card.right + 0.01));
        expect(part.bottom, lessThanOrEqualTo(card.bottom + 0.01));
        for (final other in parts) {
          if (part != other) expect(part.overlaps(other), isFalse);
        }
      }
    }
  });

  testWidgets('right to left', (tester) async {
    await _pump(
      tester,
      Directionality(textDirection: TextDirection.rtl, child: _full()),
    );
    final card = tester.getRect(_card);
    expect(tester.getRect(_image).right, card.right);
    expect(tester.getRect(_checkbox).topRight, tester.getRect(_image).topRight);
    expect(
      tester
          .getRect(
            find.ancestor(
              of: _icon(PersonalizationIcons.heartFill),
              matching: find.byType(PersonalizationButton),
            ),
          )
          .right,
      card.right,
    );
    expect(
      tester
          .getRect(
            find.ancestor(
              of: find.text('Buy'),
              matching: find.byType(PersonalizationButton),
            ),
          )
          .left,
      card.left,
    );

    // The second line, when there is one, stands at the end too.
    await _pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: _full(action: 'Buy it right now'),
      ),
      width: 320,
    );
    final action = tester.getRect(
      find.ancestor(
        of: find.text('Buy it right now'),
        matching: find.byType(PersonalizationButton),
      ),
    );
    expect(action.left, tester.getRect(_card).left);
    expect(
      action.top,
      greaterThanOrEqualTo(
        tester
            .getRect(
              find.ancestor(
                of: _icon(PersonalizationIcons.heartFill),
                matching: find.byType(PersonalizationButton),
              ),
            )
            .bottom,
      ),
    );
  });

  testWidgets('for the reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _full());
    expect(
      tester.getSemantics(_checkbox),
      matchesSemantics(
        label: 'Product',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Favorites')),
      matchesSemantics(
        label: 'Favorites',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel('Remove'), findsOneWidget);
    expect(find.bySemanticsLabel('Quantity'), findsOneWidget);
    expect(find.bySemanticsLabel('Decrease'), findsOneWidget);
    expect(find.bySemanticsLabel('Increase'), findsOneWidget);
    expect(find.bySemanticsLabel('100\n150\nProduct'), findsOneWidget);
    semantics.dispose();
  });
}
