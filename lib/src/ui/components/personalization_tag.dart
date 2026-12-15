import 'package:flutter/widgets.dart';

import '../personalization_theme.dart';
import '../personalization_icons.dart';

/// Вид тега.
enum PersonalizationTagView { primary, secondary }

/// Тег дизайн-системы.
///
/// Источник: Figma Mobile SDK UI Kit, секция Tag (243:10993).
/// В макете только размер MD, поэтому размера в API нет.
///
/// Крестик удаления отдаётся как путь к SVG-ассету в [iconAsset]: пакет не
/// рисует SVG сам, отрисовку выбирает потребитель. Через [iconBuilder] тег сам
/// красит крестик: Text/Light Hint у primary, Text/Hint у secondary.
class PersonalizationTag extends StatelessWidget {
  const PersonalizationTag({
    super.key,
    required this.label,
    this.view = PersonalizationTagView.primary,
    this.onRemove,
    this.removeIconBuilder,
    this.iconBuilder,
  });

  final String label;
  final PersonalizationTagView view;

  /// Задан — тег показывает крестик и зовёт колбэк по нажатию.
  final VoidCallback? onRemove;

  /// Как нарисовать крестик 16x16 из [iconAsset]. Не задан — место под иконку
  /// остаётся пустым, но отступы сохраняются.
  final Widget Function(BuildContext context, String asset)? removeIconBuilder;

  /// Как нарисовать крестик заданного размера и цвета; цвет выбирает тег по виду.
  /// Задан и [removeIconBuilder] — рисует тот.
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Ассет крестика для [removeIconBuilder].
  static const String iconAsset = PersonalizationIcons.cross;

  bool get _removable => onRemove != null;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final isPrimary = view == PersonalizationTagView.primary;

    return Container(
      padding: EdgeInsets.only(
        left: 8,
        right: _removable ? 4 : 8,
        top: 4,
        bottom: 4,
      ),
      decoration: BoxDecoration(
        color: isPrimary ? colors.buttonPrimary : colors.buttonSecondary,
        borderRadius: BorderRadius.circular(
          theme.radius.resolve(PersonalizationRadiusToken.buttonSm),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              letterSpacing: 0.05,
              fontWeight: FontWeight.w400,
              fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
              package: theme.fontFamily.package,
              color: isPrimary ? colors.textLightPrimary : colors.textPrimary,
            ),
          ),
          if (_removable) ...<Widget>[
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              child: SizedBox(
                width: 16,
                height: 16,
                child:
                    removeIconBuilder?.call(context, iconAsset) ??
                    iconBuilder?.call(
                      context,
                      iconAsset,
                      16,
                      isPrimary ? colors.textLightHint : colors.textHint,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
