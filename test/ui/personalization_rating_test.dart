import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the star, the value and the count, ${brightness.name}', (
      tester,
    ) async {
      for (final (reviews, star) in [
        (257, colors.semanticWarningSubtle),
        (0, colors.neutralSubtle),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationRating(
              value: '4,7',
              reviews: reviews,
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final icon = kitIconOf(tester, PersonalizationIcons.starFill);
        expect(icon.size, 20);
        expect(icon.color, star);

        final value = kitTextStyle(tester, '4,7');
        expect(value.color, colors.textSecondary);
        expect(value.fontSize, 16);
        expect(kitLineHeight(value), 20);
        final count = kitTextStyle(tester, '($reviews)');
        expect(count.color, colors.textHint);
        expect(kitLineHeight(count), 20);
      }
    });
  }
}
