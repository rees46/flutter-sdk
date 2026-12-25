import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_button.dart';
import 'personalization_order_product.dart';

/// Статус заказа: цвет полосы в шапке карточки.
enum PersonalizationOrderStatus { neutral, info, success, warning, danger }

/// Товар в карточке заказа, см. [PersonalizationOrderProduct].
@immutable
class PersonalizationOrderCardProduct {
  const PersonalizationOrderCardProduct({
    this.image,
    required this.price,
    this.quantityText,
  });

  final ImageProvider? image;
  final String price;
  final String? quantityText;
}

/// Карточка заказа: статус с доставкой, лента товаров и кнопка.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Order/Order info (669:19592).
/// Рамка 1 внутрь Line/Generic, радиус Card, без заливки; внутри рамки поля 12 сверху и 16
/// с остальных сторон, зазор 12. Лента товаров начинается от поля и уходит под правую рамку
/// до края карточки, последний товар останавливается в поле от края.
class PersonalizationOrderCard extends StatelessWidget {
  const PersonalizationOrderCard({
    super.key,
    required this.title,
    this.delivery,
    this.status = PersonalizationOrderStatus.neutral,
    this.products = const <PersonalizationOrderCardProduct>[],
    this.onProductTap,
    this.actionText,
    this.onAction,
    this.onTap,
  });

  final String title;

  /// Доставка под заголовком. `null` — без неё.
  final String? delivery;
  final PersonalizationOrderStatus status;

  /// Товары. Пусто — без ленты.
  final List<PersonalizationOrderCardProduct> products;

  /// Нажат товар: его место в [products].
  final ValueChanged<int>? onProductTap;

  /// Кнопка внизу; рисуется с [onAction].
  final String? actionText;
  final VoidCallback? onAction;

  /// Нажатие на карточку мимо товаров и кнопки.
  final VoidCallback? onTap;

  static const double _border = 1;
  static const double _inset = PersonalizationSpacing.paddingX + _border;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final radius = BorderRadius.circular(theme.radius.card);
    final actionText = this.actionText;

    final card = ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        // Рамка поверх: товары уходят под неё.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: colors.lineGeneric),
        ),
        child: Padding(
          padding: const EdgeInsets.only(
            top: PersonalizationSpacing.lg + _border,
            bottom: PersonalizationSpacing.paddingY + _border,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: PersonalizationSpacing.lg,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _inset),
                child: PersonalizationOrderStatusHeader(
                  title: title,
                  delivery: delivery,
                  status: status,
                ),
              ),
              if (products.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: _inset),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: PersonalizationSpacing.sm,
                    children: <Widget>[
                      for (final (index, product) in products.indexed)
                        PersonalizationOrderProduct(
                          image: product.image,
                          price: product.price,
                          quantityText: product.quantityText,
                          onTap: onProductTap == null
                              ? null
                              : () => onProductTap!(index),
                        ),
                    ],
                  ),
                ),
              if (actionText != null && onAction != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _inset),
                  child: Semantics(
                    container: true,
                    button: true,
                    child: PersonalizationButton(
                      label: actionText,
                      size: PersonalizationButtonSize.md,
                      onPressed: onAction,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Шапка заказа: полоса цвета [status] во всю высоту текста, через 12 — заголовок 20/28
/// и под ним доставка 16/20. Шапка [PersonalizationOrderCard] и экрана деталей заказа
/// (686:7267: там доставка Text/Hint). Из кита не экспортируется.
class PersonalizationOrderStatusHeader extends StatelessWidget {
  const PersonalizationOrderStatusHeader({
    super.key,
    required this.title,
    this.delivery,
    this.status = PersonalizationOrderStatus.neutral,
    this.hintDelivery = false,
  });

  final String title;

  /// `null` — без строки доставки.
  final String? delivery;
  final PersonalizationOrderStatus status;

  /// Доставка цветом Text/Hint, как на экране деталей; иначе Text/Primary, как в
  /// карточке.
  final bool hintDelivery;

  /// Толщина полосы статуса.
  static const double barWidth = 4;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final delivery = this.delivery;
    Widget text(
      String text,
      double fontSize,
      double lineHeight,
      FontWeight weight,
      Color color,
    ) => Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        height: lineHeight / fontSize,
        letterSpacing: 0,
        fontWeight: weight,
        fontFamily: theme.fontFamily.familyFor(weight),
        package: theme.fontFamily.package,
        color: color,
      ),
    );
    // Полоса во всю высоту текста рядом с ней.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PersonalizationSpacing.lg,
        children: <Widget>[
          SizedBox(
            width: barWidth,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(theme.radius.rounded),
                color: switch (status) {
                  PersonalizationOrderStatus.neutral => colors.neutralSubtle,
                  PersonalizationOrderStatus.info => colors.semanticInfo,
                  PersonalizationOrderStatus.success => colors.semanticSuccess,
                  PersonalizationOrderStatus.warning => colors.semanticWarning,
                  PersonalizationOrderStatus.danger => colors.semanticDanger,
                },
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                text(title, 20, 28, FontWeight.w600, colors.textPrimary),
                if (delivery != null)
                  text(
                    delivery,
                    16,
                    20,
                    FontWeight.w400,
                    hintDelivery ? colors.textHint : colors.textPrimary,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
