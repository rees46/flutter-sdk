import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_badge.dart';
import 'personalization_icon_button.dart';

/// Шапка магазина: меню, название по центру, корзина со счётчиком и кабинет.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Header (656:11761).
/// Высота 48 — кнопки 40 и 8 снизу, поля по бокам 16. Фона у шапки нет. Название всегда
/// по центру экрана, какие бы кнопки ни были показаны; длинное укорачивается.
class PersonalizationHeader extends StatelessWidget {
  const PersonalizationHeader({
    super.key,
    required this.title,
    this.showMenu = true,
    this.showCart = true,
    this.showAccount = true,
    this.cartCount = 0,
    this.onMenu,
    this.onCart,
    this.onAccount,
    this.menuLabel = 'Menu',
    this.cartLabel = 'Cart',
    this.accountLabel = 'Account',
    this.iconBuilder,
  });

  final String title;

  /// Какие кнопки показаны. Показанная без колбэка — недоступна.
  final bool showMenu;
  final bool showCart;
  final bool showAccount;

  /// Число на корзине. Ноль и недоступная корзина — без счётчика.
  final int cartCount;

  final VoidCallback? onMenu;
  final VoidCallback? onCart;
  final VoidCallback? onAccount;

  /// Подписи кнопок для скринридера.
  final String menuLabel;
  final String cartLabel;
  final String accountLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double height = 48;

  static const double _gap = PersonalizationSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final count = onCart == null ? 0 : cartCount;

    // Справа занято больше: на столько же название отступает с обеих сторон.
    final buttons = (showCart ? 1 : 0) + (showAccount ? 1 : 0);
    final double trailing = buttons * (PersonalizationIconButton.size + _gap);
    final double leading = showMenu ? PersonalizationIconButton.size + _gap : 0;

    return Padding(
      padding: const EdgeInsets.only(
        left: PersonalizationSpacing.paddingX,
        right: PersonalizationSpacing.paddingX,
        bottom: PersonalizationSpacing.md,
      ),
      child: SizedBox(
        height: PersonalizationIconButton.size,
        child: Stack(
          children: <Widget>[
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: leading > trailing ? leading : trailing,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      height: 28 / 18,
                      letterSpacing: 0,
                      fontWeight: FontWeight.w600,
                      fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                      package: theme.fontFamily.package,
                      color: theme.colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: <Widget>[
                if (showMenu)
                  PersonalizationIconButton(
                    icon: PersonalizationIcons.spacingMd,
                    label: menuLabel,
                    onPressed: onMenu,
                    iconBuilder: iconBuilder,
                  ),
                const Spacer(),
                if (showCart)
                  Stack(
                    children: <Widget>[
                      PersonalizationIconButton(
                        icon: PersonalizationIcons.shoppingCart,
                        label: cartLabel,
                        value: count > 0 ? '$count' : null,
                        onPressed: onCart,
                        iconBuilder: iconBuilder,
                      ),
                      if (count > 0)
                        // Число читается у кнопки, а касания идут ей.
                        PositionedDirectional(
                          top: 0,
                          end: 0,
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: PersonalizationBadge(
                                label: '$count',
                                size: PersonalizationBadgeSize.sm,
                                view: PersonalizationBadgeView.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                if (showCart && showAccount) const SizedBox(width: _gap),
                if (showAccount)
                  PersonalizationIconButton(
                    icon: PersonalizationIcons.userHexagon,
                    label: accountLabel,
                    onPressed: onAccount,
                    iconBuilder: iconBuilder,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
