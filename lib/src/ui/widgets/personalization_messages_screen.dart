import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_icon_button.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_message_group.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_state.dart';
import '../components/personalization_toast.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_inbox.dart';
import 'personalization_order.dart';
import 'personalization_showings.dart';

/// Экран сообщений кабинета: рассылки, которые магазин уже отправил покупателю, группами
/// ([PersonalizationMessageGroup]). Это история, а не чат: поля ввода нет.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Messages» (651:8258).
/// Собран из компонентов кита: [PersonalizationPageTitle] с кнопкой «прочитать все»
/// (`message-left-check`), [PersonalizationMessageGroup] через 8,
/// [PersonalizationState], [PersonalizationLoader]. Заголовок прокручивается вместе с
/// экраном; низ списка не уходит под нижнюю безопасную зону.
///
/// Группы даёт хост: [loader]. История рассылок API (`GET /notifications`) требует секрет
/// магазина, а кит его не хранит и не шлёт, — хост берёт её у своего бэкенда и отдаёт
/// уже отформатированной; порядок групп — как отдал хост. [loader] зовётся на каждом
/// показе экрана, как у [PersonalizationOrdersScreen]: первая загрузка — загрузчик по
/// центру, её ошибка — [errorText] с кнопкой [retryText] и [onError]; повторная список не
/// прячет, её ошибка — только [onError]. Ответ загрузки, которую обогнала следующая,
/// отбрасывается. Без [loader] — загрузчик, пока ничего не загружено; заданный позже
/// сразу запускает загрузку. [loader] не зовётся посреди сборки.
///
/// Нажатие на карточку — [onGroupClick] (лента группы —
/// [PersonalizationMessageGroupScreen] хоста).
///
/// «Прочитать все» — [onReadAll]: кнопка есть, только если он задан и есть непрочитанные
/// ([PersonalizationInboxGroup.unreadCount]). Пока он идёт, кнопка неактивна. Успех —
/// бейджи сразу гаснут, и группы загружаются заново; ошибка — [onError] и тост
/// [readAllErrorText], бейджи остаются. Ответ, пришедший после ухода с экрана,
/// отбрасывается: следующий показ и так загрузит группы.
///
/// Групп нет — [PersonalizationState] с `message-center` и [emptyText].
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Показ — как у
/// [PersonalizationOrdersScreen]; маршрут поэтому не называют кодом экрана для
/// `PersonalizationScreenObserver`, иначе экран будет сообщён дважды. Инстанс SDK экрану
/// нужен только для этого: [sdk] явно, иначе [shopId] или единственный
/// зарегистрированный (`REES46.getInstance`). Без инстанса экран работает и ничего не
/// сообщает.
class PersonalizationMessagesScreen extends StatefulWidget {
  const PersonalizationMessagesScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.loader,
    this.onGroupClick,
    this.onReadAll,
    this.onBack,
    this.onError,
    this.titleText = defaultTitleText,
    this.emptyText = defaultEmptyText,
    this.errorText = defaultErrorText,
    this.retryText = defaultRetryText,
    this.readAllErrorText = defaultReadAllErrorText,
    this.unreadLabel = PersonalizationMessageGroup.defaultUnreadLabel,
    this.readAllLabel = defaultReadAllLabel,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Группы сообщений покупателя от хоста; зовётся на каждом показе. `null` — загружать
  /// нечего: пока ничего не загружено, на экране загрузчик.
  final Future<List<PersonalizationInboxGroup>> Function()? loader;

  /// Нажата карточка группы; `null` — карточки не нажимаются.
  final ValueChanged<PersonalizationInboxGroup>? onGroupClick;

  /// «Прочитать все»; `null` — без кнопки.
  final Future<void> Function()? onReadAll;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Не удались загрузка [loader] или [onReadAll].
  final ValueChanged<Object>? onError;

  final String titleText;

  /// Сообщений нет совсем.
  final String emptyText;

