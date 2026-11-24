import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Размер статуса: точка 12, 10 или 8 и подпись 16/24, 14/20 или 12/16.
enum PersonalizationStatusSize { lg, md, sm }

/// Вид статуса: цвет точки.
enum PersonalizationStatusView { success, danger, warning, info, disabled }

/// Статус: точка и подпись.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Status (686:7073).
/// Зазор 4, подпись Text/Secondary, точка цвета статуса; disabled — Neutral Subtle.
class PersonalizationStatus extends StatelessWidget {
  const PersonalizationStatus({
    super.key,
    required this.label,
    this.view = PersonalizationStatusView.success,
    this.size = PersonalizationStatusSize.md,
    this.showLabel = true,
  });

  final String label;
  final PersonalizationStatusView view;
  final PersonalizationStatusSize size;

  /// `false` — только точка; подпись остаётся скринридеру.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final (
      double dot,
      double fontSize,
      double lineHeight,
      double letterSpacing,
    ) = switch (size) {
      PersonalizationStatusSize.lg => (12, 16, 24, 0),
      PersonalizationStatusSize.md => (10, 14, 20, 0.05),
      PersonalizationStatusSize.sm => (8, 12, 16, 0.05),
    };
    final mark = Container(
      width: dot,
      height: dot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (view) {
          PersonalizationStatusView.success => colors.semanticSuccess,
          PersonalizationStatusView.danger => colors.semanticDanger,
          PersonalizationStatusView.warning => colors.semanticWarning,
          PersonalizationStatusView.info => colors.semanticInfo,
          PersonalizationStatusView.disabled => colors.neutralSubtle,
        },
      ),
    );
    if (!showLabel) return Semantics(label: label, child: mark);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: PersonalizationSpacing.sm,
      children: <Widget>[
        mark,
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              height: lineHeight / fontSize,
              letterSpacing: letterSpacing,
              fontWeight: FontWeight.w400,
              fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
              package: theme.fontFamily.package,
              color: colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
