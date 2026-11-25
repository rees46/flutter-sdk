import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_avatar.dart';
import 'personalization_icon_button.dart';

/// Профиль покупателя: аватар, имя с подробностями и кнопка правки.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/User profile (679:23856).
/// Аватар LG, зазоры 16, имя 20/32, подробности 14/20 Text/Hint.
class PersonalizationProfileCard extends StatelessWidget {
  const PersonalizationProfileCard({
    super.key,
    required this.name,
    this.details,
    this.initials = '',
    this.image,
    this.avatarView = PersonalizationAvatarView.neutral,
    this.onEdit,
    this.editLabel = 'Edit',
    this.iconBuilder,
  });

  final String name;

  /// Телефон или почта под именем. `null` — без них.
  final String? details;

  /// Инициалы и картинка аватара.
  final String initials;
  final ImageProvider? image;
  final PersonalizationAvatarView avatarView;

  /// Нажата правка. `null` — без кнопки.
  final VoidCallback? onEdit;

  /// Подпись кнопки для скринридера.
  final String editLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final details = this.details;
    return Row(
      spacing: PersonalizationSpacing.xl,
      children: <Widget>[
        // Имя стоит рядом текстом: скринридеру аватар ничего не добавляет.
        ExcludeSemantics(
          child: PersonalizationAvatar(
            size: PersonalizationAvatarSize.lg,
            initials: initials,
            image: image,
            view: avatarView,
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name,
                style: TextStyle(
                  fontSize: 20,
                  height: 32 / 20,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                  fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                  package: theme.fontFamily.package,
                  color: colors.textPrimary,
                ),
              ),
              if (details != null)
                Text(
                  details,
                  style: TextStyle(
                    fontSize: 14,
                    height: 20 / 14,
                    letterSpacing: 0.05,
                    fontWeight: FontWeight.w400,
                    fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                    package: theme.fontFamily.package,
                    color: colors.textHint,
                  ),
                ),
            ],
          ),
        ),
        if (onEdit != null)
          PersonalizationIconButton(
            icon: PersonalizationIcons.penPaper,
            label: editLabel,
            onPressed: onEdit,
            iconBuilder: iconBuilder,
          ),
      ],
    );
  }
}
