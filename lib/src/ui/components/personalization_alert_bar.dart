import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_icon_button.dart';
import 'personalization_modal_bar.dart';

/// Предупреждение у нижнего края экрана: иконка, текст и крестик.
///
/// Источник: Figma Mobile SDK UI Kit, секция Modal/Template, фрейм Subscription alert
/// (730:17478).
/// Тёмное в обеих темах — так в макете: цвета берутся из тёмного набора кита. Иконка
/// exclamation-circle 48 Semantic/Warning Heavy и крестик 32 Text/Secondary — с
/// прозрачностью 65%, текст 16/24 Text/Secondary, зазоры 8, всё по верхнему краю.
class PersonalizationAlertBar extends StatelessWidget {
  const PersonalizationAlertBar({
    super.key,
    required this.text,
    this.onClose,
    this.closeLabel = 'Close',
    this.iconBuilder,
  });

  final String text;

  /// Нажат крестик; предупреждение прячет хост. `null` — без крестика.
  final VoidCallback? onClose;

  /// Подпись крестика для скринридера.
  final String closeLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double _iconSize = 48;
  static const double _closeSize = 32;
  static const double _iconOpacity = 0.65;

  @override
  Widget build(BuildContext context) => PersonalizationBrightness(
    brightness: Brightness.dark,
    child: Builder(builder: _build),
  );

  Widget _build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    return PersonalizationModalBarSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PersonalizationSpacing.md,
        children: <Widget>[
          SizedBox.square(
            dimension: _iconSize,
            child: Opacity(
              opacity: _iconOpacity,
              child: iconBuilder?.call(
                context,
                PersonalizationIcons.exclamationCircle,
                _iconSize,
                colors.semanticWarningHeavy,
              ),
            ),
          ),
          Expanded(
            // Предупреждение появляется само: скринридер зачитывает его, не дожидаясь.
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  height: 24 / 16,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w400,
                  fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                  package: theme.fontFamily.package,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
          if (onClose != null)
            Opacity(
              opacity: _iconOpacity,
              child: PersonalizationIconTap(
                icon: PersonalizationIcons.cross,
                size: _closeSize,
                color: colors.textSecondary,
                label: closeLabel,
                onTap: onClose,
                iconBuilder: iconBuilder,
              ),
            ),
        ],
      ),
    );
  }
}
