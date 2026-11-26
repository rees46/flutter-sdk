import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_theme.dart';
import 'personalization_icon_button.dart';

/// Заголовок блока.
///
/// Источник: Figma Mobile SDK UI Kit, секция Title (167:3802).
/// Все четыре заголовка на странице — один и тот же ряд «слева иконка, заголовок,
/// справа управление», отличается только содержимое по краям:
/// Recommender block (157:5176) — кнопка «Show all», Category (167:3812) — группа кнопок,
/// Filters (204:8340) — кнопка-крестик, Search results (167:3807) — кнопка «назад» и группа.
/// Поэтому края здесь — произвольные виджеты, а не фиксированные варианты.
/// Заголовок у всех 20/32 semibold Text/Primary и занимает остаток ряда.
///
/// С [onSubcategories] между заголовком и правым краем — стрелка вниз Text/Hint:
/// подкатегории на экране категории (Title/Page/Category, 733:20353).
class PersonalizationTitle extends StatelessWidget {
  const PersonalizationTitle({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.onSubcategories,
    this.subcategoriesLabel = 'Subcategories',
    this.iconBuilder,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  /// Нажата стрелка справа от заголовка. `null` — без стрелки.
  final VoidCallback? onSubcategories;

  /// Подпись стрелки для скринридера.
  final String subcategoriesLabel;

  /// Как нарисовать стрелку. Края хост рисует сам.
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
    final colors = theme.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (leading != null) ...<Widget>[leading!, const SizedBox(width: 4)],
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              height: 32 / 20,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
              fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
              package: theme.fontFamily.package,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (onSubcategories != null) ...<Widget>[
          const SizedBox(width: 4),
          PersonalizationIconButton(
            icon: PersonalizationIcons.angleLargeDown,
            label: subcategoriesLabel,
            color: colors.textHint,
            onPressed: onSubcategories,
            iconBuilder: iconBuilder,
          ),
        ],
        if (trailing != null) ...<Widget>[const SizedBox(width: 4), trailing!],
      ],
    );
  }
}
