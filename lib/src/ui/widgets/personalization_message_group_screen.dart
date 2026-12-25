import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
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
///   страницы. Пять страниц подряд без единого нового сообщения — тоже конец.
/// - Повторный показ (закрыта страница поверх) загружает страницу 1 и заменяет ею самые
///   новые сообщения ленты: что в ней — в её порядке, чего в ней больше нет — убирается;
///   загруженные раньше более старые остаются. Ни одного общего сообщения или у известного
///   другая [PersonalizationInboxMessage.date] (прошла полночь, и подписи старых страниц
///   тоже устарели) — от ленты остаётся страница 1, старые загружаются заново. Ошибка —
///   только [onError]. Покупатель у самого низа остаётся у низа и видит новое, иначе
///   сообщения на экране не двигаются.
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
  ///
  /// Подписи дней кит не сверяет: старая страница, загруженная в открытой ленте после
  /// полуночи, приходит с новыми («Yesterday»), а прежние («Today») обновит следующий
  /// показ экрана.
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
  static const int _maxRepeats = 5;

  /// Отрицательные смещения ленты — новее этого места, см. [_newer].
  static const Key _center = ValueKey<String>('older');

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  /// Лента перевёрнута: смещение 0 — самый низ, поэтому старые страницы, добавленные
  /// сверху, экран не двигают.
  final _FeedController _scroll = _FeedController();

  /// Загруженные сообщения, новые первыми; `null` — первой удачной загрузки не было.
  List<PersonalizationInboxMessage>? _messages;

  /// Сколько самых новых из [_messages] лежит по другую сторону нуля прокрутки: их меняла
  /// страница 1, пока покупатель читал выше, и экран они поэтому не двигают; 0 — таких нет.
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

  /// Номер запроса старой страницы: ответ, у которого он уже не последний (лента началась
  /// заново, страницы хоста сдвинулись), отбрасывается.
  int _olderAsked = 0;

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
      _startAnew(null);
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
        var again = false;
        setState(() {
          _loading = false;
          _failed = false;
          again = _showFirst(page);
        });
        if (again) _askOlder();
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

  /// Ответ страницы 1 — новой ленте или поверх загруженной; `true` — старую страницу,
  /// которая в пути, надо запросить заново.
  bool _showFirst(PersonalizationInboxPage page) {
    final before = _messages ?? const <PersonalizationInboxMessage>[];
    final at = <String, int>{
      for (final (index, message) in before.indexed) message.id: index,
    };
    final first = _merged(const <PersonalizationInboxMessage>[], page.messages);
    final more = page.hasMore && first.isNotEmpty;
    // Самое старое из общих, сколько их и сменилась ли у них подпись дня.
    var last = -1;
    var common = 0;
    var redated = false;
    for (final message in first) {
      final index = at[message.id];
      if (index == null) continue;
      last = math.max(last, index);
      common++;
      redated = redated || before[index].date != message.date;
    }
    if (common == 0) {
      _startAnew(first);
      _page = 1;
      _hasMore = more;
      return false;
    }
    if (redated) {
      _forgetPages();
      _page = 1;
      _hasMore = more;
      _replace(first, nearest: false);
      return false;
    }
    // Что-то удалено, и страницы хоста сдвинулись к новым: следующая началась бы с
    // пропуском, поэтому последняя — ещё раз. Та, что в пути, запрошена до сдвига, и
    // пропуск был бы за ней: её ответ отбрасывается.
    final shifted = common <= last;
    if (_page == 1) {
      _hasMore = more;
    } else if (shifted) {
      _page--;
    }
    final again = shifted && _loadingMore;
    if (again) _olderAsked++;
    _replace(<PersonalizationInboxMessage>[
      ...first,
      ...before.skip(last + 1),
    ], nearest: true);
    return again;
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
    if (widget.loader == null || _loadingMore) return;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    _askOlder();
  }

  /// Запрос страницы после последней загруженной; загрузчик над лентой уже стоит.
  void _askOlder() {
    final loader = widget.loader;
    if (loader == null || !_hasMore) {
      setState(() => _loadingMore = false);
      return;
    }
    final asked = ++_olderAsked;
    final number = _page + 1;
    Future<PersonalizationInboxPage>.sync(() => loader(number)).then(
      (page) {
        if (!mounted || asked != _olderAsked) return;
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
          // Старые — сверху, экран они не двигают.
          _newer = merged.indexWhere(
            (message) => message.id == before[_newer].id,
          );
          _messages = merged;
          _buildRows();
        });
        _afterFrame();
      },
      onError: (Object error) {
        if (!mounted || asked != _olderAsked) return;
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

  /// Старая [page] влита в [known] (оба — новые первыми): известные обновлены на своих местах,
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

  /// Другая лента, от самого низа; `null` — ещё не загружена: её место на экране займёт
  /// загрузчик, и прокрутка уйдёт вместе с ней.
  void _startAnew(List<PersonalizationInboxMessage>? next) {
    _forgetPages();
    _page = 0;
    _hasMore = false;
    _newer = 0;
    if (next != null) _scroll.feed?.restart();
    _messages = next;
    _buildRows();
  }

  /// Старые страницы загружаются заново, поздние ответы прежних отбрасываются.
  void _forgetPages() {
    _olderAsked++;
    _repeats = 0;
    _loadingMore = false;
    _moreFailed = false;
  }

  /// Лента теперь [next], общее с прежней в ней есть. Покупатель у самого низа остаётся у
  /// низа; выше — держится нижнее из сообщений на экране, что остались. Не осталось ни
  /// одного — на его месте ближайшее к нему ([nearest]) или лента с самого низа.
  void _replace(
    List<PersonalizationInboxMessage> next, {
    required bool nearest,
  }) {
    final before = _messages!;
    final position = _scroll.feed;
    var newer = 0;
    if (position != null && position.hasContentDimensions) {
      final below = position.pixels - position.minScrollExtent;
      if (below <= PersonalizationSpacing.paddingY) {
        // Ноль прокрутки снова внизу.
        if (_newer > 0) position.shift(below - position.pixels);
      } else {
        final index = <String, int>{
          for (final (index, message) in next.indexed) message.id: index,
        };
        final visible = _visible();
        var held = visible
            .where((row) => index.containsKey(row.id))
            .firstOrNull;
        if (held == null && nearest && visible.isNotEmpty) {
          final (:id, :below) = visible.first;
          final from = before.indexWhere((message) => message.id == id);
          for (var by = 1; held == null && by < before.length; by++) {
            for (final at in <int>[from + by, from - by]) {
              if (at < 0 || at >= before.length) continue;
              if (!index.containsKey(before[at].id)) continue;
              held = (id: before[at].id, below: below);
              break;
            }
          }
        }
        if (held == null) {
          position.restart();
        } else {
          // Ноль прокрутки — под ним: что бы ни сменилось ниже, оно на своём месте.
          newer = index[held.id]!;
          final zero = newer == 0 ? _bottomPad : 0;
          position.shift(zero - held.below - position.pixels);
        }
      }
    }
    _newer = newer;
    _messages = next;
    _buildRows();
  }

  /// Сообщения на экране снизу вверх и сколько от низа каждого до низа экрана.
  List<({String id, double below})> _visible() {
    final rows = <({String id, double below})>[];
    RenderBox? viewport;
    void visit(RenderObject object) {
      if (object is RenderAbstractViewport) viewport = object as RenderBox;
      if (object case RenderMetaData(
        metaData: final PersonalizationInboxMessage message,
      )) {
        final screen = viewport!.size.height;
        final top = object.localToGlobal(Offset.zero, ancestor: viewport).dy;
        final bottom = top + object.size.height;
        if (top < screen && bottom > 0) {
          rows.add((id: message.id, below: screen - bottom));
        }
        return;
      }
      object.visitChildren(visit);
    }

    _scroll.position.context.storageContext.findRenderObject()?.visitChildren(
      visit,
    );
    return rows..sort((a, b) => a.below.compareTo(b.below));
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
        _joinIfFits();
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

  /// Экран стал выше ленты (поворот, удалённые сообщения): она снова стоит под заголовком.
  void _joinIfFits() {
    final position = _scroll.feed;
    if (_newer == 0 || position == null || !position.hasContentDimensions) {
      return;
    }
    if (position.maxScrollExtent > position.minScrollExtent) return;
    setState(() {
      position.restart();
      _newer = 0;
      _buildRows();
    });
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
    // По нему [_visible] находит строку на экране.
    return MetaData(
      metaData: message,
      child: Padding(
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
    if (by == 0) return;
    correctPixels(pixels + by);
    _shifted = true;
    final activity = this.activity;
    if (activity is BallisticScrollActivity) goBallistic(activity.velocity);
  }

  /// После [shift] место экрана может оказаться за краем ленты: над ним удалили сообщения.
  bool _shifted = false;

  /// Край старых сообщений: фреймворк не ставит его ниже нуля прокрутки, и старые, что
  /// короче экрана, можно было бы увести от заголовка.
  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    var max = maxScrollExtent;
    final older = _older;
    if (older != null && older < viewportDimension) {
      max = math.max(minScrollExtent, older - viewportDimension);
    }
    if (_shifted) {
      _shifted = false;
      final inside = pixels.clamp(minScrollExtent, max);
      if (inside != pixels) {
        correctPixels(inside);
        return false;
      }
    }
    return super.applyContentDimensions(minScrollExtent, max);
  }

  /// Высота всего, что старше нуля прокрутки; `null` — ноль у самого низа.
  double? get _older {
    RenderViewport? viewport;
    void visit(RenderObject object) {
      if (viewport != null) return;
      if (object is RenderViewport) {
        viewport = object;
      } else {
        object.visitChildren(visit);
      }
    }

    context.storageContext.findRenderObject()?.visitChildren(visit);
    var child = viewport?.center;
    if (child == null || child == viewport!.firstChild) return null;
    var height = 0.0;
    while (child != null) {
      height += child.geometry?.scrollExtent ?? 0;
      child = viewport!.childAfter(child);
    }
    return height;
  }

  /// Лента другая: стоит у нуля, прежнее движение остановлено.
  void restart() {
    if (!hasPixels) return;
    goIdle();
    correctPixels(0);
  }
}
