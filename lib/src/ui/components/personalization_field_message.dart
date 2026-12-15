import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import 'personalization_field_label.dart';
import 'personalization_input_field.dart';

/// Сообщение под полем ввода: подсказка или ошибка.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Message (665:14927).
/// Обычное начертание, 18/24 · 16/20 · 14/16 по размеру поля, сверху 4 от поля. Цвета —
/// как у [PersonalizationFieldLabel].
class PersonalizationFieldMessage extends StatelessWidget {
  const PersonalizationFieldMessage({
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
      padding: const EdgeInsets.only(top: 4),
      // Ошибка появляется, пока пользователь в поле: скринридер зачитывает её сам.
      child: Semantics(
        liveRegion: state == PersonalizationFieldState.danger,
        child: Text(
          text,
          style: personalizationFieldTextStyle(
            theme,
            size,
            state,
            FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
