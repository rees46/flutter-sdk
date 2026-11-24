import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the fills and the texts of the views, ${brightness.name}', (
      tester,
    ) async {
      final expected = <PersonalizationBadgeView, (Color fill, Color text)>{
        PersonalizationBadgeView.warning: (
          colors.semanticWarning,
          colors.textLightPrimary,
        ),
        PersonalizationBadgeView.danger: (
          colors.semanticDanger,
          colors.textLightPrimary,
        ),
        PersonalizationBadgeView.primary: (
          colors.brandPrimary,
          colors.textLightPrimary,
        ),
        PersonalizationBadgeView.secondary: (
          colors.neutralSubtle,
          colors.textPrimary,
        ),
        PersonalizationBadgeView.success: (
          colors.semanticSuccess,
          colors.textLightPrimary,
        ),
        PersonalizationBadgeView.info: (
          colors.semanticInfo,
          colors.textLightPrimary,
        ),
      };
      expect(expected.keys, unorderedEquals(PersonalizationBadgeView.values));
      for (final MapEntry(key: view, value: (fill, text)) in expected.entries) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationBadge(label: 'New', view: view),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          kitDecoration(tester, find.byType(PersonalizationBadge)).color,
          fill,
          reason: view.name,
        );
        expect(kitTextStyle(tester, 'New').color, text, reason: view.name);
      }
    });
  }

  testWidgets('the default is as before: LG, warning', (tester) async {
    await tester.pumpWidget(kitHost(const PersonalizationBadge(label: 'New')));
    final decoration = kitDecoration(tester, find.byType(PersonalizationBadge));
    expect(decoration.color, PersonalizationColors.light.semanticWarning);
    expect(
      decoration.borderRadius,
      BorderRadius.circular(PersonalizationRadius.buttonLg),
    );
    final style = kitTextStyle(tester, 'New');
    expect(style.fontSize, 20);
    expect(kitLineHeight(style), 24);
    expect(style.fontWeight, FontWeight.w600);
  });

  testWidgets('sizes: a digit stands in a square of 40, 28 or 20', (
    tester,
  ) async {
    const expected = {
      PersonalizationBadgeSize.lg: (40.0, PersonalizationRadius.buttonLg, 20.0),
      PersonalizationBadgeSize.md: (28.0, PersonalizationRadius.buttonMd, 16.0),
      PersonalizationBadgeSize.sm: (20.0, PersonalizationRadius.buttonSm, 14.0),
    };
    for (final MapEntry(key: size, value: (side, radius, fontSize))
        in expected.entries) {
      await tester.pumpWidget(
        kitHost(
          PersonalizationBadge(
            label: '5',
            size: size,
            view: PersonalizationBadgeView.primary,
          ),
        ),
      );
      final finder = find.byType(PersonalizationBadge);
      // The test font's digits are as wide as the type size; the badge is never
      // narrower than its height.
      final drawn = tester.getSize(finder);
      expect(drawn.height, side, reason: size.name);
      expect(drawn.width, greaterThanOrEqualTo(side), reason: size.name);
      expect(
        kitDecoration(tester, finder).borderRadius,
        BorderRadius.circular(radius),
      );
      expect(kitTextStyle(tester, '5').fontSize, fontSize);
    }

    await tester.pumpWidget(
      kitHost(
        const PersonalizationBadge(
          label: '',
          size: PersonalizationBadgeSize.sm,
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(PersonalizationBadge)),
      const Size(20, 20),
    );
  });
}
