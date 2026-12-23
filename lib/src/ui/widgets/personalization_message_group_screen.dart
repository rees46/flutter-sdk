import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_empty_state.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_message.dart';
import '../components/personalization_message_date.dart';
import '../components/personalization_page_title.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_inbox.dart';
import 'personalization_order.dart';
import 'personalization_showings.dart';

/// Лента группы сообщений кабинета: облачка рассылок по дням, старые сверху, новые снизу.
/// Это история, а не чат: поля ввода нет.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Messages» (688:7901).
/// Собрана из компонентов кита: [PersonalizationPageTitle.details] (аватар, название и
/// описание [group]), [PersonalizationMessageDate], [PersonalizationMessage],
/// [PersonalizationLoader]. Поля 16 (хвост облачка — в поле), дата → сообщение и
/// сообщение → сообщение 8, до следующей даты 16. Заголовок закреплён: лента
/// открывается с конца. Низ ленты не уходит под нижнюю безопасную зону.
///
/// Лента открывается прокрученной к самому новому; если сообщений меньше экрана — стоит
/// под заголовком. Подряд идущие сообщения с одинаковой
/// [PersonalizationInboxMessage.date] — один день. Строки строятся по мере прокрутки.
///
/// Страницы даёт хост: [loader] с номером от 1, где 1 — самые новые, внутри страницы
/// новые первыми. Он не зовётся посреди сборки.
/// - Первая загрузка — загрузчик по центру, её ошибка — [errorText] с кнопкой
///   [retryText] и [onError]; без [loader] — загрузчик, заданный позже сразу запускает
///   загрузку.
/// - Прокрутка к верху подгружает следующую страницу, пока
///   [PersonalizationInboxPage.hasMore]; если загруженное влезло в экран — подгружает сам.
///   Сообщения на экране при этом не сдвигаются. Пустая страница — конец ленты. Ошибка —
///   кнопка [retryText] сверху ленты и [onError]; сама загрузка не повторяется.
/// - Повторы по [PersonalizationInboxMessage.id] убираются: новые рассылки сдвигают
///   страницы. Несколько страниц подряд без единого нового сообщения — тоже конец.
/// - Повторный показ (закрыта страница поверх) загружает страницу 1 и вливает её: новые —
///   вниз, известные обновляются; ни одного общего сообщения — лента начинается заново.
///   Ошибка — только [onError]. Покупатель у самого низа остаётся у низа и видит новое,
///   иначе лента не двигается.
///
/// Другая группа (другой [PersonalizationInboxGroup.id]) или другой инстанс ([sdk],
/// [shopId]) — экран начинает заново, поздние ответы прежней отбрасываются. Новые
/// название, описание и аватар той же группы меняют только заголовок.
///
/// [onRead] получает непрочитанные сообщения загруженных страниц — после кадра с ними,
/// каждое один раз. [onMessageClick] делает облачка кнопками, кроме сообщений с
/// [PersonalizationInboxMessage.clickable] `false`.
///
/// Без ограничения по высоте (колонка, чужой скролл) лента стоит по содержимому и
/// загружает все страницы.
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Показ — как у
/// [PersonalizationOrdersScreen]; маршрут поэтому не называют кодом экрана для
/// `PersonalizationScreenObserver`, иначе экран будет сообщён дважды. Инстанс SDK экрану
/// нужен только для этого: [sdk] явно, иначе [shopId] или единственный
/// зарегистрированный (`REES46.getInstance`). Без инстанса экран работает и ничего не
/// сообщает.
class PersonalizationMessageGroupScreen extends StatefulWidget {
  const PersonalizationMessageGroupScreen({
    super.key,
    required this.group,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.loader,
    this.onRead,
    this.onMessageClick,
    this.onBack,
    this.onError,
    this.emptyText = defaultEmptyText,
    this.errorText = defaultErrorText,
    this.retryText = defaultRetryText,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  /// Группа, лента которой на экране: заголовок и [loader] — о ней.
  final PersonalizationInboxGroup group;

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Страница ленты от хоста: номер от 1, 1 — самые новые. `null` — загружать нечего:
  /// пока ничего не загружено, на экране загрузчик.
  final Future<PersonalizationInboxPage> Function(int page)? loader;

  /// Непрочитанные сообщения, показанные покупателю: хост отмечает их прочитанными.
  final ValueChanged<List<PersonalizationInboxMessage>>? onRead;

  /// Нажато сообщение; `null` — сообщения не нажимаются.
  final ValueChanged<PersonalizationInboxMessage>? onMessageClick;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Не удалась загрузка [loader].
  final ValueChanged<Object>? onError;

  /// В группе нет сообщений.
  final String emptyText;

  /// Текст вместо ленты, когда первая загрузка не удалась, и кнопка повтора — под ним, а
  /// при ошибке следующей страницы — сверху ленты.
  final String errorText;
  final String retryText;

  /// Подпись «назад» для скринридера.
  final String backLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'message_group';

  static const String defaultEmptyText = 'No messages here yet.';
  static const String defaultErrorText = 'Could not load the messages.';
  static const String defaultRetryText = 'Retry';

  @override
  State<PersonalizationMessageGroupScreen> createState() =>
      _PersonalizationMessageGroupScreenState();
}

/// Строка ленты — подпись дня или сообщение — с зазором над ней.
typedef _Row = ({
  String? date,
  PersonalizationInboxMessage? message,
  double gap,
});

class _PersonalizationMessageGroupScreenState
    extends State<PersonalizationMessageGroupScreen>
    with PersonalizationShowings<PersonalizationMessageGroupScreen> {
  static const String _name = 'PersonalizationMessageGroupScreen';

  /// Сколько страниц подряд могут не принести ни одного нового сообщения: дальше — конец
  /// ленты. Столько повторов дают рассылки, пришедшие, пока лента открыта; хост, который
  /// на любой номер отдаёт одно и то же, иначе спрашивался бы без конца.
  static const int _maxRepeats = 3;

  /// Отрицательные смещения ленты — новее этого места, см. [_newer].
  static const Key _center = ValueKey<String>('older');

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  /// Лента перевёрнута: смещение 0 — самый низ, поэтому старые страницы, добавленные
  /// сверху, экран не двигают.
  final _FeedController _scroll = _FeedController();

  /// Загруженные сообщения, новые первыми; `null` — первой удачной загрузки не было.
  List<PersonalizationInboxMessage>? _messages;

  /// Сколько самых новых из [_messages] пришло, пока покупатель читал выше. Они лежат по
  /// другую сторону нуля прокрутки и поэтому тоже не двигают экран; 0 — таких нет.
  int _newer = 0;

  /// Строки [_messages]: старше нуля прокрутки — снизу вверх, новее — сверху вниз.
  List<_Row> _olderRows = const <_Row>[];
  List<_Row> _newerRows = const <_Row>[];

  /// Поле под лентой.
  double _bottomPad = PersonalizationSpacing.paddingY;

  /// Последняя загруженная страница и есть ли следующая.
  int _page = 0;
  bool _hasMore = false;

  /// Страниц подряд без новых сообщений.
  int _repeats = 0;
  bool _loadingMore = false;
  bool _moreFailed = false;

  /// Первая загрузка: идёт или не удалась.
  bool _loading = false;
  bool _failed = false;

  /// Номер загрузки страницы 1: ответ обогнанной загрузки отбрасывается.
  int _loads = 0;

  /// Номер ленты: растёт, когда она начинается заново, — страницы прежней отбрасываются.
  int _feed = 0;

  /// Уже отданные [PersonalizationMessageGroupScreen.onRead].
  final Set<String> _sent = <String>{};

  @override
  void initState() {
    super.initState();
    _load(inBuild: true);
  }

  @override
  void didUpdateWidget(PersonalizationMessageGroupScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final instance =
        oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId;
    if (instance) _reporter.reset();
    if (instance || oldWidget.group.id != widget.group.id) {
      _sent.clear();
      _failed = false;
      _set(null);
      _load(inBuild: true);
      return;
    }
    // Загрузчик пришёл, когда экран уже стоит, а загружено ничего не было.
    if (oldWidget.loader == null &&
        widget.loader != null &&
        _messages == null) {
      _load(inBuild: true);
    }
    if (oldWidget.onRead == null && widget.onRead != null) _afterFrame();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Показ: попапам v3; повторный — и страница 1 заново. Пришедшее, пока экран был
  /// скрыт, покупатель видит только теперь.
  @override
  void shown({required bool first}) {
    _reporter.report(
      sdk: widget.sdk,
      shopId: widget.shopId,
      screenName: widget.screenName,
    );
    if (first) return;
    _sendRead();
    _load();
    _loadMoreIfNear();
  }

  /// Страница 1: первая загрузка или, когда лента уже есть, вливание нового. [inBuild] —
  /// из [initState] или [didUpdateWidget], где сборка и так следует и `setState` не нужен.
  void _load({bool inBuild = false}) {
    final load = ++_loads;
    final loader = widget.loader;
    void update(VoidCallback change) => inBuild ? change() : setState(change);
    if (loader == null) {
      update(() {
        _loading = false;
        _failed = false;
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

  void _ask(
    int load,
    Future<PersonalizationInboxPage> Function(int page) loader,
  ) {
    Future<PersonalizationInboxPage>.sync(() => loader(1)).then(
      (page) {
        if (!mounted || load != _loads) return;
        setState(() {
          _loading = false;
          _failed = false;
          _showFirst(page);
        });
        _afterFrame();
      },
      onError: (Object error) {
        if (!mounted || load != _loads) return;
        setState(() {
          _loading = false;
          _failed = _messages == null;
        });
        _report(error);
      },
    );
  }

  /// Ответ страницы 1 — новой ленте или поверх загруженной.
  void _showFirst(PersonalizationInboxPage page) {
    final before = _messages ?? const <PersonalizationInboxMessage>[];
    final known = <String>{for (final message in before) message.id};
    final more = page.hasMore && page.messages.isNotEmpty;
    if (!page.messages.any((message) => known.contains(message.id))) {
      _set(_merged(const <PersonalizationInboxMessage>[], page.messages));
      _page = 1;
      _hasMore = more;
      return;
    }
    _set(_merged(before, page.messages));
    if (_page == 1) _hasMore = more;
  }

  /// Следующая страница, если верх загруженного близко (или всё влезло).
  void _loadMoreIfNear() {
    if (!mounted || !onScreen || !_scroll.hasClients) return;
    if (!_hasMore || _loadingMore || _moreFailed) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions) return;
    if (position.extentAfter > position.viewportDimension / 2) return;
    _loadMore();
  }

  void _loadMore() {
    final loader = widget.loader;
    if (loader == null || _loadingMore) return;
    final feed = _feed;
    final number = _page + 1;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    Future<PersonalizationInboxPage>.sync(() => loader(number)).then(
      (page) {
        if (!mounted || feed != _feed) return;
        setState(() {
          _loadingMore = false;
          _page = number;
          final before = _messages!;
          final merged = _merged(before, page.messages);
          _repeats = merged.length > before.length ? 0 : _repeats + 1;
          _hasMore =
              page.hasMore &&
              page.messages.isNotEmpty &&
              _repeats < _maxRepeats;
          _set(merged);
        });
        _afterFrame();
      },
      onError: (Object error) {
        if (!mounted || feed != _feed) return;
        setState(() {
          _loadingMore = false;
          _moreFailed = true;
        });
        _report(error);
      },
    );
  }

  void _report(Object error) {
    // Только тип: в тексте ошибки хоста может быть адрес с секретом и телефоном.
    debugPrint('$_name: messages not loaded — ${error.runtimeType}');
    widget.onError?.call(error);
  }

  /// [page] влита в [known] (оба — новые первыми): известные обновлены на своих местах,
  /// новые встали перед тем известным, перед которым стоят в странице, а без него — после
  /// последнего известного; повторы убраны.
  static List<PersonalizationInboxMessage> _merged(
    List<PersonalizationInboxMessage> known,
    List<PersonalizationInboxMessage> page,
  ) {
    final result = List<PersonalizationInboxMessage>.of(known);
    final seen = <String>{};
    final fresh = <PersonalizationInboxMessage>[];
    var end = result.length;
    for (final message in page) {
      if (!seen.add(message.id)) continue;
      final at = result.indexWhere((other) => other.id == message.id);
      if (at < 0) {
        fresh.add(message);
        continue;
      }
      result[at] = message;
      result.insertAll(at, fresh);
      end = at + fresh.length + 1;
      fresh.clear();
    }
    return result..insertAll(end, fresh);
  }

  /// Новое содержимое ленты; `null` — ещё не загружена. Ничего общего с прежним — лента
  /// начинается заново, от самого низа.
  void _set(List<PersonalizationInboxMessage>? next) {
    final before = _messages ?? const <PersonalizationInboxMessage>[];
    // Сообщение, стоявшее у нуля прокрутки.
    final anchor = before.isEmpty || next == null
        ? -1
        : next.indexWhere((message) => message.id == before[_newer].id);
    final position = _scroll.feed;
    final below = position == null || !position.hasContentDimensions
        ? 0.0
        : position.pixels - position.minScrollExtent;
    if (anchor < 0) {
      _feed++;
      _page = 0;
      _hasMore = false;
      _repeats = 0;
      _loadingMore = false;
      _moreFailed = false;
      _newer = 0;
      position?.restart();
    } else if (below <= PersonalizationSpacing.paddingY) {
      // У самого низа: новое — на экран, ноль прокрутки снова внизу.
      if (_newer > 0) position!.shift(-position.minScrollExtent);
      _newer = 0;
    } else {
      // Нижнее поле уходит под новые сообщения, по другую сторону нуля.
      if (_newer == 0 && anchor > 0) {
        position!.shift(-_bottomPad);
      }
      _newer = anchor;
    }
    _messages = next;
    _buildRows();
  }

  void _buildRows() {
    final messages = _messages ?? const <PersonalizationInboxMessage>[];
    final older = <_Row>[];
    final newer = <_Row>[];
    String? date;
    for (var i = messages.length - 1; i >= 0; i--) {
      final message = messages[i];
      final rows = i < _newer ? newer : older;
      final first = date == null;
      final day = message.date != date;
      date = message.date;
      if (day && date.isNotEmpty) {
        rows.add((
          date: date,
          message: null,
          gap: first ? 0 : PersonalizationSpacing.paddingY,
        ));
      }
      rows.add((
        date: null,
        message: message,
        gap: first && date.isEmpty ? 0 : PersonalizationSpacing.md,
      ));
    }
    _olderRows = older.reversed.toList(growable: false);
    _newerRows = newer;
  }

  /// После кадра с новыми сообщениями: непрочитанные — хосту, и следующая страница, если
  /// есть место.
  void _afterFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    _sendRead();
    _loadMoreIfNear();
  });

  void _sendRead() {
    final onRead = widget.onRead;
    final messages = _messages;
    if (onRead == null || messages == null || !onScreen) return;
    final unread = <PersonalizationInboxMessage>[
      for (final message in messages)
        if (message.unread && _sent.add(message.id)) message,
    ];
    if (unread.isNotEmpty) onRead(unread);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    _bottomPad = PersonalizationSpacing.paddingY + bottom;
    final group = widget.group;
    final title = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PersonalizationSpacing.paddingX,
      ),
      child: PersonalizationPageTitle.details(
        title: group.title,
        description: group.details,
        initials: inboxGroupInitials(group),
        image: inboxGroupImage(group),
        avatarView: group.avatarView,
        onBack: widget.onBack,
        backLabel: widget.backLabel,
        iconBuilder: widget.iconBuilder,
      ),
    );
    // Состояние вместо ленты: загрузка, ошибка, сообщений нет.
    final Widget? state = switch (_messages) {
      null when _failed && !_loading => InboxFailure(
        errorText: widget.errorText,
        retryText: widget.retryText,
        onRetry: _load,
        iconBuilder: widget.iconBuilder,
      ),
      null => const PersonalizationLoader(),
      [] => PersonalizationEmptyState(message: widget.emptyText),
      _ => null,
    };
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bounded = constraints.hasBoundedHeight;
          Widget body;
          if (state == null) {
            body = _feedView(bounded: bounded);
            // Короткая лента — под заголовком, а не у низа.
            if (bounded) {
              body = Align(alignment: Alignment.topCenter, child: body);
            }
          } else {
            body = Padding(
              padding: EdgeInsets.fromLTRB(
                PersonalizationSpacing.paddingX,
                PersonalizationSpacing.paddingY,
                PersonalizationSpacing.paddingX,
                PersonalizationSpacing.paddingY + bottom,
              ),
              child: Center(child: state),
            );
            if (bounded) {
              body = CustomScrollView(
                slivers: <Widget>[
                  SliverFillRemaining(hasScrollBody: false, child: body),
                ],
              );
            }
          }
          return Column(
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              title,
              if (bounded) Expanded(child: body) else body,
            ],
          );
        },
      ),
    );
  }

  Widget _feedView({required bool bounded}) {
    final anchored = _newer > 0;
    final bottomPad = SliverToBoxAdapter(child: SizedBox(height: _bottomPad));
    final scroll = CustomScrollView(
      controller: _scroll,
      reverse: true,
      // По содержимому, пока оно короче экрана; строки всё равно строятся лениво.
      shrinkWrap: !anchored,
      center: anchored ? _center : null,
      physics: bounded ? null : const NeverScrollableScrollPhysics(),
      slivers: <Widget>[
        bottomPad,
        if (anchored) _rows(_newerRows),
        _rows(_olderRows, key: _center),
        SliverToBoxAdapter(child: _top()),
      ],
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _loadMoreIfNear();
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (_) {
          _loadMoreIfNear();
          return false;
        },
        child: scroll,
      ),
    );
  }

  /// Над лентой: поле, а при подгрузке — загрузчик или «повторить».
  Widget _top() {
    const side = PersonalizationSpacing.paddingX;
    final Widget? child = _loadingMore
        ? const PersonalizationLoader()
        : _moreFailed
        ? InboxRetryButton(
            text: widget.retryText,
            onRetry: _loadMore,
            iconBuilder: widget.iconBuilder,
          )
        : null;
    if (child == null) {
      return const SizedBox(height: PersonalizationSpacing.paddingY);
    }
    return Padding(padding: const EdgeInsets.all(side), child: child);
  }

  Widget _rows(List<_Row> rows, {Key? key}) => SliverList.builder(
    key: key,
    itemCount: rows.length,
    itemBuilder: (context, index) => _row(rows[index]),
  );

  Widget _row(_Row row) {
    final message = row.message;
    if (message == null) {
      return Padding(
        padding: EdgeInsets.only(
          left: PersonalizationSpacing.paddingX,
          right: PersonalizationSpacing.paddingX,
          top: row.gap,
        ),
        child: PersonalizationMessageDate(label: row.date!),
      );
    }
    final onMessageClick = widget.onMessageClick;
    return Padding(
      // Облачко — от поля 16, его хвост (слева 8) — в поле, как в макете.
      padding: EdgeInsetsDirectional.only(
        start: PersonalizationSpacing.paddingX - PersonalizationSpacing.md,
        end: PersonalizationSpacing.paddingX + PersonalizationSpacing.md,
        top: row.gap,
      ),
      child: PersonalizationMessage(
        title: message.title,
        text: message.text,
        time: message.time,
        onTap: onMessageClick == null || !message.clickable
            ? null
            : () => onMessageClick(message),
      ),
    );
  }
}

/// Прокрутка ленты, ноль которой можно перенести: см. [_FeedPosition].
class _FeedController extends ScrollController {
  _FeedController() : super(keepScrollOffset: false);

  /// Прокрутка ленты на экране; `null` — ленты нет.
  _FeedPosition? get feed => hasClients ? position as _FeedPosition : null;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _FeedPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _FeedPosition extends ScrollPositionWithSingleContext {
  _FeedPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  }) : super(keepScrollOffset: false);

  /// Лента та же, но её ноль теперь в другом месте: то же место экрана — это смещение
  /// на [by] больше. Бросок продолжается отсюда: идущий помнит прежние смещения и на
  /// следующем кадре вернул бы их.
  void shift(double by) {
    correctPixels(pixels + by);
    final activity = this.activity;
    if (activity is BallisticScrollActivity) goBallistic(activity.velocity);
  }

  /// Лента другая: стоит у нуля, прежнее движение остановлено.
  void restart() {
    if (!hasPixels) return;
    goIdle();
    correctPixels(0);
  }
}
