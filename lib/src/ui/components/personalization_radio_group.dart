import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import 'personalization_radio_with_label.dart';

/// Вариант группы радиокнопок.
class PersonalizationRadioGroupItem {
  const PersonalizationRadioGroupItem({
    required this.id,
    required this.title,
    this.disabled = false,
  });

  /// Идентификатор варианта, один на группу.
  final String id;
  final String title;

  /// `true` — вариант виден, но не выбирается.
  final bool disabled;
}

/// Группа радиокнопок: один выбранный вариант из списка.
///
/// В макете группы нет: это столбец [PersonalizationRadioWithLabel] с шагом 12, как у
/// чекбоксов в фильтрах. Выбор держит хост: группа зовёт [onChanged], а рисует [value].
class PersonalizationRadioGroup extends StatelessWidget {
  const PersonalizationRadioGroup({
    super.key,
    required this.items,
    this.value,
    this.onChanged,
    this.size = PersonalizationRadioWithLabelSize.md,
    this.semanticLabel,
  });

  final List<PersonalizationRadioGroupItem> items;

  /// Идентификатор выбранного варианта. `null` — не выбран ни один.
  final String? value;

  /// Выбран другой вариант. Нажатие на уже выбранный сюда не приходит. `null` — группа
  /// только показывается.
  final ValueChanged<String>? onChanged;
  final PersonalizationRadioWithLabelSize size;

  /// Подпись группы для скринридера: что выбирают.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: semanticLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PersonalizationSpacing.lg,
        children: <Widget>[
          for (final item in items)
            PersonalizationRadioWithLabel(
              key: ValueKey<String>(item.id),
              label: item.title,
              size: size,
              checked: item.id == value,
              disabled: item.disabled,
              onSelected: onChanged == null
                  ? null
                  : () {
                      if (item.id != value) onChanged(item.id);
                    },
            ),
        ],
      ),
    );
  }
}
