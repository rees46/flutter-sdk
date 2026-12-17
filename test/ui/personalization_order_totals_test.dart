import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// The totals of the mock-up 686:7267.
const PersonalizationOrderTotals _paid = PersonalizationOrderTotals(
  title: '2 items',
  rows: [
    PersonalizationOrderTotalsRow(label: 'Subtotal', value: '2 000 ₽'),
    PersonalizationOrderTotalsRow(label: 'Discount', value: '−500 ₽'),
    PersonalizationOrderTotalsRow(label: 'Bonuses', value: '−500'),
    PersonalizationOrderTotalsRow(
      label: 'Delivery',
      note: 'Courier:',
      value: '250 ₽',
    ),
  ],
  total: PersonalizationOrderTotalsRow(label: 'Paid', value: '1 250 ₽'),
);

Future<void> _pump(
  WidgetTester tester,
  Widget totals, {
  Brightness brightness = Brightness.light,
}) => tester.pumpWidget(
  // Wide: the test font draws every letter as wide as it is high.
  kitHost(SizedBox(width: 600, child: totals), brightness: brightness),
);

/// The 1-high lines of the totals.
Finder get _dividers => find.descendant(
  of: find.byType(PersonalizationOrderTotals),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is SizedBox &&
        widget.height == PersonalizationOrderTotals.dividerHeight,
  ),
);

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the mock-up: a divider, the title, the rows, a divider and '
        'the total, 8 apart, LG 18/28, ${brightness.name}', (tester) async {
      await _pump(tester, _paid, brightness: brightness);
      expect(tester.takeException(), isNull);
      for (final text in [
        '2 items',
        'Subtotal',
        '2 000 ₽',
        'Discount',
        '−500 ₽',
        'Bonuses',
        '−500',
        'Delivery',
        'Courier:',
        '250 ₽',
        'Paid',
        '1 250 ₽',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
        final style = kitTextStyle(tester, text);
        expect(style.fontSize, 18, reason: text);
        expect(kitLineHeight(style), moreOrLessEquals(28), reason: text);
      }
      expect(_dividers, findsNWidgets(2));
      final dividers = tester.widgetList<SizedBox>(_dividers).toList();
      for (final divider in dividers) {
        expect((divider.child! as ColoredBox).color, colors.lineGeneric);
      }

      // Top to bottom, 8 apart: 1 + 8 + 28 + (8 + 28) × 4 + 8 + 1 + 8 + 28.
      final top = tester.getTopLeft(find.byType(PersonalizationOrderTotals)).dy;
      double at(String text) => tester.getTopLeft(find.text(text)).dy - top;
      expect(at('2 items'), 9);
      expect(at('Subtotal'), 45);
      expect(at('Discount'), 81);
      expect(at('Bonuses'), 117);
      expect(at('Delivery'), 153);
      expect(at('Paid'), 198);
      expect(
        tester.getSize(find.byType(PersonalizationOrderTotals)),
        const Size(600, 226),
      );

      // Weights and colours: labels and the title regular, the note a hint, the
      // sums and the whole total emphasized.
      for (final text in ['2 items', 'Subtotal', 'Delivery']) {
        expect(kitTextStyle(tester, text).fontWeight, FontWeight.w400);
        expect(kitTextStyle(tester, text).color, colors.textPrimary);
      }
      expect(kitTextStyle(tester, 'Courier:').fontWeight, FontWeight.w400);
      expect(kitTextStyle(tester, 'Courier:').color, colors.textHint);
      for (final text in ['2 000 ₽', '250 ₽', 'Paid', '1 250 ₽']) {
        expect(kitTextStyle(tester, text).fontWeight, FontWeight.w600);
        expect(kitTextStyle(tester, text).color, colors.textPrimary);
      }
    });
  }

  testWidgets('a row: the label from the start, the note and the value at the '
      'end, 8 apart', (tester) async {
    await _pump(tester, _paid);
    final box = tester.getRect(find.byType(PersonalizationOrderTotals));
    final label = tester.getRect(find.text('Delivery'));
    final note = tester.getRect(find.text('Courier:'));
    final value = tester.getRect(find.text('250 ₽'));
    expect(label.left, box.left);
    expect(value.right, box.right);
    expect(value.left - note.right, 8);
    expect(note.left - label.right, 8);
    expect(tester.getRect(find.text('2 000 ₽')).right, box.right);
    expect(tester.getRect(find.text('1 250 ₽')).right, box.right);
  });

  testWidgets('a long note wraps within half of the row and pushes nothing '
      'out', (tester) async {
    await _pump(
      tester,
      const PersonalizationOrderTotals(
        rows: [
          PersonalizationOrderTotalsRow(
            label: 'Delivery',
            note: 'Pickup point at the far end of the long street:',
            value: 'Free',
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('Delivery')).width, greaterThan(0));
    expect(
      tester
          .getSize(
            find.text(
              'Pickup point at the far end of the long '
              'street:',
            ),
          )
          .width,
      lessThanOrEqualTo(300),
    );
    expect(
      tester.getRect(find.text('Free')).right,
      tester.getRect(find.byType(PersonalizationOrderTotals)).right,
    );
  });

  testWidgets('without the total: no lower divider; without the title: no '
      'line of it', (tester) async {
    await _pump(
      tester,
      const PersonalizationOrderTotals(
        rows: [PersonalizationOrderTotalsRow(label: 'Subtotal', value: '1')],
      ),
    );
    expect(_dividers, findsOneWidget);
    expect(find.text('Subtotal'), findsOneWidget);
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotals)).height,
      1 + 8 + 28,
    );

    await _pump(
      tester,
      const PersonalizationOrderTotals(
        title: '',
        total: PersonalizationOrderTotalsRow(label: 'To pay', value: '2'),
      ),
    );
    expect(_dividers, findsNWidgets(2));
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotals)).height,
      1 + 8 + 1 + 8 + 28,
    );
  });

  testWidgets('an empty note is no note', (tester) async {
    await _pump(
      tester,
      const PersonalizationOrderTotals(
        rows: [
          PersonalizationOrderTotalsRow(
            label: 'Delivery',
            note: '',
            value: '1',
          ),
        ],
      ),
    );
    expect(
      find.descendant(
        of: find.byType(PersonalizationOrderTotals),
        matching: find.byType(Text),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('nothing given: nothing drawn', (tester) async {
    await _pump(tester, const PersonalizationOrderTotals());
    expect(tester.getSize(find.byType(PersonalizationOrderTotals)).height, 0);
    expect(_dividers, findsNothing);
  });

  testWidgets('a reader hears a row as one phrase', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _paid);
    expect(
      tester.getSemantics(find.text('Courier:')),
      matchesSemantics(label: 'Delivery\nCourier:\n250 ₽'),
    );
    semantics.dispose();
  });
}
