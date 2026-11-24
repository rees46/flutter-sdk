import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_radio.dart';
import 'personalization_touch_target.dart';

/// Размер радиокнопки с подписью. Сама кнопка одна, 20x20; меняется подпись: 16/20 у md,
/// 14/20 у sm.
enum PersonalizationRadioWithLabelSize { md, sm }

/// Радиокнопка с подписью: нажимается вся строка.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Radio with Label (816:14513).
/// Зазор 8, подпись обычного начертания Text/Primary; в disabled — Text/Hint.
///
/// Какая из группы выбрана, держит хост — как у [PersonalizationRadio].
class PersonalizationRadioWithLabel extends StatelessWidget {
  const PersonalizationRadioWithLabel({
    super.key,
    required this.label,
    this.checked = false,
    this.disabled = false,
    this.onSelected,
    this.size = PersonalizationRadioWithLabelSize.md,
  });

  final String label;
  final bool checked;
  final bool disabled;
  final VoidCallback? onSelected;
  final PersonalizationRadioWithLabelSize size;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final (double fontSize, double? letterSpacing) = switch (size) {
      PersonalizationRadioWithLabelSize.md => (16, null),
      PersonalizationRadioWithLabelSize.sm => (14, 0.05),
    };
    final enabled = !disabled && onSelected != null;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        // Роль и состояние — у строки: сама кнопка для скринридера не второй контрол.
        ExcludeSemantics(
          child: PersonalizationRadio(checked: checked, disabled: disabled),
        ),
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
    );

    return PersonalizationTouchTarget(
      enabled: enabled,
      child: Semantics(
        checked: checked,
        inMutuallyExclusiveGroup: true,
        enabled: enabled,
        child: enabled
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelected,
                child: row,
              )
            : row,
      ),
    );
  }
}
