import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

List<BoxDecoration> _parts(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(PersonalizationRadio),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((box) => box.decoration as BoxDecoration)
    .toList();

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('states, ${brightness.name}', (tester) async {
      for (final (disabled, fill) in [
        (false, colors.backgroundInput),
        (true, colors.backgroundInputDisabled),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationRadio(disabled: disabled),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final circle = _parts(tester).single;
        expect(circle.color, fill);
        expect(circle.border, Border.all(color: colors.lineInput));
        expect(circle.shape, BoxShape.circle);
      }
      for (final (disabled, fill, dot) in [
        (false, colors.buttonPrimary, colors.textLightPrimary),
        (true, colors.buttonPrimaryDisabled, colors.textLightHint),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationRadio(checked: true, disabled: disabled),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final parts = _parts(tester);
        expect(parts, hasLength(2));
        expect(parts.first.color, fill);
        expect(parts.first.border, isNull);
        expect(parts.last.color, dot);
      }
    });

    testWidgets('the label, ${brightness.name}', (tester) async {
      for (final (disabled, color) in [
        (false, colors.textPrimary),
        (true, colors.textHint),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationRadioWithLabel(label: 'Label', disabled: disabled),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(kitTextStyle(tester, 'Label').color, color);
      }
    });
  }

  testWidgets('20 x 20 with a dot of 8', (tester) async {
    await tester.pumpWidget(kitHost(const PersonalizationRadio(checked: true)));
    expect(
      tester.getSize(find.byType(PersonalizationRadio)),
      const Size(20, 20),
    );
    expect(
      tester.getSize(
        find
            .descendant(
              of: find.byType(PersonalizationRadio),
              matching: find.byType(DecoratedBox),
            )
            .last,
      ),
      const Size(8, 8),
    );
  });

  testWidgets('the label: 16/20 in MD, 14/20 in SM, 8 from the radio', (
    tester,
  ) async {
    for (final (size, fontSize) in [
      (PersonalizationRadioWithLabelSize.md, 16.0),
      (PersonalizationRadioWithLabelSize.sm, 14.0),
    ]) {
      await tester.pumpWidget(
        kitHost(PersonalizationRadioWithLabel(label: 'Label', size: size)),
      );
      final style = kitTextStyle(tester, 'Label');
      expect(style.fontSize, fontSize);
      expect(kitLineHeight(style), 20);
      expect(style.fontWeight, FontWeight.w400);
      expect(
        tester.getRect(find.text('Label')).left -
            tester.getRect(find.byType(PersonalizationRadio)).right,
        8,
      );
      expect(
        tester.getSize(find.byType(PersonalizationRadioWithLabel)).height,
        20,
      );
    }
  });

  testWidgets('a press selects; the reader gets the role, label and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var selected = 0;
    await tester.pumpWidget(
      kitHost(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonalizationRadio(
              semanticLabel: 'Bare',
              onSelected: () => selected += 1,
            ),
            const SizedBox(height: 60),
            PersonalizationRadioWithLabel(
              label: 'Courier',
              checked: true,
              onSelected: () => selected += 10,
            ),
            const SizedBox(height: 60),
            PersonalizationRadioWithLabel(
              label: 'Pickup',
              disabled: true,
              onSelected: () => selected += 100,
            ),
          ],
        ),
      ),
    );
    final bare = tester.getRect(find.byType(PersonalizationRadio).first);
    await tester.tapAt(bare.bottomCenter + const Offset(0, 11));
    expect(selected, 1);
    await tester.tap(find.text('Courier'));
    expect(selected, 11);
    await tester.tap(find.text('Pickup'), warnIfMissed: false);
    expect(selected, 11);

    final node = tester.getSemantics(find.byType(PersonalizationRadio).first);
    expect(node.rect.size, const Size(44, 44));
    expect(
      node,
      matchesSemantics(
        label: 'Bare',
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Courier')),
      matchesSemantics(
        label: 'Courier',
        hasCheckedState: true,
        isChecked: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Pickup')),
      matchesSemantics(
        label: 'Pickup',
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });
}
