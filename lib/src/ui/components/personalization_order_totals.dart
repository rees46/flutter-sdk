import 'dart:math' as math;

import 'package:flutter/rendering.dart';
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
/// Emphasized. Не помещаются в строку (длинная сумма, крупный шрифт) — подпись и сумма
/// делят ширину: каждая по себе, пока другая рядом помещается, иначе не уже половины, и
/// переносятся (сумма — по правому краю); за край ничего не выходит.
///
/// Рисует данные [totals] (`PersonalizationOrder.totals`): экран деталей заказа ставит
/// их под лентой товаров, а хост может поставить их и на свой экран.
///
/// Без заголовка — без его строки; разделитель — только перед непустой частью: без
/// итоговой строки или без заголовка и строк над ней — без нижнего разделителя, двух
/// подряд не бывает; ничего нет — ничего не рисуется.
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
          // Над итоговой строкой — только если выше что-то есть.
          if (title.isNotEmpty || totals.rows.isNotEmpty) divider,
          _row(theme, total, emphasized: true),
        ],
      ],
    );
  }

  /// Подпись во всю ширину, пояснение и сумма в конце, не шире строки; скринридеру —
  /// одной фразой.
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
        child: _TotalsLine(start: label, end: value),
      );
    }
    // Подпись забирает остаток; пояснение — по себе, но не шире половины строки, иначе
    // переносится; с суммой оно делит место так же, как подпись с ними.
    return MergeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) => _TotalsLine(
          start: label,
          end: _TotalsLine(
            fill: false,
            start: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                note,
                textAlign: TextAlign.end,
                style: _style(theme, FontWeight.w400, colors.textHint),
              ),
            ),
            end: value,
          ),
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

/// Строка итогов: [start] с начала, [end] в конце через [PersonalizationSpacing.md],
/// по верхнему краю. Помещаются — каждый по себе (как `Row` с `Expanded` у [start]).
/// Нет — делят ширину: [end] по себе, если [start] по себе рядом помещается, иначе до
/// остатка после [start], но не уже половины; [start] — остальное. Оба переносятся,
/// за край ничего не выходит. [fill] — строка во всю ширину и [start] во весь остаток;
/// иначе строка по ним, [start] по себе.
class _TotalsLine extends MultiChildRenderObjectWidget {
  _TotalsLine({required Widget start, required Widget end, this.fill = true})
    : super(children: <Widget>[start, end]);

  final bool fill;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTotalsLine(fill: fill, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTotalsLine renderObject,
  ) {
    renderObject
      ..fill = fill
      ..textDirection = Directionality.of(context);
  }
}

class _TotalsLineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTotalsLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TotalsLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TotalsLineParentData> {
  _RenderTotalsLine({required bool fill, required TextDirection textDirection})
    : _fill = fill,
      _textDirection = textDirection;

  static const double _gap = PersonalizationSpacing.md;

  bool get fill => _fill;
  bool _fill;
  set fill(bool value) {
    if (_fill == value) return;
    _fill = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _start => firstChild!;
  RenderBox get _end => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TotalsLineParentData) {
      child.parentData = _TotalsLineParentData();
    }
  }

  /// Наибольшая ширина [_end] в строке шириной [width].
  double _endWidth(double width) {
    final end = _end.getMaxIntrinsicWidth(double.infinity);
    if (!width.isFinite) return end;
    final room = math.max(0.0, width - _gap);
    final start = _start.getMaxIntrinsicWidth(double.infinity);
    return math.min(end, math.max(room - start, room / 2));
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _start.getMinIntrinsicWidth(height) +
      _gap +
      _end.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _start.getMaxIntrinsicWidth(height) +
      _gap +
      _end.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  double _height(double width, double Function(RenderBox, double) height) {
    final end = _endWidth(width);
    final start = width.isFinite
        ? math.max(0.0, width - _gap - end)
        : double.infinity;
    return math.max(height(_start, start), height(_end, end));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layout(
    constraints,
    (child, constraints) => child.getDryLayout(constraints),
  );

  @override
  void performLayout() {
    size = _layout(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) layoutChild, {
    bool place = false,
  }) {
    final width = constraints.maxWidth;
    final end = layoutChild(_end, BoxConstraints(maxWidth: _endWidth(width)));
    final fill = _fill && width.isFinite;
    final room = math.max(0.0, width - _gap - end.width);
    final start = layoutChild(
      _start,
      fill
          ? BoxConstraints.tightFor(width: room)
          : BoxConstraints(maxWidth: room),
    );
    final size = constraints.constrain(
      Size(
        fill ? width : start.width + _gap + end.width,
        math.max(start.height, end.height),
      ),
    );
    if (place) {
      final ltr = _textDirection == TextDirection.ltr;
      _place(_start, ltr ? 0 : size.width - start.width);
      _place(_end, ltr ? size.width - end.width : 0);
    }
    return size;
  }

  static void _place(RenderBox child, double x) =>
      (child.parentData! as _TotalsLineParentData).offset = Offset(x, 0);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
