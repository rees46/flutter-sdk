import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 360,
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

void _expectElevation1(List<BoxShadow>? shadows, Color color) {
  expect(shadows, hasLength(PersonalizationElevation.e1.length));
  for (final (index, shadow) in shadows!.indexed) {
    expect(shadow.color, color);
    expect(shadow.offset, PersonalizationElevation.e1[index].offset);
    expect(shadow.blurRadius, PersonalizationElevation.e1[index].blurRadius);
  }
}

void main() {
  group('group', () {
    final group = find.byType(PersonalizationMessageGroup);
    final badge = find.byType(PersonalizationBadge);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the surface and the texts, ${brightness.name}', (
        tester,
      ) async {
        await _pump(
          tester,
          const PersonalizationMessageGroup(
            title: 'Orders',
            details: 'Status',
            time: 'Now',
            unreadCount: 5,
            initials: 'O',
            avatarView: PersonalizationAvatarView.info,
          ),
          brightness: brightness,
        );
        final surface = kitDecoration(tester, group);
        expect(surface.color, colors.backgroundCard);
        expect(
          surface.borderRadius,
          BorderRadius.circular(PersonalizationRadius.card),
        );
        final border = (surface.border! as Border).top;
        expect(border.color, colors.lineGenericSubtle);
        expect(border.width, 1);
        expect(border.strokeAlign, BorderSide.strokeAlignOutside);
        _expectElevation1(surface.boxShadow, colors.shadowHeavy);

        final title = kitTextStyle(tester, 'Orders');
        expect(title.color, colors.textPrimary);
        expect(title.fontSize, 16);
        expect(kitLineHeight(title), 20);
        expect(title.fontWeight, FontWeight.w600);
        final details = kitTextStyle(tester, 'Status');
        expect(details.color, colors.textSecondary);
        expect(details.fontSize, 14);
        expect(kitLineHeight(details), closeTo(20, 0.001));
        final time = kitTextStyle(tester, 'Now');
        expect(time.color, colors.textHint);
        expect(time.fontSize, 12);
        expect(kitLineHeight(time), closeTo(16, 0.001));

        final avatar = tester.widget<PersonalizationAvatar>(
          find.byType(PersonalizationAvatar),
        );
        expect(avatar.size, PersonalizationAvatarSize.sm);
        expect(avatar.view, PersonalizationAvatarView.info);
        expect(
          tester.widget<PersonalizationBadge>(badge).view,
          PersonalizationBadgeView.info,
        );
        expect(
          tester.widget<PersonalizationBadge>(badge).size,
          PersonalizationBadgeSize.sm,
        );
      });
    }

    testWidgets('geometry: 360 x 64 as drawn', (tester) async {
      await _pump(
        tester,
        const PersonalizationMessageGroup(
          title: 'Orders',
          details: 'Status',
          time: 'Now',
          unreadCount: 5,
          initials: 'O',
        ),
      );
      final card = tester.getRect(group);
      expect(card.size, const Size(360, 64));
      final avatar = tester.getRect(find.byType(PersonalizationAvatar));
      expect(avatar, card.topLeft + const Offset(12, 12) & const Size(40, 40));
      expect(
        tester.getRect(find.text('Orders')).topLeft,
        avatar.topRight + const Offset(12, 0),
      );
      expect(
        tester.getRect(find.text('Now')).topRight,
        card.topRight + const Offset(-12, 12),
      );
      expect(
        tester.getRect(badge).bottomRight,
        card.bottomRight - const Offset(12, 12),
      );
      expect(tester.getSize(badge).height, 20);
    });

    testWidgets('details wrap, the time stays above and the number below', (
      tester,
    ) async {
      await _pump(
        tester,
        PersonalizationMessageGroup(
          title: 'Orders',
          details: 'Word ' * 20,
          time: 'Now',
          unreadCount: 5,
          initials: 'O',
        ),
      );
      final card = tester.getRect(group);
      expect(card.height, greaterThan(64 + 40));
      expect(tester.getRect(find.text('Now')).top, card.top + 12);
      expect(tester.getRect(badge).bottom, card.bottom - 12);
      expect(
        tester.getRect(find.byType(PersonalizationAvatar)).top,
        card.top + 12,
      );
    });

    testWidgets('the number: none at zero, 99+ above 99', (tester) async {
      for (final (unread, shown) in [
        (-1, null),
        (0, null),
        (1, '1'),
        (99, '99'),
        (100, '99+'),
      ]) {
        await _pump(
          tester,
          PersonalizationMessageGroup(title: 'Orders', unreadCount: unread),
        );
        if (shown == null) {
          expect(badge, findsNothing);
        } else {
          expect(tester.widget<PersonalizationBadge>(badge).label, shown);
        }
      }
    });

    testWidgets('large fonts on a narrow screen', (tester) async {
      await _pump(
        tester,
        const PersonalizationMessageGroup(
          title: 'Offers and sales',
          details: 'New offers, new goods',
          time: '9:00',
          unreadCount: 120,
          initials: 'O',
        ),
        width: 320,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('9:00')).overlaps(tester.getRect(badge)),
        isFalse,
      );
    });

    testWidgets('one element for the reader, with the unread number', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await _pump(
        tester,
        PersonalizationMessageGroup(
          title: 'Orders',
          details: 'Status',
          time: 'Now',
          unreadCount: 120,
          initials: 'O',
          onTap: () => taps++,
        ),
      );
      await tester.tap(find.text('Status'));
      expect(taps, 1);
      expect(
        tester.getSemantics(group),
        matchesSemantics(
          label: 'Orders\nStatus\nNow\n120 unread',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await _pump(
        tester,
        PersonalizationMessageGroup(
          title: 'Orders',
          unreadCount: 2,
          unreadLabel: (unread) => 'new: $unread',
        ),
      );
      expect(
        tester.getSemantics(group),
        matchesSemantics(label: 'Orders\nnew: 2'),
      );
      await _pump(tester, const PersonalizationMessageGroup(title: 'Orders'));
      expect(tester.getSemantics(group), matchesSemantics(label: 'Orders'));
      semantics.dispose();
    });
  });

  group('message', () {
    final message = find.byType(PersonalizationMessage);
    final bubble = find.descendant(
      of: message,
      matching: find.byType(DecoratedBox),
    );

    ShapeDecoration decoration(WidgetTester tester) =>
        tester.widget<DecoratedBox>(bubble).decoration as ShapeDecoration;

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the bubble and the texts, ${brightness.name}', (
        tester,
      ) async {
        await _pump(
          tester,
          const PersonalizationMessage(
            title: 'Title',
            text: 'Message',
            time: 'Now',
          ),
          brightness: brightness,
        );
        expect(decoration(tester).color, colors.backgroundCard);
        _expectElevation1(decoration(tester).shadows, colors.shadowHeavy);
        for (final (text, color, weight) in [
          ('Title', colors.textPrimary, FontWeight.w600),
          ('Message', colors.textSecondary, FontWeight.w400),
          ('Now', colors.textHint, FontWeight.w400),
        ]) {
          final style = kitTextStyle(tester, text);
          expect(style.color, color);
          expect(style.fontWeight, weight);
          expect(style.fontSize, 12);
          expect(kitLineHeight(style), closeTo(16, 0.001));
        }
      });
    }

    testWidgets('as wide as its text, 8 reserved for the tail', (tester) async {
      await _pump(
        tester,
        const PersonalizationMessage(
          title: 'Title',
          text: 'Message',
          time: 'Now',
        ),
      );
      final box = tester.getRect(bubble);
      final text = tester.getRect(find.text('Message'));
      expect(box.left, tester.getRect(message).left + 8);
      expect(box.size, Size(text.width + 24, 12 + 16 * 3 + 12));
      expect(text.topLeft, box.topLeft + const Offset(12, 28));
      // The time is on its own line, at the right.
      expect(
        tester.getRect(find.text('Now')).bottomRight,
        box.bottomRight - const Offset(12, 12),
      );
    });

    testWidgets('at most 85 % of the place', (tester) async {
      await _pump(
        tester,
        PersonalizationMessage(text: 'Word ' * 60, time: 'Now'),
      );
      expect(tester.getSize(bubble).width, closeTo(360 * 0.85, 0.01));
      expect(
        tester.getRect(find.text('Now')).right,
        tester.getRect(bubble).right - 12,
      );
    });

    testWidgets('the tail at the bottom left, the corner of it is square', (
      tester,
    ) async {
      await _pump(
        tester,
        const PersonalizationMessage(text: 'Message', time: 'Now'),
      );
      const rect = Rect.fromLTWH(100, 100, 200, 72);
      final path = decoration(tester).shape.getOuterPath(rect);
      expect(path.getBounds(), const Rect.fromLTRB(92, 100, 300, 172));
      for (final (point, inside) in [
        // The square corner and the tail beside it.
        (const Offset(100.5, 171.5), true),
        (const Offset(98.5, 171.5), true),
        (const Offset(95, 171.8), true),
        // Over the concave side of the tail, and above it.
        (const Offset(95, 168), false),
        (const Offset(99, 162), false),
        // The other corners are round.
        (const Offset(101, 101), false),
        (const Offset(299, 101), false),
        (const Offset(299, 171), false),
        (const Offset(100.5, 140), true),
      ]) {
        expect(path.contains(point), inside, reason: '$point');
      }
    });

    testWidgets('right to left it is mirrored', (tester) async {
      await _pump(
        tester,
        const Directionality(
          textDirection: TextDirection.rtl,
          child: PersonalizationMessage(text: 'Message', time: 'Now'),
        ),
      );
      expect(tester.getRect(bubble).right, tester.getRect(message).right - 8);
      const rect = Rect.fromLTWH(100, 100, 200, 72);
      expect(
        decoration(tester).shape.getOuterPath(rect).getBounds(),
        const Rect.fromLTRB(100, 100, 308, 172),
      );
    });

    testWidgets('onTap: the bubble is a button, its look is the same', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const PersonalizationMessage(text: 'Message'));
      final plain = tester.getRect(bubble);
      var taps = 0;
      await _pump(
        tester,
        PersonalizationMessage(text: 'Message', onTap: () => taps++),
      );
      expect(tester.getRect(bubble), plain);
      await tester.tapAt(plain.topLeft + const Offset(3, 3));
      await tester.tapAt(plain.centerRight + const Offset(5, 0));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Message')),
        matchesSemantics(label: 'Message', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('without a title and a time; one node for the reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const PersonalizationMessage(text: 'Message'));
      expect(tester.getSize(bubble).height, 40);
      await _pump(
        tester,
        const PersonalizationMessage(
          title: 'Title',
          text: 'Message',
          time: 'Now',
        ),
      );
      expect(find.bySemanticsLabel('Title\nMessage\nNow'), findsOneWidget);
      semantics.dispose();
    });
  });
}
