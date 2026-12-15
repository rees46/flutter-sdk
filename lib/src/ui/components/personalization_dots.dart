import 'package:flutter/widgets.dart';

import '../personalization_radius.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Вид точек: полоски 24x4 через 4 (как в макете) или круги 16 через 12 (прежний вид).
enum PersonalizationDotsView { round, bar }

/// Точки-индикатор карусели.
///
/// Источник: Figma Mobile SDK UI Kit, секция Navigation (90:660),
/// символы Dots (90:669) и Dot (90:685).
/// В макете нарисовано пять точек, число вынесено в API. В макете точки только полоски:
/// это вид по умолчанию, круги — прежний вид на выбор. Поля сверху и снизу 8, так что
/// ряд полосок высотой 20. Неактивные: полоски — Neutral Subtle, круги — Line/Generic.
class PersonalizationDots extends StatelessWidget {
  const PersonalizationDots({
    super.key,
    required this.count,
    this.selectedIndex = 0,
    this.onDark = false,
    this.view = PersonalizationDotsView.bar,
  });

  final int count;
  final int selectedIndex;

  /// Точки стоят поверх тёмного (просмотр фото): неактивные — Text/Light Hint.
  final bool onDark;
  final PersonalizationDotsView view;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final bar = view == PersonalizationDotsView.bar;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int index = 0; index < count; index++) ...<Widget>[
            if (index > 0)
              SizedBox(width: bar ? PersonalizationSpacing.sm : 12),
            Container(
              width: bar ? 24 : 16,
              height: bar ? 4 : 16,
              decoration: BoxDecoration(
                borderRadius: bar
                    ? const BorderRadius.all(
                        Radius.circular(PersonalizationRadius.rounded),
                      )
                    : null,
                shape: bar ? BoxShape.rectangle : BoxShape.circle,
                color: index == selectedIndex
                    ? colors.brandPrimary
                    : onDark
                    ? colors.textLightHint
                    : bar
                    ? colors.neutralSubtle
                    : colors.lineGeneric,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
