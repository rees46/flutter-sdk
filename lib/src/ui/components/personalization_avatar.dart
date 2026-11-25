import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';

/// Размер аватара: 80, 60 и 40.
enum PersonalizationAvatarSize { lg, md, sm }

/// Подложка аватара: Neutral Subtle или приглушённая ступень статуса.
enum PersonalizationAvatarView { neutral, info, success, warning, danger }

/// Аватар: картинка, а без неё — инициалы.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Avatar (688:8058).
/// Подложка по [view], инициалы Text/Secondary усиленным начертанием. Картинка
/// заполняет аватар с обрезкой; пока не загрузилась или не загрузилась совсем — инициалы.
class PersonalizationAvatar extends StatelessWidget {
  const PersonalizationAvatar({
    super.key,
    this.initials = '',
    this.image,
    this.size = PersonalizationAvatarSize.md,
    this.semanticLabel,
    this.view = PersonalizationAvatarView.neutral,
  });

  /// Инициалы как есть: «AV». Из имени их собирает хост.
  final String initials;
  final ImageProvider? image;
  final PersonalizationAvatarSize size;
  final PersonalizationAvatarView view;

  /// Подпись для скринридера, обычно имя. Без неё читаются инициалы.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final (
      double side,
      PersonalizationRadiusToken radius,
      double fontSize,
      double lineHeight,
      double letterSpacing,
    ) = switch (size) {
      PersonalizationAvatarSize.lg => (
        80,
        PersonalizationRadiusToken.buttonLg,
        30,
        40,
        -0.5,
      ),
      PersonalizationAvatarSize.md => (
        60,
        PersonalizationRadiusToken.buttonMd,
        24,
        36,
        0,
      ),
      PersonalizationAvatarSize.sm => (
        40,
        PersonalizationRadiusToken.buttonSm,
        18,
        28,
        0,
      ),
    };
    final placeholder = Center(
      child: Text(
        initials,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: fontSize,
          height: lineHeight / fontSize,
          letterSpacing: letterSpacing,
          fontWeight: FontWeight.w600,
          fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
          package: theme.fontFamily.package,
          color: colors.textSecondary,
        ),
      ),
    );
    final image = this.image;
    final label = semanticLabel;

    return Semantics(
      container: true,
      image: true,
      label: label,
      excludeSemantics: label != null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(theme.radius.resolve(radius)),
        child: Container(
          width: side,
          height: side,
          color: switch (view) {
            PersonalizationAvatarView.neutral => colors.neutralSubtle,
            PersonalizationAvatarView.info => colors.semanticInfoSubtle,
            PersonalizationAvatarView.success => colors.semanticSuccessSubtle,
            PersonalizationAvatarView.warning => colors.semanticWarningSubtle,
            PersonalizationAvatarView.danger => colors.semanticDangerSubtle,
          },
          child: image == null
              ? placeholder
              : Image(
                  image: image,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  frameBuilder: (context, child, frame, synchronous) =>
                      frame == null ? placeholder : child,
                  errorBuilder: (context, error, stackTrace) => placeholder,
                ),
        ),
      ),
    );
  }
}
