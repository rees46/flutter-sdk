import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'owned_route.dart';
import 'personalization_button.dart';
import 'personalization_dots.dart';
import 'personalization_icon_button.dart';
import 'personalization_touch_target.dart';

/// Фото отзыва на весь экран: листание, «назад» и удаление.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Review/Preview uploaded photo (730:11980).
/// Чёрный в обеих темах, значки статус-бара светлые. Фото по ширине экрана, по центру места
/// между верхней безопасной зоной и нижним блоком; выше этого места фото не становится.
/// Нижний блок 144 — полоски точек и через 32 корзина — стоит над отступом 64 или безопасной зоной,
/// если она больше. Одно фото — без точек, без [onRemove] — без корзины. Увеличения нет.
///
/// Список фото держит хост: корзина зовёт [onRemove], хост отдаёт новый список. Опустел —
/// экран закрывается. Открыть экран маршрутом — [show]; «назад», в том числе системное,
/// его закрывает.
class PersonalizationReviewPhotoViewer extends StatefulWidget {
  const PersonalizationReviewPhotoViewer({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.onIndexChanged,
    this.onRemove,
    this.onClose,
    this.photoLabel = defaultPhotoLabel,
    this.backLabel = 'Back',
    this.removeLabel = 'Remove photo',
    this.iconBuilder,
  });

  final List<ImageProvider> photos;

  /// С какого фото открыть.
  final int initialIndex;

  /// Открыто другое фото.
  final ValueChanged<int>? onIndexChanged;

  /// Нажата корзина: место открытого фото в [photos]. `null` — без корзины.
  final ValueChanged<int>? onRemove;

  /// Экран пора закрыть: нажато «назад» или фото кончились. `null` — закрывает текущий
  /// маршрут.
  final VoidCallback? onClose;

  /// Подписи для скринридера.
  final String Function(int number, int count) photoLabel;
  final String backLabel;
  final String removeLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static String defaultPhotoLabel(int number, int count) =>
      'Photo $number of $count';

  /// Открывает экран поверх текущего. Список фото — [photos]: хост меняет его в ответ на
  /// [onRemove], и экран показывает новый. Завершается, когда экран закрыт.
  static Future<void> show(
    BuildContext context, {
    required ValueListenable<List<ImageProvider>> photos,
    int initialIndex = 0,
    ValueChanged<int>? onIndexChanged,
    ValueChanged<int>? onRemove,
    String Function(int number, int count) photoLabel = defaultPhotoLabel,
    String backLabel = 'Back',
    String removeLabel = 'Remove photo',
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    )?
    iconBuilder,
  }) => Navigator.of(context, rootNavigator: true).push<void>(
    reviewPhotoViewerRoute(
      photos: photos,
      initialIndex: initialIndex,
      onIndexChanged: onIndexChanged,
      onRemove: onRemove,
      photoLabel: photoLabel,
      backLabel: backLabel,
      removeLabel: removeLabel,
      iconBuilder: iconBuilder,
    ),
  );

  @override
  State<PersonalizationReviewPhotoViewer> createState() =>
      _PersonalizationReviewPhotoViewerState();
}

