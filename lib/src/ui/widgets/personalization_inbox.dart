import 'package:flutter/widgets.dart';

import '../components/personalization_avatar.dart';
import '../components/personalization_button.dart';
import '../components/personalization_empty_state.dart';
import '../components/personalization_icon_button.dart';
import '../personalization_icons.dart';

/// Группа сообщений кабинета: карточка [PersonalizationMessagesScreen] и заголовок
/// [PersonalizationMessageGroupScreen]. Все строки — от хоста, уже отформатированные:
/// время кит не считает.
@immutable
class PersonalizationInboxGroup {
  const PersonalizationInboxGroup({
    required this.id,
    required this.title,
    this.details,
    this.time,
    this.unreadCount = 0,
    this.initials,
    this.imageUrl,
    this.image,
    this.avatarView = PersonalizationAvatarView.neutral,
  });

  /// Id группы — для хоста; лента другой группы начинается заново.
  final String id;

  final String title;

  /// Описание: под названием на карточке и одной строкой в заголовке ленты. `null` —
  /// без него.
  final String? details;

  /// Когда пришло последнее: «Now», «9:00», «20 December 2026». `null` — без времени.
  final String? time;

  /// Непрочитанные: бейдж карточки; 0 и меньше — без него.
  final int unreadCount;

  /// Инициалы аватара; `null` — первая буква [title].
  final String? initials;

  /// Картинка аватара по адресу; `null` или пустая строка — инициалы.
  final String? imageUrl;

  /// Своя картинка вместо [imageUrl]: ассет, файл, картинка из кэша хоста.
  final ImageProvider? image;

  /// Подложка аватара.
  final PersonalizationAvatarView avatarView;
}

/// Сообщение группы: облачко ленты [PersonalizationMessageGroupScreen].
@immutable
class PersonalizationInboxMessage {
  const PersonalizationInboxMessage({
    required this.id,
    required this.text,
    this.title,
    this.time,
    required this.date,
    this.unread = false,
    this.clickable = true,
  });

  /// Id сообщения: по нему лента убирает повторы и сливает страницы.
  final String id;

  final String text;

  /// Заголовок; `null` — без него.
  final String? title;

  /// Время, уже отформатированное: «9:00», «2 min ago»; `null` — без него.
  final String? time;

  /// Подпись дня над сообщениями, уже отформатированная: «Today», «20 December 2026».
  /// Подряд идущие сообщения с одной подписью — один день; пустая строка — без подписи.
  /// Строка готовая, и полночь кит не замечает: если она прошла при открытой ленте,
  /// подписи обновит следующий показ экрана.
  final String date;

  /// Ещё не прочитано: экран отдаст его [PersonalizationMessageGroupScreen.onRead].
  final bool unread;

  /// Нажимается, если у экрана есть [PersonalizationMessageGroupScreen.onMessageClick];
  /// `false` — это сообщение кнопкой не становится.
  final bool clickable;
}

/// Страница ленты группы.
@immutable
class PersonalizationInboxPage {
  const PersonalizationInboxPage({
    required this.messages,
    this.hasMore = false,
  });

  /// Сообщения, новые первыми — как отдаёт API.
  final List<PersonalizationInboxMessage> messages;

  /// Есть страницы старше.
  final bool hasMore;
}

/// Инициалы аватара группы: свои, иначе первая буква названия (без букв — первый знак).
String inboxGroupInitials(PersonalizationInboxGroup group) {
  final initials = group.initials;
  if (initials != null) return initials;
  final chars = group.title.trim().characters;
  if (chars.isEmpty) return '';
  return chars
      .firstWhere(_letter.hasMatch, orElse: () => chars.first)
      .toUpperCase();
}

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

/// Картинка аватара группы: своя, иначе по адресу; нет ни той, ни другой — `null`.
ImageProvider? inboxGroupImage(PersonalizationInboxGroup group) {
  final image = group.image;
  if (image != null) return image;
  final url = group.imageUrl ?? '';
  return url.isEmpty ? null : NetworkImage(url);
}

/// Ошибка первой загрузки экранов сообщений: текст и «повторить», как у заказов.
class InboxFailure extends StatelessWidget {
  const InboxFailure({
    super.key,
    required this.errorText,
    required this.retryText,
    required this.onRetry,
    required this.iconBuilder,
  });

  final String errorText;
  final String retryText;
  final VoidCallback onRetry;
  final PersonalizationIconBuilder? iconBuilder;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PersonalizationEmptyState(message: errorText),
      InboxRetryButton(
        text: retryText,
        onRetry: onRetry,
        iconBuilder: iconBuilder,
      ),
    ],
  );
}

/// Кнопка «повторить» экранов сообщений.
class InboxRetryButton extends StatelessWidget {
  const InboxRetryButton({
    super.key,
    required this.text,
    required this.onRetry,
    required this.iconBuilder,
  });

  final String text;
  final VoidCallback onRetry;
  final PersonalizationIconBuilder? iconBuilder;

  @override
  Widget build(BuildContext context) => PersonalizationButton(
    label: text,
    size: PersonalizationButtonSize.md,
    view: PersonalizationButtonView.secondary,
    iconStart: PersonalizationIcons.arrowRotateCw,
    iconBuilder: iconBuilder,
    onPressed: onRetry,
  );
}
