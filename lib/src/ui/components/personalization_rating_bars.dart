import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_progress_bar.dart';

/// Разбивка оценок товара: пять строк от 5 звёзд до 1 с долей и числом отзывов.
///
/// Источник: Figma Mobile SDK UI Kit, экран Product reviews (703:3210).
/// Строки 28 без зазора, части через 8: цифра 18/28 Text/Hint со звездой 16 через 2, полоса
/// прогресса, число 18/28 у правого края. Слева и справа все строки одной ширины.
class PersonalizationRatingBars extends StatelessWidget {
  const PersonalizationRatingBars({
    super.key,
    required this.counts,
    this.onRowTap,
    this.rowLabel = defaultRowLabel,
    this.iconBuilder,
  });

  /// Сколько отзывов с 5, 4, 3, 2 и 1 звездой. Доля строки — от их суммы.
  final List<int> counts;

  /// Нажата строка: сколько в ней звёзд.
  final ValueChanged<int>? onRowTap;

  /// Как скринридеру прочитать строку.
  final String Function(int stars, int reviews) rowLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static String defaultRowLabel(int stars, int reviews) =>
      '$stars ${stars == 1 ? 'star' : 'stars'}, '
      '$reviews ${reviews == 1 ? 'review' : 'reviews'}';

  static const int _rows = 5;

  int _count(int row) => row < counts.length ? counts[row] : 0;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    int sum = 0;
    for (int row = 0; row < _rows; row++) {
      sum += _count(row);
    }
    Widget text(String text, FontWeight weight, Color color) => Text(
      text,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontSize: 18,
        height: 28 / 18,
        letterSpacing: 0,
        fontWeight: weight,
        fontFamily: theme.fontFamily.familyFor(weight),
        package: theme.fontFamily.package,
        color: color,
      ),
    );

    return Stack(
      children: <Widget>[
        // Строку целиком скринридер читает со слоя поверх.
        ExcludeSemantics(
          child: Table(
            // Крайние колонки — по самой широкой ячейке, полосе остальное.
            columnWidths: const <int, TableColumnWidth>{
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
              2: IntrinsicColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: <TableRow>[
              for (int row = 0; row < _rows; row++)
                TableRow(
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: PersonalizationSpacing.xs,
                      children: <Widget>[
                        text(
                          '${_rows - row}',
                          FontWeight.w400,
                          colors.textHint,
                        ),
                        SizedBox.square(
                          dimension: 16,
                          child: iconBuilder?.call(
                            context,
                            PersonalizationIcons.starFill,
                            16,
                            colors.semanticWarningSubtle,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PersonalizationSpacing.md,
                      ),
                      child: PersonalizationProgressBar(
                        value: sum > 0 ? _count(row) / sum : 0,
                      ),
                    ),
                    text('${_count(row)}', FontWeight.w600, colors.textPrimary),
                  ],
                ),
            ],
          ),
        ),
        Positioned.fill(
          child: Column(
            children: <Widget>[
              for (int row = 0; row < _rows; row++)
                Expanded(child: _overlay(row)),
            ],
          ),
        ),
      ],
    );
  }

  /// Строка для касания и скринридера.
  Widget _overlay(int row) {
    final stars = _rows - row;
    final onRowTap = this.onRowTap;
    return Semantics(
      container: true,
      button: onRowTap != null,
      label: rowLabel(stars, _count(row)),
      child: onRowTap == null
          ? const SizedBox.expand()
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onRowTap(stars),
              child: const SizedBox.expand(),
            ),
    );
  }
}
