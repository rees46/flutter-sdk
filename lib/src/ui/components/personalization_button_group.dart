import 'package:flutter/widgets.dart';

import '../personalization_colors.dart';
import '../personalization_theme.dart';

/// Размер группы кнопок.
enum PersonalizationButtonGroupSize { md, sm }

/// Вид группы: primary — выбранный сегмент залит Brand/Primary, secondary — приглушённой
/// Button/Secondary Focus.
enum PersonalizationButtonGroupView { primary, secondary }

/// Сегмент группы: иконка или текст.
class PersonalizationButtonGroupItem {
  /// Сегмент-иконка.
  const PersonalizationButtonGroupItem({
    required this.icon,
    this.activeIcon,
    this.semanticLabel,
  }) : label = null;

  /// Сегмент с текстом [label].
  const PersonalizationButtonGroupItem.text(String this.label)
    : icon = '',
      activeIcon = null,
      semanticLabel = null;

  /// Ассет иконки сегмента. У сегмента с текстом — пустая строка.
  final String icon;

  /// Ассет иконки выбранного сегмента. В макете Grid оставляет ту же иконку,
  /// а List подменяет её на залитую, поэтому это отдельное поле.
  final String? activeIcon;

  /// Текст сегмента. `null` — сегмент-иконка.
  final String? label;

  /// Подпись иконки для скринридера. У сегмента с текстом читается сам текст.
  final String? semanticLabel;
}

/// Группа кнопок (сегментированный переключатель).
///
/// Источник: Figma Mobile SDK UI Kit, секция Button Group (185:5253):
/// фрейм Base Button (185:5315) — сегмент, фрейм Base (652:11207) — сама группа.
///
/// Сегменты — иконки или текст, число не ограничено. Текстовые сегменты шириной по
/// подписи и не сжимаются: если группа длиннее экрана, её прокручивает хост. С
/// [expanded] группа — на всю ширину, сегменты делят её поровну, подпись — по центру
/// сегмента и с многоточием, если не влезла (вкладки «Current» / «Finished» заказов
/// кабинета, PersonalAccount / Orders 672:20183).
class PersonalizationButtonGroup extends StatelessWidget {
  const PersonalizationButtonGroup({
    super.key,
    required this.items,
    this.selectedIndex = 0,
    this.size = PersonalizationButtonGroupSize.md,
    this.onSelected,
    this.iconBuilder,
    this.view = PersonalizationButtonGroupView.primary,
    this.expanded = false,
  });

  final List<PersonalizationButtonGroupItem> items;
  final int selectedIndex;
  final PersonalizationButtonGroupSize size;
  final ValueChanged<int>? onSelected;
  final PersonalizationButtonGroupView view;

  /// На всю ширину, сегменты поровну; `false` — по содержимому.
  final bool expanded;

  /// Как нарисовать иконку заданного размера и цвета из ассета. Не задан —
  /// место под иконку остаётся пустым, но отступы сохраняются.
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final metrics = _groupMetrics[size]!;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: theme.colors.buttonSecondary,
        borderRadius: BorderRadius.circular(
          theme.radius.resolve(metrics.groupRadius),
        ),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: <Widget>[
          for (int index = 0; index < items.length; index++) ...<Widget>[
            if (index > 0) const SizedBox(width: 2),
            if (expanded)
              Expanded(child: _segment(context, theme, metrics, index))
            else
              _segment(context, theme, metrics, index),
          ],
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    PersonalizationTheme theme,
    _GroupMetrics metrics,
    int index,
  ) {
    final item = items[index];
    final active = index == selectedIndex;
    final (fill, tint) = _colors(theme.colors, active);
    final side = metrics.iconSize + metrics.iconPadding * 2;
    final label = item.label;

    return Semantics(
      container: true,
      button: true,
      selected: active,
      enabled: onSelected != null,
      label: item.semanticLabel,
      child: GestureDetector(
        onTap: onSelected == null ? null : () => onSelected!(index),
        child: Container(
          width: label == null && !expanded ? side : null,
          height: label == null ? side : null,
          alignment: label == null ? Alignment.center : null,
          padding: label == null
              ? null
              : EdgeInsets.symmetric(
                  horizontal: metrics.textPaddingHorizontal,
                  vertical: metrics.textPaddingVertical,
                ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(
              theme.radius.resolve(metrics.radius),
            ),
          ),
          child: label == null
              ? SizedBox(
                  width: metrics.iconSize,
                  height: metrics.iconSize,
                  child: iconBuilder?.call(
                    context,
                    active ? (item.activeIcon ?? item.icon) : item.icon,
                    metrics.iconSize,
                    tint,
                  ),
                )
              : Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: expanded ? TextOverflow.ellipsis : null,
                  textAlign: expanded ? TextAlign.center : null,
                  style: TextStyle(
                    fontSize: metrics.fontSize,
                    height: 24 / metrics.fontSize,
                    letterSpacing: metrics.letterSpacing,
                    fontWeight: FontWeight.w600,
                    fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                    package: theme.fontFamily.package,
                    color: tint,
                  ),
                ),
        ),
      ),
    );
  }

  /// Заливка и цвет содержимого сегмента.
  (Color, Color) _colors(PersonalizationColors colors, bool active) {
    if (!active) return (colors.backgroundTransparent, colors.textHint);
    return switch (view) {
      PersonalizationButtonGroupView.primary => (
        colors.brandPrimary,
        colors.textLightPrimary,
      ),
      PersonalizationButtonGroupView.secondary => (
        colors.buttonSecondaryFocus,
        colors.textPrimary,
      ),
    };
  }
}

class _GroupMetrics {
  const _GroupMetrics({
    required this.groupRadius,
    required this.radius,
    required this.iconPadding,
    required this.iconSize,
    required this.textPaddingHorizontal,
    required this.textPaddingVertical,
    required this.fontSize,
    required this.letterSpacing,
  });

  final PersonalizationRadiusToken groupRadius;
  final PersonalizationRadiusToken radius;

  /// Отступ сегмента-иконки: 6 в MD и 2 в SM, обоих значений нет в шкале спейсингов.
  final double iconPadding;
  final double iconSize;

  /// Отступы текстового сегмента: высота 36 в MD и 28 в SM при строке 24.
  final double textPaddingHorizontal;
  final double textPaddingVertical;
  final double fontSize;
  final double letterSpacing;
}

const Map<PersonalizationButtonGroupSize, _GroupMetrics> _groupMetrics =
    <PersonalizationButtonGroupSize, _GroupMetrics>{
      PersonalizationButtonGroupSize.md: _GroupMetrics(
        groupRadius: PersonalizationRadiusToken.buttonMd,
        radius: PersonalizationRadiusToken.segmentedMd,
        iconPadding: 6,
        iconSize: 24,
        textPaddingHorizontal: 16,
        textPaddingVertical: 6,
        fontSize: 16,
        letterSpacing: 0,
      ),
      PersonalizationButtonGroupSize.sm: _GroupMetrics(
        groupRadius: PersonalizationRadiusToken.buttonSm,
        radius: PersonalizationRadiusToken.segmentedSm,
        iconPadding: 2,
        iconSize: 20,
        textPaddingHorizontal: 12,
        textPaddingVertical: 2,
        fontSize: 14,
        letterSpacing: 0.05,
      ),
    };
