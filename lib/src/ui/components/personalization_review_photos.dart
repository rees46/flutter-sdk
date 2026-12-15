import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Фото отзыва: ряд плиток, при правке — с удалением и пустой плиткой «добавить».
///
/// Источник: Figma Mobile SDK UI Kit, фреймы Card/Review/Uploaded photos (730:11446) и
/// Image/Uploaded photo preview (730:11226).
/// Плитки 60 с радиусом Button SM и рамкой 1 внутрь Line/Generic Subtle, зазор 8; не
/// помещаются — ряд прокручивается. С [onRemove] в углу плитки корзина на плашке цвета
/// экрана, с [onAdd] последней стоит пустая плитка, пока фото меньше [maxPhotos].
///
/// Нажимается вся плитка — открыть; её угол 28x28 — удалить. Центр плитки открывает.
class PersonalizationReviewPhotos extends StatelessWidget {
  const PersonalizationReviewPhotos({
    super.key,
    required this.photos,
    this.maxPhotos = 5,
    this.onPhotoTap,
    this.onRemove,
    this.onAdd,
    this.photoLabel = defaultPhotoLabel,
    this.removeLabel = defaultRemoveLabel,
    this.addLabel = 'Add photo',
    this.iconBuilder,
  });

  final List<ImageProvider> photos;

  /// Сколько фото можно добавить.
  final int maxPhotos;

  /// Нажато фото: его место в [photos].
  final ValueChanged<int>? onPhotoTap;

  /// Нажата корзина на фото. `null` — без корзин.
  final ValueChanged<int>? onRemove;

  /// Нажата пустая плитка. `null` — без неё.
  final VoidCallback? onAdd;

  /// Подписи для скринридера: фото и его корзина — по номеру с единицы и числу фото.
  final String Function(int number, int count) photoLabel;
  final String Function(int number, int count) removeLabel;
  final String addLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static String defaultPhotoLabel(int number, int count) =>
      'Photo $number of $count';

  static String defaultRemoveLabel(int number, int count) =>
      'Remove photo $number of $count';

  static const double _side = 60;

  /// Угол плитки, который удаляет.
  static const double _corner = 28;

  @override
  Widget build(BuildContext context) {
    final adds = onAdd != null && photos.length < maxPhotos;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: PersonalizationSpacing.md,
        children: <Widget>[
          for (int index = 0; index < photos.length; index++)
            _photo(context, index),
          if (adds) _add(context),
        ],
      ),
    );
  }

  /// Плитка: [child] со скруглением, рамка поверх него.
  Widget _tile(BuildContext context, Widget child) {
    final theme = PersonalizationTheme.of(context);
    final radius = BorderRadius.circular(theme.radius.buttonSm);
    return SizedBox.square(
      dimension: _side,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: theme.colors.lineGenericSubtle),
        ),
        child: ClipRRect(borderRadius: radius, child: child),
      ),
    );
  }

  Widget _photo(BuildContext context, int index) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final onPhotoTap = this.onPhotoTap;
    final onRemove = this.onRemove;
    final tile = _tile(
      context,
      // Не загрузилось — остаётся заглушка.
      ColoredBox(
        color: colors.neutral50,
        child: Image(
          image: photos[index],
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
      ),
    );
    final photo = Semantics(
      container: true,
      image: true,
      button: onPhotoTap != null,
      label: photoLabel(index + 1, photos.length),
      child: onPhotoTap == null
          ? tile
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPhotoTap(index),
              child: tile,
            ),
    );
    if (onRemove == null) return photo;
    return Stack(
      children: <Widget>[
        photo,
        PositionedDirectional(
          top: 0,
          end: 0,
          child: Semantics(
            container: true,
            button: true,
            label: removeLabel(index + 1, photos.length),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onRemove(index),
              child: SizedBox.square(
                dimension: _corner,
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.brandBackground,
                      borderRadius: BorderRadiusDirectional.only(
                        bottomStart: Radius.circular(theme.radius.md),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 2,
                        bottom: 2,
                      ),
                      child: SizedBox.square(
                        dimension: 16,
                        child: iconBuilder?.call(
                          context,
                          PersonalizationIcons.trashCanAltFill,
                          16,
                          colors.semanticDanger,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _add(BuildContext context) {
    final colors = PersonalizationTheme.of(context).colors;
    return Semantics(
      container: true,
      button: true,
      label: addLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onAdd,
        child: _tile(
          context,
          Center(
            child: SizedBox.square(
              dimension: 24,
              child: iconBuilder?.call(
                context,
                PersonalizationIcons.plusLarge,
                24,
                colors.textHint,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
