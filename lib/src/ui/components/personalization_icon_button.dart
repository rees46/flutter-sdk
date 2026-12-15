import 'package:flutter/widgets.dart';

import 'personalization_button.dart';
import 'personalization_touch_target.dart';

/// Как нарисовать иконку заданного размера и цвета из ассета.
typedef PersonalizationIconBuilder =
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    );

/// Кнопка-иконка шапок, заголовков и карточек: призрачная кнопка, по умолчанию MD 40x40, с
/// подписью для скринридера и зоной касания 44. Без [onPressed] — недоступна.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationIconButton extends StatelessWidget {
  const PersonalizationIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.toggled,
    this.color,
    this.buttonSize = PersonalizationButtonSize.md,
    this.view = PersonalizationButtonView.ghost,
    this.onDark = false,
    required this.onPressed,
    required this.iconBuilder,
  });

  final String icon;
  final String label;

  /// Значение для скринридера: число товаров у корзины.
  final String? value;

  /// Состояние кнопки-переключателя: сердце. `null` — обычная кнопка.
  final bool? toggled;

  /// Цвет иконки. `null` — как у кнопки этого вида.
  final Color? color;
  final PersonalizationButtonSize buttonSize;
  final PersonalizationButtonView view;
  final bool onDark;
  final VoidCallback? onPressed;
  final PersonalizationIconBuilder? iconBuilder;

  /// Сторона кнопки MD.
  static const double size = 40;

  PersonalizationIconBuilder? get _iconBuilder {
    final builder = iconBuilder;
    final color = this.color;
    if (builder == null || color == null) return builder;
    return (context, asset, size, _) => builder(context, asset, size, color);
  }

  @override
  Widget build(BuildContext context) => PersonalizationTouchTarget(
    enabled: onPressed != null,
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      value: value,
      toggled: toggled,
      child: PersonalizationButton(
        size: buttonSize,
        view: view,
        onDark: onDark,
        iconStart: icon,
        iconBuilder: _iconBuilder,
        onPressed: onPressed,
      ),
    ),
  );
}

/// Иконка, которая сама кнопка, без подложки: крестик и «назад» меню, крестик
/// предупреждения. Зона касания — 44.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationIconTap extends StatelessWidget {
  const PersonalizationIconTap({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
    required this.label,
    required this.onTap,
    required this.iconBuilder,
  });

  final String icon;
  final double size;
  final Color color;
  final String label;
  final VoidCallback? onTap;
  final PersonalizationIconBuilder? iconBuilder;

  @override
  Widget build(BuildContext context) => PersonalizationTouchTarget(
    enabled: onTap != null,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: iconBuilder?.call(context, icon, size, color),
        ),
      ),
    ),
  );
}
