import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_badge.dart';
import 'personalization_dots.dart';
import 'personalization_heart_badge.dart';
import 'personalization_heart_corner.dart';
import 'personalization_product_image.dart';

/// Галерея товара: листаемые квадратные картинки, бейдж, сердце и точки.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Product/Details (817:19561).
/// Картинки во всю ширину с радиусом Button LG, под ними через 4 полоски точек. Бейдж SM и
/// сердце LG стоят в 12 от краёв и при листании остаются на месте. Одна картинка — без
/// точек и листания, ни одной — заглушка. В RTL порядок картинок обратный.
///
/// Какая картинка открыта, галерея помнит сама; хост может задать её через [selectedIndex]
/// и узнать о листании из [onIndexChanged].
class PersonalizationProductGallery extends StatefulWidget {
  const PersonalizationProductGallery({
    super.key,
    this.images = const <ImageProvider>[],
    this.selectedIndex,
    this.onIndexChanged,
    this.badgeText,
    this.badgeView = PersonalizationBadgeView.warning,
    this.isFavorite = false,
    this.onFavoriteChanged,
    this.onImageTap,
    this.photoLabel = defaultPhotoLabel,
    this.favoriteLabel = 'Favorites',
  });

  final List<ImageProvider> images;

  /// Открытая картинка; смена листает галерею. `null` — решает пользователь.
  final int? selectedIndex;

  /// Пользователь открыл другую картинку.
  final ValueChanged<int>? onIndexChanged;

  /// Бейдж на картинке. `null` — без него.
  final String? badgeText;
  final PersonalizationBadgeView badgeView;

  /// Товар в избранном; рисуется, когда задан [onFavoriteChanged].
  final bool isFavorite;

  /// Нажато сердце: состояние, в которое оно переходит. `null` — без сердца.
  final ValueChanged<bool>? onFavoriteChanged;

  /// Нажата картинка: её место в [images].
  final ValueChanged<int>? onImageTap;

  /// Подписи для скринридера: картинка по номеру с единицы и числу картинок, сердце.
  final String Function(int number, int count) photoLabel;
  final String favoriteLabel;

  static String defaultPhotoLabel(int number, int count) =>
      'Photo $number of $count';

  @override
  State<PersonalizationProductGallery> createState() =>
      _PersonalizationProductGalleryState();
}

class _PersonalizationProductGalleryState
    extends State<PersonalizationProductGallery> {
  static const double _inset = PersonalizationSpacing.lg;

  late int _index = _clamp(widget.selectedIndex ?? 0);
  late final PageController _pages = PageController(initialPage: _index);

  int _clamp(int index) =>
      widget.images.isEmpty ? 0 : index.clamp(0, widget.images.length - 1);

  @override
  void didUpdateWidget(PersonalizationProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = widget.selectedIndex;
    final index = _clamp(
      selected != null && selected != oldWidget.selectedIndex
          ? selected
          : _index,
    );
    if (index == _index && widget.images.length == oldWidget.images.length) {
      return;
    }
    _index = index;
    // После кадра: страниц могло стать меньше, и листать надо уже по новым.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pages.hasClients) _pages.jumpToPage(_index);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _pageChanged(int index) {
    // Перелистывание хостом уже учтено.
    if (index == _index) return;
    setState(() => _index = index);
    widget.onIndexChanged?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final count = widget.images.length;
    final badgeText = widget.badgeText;
    final onFavoriteChanged = widget.onFavoriteChanged;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.sm,
      children: <Widget>[
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(theme.radius.buttonLg),
                child: count == 0
                    ? const PersonalizationProductImage()
                    : PageView.builder(
                        controller: _pages,
                        physics: count > 1
                            ? null
                            : const NeverScrollableScrollPhysics(),
                        itemCount: count,
                        onPageChanged: _pageChanged,
                        itemBuilder: (context, index) => _page(index, count),
                      ),
              ),
              if (badgeText != null)
                PositionedDirectional(
                  start: _inset,
                  end: _inset,
                  bottom: _inset,
                  // Листание, начатое на бейдже, достаётся картинкам.
                  child: IgnorePointer(
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: PersonalizationBadge(
                        label: badgeText,
                        size: PersonalizationBadgeSize.sm,
                        view: widget.badgeView,
                      ),
                    ),
                  ),
                ),
              if (onFavoriteChanged != null)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: PersonalizationHeartCorner(
                    checked: widget.isFavorite,
                    onChanged: onFavoriteChanged,
                    inset: _inset,
                    size: PersonalizationHeartBadgeSize.lg,
                    semanticLabel: widget.favoriteLabel,
                  ),
                ),
            ],
          ),
        ),
        if (count > 1)
          Center(
            heightFactor: 1,
            // Точек больше, чем помещается, — ряд ужимается целиком.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: PersonalizationDots(
                count: count,
                selectedIndex: _index,
                view: PersonalizationDotsView.bar,
              ),
            ),
          ),
      ],
    );
  }

  Widget _page(int index, int count) {
    final onImageTap = widget.onImageTap;
    final image = ExcludeSemantics(
      child: PersonalizationProductImage(image: widget.images[index]),
    );
    return Semantics(
      container: true,
      image: true,
      button: onImageTap != null,
      label: widget.photoLabel(index + 1, count),
      child: onImageTap == null
          ? image
          : GestureDetector(onTap: () => onImageTap(index), child: image),
    );
  }
}
