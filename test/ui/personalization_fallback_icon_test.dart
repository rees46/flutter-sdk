import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/components/personalization_fallback_icon.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

void main() {
  test('the paths of the assets are read whole', () {
    final square = parsePersonalizationIconPath('M2 2 L10 2 V10 H2 Z');
    expect(square.getBounds(), const Rect.fromLTRB(2, 2, 10, 10));
    final curve = parsePersonalizationIconPath(
      'M0 0 C0 10 10 10 10 0 Z M3 3 L4 4',
    );
    expect(curve.getBounds().left, 0);
    expect(curve.getBounds().right, 10);
    expect(
      () => parsePersonalizationIconPath('M0 0 A1 1 0 0 1 2 2'),
      throwsFormatException,
    );
  });

  test('the kit draws the magnifier and the shield itself', () {
    expect(
      PersonalizationFallbackIcon.supports(PersonalizationIcons.magnifier),
      isTrue,
    );
    expect(
      PersonalizationFallbackIcon.supports(PersonalizationIcons.checkShield),
      isTrue,
    );
    expect(
      PersonalizationFallbackIcon.supports(PersonalizationIcons.cross),
      isFalse,
    );
  });

  testWidgets('a drawn icon takes its size and paints', (tester) async {
    for (final asset in [
      PersonalizationIcons.magnifier,
      PersonalizationIcons.checkShield,
    ]) {
      await tester.pumpWidget(
        Center(
          child: PersonalizationFallbackIcon(
            asset: asset,
            size: 80,
            color: const Color(0xFF00FF00),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PersonalizationFallbackIcon)),
        const Size(80, 80),
      );
    }
  });
}
