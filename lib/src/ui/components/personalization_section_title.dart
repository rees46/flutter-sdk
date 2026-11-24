import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_button.dart';

/// Заголовок блока внутри экрана с кнопкой «показать все».
///
/// Источник: Figma Mobile SDK UI Kit, фрейм _Title/Section (679:21932).
/// Название 20/32, кнопка — призрачная SM с уголком, зазор 4, высота 32. Заголовок блока
/// товаров крупнее, 24/36, — он у `PersonalizationProductsBlock` свой.
class PersonalizationSectionTitle extends StatelessWidget {
  const PersonalizationSectionTitle({
    super.key,
    required this.title,
    this.showAllText,
    this.onShowAll,
    this.iconBuilder,
  });

  final String title;

  /// Подпись кнопки «показать все». `null` или пустая строка — без кнопки.
  final String? showAllText;
  final VoidCallback? onShowAll;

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
    final showAllText = this.showAllText ?? '';
    return Row(
      spacing: PersonalizationSpacing.sm,
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 20,
                height: 32 / 20,
                letterSpacing: 0,
                fontWeight: FontWeight.w600,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                package: theme.fontFamily.package,
                color: theme.colors.textPrimary,
              ),
            ),
          ),
        ),
        if (showAllText.isNotEmpty)
          Semantics(
            container: true,
            button: true,
            enabled: onShowAll != null,
            child: PersonalizationButton(
              label: showAllText,
              size: PersonalizationButtonSize.sm,
              view: PersonalizationButtonView.ghost,
              iconEnd: PersonalizationIcons.angleLargeRight,
              iconBuilder: iconBuilder,
              onPressed: onShowAll,
            ),
          ),
      ],
    );
  }
}
