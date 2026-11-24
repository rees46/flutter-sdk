import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_touch_target.dart';

/// Радиокнопка дизайн-системы, 20x20.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Radio (816:14165).
/// Пустая — Background/Input с рамкой 1 Line/Input, выбранная — Button/Primary с точкой 8
/// Text/Light Primary; у недоступной — Background/Input Disabled, Button/Primary Disabled
/// и точка Text/Light Hint.
///
/// Какая из группы выбрана, держит хост: нажатие зовёт [onSelected], рисуется [checked].
class PersonalizationRadio extends StatelessWidget {
  const PersonalizationRadio({
    super.key,
    this.checked = false,
    this.disabled = false,
    this.onSelected,
    this.semanticLabel,
  });

  final bool checked;
  final bool disabled;

  /// Нажатие. Выбранная радиокнопка нажатием не снимается.
  final VoidCallback? onSelected;

  /// Подпись для скринридера. У [PersonalizationRadioWithLabel] читается его подпись.
  final String? semanticLabel;

  static const double size = 20;
  static const double _dot = 8;

  @override
  Widget build(BuildContext context) {
    final colors = PersonalizationTheme.of(context).colors;
    final enabled = !disabled && onSelected != null;

    final circle = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked
            ? (disabled ? colors.buttonPrimaryDisabled : colors.buttonPrimary)
            : (disabled
                  ? colors.backgroundInputDisabled
                  : colors.backgroundInput),
        border: checked ? null : Border.all(color: colors.lineInput),
      ),
      child: checked
          ? Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: disabled
                    ? colors.textLightHint
                    : colors.textLightPrimary,
              ),
            )
          : null,
    );

    return PersonalizationTouchTarget(
      enabled: enabled,
      child: Semantics(
        checked: checked,
        inMutuallyExclusiveGroup: true,
        enabled: enabled,
        label: semanticLabel,
        child: enabled
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelected,
                child: circle,
              )
            : circle,
      ),
    );
  }
}
