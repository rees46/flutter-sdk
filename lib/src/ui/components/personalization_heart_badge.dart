import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_touch_target.dart';

/// Размер сердца: 24 на карточке товара и 32 на его странице.
enum PersonalizationHeartBadgeSize { md, lg }

/// Сердце «в избранное» на карточке и странице товара.
///
/// Источник: Figma Mobile SDK UI Kit, фреймы Badge/Favorites (669:18405) и
/// Product/Details (817:19561).
/// Пустое — заливка Background/Generic с рамкой 2 внутрь Line/Generic, отмеченное —
/// Semantic/Danger. Метка закреплённой сторис со звездой — другой компонент,
/// `PersonalizationFavoritesBadge`.
///
/// Рисуется само, по геометрии иконки heart-fill: рамку внутрь перекраской иконки не
/// получить. Состояние держит хост; без [onChanged] сердце не нажимается.
class PersonalizationHeartBadge extends StatelessWidget {
  const PersonalizationHeartBadge({
    super.key,
    this.checked = false,
    this.onChanged,
    this.semanticLabel = 'Favorites',
    this.size = PersonalizationHeartBadgeSize.md,
  });

  final bool checked;

  /// Зовётся с состоянием, в которое сердце переходит по нажатию.
  final ValueChanged<bool>? onChanged;

  /// Подпись для скринридера; отмечено ли сердце, он читает сам.
  final String semanticLabel;
  final PersonalizationHeartBadgeSize size;

  double get _side => switch (size) {
    PersonalizationHeartBadgeSize.md => 24,
    PersonalizationHeartBadgeSize.lg => 32,
  };

  @override
  Widget build(BuildContext context) {
    final colors = PersonalizationTheme.of(context).colors;
    final onChanged = this.onChanged;
    final heart = CustomPaint(
      size: Size.square(_side),
      painter: _HeartPainter(
        fill: checked ? colors.semanticDanger : colors.backgroundGeneric,
        border: checked ? null : colors.lineGeneric,
      ),
    );
    return PersonalizationTouchTarget(
      enabled: onChanged != null,
      child: Semantics(
        button: onChanged != null,
        toggled: onChanged == null ? null : checked,
        selected: onChanged == null ? checked : null,
        label: semanticLabel,
        child: onChanged == null
            ? heart
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(!checked),
                child: heart,
              ),
      ),
    );
  }
}

class _HeartPainter extends CustomPainter {
  const _HeartPainter({required this.fill, required this.border});

  final Color fill;
  final Color? border;

  static const double _borderWidth = 2;

  /// Сетка, на которой нарисовано сердце; рамка 2 в любом размере.
  static const double _grid = 24;

  /// heart-fill на сетке 24.
  static final Path _heart = Path()
    ..moveTo(12.0585, 4.15052)
    ..cubicTo(14.6186, 1.61649, 18.7665, 1.61649, 21.3266, 4.15052)
    ..cubicTo(23.8907, 6.68876, 23.8908, 10.8071, 21.3266, 13.3453)
    ..lineTo(20.7399, 13.9247)
    ..lineTo(20.7399, 13.9262)
    ..lineTo(13.4281, 21.1639)
    ..cubicTo(12.6386, 21.9453, 11.3612, 21.9453, 10.5717, 21.1639)
    ..lineTo(2.67324, 13.3453)
    ..cubicTo(0.108907, 10.8071, 0.108935, 6.68877, 2.67324, 4.15052)
    ..cubicTo(5.23329, 1.61653, 9.38048, 1.6166, 11.9406, 4.15052)
    ..lineTo(11.9992, 4.20838)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final heart = size.width == _grid
        ? _heart
        : _heart.transform(
            Matrix4.diagonal3Values(
              size.width / _grid,
              size.height / _grid,
              1,
            ).storage,
          );
    canvas.drawPath(heart, Paint()..color = fill);
    final border = this.border;
    if (border == null) return;
    // Рамка внутрь: двойная толщина, внешняя половина срезана по контуру.
    canvas
      ..save()
      ..clipPath(heart)
      ..drawPath(
        heart,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = _borderWidth * 2,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_HeartPainter old) =>
      old.fill != fill || old.border != border;
}
