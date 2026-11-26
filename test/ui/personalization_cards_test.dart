import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 402,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    kitHost(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SizedBox(width: width, child: child),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('profile', () {
    final card = find.byType(PersonalizationProfileCard);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts and the button, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          PersonalizationProfileCard(
            name: 'User Name',
            details: '+7 123',
            initials: 'UN',
            onEdit: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        final name = kitTextStyle(tester, 'User Name');
        expect(name.color, colors.textPrimary);
        expect(name.fontSize, 20);
        expect(kitLineHeight(name), 32);
        expect(name.fontWeight, FontWeight.w600);
        final details = kitTextStyle(tester, '+7 123');
        expect(details.color, colors.textHint);
        expect(details.fontSize, 14);
        expect(kitLineHeight(details), closeTo(20, 0.001));
        final icon = kitIcons(tester).single;
        expect(icon.asset, PersonalizationIcons.penPaper);
        expect(icon.size, 24);
        expect(icon.color, colors.textPrimary);
      });
    }

    testWidgets('geometry: 402 x 80, 16 between the parts', (tester) async {
      await _pump(
        tester,
        PersonalizationProfileCard(
          name: 'User Name',
          details: '+7 123',
          initials: 'UN',
          onEdit: () {},
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(card);
      expect(drawn.size, const Size(402, 80));
      final avatar = tester.getRect(find.byType(PersonalizationAvatar));
      expect(avatar, drawn.topLeft & const Size(80, 80));
      final name = tester.getRect(find.text('User Name'));
      expect(name.left, avatar.right + 16);
      expect(name.top, drawn.top + (80 - 52) / 2);
      final edit = tester.getRect(find.byType(PersonalizationButton));
      expect(edit.size, const Size(40, 40));
      expect(edit.right, drawn.right);
      expect(edit.center.dy, drawn.center.dy);
    });

    testWidgets('optional parts, presses, the reader, large fonts', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        const PersonalizationProfileCard(name: 'User Name', initials: 'UN'),
      );
      expect(find.byType(PersonalizationButton), findsNothing);
      expect(tester.getSize(card).height, 80);

      var edits = 0;
      await _pump(
        tester,
        PersonalizationProfileCard(
          name: 'User Name of a long kind',
          details: 'name@example.com',
          initials: 'UN',
          onEdit: () => edits++,
          iconBuilder: kitIcon,
        ),
        width: 320,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Edit'));
      expect(edits, 1);
      expect(find.bySemanticsLabel('UN'), findsNothing);
      semantics.dispose();
    });
  });

  group('category', () {
    final card = find.byType(PersonalizationCategoryCard);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('177 x 205 as drawn, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationCategoryCard(title: 'Category'),
          brightness: brightness,
          width: 177,
        );
        expect(tester.getSize(card), const Size(177, 205));
        final image = find.byType(PersonalizationProductImage);
        expect(tester.getSize(image), const Size(177, 177));
        expect(
          tester
              .widget<ClipRRect>(
                find.descendant(of: image, matching: find.byType(ClipRRect)),
              )
              .borderRadius,
          BorderRadius.circular(PersonalizationRadius.buttonMd),
        );
        final title = kitTextStyle(tester, 'Category');
        expect(title.color, colors.textPrimary);
        expect(title.fontSize, 16);
        expect(kitLineHeight(title), 24);
        expect(title.fontWeight, FontWeight.w600);
      });
    }

    testWidgets('the title wraps; a press; a button for the reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await _pump(
        tester,
        PersonalizationCategoryCard(
          title: 'Everything for a garden',
          onTap: () => taps++,
        ),
        width: 177,
      );
      expect(tester.getSize(card).height, greaterThan(205));
      await tester.tap(find.byType(PersonalizationProductImage));
      expect(taps, 1);
      expect(
        tester.getSemantics(card),
        matchesSemantics(
          label: 'Everything for a garden',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('cart bar', () {
    final bar = find.byType(PersonalizationCartBar);
    final button = find.byType(PersonalizationButton);

    for (final (brightness, _) in kitSchemes) {
      testWidgets('dark in the ${brightness.name} theme too', (tester) async {
        const dark = PersonalizationColors.dark;
        await _pump(
          tester,
          PersonalizationCartBar(
            caption: 'Three goods',
            total: '6450',
            oldTotal: '9450',
            actionText: 'Order',
            onAction: () {},
          ),
          brightness: brightness,
        );
        expect(
          tester
              .widgetList<ColoredBox>(
                find.descendant(of: bar, matching: find.byType(ColoredBox)),
              )
              .first
              .color,
          dark.backgroundModal,
        );
        final caption = kitTextStyle(tester, 'Three goods');
        expect(caption.color, dark.textSecondary);
        expect(caption.fontSize, 16);
        expect(kitLineHeight(caption), 24);
        final total = kitTextStyle(tester, '6450');
        expect(total.color, dark.textPrimary);
        expect(total.fontSize, 20);
        expect(kitLineHeight(total), 32);
        expect(total.fontWeight, FontWeight.w600);
        final old = kitTextStyle(tester, '9450');
        expect(old.color, dark.textHint);
        expect(old.fontSize, 16);
        expect(kitLineHeight(old), 24);
        expect(old.fontWeight, FontWeight.w600);
        expect(old.decoration, isNull);
      });
    }

    testWidgets('geometry: 88 high, the button at the right', (tester) async {
      await _pump(
        tester,
        PersonalizationCartBar(
          caption: 'Three',
          total: '6450',
          oldTotal: '9450',
          actionText: 'Order',
          onAction: () {},
        ),
        width: 381,
      );
      final drawn = tester.getRect(bar);
      expect(drawn.size, const Size(381, 88));
      final caption = tester.getRect(find.text('Three'));
      expect(caption.topLeft, drawn.topLeft + const Offset(20, 16));
      final total = tester.getRect(find.text('6450'));
      expect(total.topLeft, caption.bottomLeft);
      expect(tester.getRect(find.text('9450')).left, total.right + 8);
      final action = tester.getRect(button);
      expect(action.right, drawn.right - 20);
      expect(action.center.dy, drawn.center.dy);
      expect(action.height, 40);
    });

    testWidgets('what does not fit moves the button under the text, to the '
        'start', (tester) async {
      for (final (width, scale) in [(320.0, 1.0), (381.0, 2.0)]) {
        await _pump(
          tester,
          PersonalizationCartBar(
            caption: 'Three goods for',
            total: '6450',
            oldTotal: '9450',
            actionText: 'Order',
            onAction: () {},
          ),
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final action = tester.getRect(button);
        expect(
          action.top,
          greaterThanOrEqualTo(tester.getRect(find.text('6450')).bottom + 12),
        );
        expect(action.left, tester.getRect(bar).left + 20);
        expect(action.left, tester.getRect(find.text('6450')).left);
      }
      await _pump(
        tester,
        Directionality(
          textDirection: TextDirection.rtl,
          child: PersonalizationCartBar(
            caption: 'Three goods for',
            total: '6450',
            oldTotal: '9450',
            actionText: 'Order',
            onAction: () {},
          ),
        ),
        width: 320,
      );
      final action = tester.getRect(button);
      expect(action.top, greaterThan(tester.getRect(find.text('6450')).bottom));
      expect(action.right, tester.getRect(bar).right - 20);
    });

    testWidgets('optional parts and a press', (tester) async {
      await _pump(
        tester,
        const PersonalizationCartBar(caption: 'Three', total: '6450'),
      );
      expect(button, findsNothing);
      expect(tester.getSize(bar).height, 88);
      var presses = 0;
      await _pump(
        tester,
        PersonalizationCartBar(
          caption: 'Three',
          total: '6450',
          actionText: 'Order',
          onAction: () => presses++,
        ),
      );
      await tester.tap(find.text('Order'));
      expect(presses, 1);
    });

    testWidgets('the action can be disabled: it is drawn and not pressed', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var presses = 0;
      for (final enabled in [true, false, true]) {
        await _pump(
          tester,
          PersonalizationCartBar(
            caption: 'Three',
            total: '6450',
            actionText: 'Order',
            actionEnabled: enabled,
            onAction: () => presses++,
          ),
        );
        expect(button, findsOneWidget);
        expect(
          tester.widget<PersonalizationButton>(button).onPressed,
          enabled ? isNotNull : isNull,
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Order')),
          matchesSemantics(
            label: 'Order',
            isButton: true,
            hasEnabledState: true,
            isEnabled: enabled,
            hasTapAction: enabled,
          ),
        );
        presses = 0;
        await tester.tap(find.text('Order'), warnIfMissed: false);
        expect(presses, enabled ? 1 : 0);
      }
      semantics.dispose();
    });
  });
}
