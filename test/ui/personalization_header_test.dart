import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 402,
}) async {
  await tester.pumpWidget(
    kitHost(
      SizedBox(width: width, child: child),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _icon(String asset) => kitIconFinder(asset);

void main() {
  group('header', () {
    final header = find.byType(PersonalizationHeader);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('colours, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          PersonalizationHeader(
            title: 'Demo Store',
            cartCount: 5,
            onMenu: () {},
            onCart: () {},
            onAccount: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        expect(
          kitIcons(tester).map((icon) => (icon.asset, icon.size, icon.color)),
          [
            (PersonalizationIcons.spacingMd, 24.0, colors.textPrimary),
            (PersonalizationIcons.shoppingCart, 24.0, colors.textPrimary),
            (PersonalizationIcons.userHexagon, 24.0, colors.textPrimary),
          ],
        );
        final title = kitTextStyle(tester, 'Demo Store');
        expect(title.color, colors.textSecondary);
        expect(title.fontSize, 18);
        expect(kitLineHeight(title), 28);
        expect(title.fontWeight, FontWeight.w600);
        final badge = tester.widget<PersonalizationBadge>(
          find.byType(PersonalizationBadge),
        );
        expect(badge.view, PersonalizationBadgeView.primary);
        expect(badge.size, PersonalizationBadgeSize.sm);
        expect(badge.label, '5');
      });
    }

    testWidgets('geometry: 48 high, buttons of 40, a centred title', (
      tester,
    ) async {
      await _pump(
        tester,
        PersonalizationHeader(
          title: 'Demo Store',
          cartCount: 5,
          onMenu: () {},
          onCart: () {},
          onAccount: () {},
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(header);
      expect(drawn.height, 48);
      Rect button(String asset) => tester.getRect(
        find
            .ancestor(
              of: _icon(asset),
              matching: find.byType(PersonalizationButton),
            )
            .first,
      );
      final menu = button(PersonalizationIcons.spacingMd);
      final cart = button(PersonalizationIcons.shoppingCart);
      final account = button(PersonalizationIcons.userHexagon);
      expect(menu, drawn.topLeft + const Offset(16, 0) & const Size(40, 40));
      expect(account.topRight, drawn.topRight - const Offset(16, 0));
      expect(account.left - cart.right, 4);
      expect(tester.getCenter(find.text('Demo Store')).dx, drawn.center.dx);
      expect(tester.getCenter(find.text('Demo Store')).dy, menu.center.dy);
      // The badge is in the top right corner of the cart.
      final badge = tester.getRect(find.byType(PersonalizationBadge));
      expect(badge.topRight, cart.topRight);
      expect(badge.height, 20);
    });

    testWidgets('a title stays in the middle and away from the buttons', (
      tester,
    ) async {
      await _pump(
        tester,
        PersonalizationHeader(
          title: 'A very long name of a shop that does not fit',
          onMenu: () {},
          onCart: () {},
          onAccount: () {},
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(header);
      final title = tester.getRect(
        find.text('A very long name of a shop that does not fit'),
      );
      expect(title.center.dx, drawn.center.dx);
      expect(title.right, lessThanOrEqualTo(drawn.right - 16 - 84));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the flags', (tester) async {
      await _pump(
        tester,
        PersonalizationHeader(
          title: 'Shop',
          showMenu: false,
          showAccount: false,
          onCart: () {},
          cartCount: 2,
          iconBuilder: kitIcon,
        ),
      );
      expect(_icon(PersonalizationIcons.spacingMd), findsNothing);
      expect(_icon(PersonalizationIcons.userHexagon), findsNothing);
      expect(_icon(PersonalizationIcons.shoppingCart), findsOneWidget);
      expect(
        tester.getCenter(find.text('Shop')).dx,
        tester.getCenter(header).dx,
      );

      await _pump(
        tester,
        const PersonalizationHeader(
          title: 'Shop',
          showMenu: false,
          showCart: false,
          showAccount: false,
          iconBuilder: kitIcon,
        ),
      );
      expect(kitIcons(tester), isEmpty);
      expect(tester.getSize(header).height, 48);
    });

    testWidgets('no badge for an empty or a disabled cart', (tester) async {
      for (final (count, onCart) in <(int, VoidCallback?)>[
        (0, () {}),
        (-1, () {}),
        (5, null),
      ]) {
        await _pump(
          tester,
          PersonalizationHeader(
            title: 'Shop',
            cartCount: count,
            onCart: onCart,
            iconBuilder: kitIcon,
          ),
        );
        expect(find.byType(PersonalizationBadge), findsNothing);
      }
    });

    testWidgets('callbacks, also under the badge; the reader gets the count', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final pressed = <String>[];
      await _pump(
        tester,
        PersonalizationHeader(
          title: 'Shop',
          cartCount: 12,
          onMenu: () => pressed.add('menu'),
          onCart: () => pressed.add('cart'),
          onAccount: () => pressed.add('account'),
          iconBuilder: kitIcon,
        ),
      );
      await tester.tap(_icon(PersonalizationIcons.spacingMd));
      await tester.tap(_icon(PersonalizationIcons.userHexagon));
      await tester.tapAt(tester.getCenter(find.byType(PersonalizationBadge)));
      expect(pressed, ['menu', 'account', 'cart']);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Cart')),
        matchesSemantics(
          label: 'Cart',
          value: '12',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(find.bySemanticsLabel('Menu'), findsOneWidget);
      expect(find.bySemanticsLabel('Account'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Shop')),
        matchesSemantics(label: 'Shop', isHeader: true),
      );
      semantics.dispose();
    });
  });

  group('page title', () {
    final title = find.byType(PersonalizationPageTitle);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('colours and texts, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          PersonalizationPageTitle(
            title: 'Orders',
            onBack: () {},
            onClose: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        final style = kitTextStyle(tester, 'Orders');
        expect(style.color, colors.textPrimary);
        expect(style.fontSize, 20);
        expect(kitLineHeight(style), 32);
        expect(style.fontWeight, FontWeight.w600);
        expect(
          kitIcons(tester).map((icon) => (icon.asset, icon.size, icon.color)),
          [
            (PersonalizationIcons.angleLargeLeft, 24.0, colors.textPrimary),
            (PersonalizationIcons.crossLarge, 24.0, colors.textHint),
          ],
        );

        await _pump(
          tester,
          PersonalizationPageTitle.details(
            title: 'Support',
            description: 'Online',
            initials: 'AV',
            onBack: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        final details = kitTextStyle(tester, 'Support');
        expect(details.color, colors.textPrimary);
        expect(kitLineHeight(details), 20);
        final description = kitTextStyle(tester, 'Online');
        expect(description.color, colors.textHint);
        expect(description.fontSize, 14);
        expect(kitLineHeight(description), closeTo(16, 0.001));
      });
    }

    testWidgets('geometry: 40 high, 4 between the parts', (tester) async {
      await _pump(
        tester,
        PersonalizationPageTitle(
          title: 'Orders',
          onBack: () {},
          onClose: () {},
          actions: const [SizedBox(key: Key('action'), width: 78, height: 40)],
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(title);
      expect(drawn.height, 40);
      final buttons = find.byType(PersonalizationButton);
      final back = tester.getRect(buttons.first);
      final close = tester.getRect(buttons.last);
      final action = tester.getRect(find.byKey(const Key('action')));
      expect(back, drawn.topLeft & const Size(40, 40));
      expect(tester.getRect(find.text('Orders')).left, back.right + 4);
      expect(close.topRight, drawn.topRight);
      expect(close.left - action.right, 4);

      await _pump(tester, const PersonalizationPageTitle(title: 'Orders'));
      expect(tester.getSize(title).height, 40);
      expect(find.byType(PersonalizationButton), findsNothing);
      expect(
        tester.getRect(find.text('Orders')).left,
        tester.getRect(title).left,
      );
    });

    testWidgets('details: the letters of the avatar are not read apart, the '
        'name is next to them', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        const PersonalizationPageTitle.details(title: 'Orders', initials: 'O'),
      );
      expect(find.text('O'), findsOneWidget);
      expect(find.bySemanticsLabel('O'), findsNothing);
      expect(find.bySemanticsLabel('Orders'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('details: a small avatar, 8 to the texts, 4 between them', (
      tester,
    ) async {
      await _pump(
        tester,
        PersonalizationPageTitle.details(
          title: 'Support',
          description: 'Online',
          initials: 'AV',
          onBack: () {},
          iconBuilder: kitIcon,
        ),
      );
      expect(tester.getSize(title).height, 40);
      final avatar = tester.getRect(find.byType(PersonalizationAvatar));
      expect(avatar.size, const Size(40, 40));
      expect(
        avatar.left - tester.getRect(find.byType(PersonalizationButton)).right,
        4,
      );
      expect(tester.getRect(find.text('Support')).left, avatar.right + 8);
      expect(
        tester.getRect(find.text('Online')).top -
            tester.getRect(find.text('Support')).bottom,
        4,
      );

      await _pump(
        tester,
        const PersonalizationPageTitle.details(title: 'Support'),
      );
      expect(find.byType(PersonalizationAvatar), findsNothing);
    });

    testWidgets('callbacks and the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final pressed = <String>[];
      await _pump(
        tester,
        PersonalizationPageTitle(
          title: 'Orders',
          onBack: () => pressed.add('back'),
          onClose: () => pressed.add('close'),
          iconBuilder: kitIcon,
        ),
      );
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.tap(find.bySemanticsLabel('Close'));
      expect(pressed, ['back', 'close']);
      expect(
        tester.getSemantics(find.text('Orders')),
        matchesSemantics(label: 'Orders', isHeader: true),
      );
      semantics.dispose();
    });
  });

  group('section title', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the title and the button, ${brightness.name}', (
        tester,
      ) async {
        await _pump(
          tester,
          PersonalizationSectionTitle(
            title: 'Reviews',
            showAllText: 'Show all',
            onShowAll: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        final style = kitTextStyle(tester, 'Reviews');
        expect(style.color, colors.textPrimary);
        expect(style.fontSize, 20);
        expect(kitLineHeight(style), 32);
        final button = tester.widget<PersonalizationButton>(
          find.byType(PersonalizationButton),
        );
        expect(button.view, PersonalizationButtonView.ghost);
        expect(button.size, PersonalizationButtonSize.sm);
        final icon = kitIcons(tester).single;
        expect(icon.asset, PersonalizationIcons.angleLargeRight);
        expect(icon.size, 20);
        expect(icon.color, colors.textPrimary);
        expect(
          tester.getSize(find.byType(PersonalizationSectionTitle)).height,
          32,
        );
      });
    }

    testWidgets('without a text there is no button', (tester) async {
      for (final text in [null, '']) {
        await _pump(
          tester,
          PersonalizationSectionTitle(
            title: 'Reviews',
            showAllText: text,
            onShowAll: () {},
          ),
        );
        expect(find.byType(PersonalizationButton), findsNothing);
      }
      var pressed = 0;
      await _pump(
        tester,
        PersonalizationSectionTitle(
          title: 'Reviews',
          showAllText: 'Show all',
          onShowAll: () => pressed++,
        ),
      );
      await tester.tap(find.text('Show all'));
      expect(pressed, 1);
    });
  });

  group('menu item', () {
    final item = find.byType(PersonalizationMenuItem);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('colours, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          PersonalizationMenuItem(
            label: 'Orders',
            icon: PersonalizationIcons.bags,
            badge: '3',
            onPressed: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        final label = kitTextStyle(tester, 'Orders');
        expect(label.color, colors.textPrimary);
        expect(label.fontSize, 18);
        expect(kitLineHeight(label), 28);
        expect(label.fontWeight, FontWeight.w400);
        expect(
          kitIcons(tester).map((icon) => (icon.asset, icon.size, icon.color)),
          [
            (PersonalizationIcons.bags, 32.0, colors.textHint),
            (PersonalizationIcons.angleRight, 32.0, colors.textHint),
          ],
        );
        final badge = tester.widget<PersonalizationBadge>(
          find.byType(PersonalizationBadge),
        );
        expect(badge.view, PersonalizationBadgeView.primary);
        expect(badge.size, PersonalizationBadgeSize.md);
      });
    }

    testWidgets('geometry: 32 high, 16 between the parts', (tester) async {
      await _pump(
        tester,
        PersonalizationMenuItem(
          label: 'Orders',
          icon: PersonalizationIcons.bags,
          badge: '3',
          onPressed: () {},
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(item);
      expect(drawn.height, 32);
      final icon = tester.getRect(_icon(PersonalizationIcons.bags));
      final chevron = tester.getRect(_icon(PersonalizationIcons.angleRight));
      final badge = tester.getRect(find.byType(PersonalizationBadge));
      expect(icon.left, drawn.left);
      expect(tester.getRect(find.text('Orders')).left, icon.right + 16);
      expect(chevron.right, drawn.right);
      expect(chevron.left - badge.right, 16);
      expect(badge.center.dy, drawn.center.dy);

      await _pump(
        tester,
        const PersonalizationMenuItem(
          label: 'Orders',
          showChevron: false,
          iconBuilder: kitIcon,
        ),
      );
      expect(kitIcons(tester), isEmpty);
      expect(find.byType(PersonalizationBadge), findsNothing);
      expect(tester.getSize(item).height, 32);
    });

    testWidgets('a press within 44, one node for the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      var pressed = 0;
      await _pump(
        tester,
        PersonalizationMenuItem(
          label: 'Orders',
          badge: '3',
          onPressed: () => pressed++,
          iconBuilder: kitIcon,
        ),
      );
      await tester.tap(find.text('Orders'));
      expect(pressed, 1);
      final node = tester.getSemantics(item);
      expect(node.rect.height, 44);
      expect(
        node,
        matchesSemantics(
          label: 'Orders\n3',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('message date', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('a centred hint, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationMessageDate(label: '20 December 2026'),
          brightness: brightness,
        );
        final style = kitTextStyle(tester, '20 December 2026');
        expect(style.color, colors.textHint);
        expect(style.fontSize, 14);
        expect(kitLineHeight(style), 20);
        final date = tester.getRect(find.byType(PersonalizationMessageDate));
        expect(date.size, const Size(402, 20));
        expect(
          tester.getCenter(find.text('20 December 2026')).dx,
          date.center.dx,
        );
      });
    }
  });
}
