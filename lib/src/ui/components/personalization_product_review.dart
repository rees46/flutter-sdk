import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_avatar.dart';
import 'personalization_review_parts.dart';
import 'personalization_review_photos.dart';
import 'personalization_review_stars.dart';
import 'personalization_user_review.dart';
import 'personalization_wrap_row.dart';

/// Отзыв о товаре другого покупателя — на экране всех отзывов.
///
/// Источник: Figma Mobile SDK UI Kit, экран Product reviews (703:3210).
/// Поля и шаг 16: автор с датой, звёзды, рекомендация, разделы и фото. Имя 18/28 и дата
/// 14/20 на одной базовой линии через 8; дата, которой нет места, уходит на свою строку.
/// Отзыв самого пользователя — [PersonalizationUserReview].
class PersonalizationProductReview extends StatelessWidget {
  const PersonalizationProductReview({
    super.key,
    required this.author,
    this.date,
    this.initials = '',
    this.image,
    this.avatarView = PersonalizationAvatarView.neutral,
    this.rating,
    this.recommendation,
    this.sections = const <PersonalizationReviewSection>[],
    this.photos = const <ImageProvider>[],
    this.onPhotoTap,
    this.photoLabel = PersonalizationReviewPhotos.defaultPhotoLabel,
    this.iconBuilder,
  });

  final String author;

  /// Когда оставлен. `null` — без даты.
  final String? date;

  /// Инициалы, картинка и подложка аватара.
  final String initials;
  final ImageProvider? image;
  final PersonalizationAvatarView avatarView;

  /// Оценка 0…5. `null` — без звёзд.
  final double? rating;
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
    final colors = theme.colors;
    final date = this.date;
    final rating = this.rating;
    return Padding(
      padding: const EdgeInsets.all(PersonalizationSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PersonalizationSpacing.xl,
        children: <Widget>[
          Row(
            spacing: PersonalizationSpacing.md,
            children: <Widget>[
              // Имя стоит рядом текстом: скринридеру аватар ничего не добавляет.
              ExcludeSemantics(
                child: PersonalizationAvatar(
                  size: PersonalizationAvatarSize.sm,
                  initials: initials,
                  image: image,
                  view: avatarView,
                ),
              ),
              Expanded(
                child: PersonalizationWrapRow(
                  horizontalGap: PersonalizationSpacing.md,
                  verticalGap: 0,
                  alignBaseline: true,
                  textDirection: Directionality.of(context),
                  children: <Widget>[
                    Text(
                      author,
                      style: TextStyle(
                        fontSize: 18,
                        height: 28 / 18,
                        letterSpacing: 0,
                        fontWeight: FontWeight.w600,
                        fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                        package: theme.fontFamily.package,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (date != null)
                      Text(
                        date,
                        style: TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          letterSpacing: 0.05,
                          fontWeight: FontWeight.w400,
                          fontFamily: theme.fontFamily.familyFor(
                            FontWeight.w400,
                          ),
                          package: theme.fontFamily.package,
                          color: colors.textHint,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (rating != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PersonalizationReviewStars(
                value: rating,
                size: PersonalizationReviewStarsSize.sm,
                iconBuilder: iconBuilder,
              ),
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
      ),
    );
  }
}
