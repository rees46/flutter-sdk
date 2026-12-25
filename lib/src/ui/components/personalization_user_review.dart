import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_review_parts.dart';
import 'personalization_review_photos.dart';
import 'personalization_review_stars.dart';
import 'personalization_reviewed_product.dart';
import 'personalization_status.dart';
import 'personalization_wrap_row.dart';

/// Раздел отзыва: «Достоинства», «Недостатки», «Комментарий».
@immutable
class PersonalizationReviewSection {
  const PersonalizationReviewSection({required this.title, required this.text});

  final String title;
  final String text;
}

/// Отзыв пользователя о товаре — в списке «мои отзывы».
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Review/User review (708:11098).
/// Колонка с шагом 12: товар, звёзды с датой, рекомендация, разделы и фото; любая часть
/// необязательна. Статуса модерации ([statusText]) в макете нет: это добавка кита — строка
/// [PersonalizationStatus] SM между звёздами и рекомендацией. Чужой отзыв о товаре — `PersonalizationProductReview`.
class PersonalizationUserReview extends StatelessWidget {
  const PersonalizationUserReview({
    super.key,
    this.productImage,
    this.productBrand,
    this.productName,
    this.onProductTap,
    this.rating,
    this.date,
    this.time,
    this.statusText,
    this.status = PersonalizationStatusView.info,
    this.recommendation,
    this.sections = const <PersonalizationReviewSection>[],
    this.photos = const <ImageProvider>[],
    this.onPhotoTap,
    this.photoLabel = PersonalizationReviewPhotos.defaultPhotoLabel,
    this.iconBuilder,
  });

  /// Товар; рисуется, когда задано [productName].
  final ImageProvider? productImage;
  final String? productBrand;
  final String? productName;
  final VoidCallback? onProductTap;

  /// Оценка 0…5. `null` — без звёзд.
  final double? rating;

  /// Дата и время; без времени нет и черты между ними.
  final String? date;
  final String? time;

  /// Статус отзыва («On moderation») и цвет его точки. `null` или пустая строка — без
  /// статуса.
  final String? statusText;
  final PersonalizationStatusView status;
  final String? recommendation;
  final List<PersonalizationReviewSection> sections;
  final List<ImageProvider> photos;

  /// Нажато фото: его место в [photos].
  final ValueChanged<int>? onPhotoTap;

  /// Подпись фото для скринридера.
  final String Function(int number, int count) photoLabel;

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
    final productName = this.productName;
    final rating = this.rating;
    final statusText = this.statusText ?? '';
    final Widget? stars = rating == null
        ? null
        : PersonalizationReviewStars(
            value: rating,
            size: PersonalizationReviewStarsSize.sm,
            iconBuilder: iconBuilder,
          );
    final Widget? when = _when(theme);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.lg,
      children: <Widget>[
        if (productName != null)
          PersonalizationReviewedProduct(
            image: productImage,
            brand: productBrand,
            name: productName,
            onTap: onProductTap,
          ),
        if (stars != null || when != null)
          PersonalizationWrapRow(
            horizontalGap: PersonalizationSpacing.lg,
            verticalGap: PersonalizationSpacing.sm,
            pinEnd: true,
            textDirection: Directionality.of(context),
            children: <Widget>[stars ?? const SizedBox.shrink(), ?when],
          ),
        if (statusText.isNotEmpty)
          PersonalizationStatus(
            label: statusText,
            view: status,
            size: PersonalizationStatusSize.sm,
          ),
        ...personalizationReviewParts(
          theme,
          recommendation: recommendation,
          sections: sections,
          photos: photos,
          onPhotoTap: onPhotoTap,
          photoLabel: photoLabel,
          iconBuilder: iconBuilder,
        ),
      ],
    );
  }

  Widget? _when(PersonalizationTheme theme) {
    final colors = theme.colors;
    final date = this.date;
    final time = this.time;
    if (date == null && time == null) return null;
    Widget text(String text, Color color) => Text(
      text,
      style: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        letterSpacing: 0.05,
        fontWeight: FontWeight.w400,
        fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
        package: theme.fontFamily.package,
        color: color,
      ),
    );
    return MergeSemantics(
      child: Wrap(
        spacing: PersonalizationSpacing.sm,
        children: <Widget>[
          if (date != null) text(date, colors.textSecondary),
          if (date != null && time != null)
            ExcludeSemantics(child: text('|', colors.textHint)),
          if (time != null) text(time, colors.textSecondary),
        ],
      ),
    );
  }
}
