import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  testWidgets('the image on its own is rounded by Button LG; a card gives its '
      'own radius; 0 clips nothing', (tester) async {
    final image = find.byType(PersonalizationProductImage);
    Finder clip() =>
        find.descendant(of: image, matching: find.byType(ClipRRect));
    for (final (radius, expected) in [
      (null, BorderRadius.circular(PersonalizationRadius.buttonLg)),
      (8.0, BorderRadius.circular(8)),
    ]) {
      await tester.pumpWidget(
        kitHost(
          SizedBox(
            width: 120,
            child: PersonalizationProductImage(radius: radius),
          ),
        ),
      );
      expect(tester.widget<ClipRRect>(clip()).borderRadius, expected);
      expect(tester.getSize(image), const Size(120, 120));
    }
    expect(PersonalizationRadius.buttonLg, 12);
    await tester.pumpWidget(
      kitHost(
        const SizedBox(
          width: 120,
          child: PersonalizationProductImage(radius: 0),
        ),
      ),
    );
    expect(clip(), findsNothing);
  });
}
