import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import '../personalization_typography.dart';

/// Тон суммы в строке итогов — её цвет: [neutral] Text/Primary, остальные — Semantic/*
/// кита. В макете скидка — [success], бонусы — [warning], «Free» доставки — [success].
enum PersonalizationOrderTotalsTone { neutral, success, warning, danger }

/// Строка итогов заказа: подпись слева, сумма справа и перед ней, если есть, пояснение
/// («Delivery …… Courier: 250 ₽»). Все строки — от хоста, уже отформатированные.
@immutable
class PersonalizationOrderTotalsRow {
  const PersonalizationOrderTotalsRow({
    required this.label,
    required this.value,
    this.note,
    this.tone = PersonalizationOrderTotalsTone.neutral,
  });

  /// «Subtotal», «Discount», «Delivery», «Paid».
  final String label;

  /// «2 000 ₽», «−500», «Free».
  final String value;

  /// Пояснение перед [value]: «Courier:», «Pickup point:»; `null` или пустая строка — без
  /// него.
  final String? note;

  /// Цвет [value].
  final PersonalizationOrderTotalsTone tone;
}

/// Итоги заказа — данные: заголовок, строки и итоговая строка. Рисует их
/// [PersonalizationOrderTotalsView]; экран деталей заказа ставит их под лентой товаров.
@immutable
class PersonalizationOrderTotals {
  const PersonalizationOrderTotals({
    this.title,
    this.rows = const <PersonalizationOrderTotalsRow>[],
    this.total,
  });

  /// Над строками: «2 items»; `null` или пустая строка — без него.
  final String? title;

  /// Строки по порядку: «Subtotal», «Discount», «Bonuses», «Delivery».
  final List<PersonalizationOrderTotalsRow> rows;

  /// Итоговая строка под разделителем: «Paid», «To pay»; `null` — без неё.
  final PersonalizationOrderTotalsRow? total;

  /// Ни заголовка, ни строк, ни итоговой строки.
  bool get isEmpty => (title ?? '').isEmpty && rows.isEmpty && total == null;
}

/// Итоги заказа: разделитель, заголовок, строки, разделитель и итоговая строка.
///
/// Источник: Figma, страница PersonalAccount, «PersonalAccount / Orders / Order details»
/// (686:7267, 686:7568), блок под лентой товаров. Вертикально через 8; разделители 1
/// Line/Generic; всё — LG 18/28. Заголовок — LG Emphasized Text/Primary; в строке
/// подпись слева во всю ширину — LG Default Text/Primary, в конце через 8
/// [PersonalizationOrderTotalsRow.note] — LG Default Text/Hint и сумма — LG Emphasized
/// цветом её [PersonalizationOrderTotalsRow.tone]. Итоговая строка — подпись и сумма LG
/// Emphasized.
///
/// Рисует данные [totals] (`PersonalizationOrder.totals`): экран деталей заказа ставит
/// их под лентой товаров, а хост может поставить их и на свой экран.
///
/// Без заголовка — без его строки; без итоговой строки — без нижнего разделителя;
/// ничего нет — ничего не рисуется.
class PersonalizationOrderTotalsView extends StatelessWidget {
  const PersonalizationOrderTotalsView({super.key, required this.totals});

  final PersonalizationOrderTotals totals;

  /// Толщина разделителя.
  static const double dividerHeight = 1;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox.shrink();
    final title = totals.title ?? '';
    final total = totals.total;
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final divider = SizedBox(
      height: dividerHeight,
      child: ColoredBox(color: colors.lineGeneric),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.md,
      children: <Widget>[
        divider,
        if (title.isNotEmpty)
          Text(
            title,
            style: _style(theme, FontWeight.w600, colors.textPrimary),
          ),
        for (final row in totals.rows) _row(theme, row, emphasized: false),
        if (total != null) ...<Widget>[
          divider,
          _row(theme, total, emphasized: true),
        ],
      ],
    );
  }

  /// Подпись во всю ширину, пояснение и сумма в конце; скринридеру — одной фразой.
  Widget _row(
    PersonalizationTheme theme,
    PersonalizationOrderTotalsRow row, {
    required bool emphasized,
  }) {
    final colors = theme.colors;
    final note = row.note ?? '';
    final label = Text(
      row.label,
      style: _style(
        theme,
        emphasized ? FontWeight.w600 : FontWeight.w400,
        colors.textPrimary,
      ),
    );
    final value = Text(
      row.value,
      textAlign: TextAlign.end,
      style: _style(theme, FontWeight.w600, switch (row.tone) {
        PersonalizationOrderTotalsTone.neutral => colors.textPrimary,
        PersonalizationOrderTotalsTone.success => colors.semanticSuccess,
        PersonalizationOrderTotalsTone.warning => colors.semanticWarning,
        PersonalizationOrderTotalsTone.danger => colors.semanticDanger,
      }),
    );
    if (note.isEmpty) {
      return MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: PersonalizationSpacing.md,
          children: <Widget>[
            Expanded(child: label),
            value,
          ],
        ),
      );
    }
    // Подпись забирает остаток; пояснение — по себе, но не шире половины строки, иначе
    // переносится.
    return MergeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: PersonalizationSpacing.md,
          children: <Widget>[
            Expanded(child: label),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                note,
                textAlign: TextAlign.end,
                style: _style(theme, FontWeight.w400, colors.textHint),
              ),
            ),
            value,
          ],
        ),
      ),
    );
  }

  /// LG 18/28 ([PersonalizationTypography.lgDefault] и `lgEmphasized`) с точным
  /// интерлиньяжем: строки по 28, как в макете.
  static TextStyle _style(
    PersonalizationTheme theme,
    FontWeight weight,
    Color color,
  ) => TextStyle(
    fontSize: 18,
    height: 28 / 18,
    letterSpacing: 0,
    fontWeight: weight,
    fontFamily: theme.fontFamily.familyFor(weight),
    package: theme.fontFamily.package,
    color: color,
  );
}
