import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_avatar.dart';
import 'personalization_icon_button.dart';

/// Заголовок экрана: «назад», название, место под кнопки экрана и крестик.
///
/// Источник: Figma Mobile SDK UI Kit, фреймы _Title/Page (679:21903) и
/// _Title/Page/Details (688:7858).
/// Высота 40, зазоры 4. Название 20/32; в [PersonalizationPageTitle.details] — аватар SM,
/// название 20/20 и под ним описание 14/16 Text/Hint. «Назад» — Text/Primary, крестик —
/// Text/Hint.
///
/// Заголовок блока внутри экрана — `PersonalizationSectionTitle`, заголовки выдачи и блока
/// товаров 24/36 — `PersonalizationTitle`.
class PersonalizationPageTitle extends StatelessWidget {
  const PersonalizationPageTitle({
    super.key,
    required this.title,
    this.onBack,
    this.onClose,
    this.actions = const <Widget>[],
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.iconBuilder,
  }) : description = null,
       initials = null,
       image = null,
       avatarView = PersonalizationAvatarView.neutral,
       _details = false;

  /// Заголовок с описанием и, если заданы [initials] или [image], аватаром.
  const PersonalizationPageTitle.details({
    super.key,
    required this.title,
    this.description,
    this.initials,
    this.image,
    this.avatarView = PersonalizationAvatarView.neutral,
    this.onBack,
    this.onClose,
    this.actions = const <Widget>[],
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.iconBuilder,
  }) : _details = true;

  final String title;
  final String? description;

  /// Инициалы и картинка аватара.
  final String? initials;
  final ImageProvider? image;

  /// Подложка аватара.
  final PersonalizationAvatarView avatarView;

  /// «Назад» и крестик. `null` — без кнопки.
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  /// Кнопки экрана между названием и крестиком.
  final List<Widget> actions;

  /// Подписи кнопок для скринридера.
  final String backLabel;
  final String closeLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  final bool _details;

  static const double height = 40;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Row(
        spacing: PersonalizationSpacing.sm,
        children: <Widget>[
          if (onBack != null)
            PersonalizationIconButton(
              icon: PersonalizationIcons.angleLargeLeft,
              label: backLabel,
              onPressed: onBack,
              iconBuilder: iconBuilder,
            ),
          Expanded(child: _details ? _detailsBody(theme) : _title(theme, 32)),
          ...actions,
          if (onClose != null)
            PersonalizationIconButton(
              icon: PersonalizationIcons.crossLarge,
              label: closeLabel,
              color: theme.colors.textHint,
              onPressed: onClose,
              iconBuilder: iconBuilder,
            ),
        ],
      ),
    );
  }

  Widget _detailsBody(PersonalizationTheme theme) {
    final description = this.description;
    return Row(
      spacing: PersonalizationSpacing.md,
      children: <Widget>[
        if (initials != null || image != null)
          // Название рядом: буквы аватара отдельно не читаются.
          ExcludeSemantics(
            child: PersonalizationAvatar(
              size: PersonalizationAvatarSize.sm,
              initials: initials ?? '',
              image: image,
              view: avatarView,
            ),
          ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: PersonalizationSpacing.sm,
            children: <Widget>[
              _title(theme, 20),
              if (description != null)
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    height: 16 / 14,
                    letterSpacing: 0.05,
                    fontWeight: FontWeight.w400,
                    fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                    package: theme.fontFamily.package,
                    color: theme.colors.textHint,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _title(PersonalizationTheme theme, double lineHeight) => Semantics(
    header: true,
    child: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 20,
        height: lineHeight / 20,
        letterSpacing: 0,
        fontWeight: FontWeight.w600,
        fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
        package: theme.fontFamily.package,
        color: theme.colors.textPrimary,
      ),
    ),
  );
}
