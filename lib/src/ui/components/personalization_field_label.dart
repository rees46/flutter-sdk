import 'package:flutter/widgets.dart';

import '../personalization_colors.dart';
import '../personalization_theme.dart';
import 'personalization_input_field.dart';

/// Состояние подписи и сообщения поля ввода.
enum PersonalizationFieldState { normal, danger, disabled }

/// Подпись над полем ввода.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Label (665:14922).
/// Начертание Medium, 18/24 · 16/20 · 14/16 по размеру поля, снизу 8 до поля.
/// Цвет Text/Secondary, при ошибке Semantic/Danger, у недоступного поля Text/Hint.
class PersonalizationFieldLabel extends StatelessWidget {
  const PersonalizationFieldLabel({
    super.key,
    required this.text,
    this.size = PersonalizationInputFieldSize.lg,
    this.state = PersonalizationFieldState.normal,
  });

  final String text;
  final PersonalizationInputFieldSize size;
  final PersonalizationFieldState state;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: personalizationFieldTextStyle(
          theme,
          size,
          state,
          FontWeight.w500,
        ),
      ),
    );
  }
}

/// Текст подписи и сообщения поля: они различаются только начертанием. Внутреннее, из
/// пакета не экспортируется.
TextStyle personalizationFieldTextStyle(
  PersonalizationTheme theme,
  PersonalizationInputFieldSize size,
  PersonalizationFieldState state,
  FontWeight weight,
) {
  final PersonalizationColors colors = theme.colors;
  final (
    double fontSize,
    double lineHeight,
    double letterSpacing,
  ) = switch (size) {
    PersonalizationInputFieldSize.lg => (18, 24, 0),
    PersonalizationInputFieldSize.md => (16, 20, 0),
    PersonalizationInputFieldSize.sm => (14, 16, 0.05),
  };
  return TextStyle(
    fontSize: fontSize,
    height: lineHeight / fontSize,
    letterSpacing: letterSpacing,
    fontWeight: weight,
    fontFamily: theme.fontFamily.familyFor(weight),
    package: theme.fontFamily.package,
    color: switch (state) {
      PersonalizationFieldState.normal => colors.textSecondary,
      PersonalizationFieldState.danger => colors.semanticDanger,
      PersonalizationFieldState.disabled => colors.textHint,
    },
  );
}
