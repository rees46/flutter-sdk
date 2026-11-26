import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

void main() {
  testWidgets('the button shows angle-large-up, and angle-large-down once the '
      'products are open', (tester) async {
    await tester.pumpWidget(
      kitHost(
        const PersonalizationStoryUsedProducts(
          products: [PersonalizationProduct(id: '1', name: 'One', price: '1')],
          iconBuilder: kitIcon,
        ),
      ),
    );
    expect(kitIconFinder(PersonalizationIcons.angleLargeUp), findsOneWidget);
    expect(kitIconFinder(PersonalizationIcons.angleUp), findsNothing);
    expect(find.byType(PersonalizationProductCard), findsNothing);

    await tester.tap(find.text('Used products'));
    await tester.pumpAndSettle();
    expect(kitIconFinder(PersonalizationIcons.angleLargeDown), findsOneWidget);
    expect(kitIconFinder(PersonalizationIcons.angleDown), findsNothing);
    expect(find.byType(PersonalizationProductCard), findsOneWidget);
    expect(find.text('Hide products'), findsOneWidget);
  });
}
