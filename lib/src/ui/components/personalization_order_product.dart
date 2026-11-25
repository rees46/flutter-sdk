import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_badge.dart';
import 'personalization_product_image.dart';

/// Товар заказа: картинка с количеством и цена.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Order/Product preview (669:19563).
/// Ширина 100, картинка с радиусом Button SM, бейдж количества SM Secondary в 4 от левого
/// и нижнего краёв, цена 16/24 под ней через 4.
class PersonalizationOrderProduct extends StatelessWidget {
  const PersonalizationOrderProduct({
    super.key,
    this.image,
    required this.price,
    this.quantityText,
    this.onTap,
  });

  final ImageProvider? image;
  final String price;

  /// Количество на картинке: «2 ШТ». `null` — без бейджа.
  final String? quantityText;
  final VoidCallback? onTap;

  static const double width = 100;
  static const double _badgeInset = 4;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final quantityText = this.quantityText;
    final product = SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PersonalizationSpacing.sm,
        children: <Widget>[
          Stack(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(theme.radius.buttonSm),
                child: PersonalizationProductImage(image: image),
              ),
              if (quantityText != null)
                PositionedDirectional(
                  start: _badgeInset,
                  bottom: _badgeInset,
                  end: _badgeInset,
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: PersonalizationBadge(
                      label: quantityText,
                      size: PersonalizationBadgeSize.sm,
                      view: PersonalizationBadgeView.secondary,
                    ),
                  ),
                ),
            ],
          ),
          Text(
            price,
            style: TextStyle(
              fontSize: 16,
              height: 24 / 16,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
              fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
              package: theme.fontFamily.package,
              color: theme.colors.textPrimary,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return product;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: product,
      ),
    );
  }
}
