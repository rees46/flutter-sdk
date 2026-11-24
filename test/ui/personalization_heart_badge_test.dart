import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _paint => find.descendant(
  of: find.byType(PersonalizationHeartBadge),
  matching: find.byType(CustomPaint),
);

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('empty and checked, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        kitHost(const PersonalizationHeartBadge(), brightness: brightness),
      );
      await tester.pumpAndSettle();
      // The border is inside: twice as wide, cut by the outline.
      expect(
        _paint,
        paints
          ..path(color: colors.backgroundGeneric, style: PaintingStyle.fill)
          ..save()
          ..clipPath()
          ..path(
            color: colors.lineGeneric,
            style: PaintingStyle.stroke,
            strokeWidth: 4,
          )
          ..restore(),
      );

      await tester.pumpWidget(
        kitHost(
          const PersonalizationHeartBadge(checked: true),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_paint, paintsExactlyCountTimes(#drawPath, 1));
      expect(
        _paint,
        paints..path(color: colors.semanticDanger, style: PaintingStyle.fill),
      );
    });
  }

  testWidgets('24 x 24; a press gives the other state, within 44', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final changes = <bool>[];
    await tester.pumpWidget(
      kitHost(PersonalizationHeartBadge(checked: true, onChanged: changes.add)),
    );
    final heart = find.byType(PersonalizationHeartBadge);
    expect(tester.getSize(heart), const Size(24, 24));
    await tester.tap(heart);
    await tester.tapAt(tester.getRect(heart).topLeft - const Offset(9, 9));
    expect(changes, [false, false]);
    final node = tester.getSemantics(heart);
    expect(node.rect.size, const Size(44, 44));
    expect(
      node,
      matchesSemantics(
        label: 'Favorites',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('without onChanged it is a picture with a state', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      kitHost(
        const PersonalizationHeartBadge(checked: true, semanticLabel: 'Saved'),
      ),
    );
    final node = tester.getSemantics(find.byType(PersonalizationHeartBadge));
    expect(node.rect.size, const Size(24, 24));
    expect(
      node,
      matchesSemantics(
        label: 'Saved',
        hasSelectedState: true,
        isSelected: true,
      ),
    );
    semantics.dispose();
  });
}
