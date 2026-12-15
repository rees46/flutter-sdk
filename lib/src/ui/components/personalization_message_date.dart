import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';

/// Дата между сообщениями переписки.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Title/Message date (688:8310).
/// Текст 14/20 Text/Hint по центру. Дату форматирует хост.
class PersonalizationMessageDate extends StatelessWidget {
  const PersonalizationMessageDate({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return Center(
      heightFactor: 1,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          height: 20 / 14,
          letterSpacing: 0.05,
          fontWeight: FontWeight.w400,
          fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
          package: theme.fontFamily.package,
          color: theme.colors.textHint,
        ),
      ),
    );
  }
}
