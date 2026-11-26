import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets(
      'the cross is Text/Light Hint on a primary tag and Text/Hint on '
      'a secondary one, ${brightness.name}',
      (tester) async {
        for (final (view, color) in [
          (PersonalizationTagView.primary, colors.textLightHint),
          (PersonalizationTagView.secondary, colors.textHint),
        ]) {
          var removed = 0;
          await tester.pumpWidget(
            kitHost(
              PersonalizationTag(
                label: 'Nike',
                view: view,
                onRemove: () => removed++,
                iconBuilder: kitIcon,
              ),
              brightness: brightness,
            ),
          );
          final cross = kitIconOf(tester, PersonalizationIcons.cross);
          expect(cross.color, color, reason: view.name);
          expect(cross.size, 16);
          await tester.tap(kitIconFinder(PersonalizationIcons.cross));
          expect(removed, 1);
        }
      },
    );
  }

  testWidgets('the older builder still draws the cross and wins', (
    tester,
  ) async {
    await tester.pumpWidget(
      kitHost(
        PersonalizationTag(
          label: 'Nike',
          onRemove: () {},
          removeIconBuilder: (context, asset) =>
              const SizedBox(key: Key('own'), width: 16, height: 16),
          iconBuilder: kitIcon,
        ),
      ),
    );
    expect(find.byKey(const Key('own')), findsOneWidget);
    expect(kitIconFinder(PersonalizationIcons.cross), findsNothing);
  });
}
