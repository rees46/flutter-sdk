import 'package:flutter/widgets.dart';

import '../personalization_elevation.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Входящее сообщение: облачко с хвостом у нижнего угла.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Messages/Message (688:8276).
/// Background/Card, радиус 16 (угол у хвоста прямой), поля 12, тень Elevation 1; заголовок,
/// текст и время 12/16, время — своей строкой справа. Облачко шириной по тексту и не шире
/// 85% места. Слева 8 отведено под хвост.
///
/// В RTL облачко стоит справа, хвост — тоже.
///
/// С [onTap] облачко — кнопка: нажимается целиком (место рядом с ним — нет), и скринридер
/// читает его одной кнопкой. Вид от этого не меняется.
class PersonalizationMessage extends StatelessWidget {
  const PersonalizationMessage({
    super.key,
    this.title,
    required this.text,
    this.time,
    this.onTap,
  });

  /// Заголовок. `null` — без него.
  final String? title;
  final String text;

  /// `null` — без времени.
  final String? time;

  /// Нажато облачко; `null` — не нажимается.
  final VoidCallback? onTap;

  static const double _tail = 8;
  static const double _maxWidth = 0.85;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final title = this.title;
    final time = this.time;
    TextStyle style(FontWeight weight, Color color) => TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.05,
      fontWeight: weight,
      fontFamily: theme.fontFamily.familyFor(weight),
      package: theme.fontFamily.package,
      color: color,
    );

    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        widthFactor: constraints.hasBoundedWidth ? null : 1,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: _tail),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth * _maxWidth,
            ),
            child: _tappable(
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.backgroundCard,
                  shape: _BubbleBorder(
                    theme.radius.card,
                    Directionality.of(context),
                  ),
                  shadows: <BoxShadow>[
                    for (final shadow in PersonalizationElevation.e1)
                      shadow.copyWith(color: colors.shadowHeavy),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(PersonalizationSpacing.lg),
                  child: IntrinsicWidth(
                    child: MergeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (title != null)
                            Text(
                              title,
                              style: style(FontWeight.w600, colors.textPrimary),
                            ),
                          Text(
                            text,
                            style: style(FontWeight.w400, colors.textSecondary),
                          ),
                          if (time != null)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Text(
                                time,
                                style: style(FontWeight.w400, colors.textHint),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [bubble] кнопкой, если есть [onTap].
  Widget _tappable(Widget bubble) {
    final onTap = this.onTap;
    if (onTap == null) return bubble;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: bubble,
        ),
      ),
    );
  }
}

/// Форма облачка вместе с хвостом: тень у них общая. Хвост 9x9 выходит за левый край на 8
/// и заходит под облачко на 1.
class _BubbleBorder extends ShapeBorder {
  const _BubbleBorder(this.radius, this.direction);

  final double radius;
  final TextDirection direction;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final corner = Radius.circular(radius);
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: corner,
          topRight: corner,
          bottomRight: corner,
        ),
      );
    final tail = Path()
      ..moveTo(9, 0)
      ..lineTo(9, 9)
      ..lineTo(0, 9)
      ..arcToPoint(
        const Offset(8, 1),
        radius: const Radius.circular(8),
        clockwise: false,
      )
      ..lineTo(8, 0)
      ..close();
    final path = Path.combine(
      PathOperation.union,
      bubble,
      tail.shift(Offset(rect.left - 8, rect.bottom - 9)),
    );
    if (direction == TextDirection.ltr) return path;
    // Зеркально относительно середины облачка.
    return path.transform(
      (Matrix4.translationValues(
        rect.left + rect.right,
        0,
        0,
      )..multiply(Matrix4.diagonal3Values(-1, 1, 1))).storage,
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => _BubbleBorder(radius * t, direction);

  @override
  bool operator ==(Object other) =>
      other is _BubbleBorder &&
      other.radius == radius &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(radius, direction);
}
