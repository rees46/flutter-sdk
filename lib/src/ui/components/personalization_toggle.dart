import 'package:flutter/widgets.dart';

import '../personalization_opacity.dart';
import '../personalization_theme.dart';
import 'personalization_touch_target.dart';

/// Размер переключателя: 56x32 с кругом 24 и 42x24 с кругом 16.
enum PersonalizationToggleSize { md, sm }

/// Переключатель дизайн-системы.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Toggle (730:12974).
/// Включён — дорожка Brand/Primary и круг Text/Light Primary, выключен — Neutral Subtle
/// и Text/Hint. Недоступный гаснет целиком до [PersonalizationOpacity.disabled].
///
/// Состояние держит хост: переключатель зовёт [onChanged], а рисует [checked].
class PersonalizationToggle extends StatelessWidget {
  const PersonalizationToggle({
    super.key,
    required this.checked,
    this.onChanged,
    this.size = PersonalizationToggleSize.md,
    this.disabled = false,
    this.semanticLabel,
  });

  final bool checked;

  /// Зовётся с состоянием, в которое переключатель переходит по нажатию.
  final ValueChanged<bool>? onChanged;
  final PersonalizationToggleSize size;
  final bool disabled;

  /// Подпись для скринридера: что включается.
  final String? semanticLabel;

  /// Круг переезжает, дорожка и круг меняют цвет.
  static const Duration duration = Duration(milliseconds: 150);

  static const double _padding = 4;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final (track, knob) = switch (size) {
      PersonalizationToggleSize.md => (const Size(56, 32), 24.0),
      PersonalizationToggleSize.sm => (const Size(42, 24), 16.0),
    };
    final enabled = !disabled && onChanged != null;

    Widget toggle = AnimatedContainer(
      duration: duration,
      curve: Curves.easeInOut,
      width: track.width,
      height: track.height,
      padding: const EdgeInsets.all(_padding),
      alignment: checked
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: checked ? colors.brandPrimary : colors.neutralSubtle,
        borderRadius: BorderRadius.circular(
          theme.radius.resolve(PersonalizationRadiusToken.rounded),
        ),
      ),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeInOut,
        width: knob,
        height: knob,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: checked ? colors.textLightPrimary : colors.textHint,
        ),
      ),
    );
    if (disabled) {
      toggle = Opacity(opacity: PersonalizationOpacity.disabled, child: toggle);
    }

    return PersonalizationTouchTarget(
      enabled: enabled,
      child: Semantics(
        toggled: checked,
        enabled: enabled,
        label: semanticLabel,
        child: enabled
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged!(!checked),
                child: toggle,
              )
            : toggle,
      ),
    );
  }
}
