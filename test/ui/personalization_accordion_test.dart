import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('label, count and a chevron of the hint colour, '
        '${brightness.name}', (tester) async {
      for (final (expanded, icon) in [
        (false, PersonalizationIcons.angleDown),
        (true, PersonalizationIcons.angleUp),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationAccordion(
              label: 'Brand',
              count: 12,
              expanded: expanded,
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
          ),
        );
        final chevron = kitIconOf(tester, icon);
        expect(chevron.size, 24);
        expect(chevron.color, colors.textHint);
        final label = kitTextStyle(tester, 'Brand');
        expect(label.fontSize, 16);
        expect(kitLineHeight(label), 24);
        expect(label.color, colors.textPrimary);
        expect(kitTextStyle(tester, '(12)').color, colors.textSecondary);
        expect(
          tester.getRect(find.text('(12)')).left,
          tester.getRect(find.text('Brand')).right + 4,
        );
        expect(
          tester.getRect(kitIconFinder(icon)).left,
          tester.getRect(find.text('(12)')).right + 4,
        );
      }
    });
  }
}
