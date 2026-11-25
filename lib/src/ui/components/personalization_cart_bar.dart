import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_button.dart';
import 'personalization_modal_bar.dart';
import 'personalization_wrap_row.dart';

/// Итог корзины у нижнего края экрана: подпись, сумма со старой суммой и кнопка.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Modal/Template/Shopping cart (665:13604).
/// Подложка — [PersonalizationModalBar], тёмная в обеих темах; сумма 20/32 и через 8 старая
/// 16/24 на одной базовой линии, не зачёркнута. Кнопка справа через 20; не помещается рядом
/// — переносится под текст, к началу строки.
class PersonalizationCartBar extends StatelessWidget {
  const PersonalizationCartBar({
    super.key,
    required this.caption,
    required this.total,
    this.oldTotal,
    this.actionText,
    this.actionEnabled = true,
    this.onAction,
  });

  final String caption;
  final String total;

  /// Старая сумма. `null` — без неё.
  final String? oldTotal;

  /// Подпись кнопки. `null` — без кнопки; без [onAction] кнопка недоступна.
  final String? actionText;

  /// Кнопка доступна. `false` — нарисована недоступной, но не скрыта.
  final bool actionEnabled;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) =>
      PersonalizationModalBarSurface(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final oldTotal = this.oldTotal;
    final actionText = this.actionText;
    final onAction = actionEnabled ? this.onAction : null;
    final direction = Directionality.of(context);
    Widget text(
      String text,
      double fontSize,
      double lineHeight,
      FontWeight weight,
      Color color,
    ) => Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        height: lineHeight / fontSize,
        letterSpacing: 0,
        fontWeight: weight,
        fontFamily: theme.fontFamily.familyFor(weight),
        package: theme.fontFamily.package,
        color: color,
      ),
    );

    return PersonalizationWrapRow(
      horizontalGap: PersonalizationSpacing.gapModal,
      verticalGap: PersonalizationSpacing.lg,
      pinEnd: true,
      wrapToStart: true,
      textDirection: direction,
      children: <Widget>[
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            text(caption, 16, 24, FontWeight.w400, colors.textSecondary),
            PersonalizationWrapRow(
              horizontalGap: PersonalizationSpacing.md,
              verticalGap: 0,
              alignBaseline: true,
              textDirection: direction,
              children: <Widget>[
                text(total, 20, 32, FontWeight.w600, colors.textPrimary),
                if (oldTotal != null)
                  text(oldTotal, 16, 24, FontWeight.w600, colors.textHint),
              ],
            ),
          ],
        ),
        if (actionText != null)
          Semantics(
            container: true,
            button: true,
            enabled: onAction != null,
            child: PersonalizationButton(
              label: actionText,
              size: PersonalizationButtonSize.md,
              onPressed: onAction,
            ),
          ),
      ],
    );
  }
}