  /// Текст вместо списка, когда первая загрузка не удалась, и кнопка повтора под ним.
  final String errorText;
  final String retryText;

  /// Тост, когда не удался [onReadAll].
  final String readAllErrorText;

  /// Как скринридеру прочитать число непрочитанных группы.
  final String Function(int unreadCount) unreadLabel;

  /// Подписи кнопок для скринридера: «прочитать все» и «назад».
  final String readAllLabel;
  final String backLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'messages';

  static const String defaultTitleText = 'Messages';
  static const String defaultEmptyText = 'You have no messages yet.';
  static const String defaultErrorText = 'Could not load the messages.';
  static const String defaultRetryText = 'Retry';
  static const String defaultReadAllErrorText =
      'Could not mark the messages as read. Try again.';
  static const String defaultReadAllLabel = 'Mark all as read';

  @override
  State<PersonalizationMessagesScreen> createState() =>
      _PersonalizationMessagesScreenState();
}

class _PersonalizationMessagesScreenState
    extends State<PersonalizationMessagesScreen>
    with PersonalizationShowings<PersonalizationMessagesScreen> {
  static const String _name = 'PersonalizationMessagesScreen';

  /// Зазор между карточками.
  static const double _gap = PersonalizationSpacing.md;

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  /// Группы последней удачной загрузки; `null` — ещё ни одной.
  List<PersonalizationInboxGroup>? _groups;

  /// Группы прочитаны все: бейджи погашены до ответа следующей загрузки.
  bool _allRead = false;

  /// Ошибка загрузки, пока списка нет.
  Object? _error;
  bool _loading = false;

  /// Идёт [PersonalizationMessagesScreen.onReadAll].
  bool _reading = false;

  /// Номер загрузки: ответ обогнанной загрузки отбрасывается.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load(inBuild: true);
  }

  @override
  void didUpdateWidget(PersonalizationMessagesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
    // Загрузчик пришёл, когда экран уже стоит, а загружено ничего не было.
    if (oldWidget.loader == null && widget.loader != null && _groups == null) {
      _load(inBuild: true);
    }
  }

  /// Показ: попапам v3; повторный — и новая загрузка (первая ушла со сборкой).
  @override
  void shown({required bool first}) {
    _reporter.report(
      sdk: widget.sdk,
      shopId: widget.shopId,
      screenName: widget.screenName,
    );
    if (!first) _load();
  }

  /// Новая загрузка; [inBuild] — из [initState] или [didUpdateWidget], где сборка и так
  /// следует и `setState` не нужен.
  void _load({bool inBuild = false}) {
    final load = ++_loads;
    final loader = widget.loader;
    void update(VoidCallback change) => inBuild ? change() : setState(change);
    if (loader == null) {
      update(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    update(() => _loading = true);
    if (!inBuild) {
      _ask(load, loader);
      return;
    }
    // Загрузчик хоста — после сборки: до первого await он может тронуть состояние
    // хоста, а посреди сборки это ошибка фреймворка.
    scheduleMicrotask(() {
      if (mounted && load == _loads) _ask(load, loader);
    });
  }

  /// Зовёт [loader] загрузки номер [load] и показывает её ответ.
  void _ask(
    int load,
    Future<List<PersonalizationInboxGroup>> Function() loader,
  ) {
    Future<List<PersonalizationInboxGroup>>.sync(loader).then(
      (groups) {
        if (!mounted || load != _loads) return;
        setState(() {
          _loading = false;
          _error = null;
          _allRead = false;
          _groups = List<PersonalizationInboxGroup>.unmodifiable(groups);
        });
      },
      onError: (Object error) {
        if (!mounted || load != _loads) return;
        // Только тип: в тексте ошибки хоста может быть адрес с секретом и телефоном.
        debugPrint('$_name: messages not loaded — ${error.runtimeType}');
        // Список уже на экране — он остаётся, ошибка только хосту.
        setState(() {
          _loading = false;
          if (_groups == null) _error = error;
        });
        widget.onError?.call(error);
      },
    );
  }

  /// Непрочитанные группы [group] на экране.
  int _unread(PersonalizationInboxGroup group) =>
      _allRead ? 0 : group.unreadCount;

  /// «Прочитать все»; второй вызов, пока идёт первый, невозможен.
  void _readAll() {
    final onReadAll = widget.onReadAll;
    if (_reading || onReadAll == null) return;
    setState(() => _reading = true);
    Future<void>.sync(onReadAll).then(
      (_) {
        if (!mounted) return;
        setState(() => _reading = false);
        if (!onScreen) return;
        setState(() => _allRead = true);
        _load();
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() => _reading = false);
        if (!onScreen) return;
        debugPrint('$_name: messages not read — ${error.runtimeType}');
        widget.onError?.call(error);
        if (!mounted) return;
        PersonalizationToast.show(context, widget.readAllErrorText);
      },
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PersonalizationTheme.of(context).colors.backgroundGeneric,
    child: LayoutBuilder(builder: _layout),
  );

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final groups = _groups;
    final title = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PersonalizationSpacing.paddingX,
      ),
      child: PersonalizationPageTitle(
        title: widget.titleText,
        onBack: widget.onBack,
        backLabel: widget.backLabel,
        iconBuilder: widget.iconBuilder,
        actions: <Widget>[
          if (widget.onReadAll != null &&
              (groups?.any((group) => _unread(group) > 0) ?? false))
            PersonalizationIconButton(
              icon: PersonalizationIcons.messageLeftCheck,
              label: widget.readAllLabel,
              onPressed: _reading ? null : _readAll,
              iconBuilder: widget.iconBuilder,
            ),
        ],
      ),
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Состояние вместо списка: загрузка, ошибка, сообщений нет.
    final Widget? state = switch (groups) {
      null when _error != null && !_loading => InboxFailure(
        errorText: widget.errorText,
        retryText: widget.retryText,
        onRetry: _load,
        iconBuilder: widget.iconBuilder,
      ),
      null => const PersonalizationLoader(),
      [] => PersonalizationState(
        icon: PersonalizationIcons.messageCenter,
        message: widget.emptyText,
        iconBuilder: widget.iconBuilder,
      ),
      _ => null,
    };
    final bounded = constraints.hasBoundedHeight;
    if (state != null) {
      final padded = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: groups == null
            ? Padding(
                padding: const EdgeInsets.all(PersonalizationSpacing.paddingX),
                child: Center(child: state),
              )
            : state,
      );
      // Высота не ограничена (колонка, чужой скролл) — по содержимому.
      if (!bounded) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[title, padded],
        );
      }
      return CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(child: title),
          SliverFillRemaining(hasScrollBody: false, child: padded),
        ],
      );
    }

    final padding = EdgeInsets.fromLTRB(
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY,
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY + bottom,
    );
    if (!bounded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          title,
          Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: <Widget>[for (final group in groups!) _card(group)],
            ),
          ),
        ],
      );
    }
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(child: title),
        SliverPadding(
          padding: padding,
          sliver: SliverList.separated(
            itemCount: groups!.length,
            separatorBuilder: (_, _) => const SizedBox(height: _gap),
            itemBuilder: (context, index) => _card(groups[index]),
          ),
        ),
      ],
    );
  }

  Widget _card(PersonalizationInboxGroup group) {
    final onGroupClick = widget.onGroupClick;
    return PersonalizationMessageGroup(
      title: group.title,
      details: group.details,
      time: group.time,
      unreadCount: _unread(group),
      initials: inboxGroupInitials(group),
      image: inboxGroupImage(group),
      avatarView: group.avatarView,
      unreadLabel: widget.unreadLabel,
      onTap: onGroupClick == null ? null : () => onGroupClick(group),
    );
  }
}
