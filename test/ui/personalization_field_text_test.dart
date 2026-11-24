import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

const Map<PersonalizationInputFieldSize, (double, double)> _sizes = {
  PersonalizationInputFieldSize.lg: (18, 24),
  PersonalizationInputFieldSize.md: (16, 20),
  PersonalizationInputFieldSize.sm: (14, 16),
};

void main() {
  for (final (brightness, colors) in kitSchemes) {
    final states = {
      PersonalizationFieldState.normal: colors.textSecondary,
      PersonalizationFieldState.danger: colors.semanticDanger,
      PersonalizationFieldState.disabled: colors.textHint,
    };

    testWidgets('the colours of the states, ${brightness.name}', (
      tester,
    ) async {
      expect(states.keys, unorderedEquals(PersonalizationFieldState.values));
      for (final MapEntry(key: state, value: color) in states.entries) {
        await tester.pumpWidget(
          kitHost(
            Column(
              children: [
                PersonalizationFieldLabel(text: 'Label', state: state),
                PersonalizationFieldMessage(text: 'Message', state: state),
              ],
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(kitTextStyle(tester, 'Label').color, color, reason: state.name);
        expect(kitTextStyle(tester, 'Message').color, color);
      }
    });
  }

  testWidgets('sizes: a medium label 8 over the field, a regular message 4 '
      'under it', (tester) async {
    for (final MapEntry(key: size, value: (fontSize, lineHeight))
        in _sizes.entries) {
      await tester.pumpWidget(
        kitHost(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PersonalizationFieldLabel(text: 'Label', size: size),
              PersonalizationFieldMessage(text: 'Message', size: size),
            ],
          ),
        ),
      );
      final label = kitTextStyle(tester, 'Label');
      expect(label.fontSize, fontSize);
      expect(kitLineHeight(label), closeTo(lineHeight, 0.001));
      expect(label.fontWeight, FontWeight.w500);
      expect(
        tester.getRect(find.byType(PersonalizationFieldLabel)).bottom -
            tester.getRect(find.text('Label')).bottom,
        8,
      );

      final message = kitTextStyle(tester, 'Message');
      expect(message.fontSize, fontSize);
      expect(kitLineHeight(message), closeTo(lineHeight, 0.001));
      expect(message.fontWeight, FontWeight.w400);
      expect(
        tester.getRect(find.text('Message')).top -
            tester.getRect(find.byType(PersonalizationFieldMessage)).top,
        4,
      );
    }
  });
}
