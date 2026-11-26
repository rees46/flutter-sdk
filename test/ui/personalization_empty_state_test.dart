import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
