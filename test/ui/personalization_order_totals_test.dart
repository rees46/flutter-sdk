import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// The totals of the mock-up 686:7267.
const PersonalizationOrderTotals _paid = PersonalizationOrderTotals(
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
);

Future<void> _pump(
  WidgetTester tester,
  PersonalizationOrderTotals totals, {
  Brightness brightness = Brightness.light,
}) => tester.pumpWidget(
  // Wide: the test font draws every letter as wide as it is high.
  kitHost(
    SizedBox(width: 600, child: PersonalizationOrderTotalsView(totals: totals)),
    brightness: brightness,
  ),
);

/// The 1-high lines of the totals.
Finder get _dividers => find.descendant(
  of: find.byType(PersonalizationOrderTotalsView),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is SizedBox &&
        widget.height == PersonalizationOrderTotalsView.dividerHeight,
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
      final top = tester
          .getTopLeft(find.byType(PersonalizationOrderTotalsView))
          .dy;
      double at(String text) => tester.getTopLeft(find.text(text)).dy - top;
      expect(at('2 items'), 9);
      expect(at('Subtotal'), 45);
      expect(at('Discount'), 81);
      expect(at('Bonuses'), 117);
      expect(at('Delivery'), 153);
      expect(at('Paid'), 198);
      expect(
        tester.getSize(find.byType(PersonalizationOrderTotalsView)),
        const Size(600, 226),
      );

      // Weights and colours: the labels regular, the note a regular hint, the
      // title, the sums and the whole total emphasized; the sums in their tones.
      for (final text in ['Subtotal', 'Discount', 'Bonuses', 'Delivery']) {
        expect(kitTextStyle(tester, text).fontWeight, FontWeight.w400);
        expect(kitTextStyle(tester, text).color, colors.textPrimary);
      }
      expect(kitTextStyle(tester, 'Courier:').fontWeight, FontWeight.w400);
      expect(kitTextStyle(tester, 'Courier:').color, colors.textHint);
      for (final text in ['2 items', '2 000 ₽', '250 ₽', 'Paid', '1 250 ₽']) {
        expect(kitTextStyle(tester, text).fontWeight, FontWeight.w600);
        expect(kitTextStyle(tester, text).color, colors.textPrimary);
      }
      expect(kitTextStyle(tester, '−500 ₽').fontWeight, FontWeight.w600);
      expect(kitTextStyle(tester, '−500 ₽').color, colors.semanticSuccess);
      expect(kitTextStyle(tester, '−500').fontWeight, FontWeight.w600);
      expect(kitTextStyle(tester, '−500').color, colors.semanticWarning);
    });

    testWidgets('a tone colours the value only: neutral Text/Primary, the '
        'others Semantic/*, ${brightness.name}', (tester) async {
      await _pump(
        tester,
        const PersonalizationOrderTotals(
          rows: [
            PersonalizationOrderTotalsRow(label: 'A', value: 'a'),
            PersonalizationOrderTotalsRow(
              label: 'B',
              value: 'b',
              note: 'n:',
              tone: PersonalizationOrderTotalsTone.success,
            ),
            PersonalizationOrderTotalsRow(
              label: 'C',
              value: 'c',
              tone: PersonalizationOrderTotalsTone.warning,
            ),
            PersonalizationOrderTotalsRow(
              label: 'D',
              value: 'd',
              tone: PersonalizationOrderTotalsTone.danger,
            ),
          ],
          total: PersonalizationOrderTotalsRow(
            label: 'E',
            value: 'e',
            tone: PersonalizationOrderTotalsTone.success,
          ),
        ),
        brightness: brightness,
      );
      expect(kitTextStyle(tester, 'a').color, colors.textPrimary);
      expect(kitTextStyle(tester, 'b').color, colors.semanticSuccess);
      expect(kitTextStyle(tester, 'c').color, colors.semanticWarning);
      expect(kitTextStyle(tester, 'd').color, colors.semanticDanger);
      expect(kitTextStyle(tester, 'e').color, colors.semanticSuccess);
      for (final text in ['A', 'B', 'C', 'D', 'E']) {
        expect(kitTextStyle(tester, text).color, colors.textPrimary);
      }
      expect(kitTextStyle(tester, 'n:').color, colors.textHint);
    });
  }

  testWidgets('a row: the label from the start, the note and the value at the '
      'end, 8 apart', (tester) async {
    await _pump(tester, _paid);
    final box = tester.getRect(find.byType(PersonalizationOrderTotalsView));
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
      tester.getRect(find.byType(PersonalizationOrderTotalsView)).right,
    );
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('a long value or large text at 328 ($scale×): the label and '
        'the value share the row, the value wraps at the end, nothing goes '
        'out', (tester) async {
      const rows = [
        PersonalizationOrderTotalsRow(
          label: 'Delivery',
          note: 'Courier:',
          value: 'Free of charge, same day',
        ),
        PersonalizationOrderTotalsRow(
          label: 'Delivery',
          value: 'Free of charge, same day',
        ),
        PersonalizationOrderTotalsRow(
          label: 'Delivery',
          note: 'Pickup point:',
          value: '129 870 ₽',
        ),
      ];
      await tester.pumpWidget(
        kitHost(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const SizedBox(
              width: 328,
              child: SingleChildScrollView(
                child: PersonalizationOrderTotalsView(
                  totals: PersonalizationOrderTotals(
                    rows: rows,
                    total: PersonalizationOrderTotalsRow(
                      label: 'To pay',
                      value: 'Free of charge, same day',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byType(PersonalizationOrderTotalsView));
      expect(box.width, 328);
      final line = 28 * scale;
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(PersonalizationOrderTotalsView),
          matching: find.byType(Text),
        ),
      )) {
        final rect = tester.getRect(find.byWidget(text));
        expect(rect.left, greaterThanOrEqualTo(box.left), reason: text.data);
        expect(rect.right, lessThanOrEqualTo(box.right), reason: text.data);
        expect(rect.width, greaterThan(0), reason: text.data);
      }
      for (final value in tester.widgetList<Text>(
        find.text('Free of charge, same day'),
      )) {
        final rect = tester.getRect(find.byWidget(value));
        expect(rect.right, box.right);
        expect(value.textAlign, TextAlign.end);
        // The test font is 1 em a letter: it never fits in one line here.
        expect(rect.height, greaterThan(line));
      }
      for (final label in tester.widgetList<Text>(find.text('Delivery'))) {
        final rect = tester.getRect(find.byWidget(label));
        // At least half the row (less the gap) or the label by itself.
        expect(
          rect.width,
          greaterThanOrEqualTo(math.min((328 - 8) / 2, 8 * 18 * scale)),
        );
      }
    });
  }

  testWidgets('without the total: no lower divider; with the total only: one '
      'divider above it, never two in a row', (tester) async {
    await _pump(
      tester,
      const PersonalizationOrderTotals(
        rows: [PersonalizationOrderTotalsRow(label: 'Subtotal', value: '1')],
      ),
    );
    expect(_dividers, findsOneWidget);
    expect(find.text('Subtotal'), findsOneWidget);
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotalsView)).height,
      1 + 8 + 28,
    );

    await _pump(
      tester,
      const PersonalizationOrderTotals(
        title: '',
        total: PersonalizationOrderTotalsRow(label: 'To pay', value: '2'),
      ),
    );
    expect(_dividers, findsOneWidget);
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotalsView)).height,
      1 + 8 + 28,
    );

    // The title alone above the total: a divider between them.
    await _pump(
      tester,
      const PersonalizationOrderTotals(
        title: '1 item',
        total: PersonalizationOrderTotalsRow(label: 'To pay', value: '2'),
      ),
    );
    expect(_dividers, findsNWidgets(2));
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotalsView)).height,
      1 + 8 + 28 + 8 + 1 + 8 + 28,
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
        of: find.byType(PersonalizationOrderTotalsView),
        matching: find.byType(Text),
      ),
      findsNWidgets(2),
    );
  });

  test('the data: a row is neutral by default; empty is no title, rows or '
      'total', () {
    expect(
      const PersonalizationOrderTotalsRow(label: 'a', value: 'b').tone,
      PersonalizationOrderTotalsTone.neutral,
    );
    expect(const PersonalizationOrderTotals().isEmpty, isTrue);
    expect(const PersonalizationOrderTotals(title: '').isEmpty, isTrue);
    expect(const PersonalizationOrderTotals(title: 't').isEmpty, isFalse);
    expect(_paid.isEmpty, isFalse);
  });

  testWidgets('nothing given: nothing drawn', (tester) async {
    await _pump(tester, const PersonalizationOrderTotals());
    expect(
      tester.getSize(find.byType(PersonalizationOrderTotalsView)).height,
      0,
    );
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
