import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_product_image.dart';

/// Категория каталога: картинка и название.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Catalog category (734:21084).
/// Занимает всю данную ширину: квадратная картинка с радиусом Button MD, под ней через 4
/// название 16/24.
class PersonalizationCategoryCard extends StatelessWidget {
  const PersonalizationCategoryCard({
    super.key,
    this.image,
    required this.title,
    this.onTap,
  });

  final ImageProvider? image;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final card = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.sm,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(theme.radius.buttonMd),
          child: PersonalizationProductImage(image: image),
        ),
        Text(
          title,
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
    );
    if (onTap == null) return card;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}
