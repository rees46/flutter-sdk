import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_touch_target.dart';

/// Размер звёзд отзыва: 32, 24 и 20.
enum PersonalizationReviewStarsSize { lg, md, sm }

/// Оценка отзыва пятью звёздами.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Rating/Review (708:10763).
/// Зазор 2, залитые — Semantic/Warning Subtle, пустые — Neutral Subtle. Половинок в макете
/// нет: [value] округляется до целого.
///
/// С [onChanged] оценка ставится нажатием и ведением пальца по звёздам; что рисовать,
/// решает хост.
class PersonalizationReviewStars extends StatelessWidget {
  const PersonalizationReviewStars({
    super.key,
    required this.value,
    this.size = PersonalizationReviewStarsSize.md,
    this.onChanged,
    this.semanticLabel,
    this.iconBuilder,
  });

  /// Оценка 0…5.
  final double value;
  final PersonalizationReviewStarsSize size;

  /// Выбрана звезда, 1…5. `null` — оценка только показывается.
  final ValueChanged<int>? onChanged;

  /// Подпись для скринридера; сама оценка читается следом.
  final String? semanticLabel;

  /// Как нарисовать иконку заданного размера и цвета из ассета. Не задан —
  /// место под иконку остаётся пустым, но отступы сохраняются.
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const int count = 5;
  static const double _gap = PersonalizationSpacing.xs;

  /// Сколько звёзд залито.
  int get _filled => value.isNaN ? 0 : value.clamp(0, count).round();

  @override
  Widget build(BuildContext context) {
    final colors = PersonalizationTheme.of(context).colors;
    final double side = switch (size) {
      PersonalizationReviewStarsSize.lg => 32,
      PersonalizationReviewStarsSize.md => 24,
      PersonalizationReviewStarsSize.sm => 20,
    };
    final filled = _filled;

    final stars = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _gap,
      children: <Widget>[
        for (int star = 1; star <= count; star++)
          SizedBox.square(
            dimension: side,
            child: iconBuilder?.call(
              context,
              PersonalizationIcons.starFill,
              side,
              star <= filled
                  ? colors.semanticWarningSubtle
                  : colors.neutralSubtle,
            ),
          ),
      ],
    );

    final onChanged = this.onChanged;
    if (onChanged == null) {
      return Semantics(
        container: true,
        label: semanticLabel,
        value: _spoken(filled),
        child: ExcludeSemantics(child: stars),
      );
    }

    void select(int star) {
      if (star != filled) onChanged(star);
    }

    void point(Offset position) {
      final pitch = side + _gap;
      final width = pitch * count - _gap;
      final x = Directionality.of(context) == TextDirection.rtl
          ? width - position.dx
          : position.dx;
      select(((x + _gap / 2) / pitch).floor().clamp(0, count - 1) + 1);
    }

    return PersonalizationTouchTarget(
      child: Semantics(
        slider: true,
        label: semanticLabel,
        value: _spoken(filled),
        increasedValue: filled < count ? _spoken(filled + 1) : null,
        decreasedValue: filled > 1 ? _spoken(filled - 1) : null,
        onIncrease: filled < count ? () => select(filled + 1) : null,
        onDecrease: filled > 1 ? () => select(filled - 1) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Скринридеру — шаги выше: у нажатия с его стороны места нет.
          excludeFromSemantics: true,
          onTapUp: (details) => point(details.localPosition),
          onHorizontalDragStart: (details) => point(details.localPosition),
          onHorizontalDragUpdate: (details) => point(details.localPosition),
          child: ExcludeSemantics(child: stars),
        ),
      ),
    );
  }

  static String _spoken(int stars) => '$stars / $count';
}
