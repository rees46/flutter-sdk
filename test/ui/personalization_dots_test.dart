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
        expect(
          tester.getSize(find.byType(PersonalizationDots)),
          const Size(3 * 16 + 2 * 12, 32),
        );
      }
    });
  }
}