class _PersonalizationReviewPhotoViewerState
    extends State<PersonalizationReviewPhotoViewer> {
  static const double _block = 144;

  late int _index = _clamp(widget.initialIndex);
  late final PageController _pages = PageController(initialPage: _index);
  bool _closing = false;

  int _clamp(int index) =>
      widget.photos.isEmpty ? 0 : index.clamp(0, widget.photos.length - 1);

  @override
  void didUpdateWidget(PersonalizationReviewPhotoViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photos.length == oldWidget.photos.length) return;
    // Фото убавилось — на месте убранного следующее, а за концом — последнее.
    _index = _clamp(_index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.photos.isEmpty) {
        _close();
      } else if (_pages.hasClients) {
        _pages.jumpToPage(_index);
      }
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
      return;
    }
    _closing = true;
    Navigator.of(context).pop();
  }

  void _pageChanged(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    widget.onIndexChanged?.call(index);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    // Экран вне Material: без своего стиля Text взял бы аварийный стиль приложения.
    child: DefaultTextStyle(
      style: const TextStyle(),
      child: Builder(builder: _build),
    ),
  );

  Widget _build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final safe = MediaQuery.paddingOf(context);
    final count = widget.photos.length;
    final onRemove = widget.onRemove;
    return ColoredBox(
      color: colors.brandBlack,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.only(
              top: safe.top,
              bottom: math.max(PersonalizationSpacing.xl7, safe.bottom),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    physics: count > 1
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    itemCount: count,
                    onPageChanged: _pageChanged,
                    itemBuilder: (context, index) => Semantics(
                      container: true,
                      image: true,
                      label: widget.photoLabel(index + 1, count),
                      child: Image(
                        image: widget.photos[index],
                        // По ширине, а высокое — целиком.
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ColoredBox(color: colors.neutral50),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: _block,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: PersonalizationSpacing.xl4,
                    children: <Widget>[
                      if (count > 1)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: PersonalizationDots(
                            count: count,
                            selectedIndex: _index,
                            onDark: true,
                            view: PersonalizationDotsView.bar,
                          ),
                        ),
                      if (onRemove != null && count > 0)
                        _removeButton(theme, () => onRemove(_index)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          PositionedDirectional(
            start: PersonalizationSpacing.paddingX,
            top: safe.top + PersonalizationSpacing.paddingY,
            child: PersonalizationIconButton(
              icon: PersonalizationIcons.angleLargeLeft,
              label: widget.backLabel,
              view: PersonalizationButtonView.secondary,
              onDark: true,
              onPressed: _close,
              iconBuilder: widget.iconBuilder,
            ),
          ),
        ],
      ),
    );
  }

  Widget _removeButton(PersonalizationTheme theme, VoidCallback onTap) {
    final colors = theme.colors;
    return PersonalizationTouchTarget(
      child: Semantics(
        button: true,
        enabled: true,
        label: widget.removeLabel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: PersonalizationIconButton.size,
            height: PersonalizationIconButton.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.semanticDanger,
              borderRadius: BorderRadius.circular(theme.radius.buttonMd),
            ),
            child: SizedBox.square(
              dimension: 24,
              child: widget.iconBuilder?.call(
                context,
                PersonalizationIcons.trashCanAlt,
                24,
                colors.textLightPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Маршрут [PersonalizationReviewPhotoViewer.show]: экраны кита открывают его сами, чтобы
/// закрыть вместе с собой (`OwnedRoute`). Из пакета не экспортируется.
Route<void> reviewPhotoViewerRoute({
  required ValueListenable<List<ImageProvider>> photos,
  int initialIndex = 0,
  ValueChanged<int>? onIndexChanged,
  ValueChanged<int>? onRemove,
  required String Function(int number, int count) photoLabel,
  required String backLabel,
  String removeLabel = 'Remove photo',
  required Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder,
  bool closesWhenCovered = false,
}) => PageRouteBuilder<void>(
  fullscreenDialog: true,
  pageBuilder: (context, animation, secondaryAnimation) {
    final viewer = ValueListenableBuilder<List<ImageProvider>>(
      valueListenable: photos,
      builder: (context, photos, _) => PersonalizationReviewPhotoViewer(
        photos: photos,
        initialIndex: initialIndex,
        onIndexChanged: onIndexChanged,
        onRemove: onRemove,
        photoLabel: photoLabel,
        backLabel: backLabel,
        removeLabel: removeLabel,
        iconBuilder: iconBuilder,
      ),
    );
    return closesWhenCovered ? ClosesWhenCovered(child: viewer) : viewer;
  },
  transitionsBuilder: (context, animation, secondaryAnimation, child) =>
      FadeTransition(opacity: animation, child: child),
);
