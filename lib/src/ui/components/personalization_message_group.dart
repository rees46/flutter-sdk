import 'package:flutter/widgets.dart';

import '../personalization_elevation.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_avatar.dart';
import 'personalization_badge.dart';

/// Группа сообщений: аватар, название с описанием, время и число непрочитанных.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Messages/Message group (688:7997).
/// Background/Card, радиус Card, поля и зазоры 12, рамка 1 наружу Line/Generic Subtle, тень
/// Elevation 1. Время сверху справа, число непрочитанных — снизу; нуля нет, больше 99 —
/// «99+». Скринридер читает группу одним элементом.
class PersonalizationMessageGroup extends StatelessWidget {
  const PersonalizationMessageGroup({
    super.key,
    required this.title,
    this.details,
    this.time,
    this.unreadCount = 0,
    this.initials = '',
    this.image,
    this.avatarView = PersonalizationAvatarView.neutral,
    this.onTap,
    this.unreadLabel = defaultUnreadLabel,
  });

  final String title;

  /// Описание под названием. `null` — без него.
  final String? details;

  /// Когда пришло последнее. `null` — без времени.
  final String? time;
  final int unreadCount;

  /// Инициалы, картинка и подложка аватара.
  final String initials;
  final ImageProvider? image;
  final PersonalizationAvatarView avatarView;
  final VoidCallback? onTap;

  /// Как скринридеру прочитать число непрочитанных.
  final String Function(int unreadCount) unreadLabel;

  static String defaultUnreadLabel(int unreadCount) => '$unreadCount unread';

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final details = this.details;
    final time = this.time;
    TextStyle style(
      double fontSize,
      double lineHeight,
      FontWeight weight,
      Color color,
    ) => TextStyle(
      fontSize: fontSize,
      height: lineHeight / fontSize,
      letterSpacing: fontSize < 16 ? 0.05 : 0,
      fontWeight: weight,
      fontFamily: theme.fontFamily.familyFor(weight),
      package: theme.fontFamily.package,
      color: color,
    );

    final group = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundCard,
        borderRadius: BorderRadius.circular(theme.radius.card),
        border: Border.all(
          color: colors.lineGenericSubtle,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        boxShadow: <BoxShadow>[
          for (final shadow in PersonalizationElevation.e1)
            shadow.copyWith(color: colors.shadowHeavy),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(PersonalizationSpacing.lg),
        // Правая колонка во всю высоту карточки: время сверху, число снизу.
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: PersonalizationSpacing.lg,
            children: <Widget>[
              Align(
                alignment: Alignment.topCenter,
                child: PersonalizationAvatar(
                  size: PersonalizationAvatarSize.sm,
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
                      title,
                      style: style(16, 20, FontWeight.w600, colors.textPrimary),
                    ),
                    if (details != null)
                      Text(
                        details,
                        style: style(
                          14,
                          20,
                          FontWeight.w400,
                          colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (time != null || unreadCount > 0)
                Column(
                  mainAxisAlignment: time == null
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: PersonalizationSpacing.sm,
                  children: <Widget>[
                    if (time != null)
                      Text(
                        time,
                        style: style(12, 16, FontWeight.w400, colors.textHint),
                      ),
                    if (unreadCount > 0)
                      PersonalizationBadge(
                        label: unreadCount > 99 ? '99+' : '$unreadCount',
                        size: PersonalizationBadgeSize.sm,
                        view: PersonalizationBadgeView.info,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: onTap != null,
      label: <String>[
        title,
        ?details,
        ?time,
        if (unreadCount > 0) unreadLabel(unreadCount),
      ].join('\n'),
      onTap: onTap,
      child: onTap == null
          ? group
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: group,
            ),
    );
  }
}
