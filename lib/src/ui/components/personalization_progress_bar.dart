import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';

/// Полоса прогресса.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Progress/Bar (700:15455).
/// Высота 8, скругление 8, дорожка Line/Generic Subtle, заливка Semantic/Info. В макете
/// полоса из десяти отрезков, здесь [value] непрерывный.
class PersonalizationProgressBar extends StatelessWidget {
  const PersonalizationProgressBar({
    super.key,
    required this.value,
    this.semanticLabel,
  });

  /// Сколько пройдено, 0…1.
  final double value;

  /// Подпись для скринридера: чего это прогресс.
  final String? semanticLabel;

  static const double height = 8;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final progress = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: semanticLabel,
      value: '${(progress * 100).round()}%',
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            theme.radius.resolve(PersonalizationRadiusToken.buttonSm),
          ),
          child: ColoredBox(
            color: colors.lineGenericSubtle,
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: progress,
              heightFactor: 1,
              child: ColoredBox(color: colors.semanticInfo),
            ),
          ),
        ),
      ),
    );
  }
}
