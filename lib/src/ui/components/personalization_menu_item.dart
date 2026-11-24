import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_badge.dart';
import 'personalization_touch_target.dart';

/// Строка меню: иконка, подпись, бейдж и уголок.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Navigation/Menuitem (679:23922).
/// Высота 32, зазоры 16, подпись 18/28, иконки 32 цвета Text/Hint.
class PersonalizationMenuItem extends StatelessWidget {
  const PersonalizationMenuItem({
    super.key,
    required this.label,
    this.icon,
    this.badge,
    this.showChevron = true,
    this.onPressed,
    this.iconBuilder,
  });

  final String label;

  /// Ассет иконки перед подписью. `null` — без неё.
  final String? icon;

  /// Подпись бейджа, обычно число. `null` — без бейджа.
  final String? badge;

  /// Уголок в конце строки.
  final bool showChevron;
  final VoidCallback? onPressed;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final icon = this.icon;
    final badge = this.badge;
    Widget drawn(String asset) => SizedBox.square(
      dimension: height,
      child: iconBuilder?.call(context, asset, height, colors.textHint),
    );

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Row(
        spacing: PersonalizationSpacing.paddingX,
        children: <Widget>[
          if (icon != null) drawn(icon),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                height: 28 / 18,
                letterSpacing: 0,
                fontWeight: FontWeight.w400,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                package: theme.fontFamily.package,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (badge != null)
            PersonalizationBadge(
              label: badge,
              size: PersonalizationBadgeSize.md,
              view: PersonalizationBadgeView.primary,
            ),
          if (showChevron) drawn(PersonalizationIcons.angleRight),
        ],
      ),
    );

    return PersonalizationTouchTarget(
      enabled: onPressed != null,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: onPressed == null
            ? row
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onPressed,
                child: row,
              ),
      ),
    );
  }
}
