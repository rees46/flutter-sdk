import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_review_stars.dart';

/// Рейтинг товара, полная форма: пять звёзд, оценка и число отзывов.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Rating/Product/Full (732:17880).
/// Звёзды 24 с зазором 2, до текста 8; оценка 20/24 Text/Secondary, число отзывов 18/20
/// Text/Hint. Без отзывов все звёзды Neutral Subtle. Короткая форма —
/// `PersonalizationRating`.
class PersonalizationRatingFull extends StatelessWidget {
  const PersonalizationRatingFull({
    super.key,
    required this.value,
    required this.stars,
    required this.reviews,
    this.iconBuilder,
  });

  /// Уже отформатированная оценка: в макете «4,7» с запятой.
  final String value;

  /// Оценка числом, 0…5: по ней закрашиваются звёзды, с округлением до целой.
  final double stars;
  final int reviews;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: <Widget>[
        // Оценку скринридер читает текстом рядом.
        ExcludeSemantics(
          child: PersonalizationReviewStars(
            value: reviews > 0 ? stars : 0,
            iconBuilder: iconBuilder,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 2,
          children: <Widget>[
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                height: 24 / 20,
                letterSpacing: 0,
                fontWeight: FontWeight.w600,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                package: theme.fontFamily.package,
                color: colors.textSecondary,
              ),
            ),
            Text(
              '($reviews)',
              style: TextStyle(
                fontSize: 18,
                height: 20 / 18,
                letterSpacing: 0,
                fontWeight: FontWeight.w400,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                package: theme.fontFamily.package,
                color: colors.textHint,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
