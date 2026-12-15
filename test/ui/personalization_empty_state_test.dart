import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/components/personalization_fallback_icon.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the message is 18/28 Text/Secondary in the middle, 92 above '
        'and below, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        kitHost(
          // As in a page: as high as its content.
          const SingleChildScrollView(
            child: SizedBox(
              width: 402,
              child: PersonalizationEmptyState(
                message: 'No results for your request.',
              ),
            ),
          ),
          brightness: brightness,
        ),
      );
      final style = kitTextStyle(tester, 'No results for your request.');
      expect(style.fontSize, 18);
      expect(kitLineHeight(style), closeTo(28, 0.001));
      expect(style.fontWeight, FontWeight.w400);
      expect(style.color, colors.textSecondary);
      final drawn = tester.getRect(find.byType(PersonalizationEmptyState));
      final text = tester.getRect(find.text('No results for your request.'));
      expect(text.top - drawn.top, 92);
      expect(drawn.bottom - text.bottom, 92);
      expect(text.center.dx, drawn.center.dx);
    });
  }

  for (final (brightness, colors) in kitSchemes) {
    testWidgets('with the icon a magnifier of 80 in Neutral Subtle stands 8 '
        'over the message, ${brightness.name}', (tester) async {
      Widget state({bool builder = true}) => kitHost(
        SingleChildScrollView(
          child: SizedBox(
            width: 402,
            child: PersonalizationEmptyState(
              message: 'No results for your request.',
              showIcon: true,
              iconBuilder: builder ? kitIcon : null,
            ),
          ),
        ),
        brightness: brightness,
      );
      await tester.pumpWidget(state());
      final icon = kitIconOf(tester, PersonalizationIcons.magnifier);
      expect(icon.size, 80);
      expect(icon.color, colors.neutralSubtle);
      final drawn = tester.getRect(find.byType(PersonalizationEmptyState));
      final magnifier = tester.getRect(
        kitIconFinder(PersonalizationIcons.magnifier),
      );
      final text = tester.getRect(find.text('No results for your request.'));
      expect(magnifier.size, const Size(80, 80));
      expect(magnifier.center.dx, drawn.center.dx);
      expect(text.top - magnifier.bottom, 8);
      expect(magnifier.top - drawn.top, 92);

      // Without a builder the kit draws the magnifier itself.
      await tester.pumpWidget(state(builder: false));
      final own = tester.widget<PersonalizationFallbackIcon>(
        find.byType(PersonalizationFallbackIcon),
      );
      expect(own.asset, PersonalizationIcons.magnifier);
      expect(own.color, colors.neutralSubtle);
      expect(own.size, 80);
    });
  }

  testWidgets('without the flag there is no magnifier', (tester) async {
    await tester.pumpWidget(
      kitHost(
        const PersonalizationEmptyState(
          message: 'Nothing',
          iconBuilder: kitIcon,
        ),
      ),
    );
    expect(kitIconFinder(PersonalizationIcons.magnifier), findsNothing);
    expect(find.byType(PersonalizationFallbackIcon), findsNothing);
  });
}
