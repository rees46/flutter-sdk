import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_theme.dart';
import 'personalization_fallback_icon.dart';

/// Пустое состояние дизайн-системы.
///
/// Источник: Figma Mobile SDK UI Kit, секция Empty State (319:7736).
/// Горизонтальные отступы 16, вертикальные 92, текст по центру ступенью
/// LG/Default (18/28) цветом Text/Secondary.
///
/// Текст не зашит: в макете стоит «No results for your request.», но строку
/// подставляет потребитель — локализация остаётся на его стороне.
class PersonalizationEmptyState extends StatelessWidget {
  const PersonalizationEmptyState({
    super.key,
    required this.message,
    this.showIcon = false,
    this.iconBuilder,
  });

  final String message;

  /// Лупа 80 Semantic/Neutral Subtle над текстом через 8, как на экранах пустой выдачи
  /// и пустой категории (319:7743, 733:19676).
  final bool showIcon;

  /// Как нарисовать лупу; без него кит рисует её сам.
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 92),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: <Widget>[
            if (showIcon)
              SizedBox.square(
                dimension: 80,
                child:
                    iconBuilder?.call(
                      context,
                      PersonalizationIcons.magnifier,
                      80,
                      colors.neutralSubtle,
                    ) ??
                    PersonalizationFallbackIcon(
                      asset: PersonalizationIcons.magnifier,
                      size: 80,
                      color: colors.neutralSubtle,
                    ),
              ),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                height: 28 / 18,
                fontWeight: FontWeight.w400,
                fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                package: theme.fontFamily.package,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
