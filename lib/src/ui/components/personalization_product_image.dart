import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';

/// Пропорция изображения товара.
enum PersonalizationProductImageAspect { square, landscape, portrait }

/// Изображение товара с фиксированной пропорцией.
///
/// Источник: Figma Mobile SDK UI Kit, секция Image (88:93), фрейм Product (88:94):
/// три пропорции — 1:1, 4:3, 3:4. Ширину задаёт разметка, высота считается сама.
///
/// Скругление по умолчанию 12 (Button LG), как у Image/Product photo; карточки задают своё.
///
/// Картинку грузит штатный [Image] по [image]: NetworkImage есть в самом фреймворке.
/// До загрузки виден плейсхолдер цвета Background/Card — в макете заливка
/// плейсхолдера к переменной не привязана, взят ближайший токен.
class PersonalizationProductImage extends StatelessWidget {
  const PersonalizationProductImage({
    super.key,
    this.image,
    this.aspect = PersonalizationProductImageAspect.square,
    this.radius,
  });

  final ImageProvider? image;
  final PersonalizationProductImageAspect aspect;

  /// Скругление углов. `null` — Button LG темы (12).
  final double? radius;

  double get _ratio => switch (aspect) {
    PersonalizationProductImageAspect.square => 1,
    PersonalizationProductImageAspect.landscape => 4 / 3,
    PersonalizationProductImageAspect.portrait => 3 / 4,
  };

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final corner = radius ?? theme.radius.buttonLg;
    final picture = AspectRatio(
      aspectRatio: _ratio,
      // Заглушка до загрузки. В макете она нетокенный серый, здесь — Neutral 50:
      // полупрозрачная, поэтому видна и на карточке, и прямо на фоне экрана.
      child: ColoredBox(
        color: colors.neutral50,
        child: image == null
            ? null
            : Image(
                image: image!,
                fit: BoxFit.cover,
                // Не загрузилась — остаётся заглушка.
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
      ),
    );
    return corner == 0
        ? picture
        : ClipRRect(
            borderRadius: BorderRadius.circular(corner),
            child: picture,
          );
  }
}
