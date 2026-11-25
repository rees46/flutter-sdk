import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_icon_button.dart';
import 'personalization_review_photos.dart';
import 'personalization_user_review.dart';

/// Общая часть отзывов: рекомендация, разделы и фото — чего нет, то не рисуется.
///
/// Внутренность кита, наружу не экспортируется.
List<Widget> personalizationReviewParts(
  PersonalizationTheme theme, {
  required String? recommendation,
  required List<PersonalizationReviewSection> sections,
  required List<ImageProvider> photos,
  required ValueChanged<int>? onPhotoTap,
  required String Function(int number, int count) photoLabel,
  required PersonalizationIconBuilder? iconBuilder,
}) {
  final colors = theme.colors;
  return <Widget>[
    if (recommendation != null)
      personalizationReviewText(
        theme,
        recommendation,
        FontWeight.w600,
        colors.textPrimary,
      ),
    for (final section in sections)
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PersonalizationSpacing.sm,
        children: <Widget>[
          personalizationReviewText(
            theme,
            section.title,
            FontWeight.w600,
            colors.textPrimary,
          ),
          personalizationReviewText(
            theme,
            section.text,
            FontWeight.w400,
            colors.textSecondary,
          ),
        ],
      ),
    if (photos.isNotEmpty)
      PersonalizationReviewPhotos(
        photos: photos,
        onPhotoTap: onPhotoTap,
        photoLabel: photoLabel,
        iconBuilder: iconBuilder,
      ),
  ];
}

/// Текст отзыва, 16/24.
Widget personalizationReviewText(
  PersonalizationTheme theme,
  String text,
  FontWeight weight,
  Color color,
) => Text(
  text,
  style: TextStyle(
    fontSize: 16,
    height: 24 / 16,
    letterSpacing: 0,
    fontWeight: weight,
    fontFamily: theme.fontFamily.familyFor(weight),
    package: theme.fontFamily.package,
    color: color,
  ),
);
