import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import 'personalization_button.dart';
import 'personalization_dots.dart';
import 'personalization_product.dart';
import 'personalization_product_card.dart';
import 'personalization_product_image.dart';
import 'personalization_products_list.dart';
import 'personalization_title.dart';

/// Блок товаров: заголовок, товары, у карусели — точки. Товары даёт хост; блок
/// рекомендаций, который сам грузит товары по коду, — `PersonalizationRecommenderBlock`.
///
/// Источник: Figma Mobile SDK UI Kit, секция Card — Recommender/Carousel (90:655),
/// Recommender/Grid (126:1944), Recommender/List (126:2551).
/// У карусели заголовок с кнопкой «Show all» и полоски точек под лентой; у плитки и
/// списка только заголовок. Поля 16 со всех сторон — у самого блока, шаг блока и шаг между
/// карточками 16 у всех трёх. Лента карусели идёт до краёв блока с отступом 16 внутри:
/// карточки уезжают под край.
///
/// Собран из [PersonalizationTitle], [PersonalizationButton],
/// [PersonalizationProductsList], [PersonalizationDots].
class PersonalizationProductsBlock extends StatefulWidget {
  const PersonalizationProductsBlock({
    super.key,
    this.layout = PersonalizationProductsLayout.carousel,
    this.title,
    this.showAllText,
    this.onShowAll,
    this.showDots = false,
    required this.products,
    this.imageAspect = PersonalizationProductImageAspect.square,
    this.onProductAction,
    this.onProductTap,
    this.showRating = true,
    this.iconBuilder,
    this.favoriteIds = const <String>{},
    this.onFavoriteChanged,
    this.favoriteLabel = 'Favorites',
  });

  final PersonalizationProductsLayout layout;

  /// Заголовок блока. `null` или пустая строка — без заголовка; строка заголовка
  /// остаётся, только если в ней есть кнопка «показать все».
  final String? title;

  /// Подпись кнопки «показать все» у карусели. `null` — без кнопки.
  final String? showAllText;
  final VoidCallback? onShowAll;

  /// Точки под каруселью (showDots в макете). По умолчанию выключены: лента прокручивается
  /// свободно, а не постранично, и точка на каждый товар индикатором не служит.
  final bool showDots;
  final List<PersonalizationProduct> products;

  /// Пропорция картинок карточек, см. [PersonalizationProductCard.imageAspect].
  final PersonalizationProductImageAspect imageAspect;
  final ValueChanged<PersonalizationProduct>? onProductAction;

  /// Нажатие на карточку — открыть товар.
  final ValueChanged<PersonalizationProduct>? onProductTap;

  /// Рисовать ли рейтинг товаров. `false` — карточки без рейтинга, даже если он у
  /// товара есть.
  final bool showRating;

  /// Id товаров в избранном; рисуется, когда задан [onFavoriteChanged].
  final Set<String> favoriteIds;

  /// Нажато сердце на карточке: товар и состояние, в которое оно переходит. Что в
  /// избранном, держит хост — в [favoriteIds]. `null` — карточки без сердец.
  final void Function(PersonalizationProduct product, bool isFavorite)?
  onFavoriteChanged;

  /// Подпись сердца для скринридера.
  final String favoriteLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<PersonalizationProductsBlock> createState() =>
      _PersonalizationProductsBlockState();
}

class _PersonalizationProductsBlockState
    extends State<PersonalizationProductsBlock> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final carousel = widget.layout == PersonalizationProductsLayout.carousel;
    const double gap = 16;
    const side = EdgeInsets.symmetric(horizontal: gap);
    final bool showAll =
        carousel &&
        widget.showAllText != null &&
        widget.showAllText!.isNotEmpty;
    final title = widget.title ?? '';
    final bool header = title.isNotEmpty || showAll;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: gap),
        if (header) ...<Widget>[
          Padding(
            padding: side,
            child: PersonalizationTitle(
              title: title,
              trailing: showAll
                  ? PersonalizationButton(
                      label: widget.showAllText,
                      size: PersonalizationButtonSize.sm,
                      view: PersonalizationButtonView.ghost,
                      iconEnd: PersonalizationIcons.angleLargeRight,
                      iconBuilder: widget.iconBuilder,
                      onPressed: widget.onShowAll,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: gap),
        ],
        _list(carousel, side),
        if (carousel && widget.showDots) ...<Widget>[
          const SizedBox(height: gap),
          PersonalizationDots(
            count: widget.products.length,
            selectedIndex: _page,
          ),
        ],
        const SizedBox(height: gap),
      ],
    );
  }

  Widget _list(bool carousel, EdgeInsets side) {
    final list = PersonalizationProductsList(
      layout: widget.layout,
      products: widget.products,
      imageAspect: widget.imageAspect,
      onProductAction: widget.onProductAction,
      onProductTap: widget.onProductTap,
      showRating: widget.showRating,
      onFirstVisibleChanged: carousel
          ? (int index) => setState(() => _page = index)
          : null,
      iconBuilder: widget.iconBuilder,
      favoriteIds: widget.favoriteIds,
      onFavoriteChanged: widget.onFavoriteChanged,
      favoriteLabel: widget.favoriteLabel,
      carouselPadding: carousel ? side : null,
    );
    // Карусель прокручивается до краёв блока, плитка и список стоят в полях.
    return carousel ? list : Padding(padding: side, child: list);
  }
}
