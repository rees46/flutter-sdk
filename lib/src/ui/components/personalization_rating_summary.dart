import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_review_parts.dart';
import 'personalization_review_stars.dart';

/// Общая оценка товара: число, звёзды и сколько отзывов.
///
/// Источник: Figma Mobile SDK UI Kit, экран Product reviews (703:3210).
/// Число 60/64, через 4 звёзды MD (целые, с округлением), через 16 подпись 16/24
/// Text/Secondary.
class PersonalizationRatingSummary extends StatelessWidget {
  const PersonalizationRatingSummary({
    super.key,
    required this.value,
    required this.rating,
    this.countText,
    this.iconBuilder,
  });

  /// Уже отформатированная оценка: «4.9».
  final String value;

  /// Оценка числом, 0…5: по ней закрашиваются звёзды.
  final double rating;

  /// Сколько отзывов: «12 reviews». `null` — без подписи.
  final String? countText;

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
    final countText = this.countText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PersonalizationSpacing.xl,
      children: <Widget>[
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: PersonalizationSpacing.sm,
          children: <Widget>[
            Text(
              value,
              style: TextStyle(
                fontSize: 60,
                height: 64 / 60,
                letterSpacing: -0.5,
                fontWeight: FontWeight.w600,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                package: theme.fontFamily.package,
                color: colors.textPrimary,
              ),
            ),
            // Оценку скринридер читает числом.
            ExcludeSemantics(
              child: PersonalizationReviewStars(
                value: rating,
                iconBuilder: iconBuilder,
              ),
            ),
          ],
        ),
        if (countText != null)
          personalizationReviewText(
            theme,
            countText,
            FontWeight.w400,
            colors.textSecondary,
          ),
      ],
    );
  }
}
