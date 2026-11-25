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
    testWidgets('dots, also on dark, ${brightness.name}', (tester) async {
      for (final (dots, idle) in [
        (
          const PersonalizationDots(count: 3, selectedIndex: 1),
          colors.lineGeneric,
        ),
        (
          const PersonalizationDots(count: 3, selectedIndex: 1, onDark: true),
          colors.textLightHint,
        ),
      ]) {
        await tester.pumpWidget(kitHost(dots, brightness: brightness));
        await tester.pumpAndSettle();
        expect(_dots(tester), [idle, colors.brandPrimary, idle]);
        // The geometry is as it was.
        expect(dots.view, PersonalizationDotsView.round);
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
            PersonalizationDots(
              count: 3,
              selectedIndex: 1,
              onDark: onDark,
              view: PersonalizationDotsView.bar,
            ),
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
}
