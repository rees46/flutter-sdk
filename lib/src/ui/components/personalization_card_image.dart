import 'package:flutter/widgets.dart';

import 'personalization_product_image.dart';

/// Квадратная картинка карточки со скруглением; нет или не загрузилась — заглушка. Для
/// скринридера её нет: карточку называют её тексты.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationCardImage extends StatelessWidget {
  const PersonalizationCardImage({
    super.key,
    required this.image,
    required this.radius,
  });

  final ImageProvider? image;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: PersonalizationProductImage(image: image),
    ),
  );
}
