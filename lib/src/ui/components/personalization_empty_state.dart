import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';

/// Пустое состояние дизайн-системы.
///
/// Источник: Figma Mobile SDK UI Kit, секция Empty State (319:7736).
/// Горизонтальные отступы 16, вертикальные 92, текст по центру ступенью
/// LG/Default (18/28) цветом Text/Secondary.
///
/// Текст не зашит: в макете стоит «No results for your request.», но строку
/// подставляет потребитель — локализация остаётся на его стороне.
class PersonalizationEmptyState extends StatelessWidget {
  const PersonalizationEmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 92),
      child: Center(
        child: Text(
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
      ),
    );
  }
}
