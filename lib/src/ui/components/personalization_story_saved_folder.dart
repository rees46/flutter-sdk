import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_theme.dart';
import '../personalization_typography.dart';
import 'personalization_story_cover.dart';

/// Папка «Сохранённые» в конце ленты сторис: круг размера обложки с закладкой и подпись.
///
/// Как в вебе: закладка 45% круга цветом нажатой кнопки плеера ([color], тема блока
/// `action_active_color`), под ней подпись [label] — шрифт и место подписи
/// [PersonalizationStoryPreview]. Круг — кольцо Neutral Subtle 4 и подложка Neutral 50.
class PersonalizationStorySavedFolder extends StatelessWidget {
  const PersonalizationStorySavedFolder({
    super.key,
    this.label = 'Saved',
    required this.color,
    this.onTap,
    this.iconBuilder,
  });

  final String label;

  /// Цвет закладки.
  final Color color;

  /// Нажатие — открыть сохранённые сторис.
  final VoidCallback? onTap;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double size = PersonalizationStoryCover.size;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    const style = PersonalizationTypography.xsDefault;
    const icon = size * 0.45;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.neutral50,
                  border: Border.all(color: colors.neutralSubtle, width: 4),
                ),
                alignment: Alignment.center,
                child: SizedBox.square(
                  dimension: icon,
                  child: iconBuilder?.call(
                    context,
                    PersonalizationIcons.bookmarkFill,
                    icon,
                    color,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: style.copyWith(
                  color: colors.textPrimary,
                  fontFamily: theme.fontFamily.familyFor(style.fontWeight!),
                  package: theme.fontFamily.package,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
