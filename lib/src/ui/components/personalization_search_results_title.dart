import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import '../personalization_icons.dart';
import 'personalization_button.dart';
import 'personalization_button_group.dart';
import 'personalization_icon_button.dart';
import 'personalization_tag.dart';
import 'personalization_title.dart';

/// Применённый фильтр: подпись и снятие по крестику.
class PersonalizationSearchFilter {
  const PersonalizationSearchFilter({
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onRemove;
}

/// Строка «найдено N товаров». Слова — параметры, локализация за интегратором; пустой
/// [prefix] не рисуется. [count] `null` — число ещё неизвестно (выдача грузится): кнопки
/// на месте, а «Найдено 0» не рисуется.
class PersonalizationSearchResults {
  const PersonalizationSearchResults({
    required this.prefix,
    required this.count,
    required this.suffix,
  });

  final String prefix;
  final int? count;
  final String suffix;
}

/// Заголовок выдачи поиска и экрана категории.
///
/// Источник: Figma Mobile SDK UI Kit, символы Title/Page/Search results (167:3807) и
/// Title/Page/Category (733:20353).
/// Три ряда через 4: заголовок 20/32 с ghost-кнопкой «назад» `angle-large-left`; ряд
/// выдачи 40 — ghost-кнопки фильтров и сортировки через 4, через 12 число найденного
/// 14/20 Text/Secondary и в конце переключатель вида (плитка / список); ряд применённых
/// фильтров-тегов через 4, крестик Text/Hint. Ряд без содержимого не рисуется; ряд
/// выдачи остаётся ради переключателя, даже когда числа и кнопок нет.
/// Поля по краям (16 по бокам) даёт контейнер: экраны кита кладут заголовок в поля ленты.
///
/// С [onSubcategories] справа от заголовка — стрелка вниз Text/Hint: подкатегории на
/// экране категории.
///
/// Собран из готовых компонентов: [PersonalizationTitle], [PersonalizationButton],
/// [PersonalizationButtonGroup], [PersonalizationTag].
class PersonalizationSearchResultsTitle extends StatelessWidget {
  const PersonalizationSearchResultsTitle({
    super.key,
    required this.title,
    this.selectedViewIndex = 0,
    this.onBack,
    this.onViewChanged,
    this.onFilters,
    this.onSort,
    this.showFiltersButton = true,
    this.showSortButton = true,
    this.results,
    this.filters = const <PersonalizationSearchFilter>[],
    this.iconBuilder,
    this.onSubcategories,
    this.subcategoriesLabel = 'Subcategories',
    this.backLabel = 'Back',
  });

  final String title;

  /// Индекс выбранного вида выдачи: 0 — плитка, 1 — список.
  final int selectedViewIndex;
  final VoidCallback? onBack;
  final ValueChanged<int>? onViewChanged;
  final VoidCallback? onFilters;
  final VoidCallback? onSort;

  /// Кнопки фильтров и сортировки; в макете они есть всегда, но виджет может их убрать.
  final bool showFiltersButton;
  final bool showSortButton;
  final PersonalizationSearchResults? results;
  final List<PersonalizationSearchFilter> filters;

  /// Нажата стрелка справа от заголовка. `null` — без стрелки.
  final VoidCallback? onSubcategories;

  /// Подпись стрелки для скринридера.
  final String subcategoriesLabel;

  /// Подпись кнопки «назад» для скринридера.
  final String backLabel;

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
    final TextStyle regular = TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.05,
      fontWeight: FontWeight.w400,
      fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
      package: theme.fontFamily.package,
      color: colors.textSecondary,
    );
    final TextStyle strong = regular.copyWith(
      fontWeight: FontWeight.w600,
      fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
    );
    final results = this.results;
    final count = results?.count;
    final bool filtersButton = results != null && showFiltersButton;
    final bool sortButton = results != null && showSortButton;

    Widget ghost(String icon, VoidCallback? onPressed) => PersonalizationButton(
      size: PersonalizationButtonSize.md,
      view: PersonalizationButtonView.ghost,
      iconStart: icon,
      iconBuilder: iconBuilder,
      onPressed: onPressed,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: <Widget>[
        PersonalizationTitle(
          title: title,
          leading: PersonalizationIconButton(
            icon: PersonalizationIcons.angleLargeLeft,
            label: backLabel,
            onPressed: onBack,
            iconBuilder: iconBuilder,
          ),
          onSubcategories: onSubcategories,
          subcategoriesLabel: subcategoriesLabel,
          iconBuilder: iconBuilder,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: <Widget>[
              if (filtersButton || sortButton) ...<Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: <Widget>[
                    if (filtersButton)
                      ghost(
                        PersonalizationIcons.equalizerHorizontal,
                        onFilters,
                      ),
                    if (sortButton)
                      ghost(PersonalizationIcons.arrowsUpDown, onSort),
                  ],
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: count == null
                    ? const SizedBox.shrink()
                    // Без префикса — просто «N товаров», как в заголовке категории.
                    : Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (results!.prefix.isNotEmpty)
                            Text(results.prefix, style: regular),
                          Text('$count', style: strong),
                          Text(results.suffix, style: strong),
                        ],
                      ),
              ),
              const SizedBox(width: 12),
              PersonalizationButtonGroup(
                items: const <PersonalizationButtonGroupItem>[
                  PersonalizationButtonGroupItem(
                    icon: PersonalizationIcons.grid2x2,
                    activeIcon: PersonalizationIcons.grid2x2Fill,
                  ),
                  PersonalizationButtonGroupItem(
                    icon: PersonalizationIcons.list,
                    activeIcon: PersonalizationIcons.listFill,
                  ),
                ],
                selectedIndex: selectedViewIndex,
                onSelected: onViewChanged,
                iconBuilder: iconBuilder,
              ),
            ],
          ),
        ),
        if (filters.isNotEmpty)
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: <Widget>[
              for (final PersonalizationSearchFilter filter in filters)
                PersonalizationTag(
                  label: filter.label,
                  view: PersonalizationTagView.secondary,
                  onRemove: filter.onRemove,
                  removeIconBuilder: iconBuilder == null
                      ? null
                      : (BuildContext context, String asset) =>
                            iconBuilder!(context, asset, 16, colors.textHint),
                ),
            ],
          ),
      ],
    );
  }
}
