import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_card_image.dart';

/// Товар, о котором отзыв: картинка, бренд и название.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Reviewed product (708:11004).
/// Картинка 120 с радиусом Button LG, через 12 бренд 12/16 Text/Hint и через 2 название
/// 14/20.
class PersonalizationReviewedProduct extends StatelessWidget {
  const PersonalizationReviewedProduct({
    super.key,
    this.image,
    this.brand,
    required this.name,
    this.onTap,
  });

  final ImageProvider? image;

  /// Бренд. `null` — без него.
  final String? brand;
  final String name;
  final VoidCallback? onTap;

  static const double _imageSide = 120;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final brand = this.brand;
    Widget text(String text, double fontSize, double lineHeight, Color color) =>
        Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            height: lineHeight / fontSize,
            letterSpacing: 0.05,
            fontWeight: FontWeight.w400,
            fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
            package: theme.fontFamily.package,
            color: color,
          ),
        );
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PersonalizationSpacing.lg,
      children: <Widget>[
        SizedBox.square(
          dimension: _imageSide,
          child: PersonalizationCardImage(
            image: image,
            radius: theme.radius.buttonLg,
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: PersonalizationSpacing.xs,
            children: <Widget>[
              if (brand != null && brand.isNotEmpty)
                text(brand, 12, 16, colors.textHint),
              text(name, 14, 20, colors.textPrimary),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: row,
      ),
    );
  }
}
