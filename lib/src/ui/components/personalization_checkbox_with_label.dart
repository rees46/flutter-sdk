import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_checkbox.dart';
import 'personalization_touch_target.dart';

/// Размер чекбокса с подписью. Сам чекбокс один, 20x20; меняется подпись: 16/20 у md,
/// 14/20 у sm.
enum PersonalizationCheckboxWithLabelSize { md, sm }

/// Чекбокс с подписью.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Checkbox with Label (205:10151).
/// Зазор 8, подпись обычного начертания; в disabled подпись уходит в Text/Hint.
///
/// Длинная подпись переносится по ширине места (согласие на обработку данных в форме
/// регистрации, Figma PersonalAccount 651:8252); чекбокс стоит у её первой строки.
class PersonalizationCheckboxWithLabel extends StatelessWidget {
  const PersonalizationCheckboxWithLabel({
    super.key,
    required this.label,
    this.state = PersonalizationCheckboxState.unchecked,
    this.disabled = false,
    this.onChanged,
    this.size = PersonalizationCheckboxWithLabelSize.md,
  });

  final String label;
  final PersonalizationCheckboxState state;
  final bool disabled;
  final ValueChanged<PersonalizationCheckboxState>? onChanged;
  final PersonalizationCheckboxWithLabelSize size;

  /// Ширина ряда, когда её не ограничили: заведомо больше любой подписи в строку.
  static const double _unboundedRow = 100000;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final (double fontSize, double? letterSpacing) = switch (size) {
      PersonalizationCheckboxWithLabelSize.md => (16, null),
      PersonalizationCheckboxWithLabelSize.sm => (14, 0.05),
    };
    final enabled = !disabled && onChanged != null;

    // Строка подписи — 20, как сам чекбокс: у первой строки они на одной высоте. Без
    // ограничения ширины (горизонтальный скролл, Row без Expanded) подпись не
    // переносится: LimitedBox даёт ряду конечную ширину только тогда.
    final row = LimitedBox(
      maxWidth: _unboundedRow,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PersonalizationCheckbox(state: state, disabled: disabled),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                height: 20 / fontSize,
                letterSpacing: letterSpacing,
                fontWeight: FontWeight.w400,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                package: theme.fontFamily.package,
                color: disabled ? colors.textHint : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );

    return PersonalizationTouchTarget(
      enabled: enabled,
      child: Semantics(
        checked: state == PersonalizationCheckboxState.checked,
        mixed: state == PersonalizationCheckboxState.indeterminate,
        enabled: enabled,
        child: enabled
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged!(
                  state == PersonalizationCheckboxState.checked
                      ? PersonalizationCheckboxState.unchecked
                      : PersonalizationCheckboxState.checked,
                ),
                child: row,
              )
            : row,
      ),
    );
  }
}
