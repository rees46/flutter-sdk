import '../core/sdk_logs.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../events/sdk_events.dart';
import '../games/games.dart';
import '../personalization_sdk.dart';
import '../popups/popup_presenter.dart';
import '../models/values.dart';
import '../profile/profile_params.dart';
import '../subscriptions/manage_subscription_params.dart';
import '../ui/components/personalization_product.dart';
import 'popup_v3.dart';
import 'popup_v3_countdown.dart';
import 'popups_v3_api.dart';
import 'popups_v3_attribution.dart';
import 'popups_v3_frequency.dart';
import 'popups_v3_preload.dart';
import 'popup_v3_wheel.dart';

/// Часы и таймеры движка — тесты подменяют.
abstract interface class PopupsV3Clock {
  /// Системные часы и таймеры.
  static const PopupsV3Clock system = _SystemClock();

  DateTime now();

  Timer timer(Duration delay, void Function() callback);
}

class _SystemClock implements PopupsV3Clock {
  const _SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Timer timer(Duration delay, void Function() callback) =>
      Timer(delay, callback);
}

/// Что движку нужно от SDK: идентичность запросов, ссылки, профиль, подписка, отзыв.
abstract interface class PopupsV3Platform {
  /// `shop_id`, `did` и `sid`; SDK ещё не готов — ждёт, не дождался — ошибка.
  Future<PopupsV3Identity> identity();

  Future<bool> openUrl(String url);

  Future<void> manageSubscription(ManageSubscriptionParams params);

  Future<void> setProfile(ProfileParams params);

  /// Оценка шкалы [kind] (`nps`, `csat`, `ces`) с телом [body] на API v3 опросов.
  Future<void> review(String kind, Map<String, Object> body);
}

/// Показанный на экране попап.
abstract interface class PopupsV3Shown {
  /// Завершается, когда попап ушёл с экрана — по любой причине.
  Future<void> get closed;

  /// Убрать попап без события `close`.
  void dismiss();
}

/// Рендер попапов: рисует [popup] и отдаёт действия его элементов в [actions].
abstract interface class PopupsV3Presenter {
  /// Показать попап с витринными переменными [variables] (`promo_code`). `null` —
  /// показать не удалось (нет навигатора).
  Future<PopupsV3Shown?> present(
    PopupV3 popup,
    Map<String, String> variables,
    PopupV3Actions actions,
  );
}

/// Данные формы профиля попапа.
class PopupV3ProfileSubmission {
  const PopupV3ProfileSubmission({
    this.email,
    this.phone,
    this.firstName,
    this.lastName,
    this.birthday,
    this.gender,
    this.custom = const <String, String>{},
    this.consentFields = const <String>[],
    this.segmentId,
  });

  final String? email;
  final String? phone;
  final String? firstName;
  final String? lastName;

  /// `YYYY-MM-DD`.
  final String? birthday;

  /// `m` или `f`.
  final String? gender;

  /// Свои свойства клиента: ключ → значение.
  final Map<String, String> custom;

  /// Флаги подписки, если согласие отмечено (`email_bulk` …).
  final List<String> consentFields;
  final String? segmentId;
}

/// Действия элементов показанного попапа: события, ссылки, формы, опрос.
abstract interface class PopupV3Actions {
  /// Инстанс SDK попапа — для блока рекомендаций.
  PersonalizationSdk get sdk;

  /// Событие попапа ([PopupV3Event.close] шлёт рендер при любом закрытии).
  void event(PopupV3Event event, {String? channel});

  /// Открыть ссылку: сначала обработчик хоста, потом система. Пустая ссылка,
  /// `javascript:` и `data:` не открываются. `true` — ссылку открыл хост, попап
  /// закрывается без события `close`; ушла системе — остаётся.
  bool openLink(String url);

  /// Кнопка «Игра»: открыть игру [code] с `source=popup` и id попапа. `null` — игр нет,
  /// кнопка работает как ссылка. Иначе завершается, когда ясно, показана ли игра:
  /// `true` — игра на экране (попап закрывается), `false` — не показана (попап остаётся,
  /// открывается запасная ссылка кнопки).
  Future<bool>? openGame(String code);

  /// Нажатие на товар блока рекомендаций: сначала обработчику хоста, не открыл он —
  /// ссылка товара ([openLink]). `true` — товар или его ссылку открыл хост, попап
  /// закрывается без события `close`.
  bool openProduct(PersonalizationProduct product);

  /// Подписка на email с флагами [consentFields] и сегментом; ошибка — исключение.
  Future<void> subscribeEmail({
    required String email,
    required List<String> consentFields,
    String? segmentId,
  });

  /// Форма профиля; ошибка — исключение.
  Future<void> submitProfile(PopupV3ProfileSubmission submission);

  /// Оценка опроса [kind] (`nps`, `csat`, `ces`) в кампанию [code]; ошибка — исключение.
  Future<void> review({
    required String kind,
    required String code,
    required int rate,
    String? comment,
  });

  /// Витринные переменные, пришедшие после показа (колесо: `wheel_prize`,
  /// `promo_code`): рендер перерисовывает попап с ними.
  ValueListenable<Map<String, String>> get runtime;

  /// Колесо фортуны элемента [elementId] этого показа (DEV-4955): одно на показ,
  /// переживает перерисовку; [config] — с первого вызова.
  PopupV3Wheel wheel(String elementId, PopupV3WheelConfig config);

  /// Показ кончился: колёса снимаются, поздние ответы ничего не делают.
  void dispose();
}

/// Слоты экрана, общие на процесс: окно одно (вместе со старыми попапами и
/// боттомшитом), баннер — по одному сверху и снизу, тост — один.
abstract final class PopupsV3Slots {
  static const String modal = 'modal';
  static const String toast = 'toast';

  static final Map<String, Object> _taken = <String, Object>{};
  static final Set<void Function()> _listeners = <void Function()>{};

  /// Занят ли экран старым попапом.
  static bool Function() legacyModal = () => PopupPresenter.isPresenting;

  static String of(PopupV3 popup) => switch (popup.layout) {
    PopupV3Layout.modal ||
    PopupV3Layout.fullscreen ||
    PopupV3Layout.bottomSheet => modal,
    PopupV3Layout.toast => toast,
    _ => 'banner_${popup.placement.name}',
  };

  static bool isFree(String slot) =>
      !_taken.containsKey(slot) && !(slot == modal && legacyModal());

  static bool isTaken(String slot) => _taken.containsKey(slot);

  static void take(String slot, Object owner) => _taken[slot] = owner;

  static void release(String slot, Object owner) {
    if (!identical(_taken[slot], owner)) return;
    _taken.remove(slot);
    if (slot == modal) PopupPresenter.resume();
    notify();
  }

  /// Слот освободился: движки показывают свои очереди.
  static void notify() {
    for (final listener in _listeners.toList()) {
      listener();
    }
  }

  static void listen(void Function() listener) => _listeners.add(listener);

  static void unlisten(void Function() listener) => _listeners.remove(listener);

  @visibleForTesting
  static void reset() {
    _taken.clear();
    _listeners.clear();
    legacyModal = () => PopupPresenter.isPresenting;
  }
}

typedef _ListCache = ({
  String sid,
  bool testMode,
  DateTime expires,
  PopupsV3List list,
});

typedef _Open = ({PopupV3 popup, PopupsV3Shown shown, String slot});

/// Попап, отложенный до закрытия игры, и экран, на котором он должен был показаться.
typedef _AfterGame = ({PopupV3 popup, bool manual, int screen});

/// Движок попапов v3 одного инстанса SDK: загрузка и кеш списка, экраны и триггеры,
/// частота, очередь на слот, промокод до показа, события.
///
/// Пока на экране игра SDK (открывается, открыта или уходит — [GameScreen.busy]),
/// оверлейные попапы — по триггеру и ручные — не показываются, а ждут её закрытия: тогда
/// попап показывается, если он всё ещё подходит (тот же экран, передний план, частота и
/// лимиты), и `show` уходит только при настоящем показе. Смена экрана за время игры
/// сбрасывает отложенные. Встроенных баннеров это не касается. Веб так не делает — это
/// отличие мобильных SDK: игра здесь — экран поверх приложения.
class PopupsV3Engine {
  PopupsV3Engine({
    required this.sdk,
    required this.platform,
    required this.presenter,
    PopupsV3Api? api,
    PopupsV3Storage? storage,
    PopupsV3Clock? clock,
    this.logTag = '',
  }) : api = api ?? PopupsV3Api(),
       clock = clock ?? const _SystemClock(),
       frequency = PopupsV3FrequencyRules(storage ?? PopupsV3MemoryStorage()) {
    openGame = _openGame;
  }

  /// Инстанс SDK магазина; переинициализация магазина подставляет новый.
  PersonalizationSdk sdk;
  final PopupsV3Platform platform;
  final PopupsV3Presenter presenter;
  final PopupsV3Api api;
  final PopupsV3Clock clock;
  final PopupsV3FrequencyRules frequency;

  /// Метка в логе (магазин).
  final String logTag;

  /// Хост ЛК без схемы.
  String appHost = 'app.rees46.ru';

  /// API-хост магазина без схемы — промокоды и сегменты.
  String apiHost = 'api.rees46.ru';

  /// Тестовый режим: попапы со статусом «Тест», частота не пишется.
  bool testMode = false;

  /// `debug=1` в списке и каждое решение движка в лог.
  bool debug = false;

  /// Обработчик ссылок хоста: `true` — ссылку открыл он, попап закрывается без
  /// события `close`.
  bool Function(String url)? onLink;

  /// Нажатие на товар рекомендаций в попапе: `true` — товар открыл хост, иначе
  /// открывается ссылка товара.
  bool Function(PersonalizationProduct product)? onProductClick;

  /// Загрузить картинки показа (DEV-4875); показ ждёт их не дольше
  /// [popupV3PreloadTimeout]. Тесты подменяют.
  Future<void> Function(List<String> urls) loadImages = popupV3LoadImages;

  /// Загрузить картинки заранее, в фоне, — у попапов, которые могут показаться.
  void Function(List<String> urls) loadImagesAhead = popupV3LoadImagesAhead;

  final ValueNotifier<int> _changes = ValueNotifier<int>(0);

  /// Список попапов поменялся (пришёл, обновился, движок остановлен): группы баннеров
  /// перестраиваются.
  Listenable get changes => _changes;

  /// `stream` событий попапов (DEV-4945): по умолчанию — платформа `ios` / `android`.
  String Function() stream = _platformStream;

  static String _platformStream() => PopupsV3Api.streamOf(null);

  /// Как открыть игру кнопки «Игра» попапа [popupId] (DEV-4968): по умолчанию
  /// `PersonalizationGames.open` над приложением; `null` — игр нет, кнопка — ссылка.
  Future<bool> Function(String code, int popupId)? openGame;

  Future<bool> _openGame(String code, int popupId) => PersonalizationGames.open(
    code,
    sdk: sdk,
    source: PersonalizationGameSource.popup,
    sourceId: popupId,
  );

  /// Показывать ли попапы самим (`enableAutoPopupPresentation` из init); ручной показ
  /// — всегда.
  bool Function() autoPresentation = _autoPresentation;

  static bool _autoPresentation() => true;

  /// Сброс кеша после смены контекста — с такой задержкой.
  static const Duration invalidateDelay = Duration(seconds: 2);

  /// Лента не пришла (нет сети, 5xx, нет `did`): на переднем плане она запрашивается
  /// снова через столько, как на Android.
  static const Duration listRetry = Duration(seconds: 30);

  /// Сколько событий `track_event` держать, пока список не пришёл, и как долго.
  static const int bufferLimit = 20;
  static const Duration bufferWindow = Duration(seconds: 10);

  bool _active = false;
  String? _sid;
  _ListCache? _cache;
  Map<int, PopupV3> _popups = <int, PopupV3>{};
  bool _armed = false;
  Future<void> _loading = Future<void>.value();

  String? _screen;
  int _screenSeq = 0;
  DateTime? _screenAt;
  final Set<int> _screenEvaluated = <int>{};
  final Map<int, Timer> _screenTimers = <int, Timer>{};
  bool _foreground = true;

  final List<({String event, DateTime at})> _buffer =
      <({String event, DateTime at})>[];
  final Set<int> _showing = <int>{};
  final Map<int, _Open> _open = <int, _Open>{};
  final List<({PopupV3 popup, bool manual})> _queue =
      <({PopupV3 popup, bool manual})>[];
  final Map<String, String> _signatures = <String, String>{};
  final Map<int, _AfterGame> _afterGame = <int, _AfterGame>{};
  Timer? _invalidateTimer;
  Timer? _retryTimer;

  /// Запросов ленты в очереди и в работе.
  int _refreshing = 0;

  /// Работает ли движок (хост включил, флаг или принудительное включение).
  bool get active => _active;

  /// Текущий экран.
  String? get screen => _screen;

  /// Попапы текущего списка.
  List<PopupV3> get popups => _popups.values.toList();

  /// Показанные сейчас попапы.
  List<int> get openIds => _open.keys.toList();

  /// Ждут слота.
  List<int> get queuedIds => <int>[for (final item in _queue) item.popup.id];

  /// Ждут закрытия игры.
  List<int> get afterGameIds => _afterGame.keys.toList();

  /// Запустить: загрузить список и поставить триггеры. Повторный вызов — обновить.
  Future<void> start() {
    if (!_active) {
      _active = true;
      PopupsV3Slots.listen(_processQueue);
      GameScreen.busy.addListener(_onGame);
    }
    return refresh();
  }

  /// Остановить: таймеры сняты, список забыт; показанные попапы остаются.
  void stop() {
    if (!_active) return;
    _active = false;
    PopupsV3Slots.unlisten(_processQueue);
    GameScreen.busy.removeListener(_onGame);
    _afterGame.clear();
    _cancelScreenTimers();
    _invalidateTimer?.cancel();
    _invalidateTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _popups = <int, PopupV3>{};
    _armed = false;
    _queue.clear();
    _changes.value++;
  }

  /// Кеш списка истёк (`ttl` ответа): пора спросить снова.
  bool get _stale {
    final cache = _cache;
    return cache == null || !clock.now().isBefore(cache.expires);
  }

  /// Обновить список: кеш годен — из кеша, иначе запрос. Новая сессия — заново
  /// триггеры запуска. Запросы идут по одному. Не пришёл — снова через [listRetry] на
  /// переднем плане.
  Future<void> refresh({bool force = false}) {
    _refreshing++;
    final next = _loading.then((_) => _refresh(force));
    _loading = next
        .catchError((Object error) {
          _log('list not loaded — $error', always: true);
          _retryLater();
        })
        .whenComplete(() => _refreshing--);
    return _loading;
  }

  void _retryLater() {
    if (!_active || !_foreground) return;
    _retryTimer?.cancel();
    _retryTimer = clock.timer(listRetry, () {
      _retryTimer = null;
      if (_active && _foreground) unawaited(refresh());
    });
  }

  /// Ленты нет или она устарела, и за ней ещё не пошли: пора.
  void _refreshIfStale() {
    if (_active && _stale && _refreshing == 0) unawaited(refresh());
  }

  Future<void> _refresh(bool force) async {
    if (!_active) return;
    final id = await platform.identity();
    if (!_active) return;
    if (_sid != id.sid) {
      if (_sid != null) _log('new session ${id.sid}');
      _sid = id.sid;
      _signatures.clear();
      // Новая сессия — и новая «страница» для частоты `every_page`.
      frequency.newPage();
    }
    final cache = _cache;
    if (!force &&
        cache != null &&
        cache.sid == id.sid &&
        cache.testMode == testMode &&
        clock.now().isBefore(cache.expires)) {
      _setList(cache.list);
      return;
    }
    final result = await api.list(
      appHost,
      id,
      testMode: testMode,
      debug: debug,
    );
    if (!_active) return;
    switch (result.outcome) {
      case PopupsV3ListOutcome.success:
        _cache = (
          sid: id.sid,
          testMode: testMode,
          expires: clock.now().add(result.list.ttl),
          list: result.list,
        );
      case PopupsV3ListOutcome.clientError:
        _log('list request failed: ${result.error}', always: true);
        _cache = (
          sid: id.sid,
          testMode: testMode,
          expires: clock.now().add(PopupsV3List.defaultTtl),
          list: PopupsV3List.empty,
        );
      case PopupsV3ListOutcome.failure:
        _log('list request failed: ${result.error}', always: true);
        _retryLater();
        return;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    _setList(result.list);
  }

  void _setList(PopupsV3List list) {
    for (final excluded in list.excluded) {
      _log('popup ${excluded.id} excluded by the server: ${excluded.reason}');
    }
    list.skipped.forEach((id, reason) => _log('popup $id skipped: $reason'));

    final next = <int, PopupV3>{
      for (final popup in list.popups) popup.id: popup,
    };
    for (final id in _popups.keys) {
      if (next.containsKey(id)) continue;
      _screenTimers.remove(id)?.cancel();
      _queue.removeWhere((item) => item.popup.id == id && !item.manual);
    }
    _popups = next;
    _armed = true;
    _log('${next.length} popup(s) loaded');

    // Запуск проверяется на каждой загрузке списка и на каждом открытом экране:
    // повтор отсекает частота (`every_page` — раз на экран).
    for (final popup in next.values) {
      if (popup.trigger != PopupV3Trigger.appStart) continue;
      _screenEvaluated.add(popup.id);
      if (popup.matchesScreen(_screen)) {
        _fire(popup);
      } else {
        _log('popup ${popup.id} waits for screen ${popup.targetScreens}');
      }
    }
    if (_screen != null) {
      for (final popup in next.values) {
        if (!_screenEvaluated.contains(popup.id)) _evaluateScreen(popup);
      }
    }
    final since = clock.now().subtract(bufferWindow);
    final buffered = _buffer.where((item) => !item.at.isBefore(since)).toList();
    _buffer.clear();
    for (final item in buffered) {
      onTrackEvent(item.event);
    }
    _changes.value++;
    unawaited(_preloadAhead(next.values.toList()));
  }

  /// Картинки попапов, которые могут показаться (частота и лимиты), — заранее, в фоне.
  Future<void> _preloadAhead(List<PopupV3> popups) async {
    final urls = <String>[];
    for (final popup in popups) {
      try {
        if (await frequency.check(popup, now: clock.now(), sid: _sid) != null) {
          continue;
        }
      } catch (_) {
        continue;
      }
      for (final url in popupV3ImageUrls(popup.design)) {
        if (!urls.contains(url)) urls.add(url);
      }
    }
    if (urls.isEmpty || !_active) return;
    try {
      loadImagesAhead(urls);
    } catch (error) {
      _log('images not preloaded — $error');
    }
  }

  /// Картинки [popup] перед показом: не дольше [popupV3PreloadTimeout], ошибка не
  /// держит.
  Future<void> preload(PopupV3 popup) {
    final urls = popupV3ImageUrls(popup.design);
    if (urls.isEmpty) return Future<void>.value();
    final done = Completer<void>();
    final timer = clock.timer(popupV3PreloadTimeout, () {
      if (done.isCompleted) return;
      _log('popup ${popup.id}: images not loaded in time');
      done.complete();
    });
    Future<void>.sync(() => loadImages(urls))
        .then(
          (_) {},
          onError: (Object error) => _log('popup ${popup.id} images — $error'),
        )
        .whenComplete(() {
          timer.cancel();
          if (!done.isCompleted) done.complete();
        });
    return done.future;
  }

  /// Баннеры группы [code], которые можно показать сейчас (частота и лимиты), по
  /// убыванию `priority` (при равных — в порядке ленты). Движок не работает — пусто.
  Future<List<PopupV3>> bannerGroup(String code) async {
    _refreshIfStale();
    final candidates = <PopupV3>[
      for (final popup in _popups.values)
        if (popup.isInline && popup.bannerGroup?.code == code) popup,
    ];
    final banners = <PopupV3>[];
    for (final popup in candidates) {
      final reason = popupV3CountdownExpired(popup.design, clock.now())
          ? 'the countdown has ended'
          : await frequency.check(popup, now: clock.now(), sid: _sid);
      if (reason == null) {
        banners.add(popup);
      } else {
        _log('banner ${popup.id} of group $code skipped: $reason');
      }
    }
    final order = <PopupV3, int>{
      for (final (index, popup) in banners.indexed) popup: index,
    };
    banners.sort((a, b) {
      final byPriority = b.priority.compareTo(a.priority);
      return byPriority != 0 ? byPriority : order[a]!.compareTo(order[b]!);
    });
    return banners;
  }

  /// Баннер группы стал видим: частота, счётчики лимитов и событие `show`.
  Future<void> bannerShown(PopupV3 popup) async {
    try {
      await frequency.record(
        popup,
        now: clock.now(),
        sid: _sid,
        testMode: testMode,
      );
    } catch (error) {
      _log('banner ${popup.id} not recorded — $error', always: true);
    }
    _log('banner ${popup.id} shown');
    sendEvent(popup, PopupV3Event.show);
  }

  /// Действия элементов [popup], показанного не движком (баннер группы).
  PopupV3Actions actionsOf(PopupV3 popup) => _EngineActions(this, popup);

  /// Персональный промокод попапа [popup] из его списка (`promo_code_list_id`); не
  /// пришёл — `null` (ошибка — в лог).
  Future<String?> promoCodeOf(PopupV3 popup) => _promoCode(popup);

  /// Открыт экран [name] — код, который маркетолог пишет в `target_screens`.
  void screenOpened(String name) {
    final screen = name.trim();
    if (screen.isEmpty) return;
    _log('screen $screen');
    _screen = screen;
    _screenSeq++;
    _screenAt = clock.now();
    _screenEvaluated.clear();
    _cancelScreenTimers();
    frequency.newPage();
    // Попапы триггеров, ждущие слота, и отложенные до закрытия игры — для прежнего
    // экрана; ручной показ слота дождётся.
    _queue.removeWhere((item) {
      if (item.manual) return false;
      _log(
        'popup ${item.popup.id} skipped: the screen changed while it waited',
      );
      return true;
    });
    for (final id in _afterGame.keys) {
      _log(
        'popup $id skipped: the screen changed while a game was on the screen',
      );
    }
    _afterGame.clear();
    // Не чаще раза в `ttl` ответа (60 с, если в ленте попап с общим лимитом); ленты
    // ещё нет (первая не пришла) — тоже: экраны оценятся, когда она придёт.
    _refreshIfStale();
    if (!_active || !_armed) return;
    for (final popup in _popups.values) {
      _evaluateScreen(popup);
    }
  }

  void _evaluateScreen(PopupV3 popup) {
    _screenEvaluated.add(popup.id);
    if (!popup.matchesScreen(_screen)) return;
    switch (popup.trigger) {
      case PopupV3Trigger.appStart:
      case PopupV3Trigger.screenOpen:
        _fire(popup);
      case PopupV3Trigger.timeOnScreen:
        _startTimer(popup);
      case PopupV3Trigger.trackEvent:
      case PopupV3Trigger.manual:
        break;
    }
  }

  void _startTimer(PopupV3 popup) {
    if (!_foreground) return;
    final since = clock.now().difference(_screenAt ?? clock.now());
    final left = popup.triggerDelay - since;
    final seq = _screenSeq;
    _screenTimers.remove(popup.id)?.cancel();
    _screenTimers[popup.id] = clock.timer(
      left.isNegative ? Duration.zero : left,
      () {
        _screenTimers.remove(popup.id);
        if (_active && _foreground && seq == _screenSeq) _fire(popup);
      },
    );
  }

  void _cancelScreenTimers() {
    for (final timer in _screenTimers.values) {
      timer.cancel();
    }
    _screenTimers.clear();
  }

  /// Приложение ушло в фон: таймеры «время на экране» и повтор ленты сброшены.
  void onBackground() {
    _foreground = false;
    _cancelScreenTimers();
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// Приложение вернулось: таймеры «время на экране» заново, список — если сменилась
  /// сессия или истёк кеш.
  void onForeground() {
    if (_foreground) return;
    _foreground = true;
    _screenAt = clock.now();
    if (_active && _armed) {
      for (final popup in _popups.values) {
        if (popup.trigger == PopupV3Trigger.timeOnScreen &&
            popup.matchesScreen(_screen)) {
          _startTimer(popup);
        }
      }
    }
    if (_active) unawaited(refresh());
  }

  /// Своё событие SDK [event] — триггер `track_event`. Экран должен подходить: событие
  /// не ждёт экрана. Пока список не пришёл, последние события копятся.
  void onTrackEvent(String event) {
    if (!_active) return;
    if (!_armed) {
      _buffer.add((event: event, at: clock.now()));
      if (_buffer.length > bufferLimit) {
        _buffer.removeRange(0, _buffer.length - bufferLimit);
      }
      return;
    }
    for (final popup in _popups.values) {
      if (popup.trigger != PopupV3Trigger.trackEvent ||
          popup.triggerEvent != event) {
        continue;
      }
      if (popup.matchesScreen(_screen)) {
        _fire(popup);
      } else {
        _log(
          'popup ${popup.id} skipped: screen $_screen is not in ${popup.targetScreens}',
        );
      }
    }
  }

  /// Смена контекста клиента: кеш сбрасывается и список запрашивается заново через
  /// [invalidateDelay]. Те же данные повторно в той же сессии кеш не сбрасывают.
  void onContextChanged(String type, String action, Object? data) {
    if (!_active) return;
    String signature;
    try {
      signature = jsonEncode(<Object?>[action, data]);
    } catch (_) {
      signature = '${math.Random().nextDouble()}';
    }
    if (_signatures[type] == signature) return;
    _signatures[type] = signature;
    _invalidate();
  }

  /// Покупка: список заново через [invalidateDelay].
  void onPurchase() {
    if (_active) _invalidate();
  }

  void _invalidate() {
    _invalidateTimer?.cancel();
    _invalidateTimer = clock.timer(invalidateDelay, () {
      _invalidateTimer = null;
      _log('list invalidated');
      _cache = null;
      unawaited(refresh(force: true));
    });
  }

  /// Показать попап [id] вручную: без триггера, экранов и частоты; слот и промокод —
  /// как обычно.
  Future<void> show(int id) async {
    final PopupsV3Identity identity;
    try {
      identity = await platform.identity();
    } catch (error) {
      _log('popup $id not loaded — $error', always: true);
      return;
    }
    final popup = await api.one(
      appHost,
      id,
      identity,
      testMode: testMode,
      onError: (error) => _log('popup $id not loaded — $error', always: true),
    );
    if (popup == null) return;
    if (popup.isInline) {
      _log(
        'popup $id is a banner of group ${popup.bannerGroup?.code}: '
        'PersonalizationBannerGroup shows it',
        always: true,
      );
      return;
    }
    await _show(popup, manual: true);
  }

  void _fire(PopupV3 popup) {
    if (popup.isInline) return;
    _log('popup ${popup.id} triggered (${popup.trigger.wire})');
    unawaited(_show(popup, manual: false));
  }

  Future<void> _show(PopupV3 popup, {required bool manual}) async {
    final id = popup.id;
    if (_showing.contains(id) || _open.containsKey(id)) return;
    _showing.add(id);
    try {
      if (!manual) {
        final reason = await frequency.check(
          popup,
          now: clock.now(),
          sid: _sid,
        );
        if (reason != null) {
          _log('popup $id skipped: $reason');
          return;
        }
        if (!autoPresentation()) {
          _log(
            'popup $id skipped: automatic popup presentation is off',
            always: true,
          );
          return;
        }
      }
      if (_countdownEnded(popup)) return;
      if (GameScreen.busy.value) {
        _waitForGame(popup, manual);
        return;
      }
      final slot = PopupsV3Slots.of(popup);
      if (!PopupsV3Slots.isFree(slot)) {
        _postpone(popup, manual, slot);
        return;
      }
      final variables = <String, String>{};
      // Картинки грузятся вместе с промокодом и ждутся не дольше 3 с (DEV-4875).
      final images = preload(popup);
      if (popup.needsPromoCode) {
        final code = await _promoCode(popup);
        if (code == null) {
          _log('popup $id skipped: no promo code', always: true);
          return;
        }
        variables['promo_code'] = code;
      }
      await images;
      // Попап триггера готовился (промокод, картинки — до 3 с) и мог перестать
      // подходить; его триггер сработает снова, когда подойдёт.
      final unfit = manual ? null : _unfit(popup);
      if (unfit != null) {
        _log('popup $id skipped: $unfit while it was prepared');
        return;
      }
      // Пока ждали промокод и картинки, отсчёт мог кончиться, открыться игра, а слот —
      // заняться.
      if (_countdownEnded(popup)) return;
      if (GameScreen.busy.value) {
        _waitForGame(popup, manual);
        return;
      }
      if (!PopupsV3Slots.isFree(slot)) {
        _postpone(popup, manual, slot);
        return;
      }
      PopupsV3Slots.take(slot, this);
      final actions = _EngineActions(this, popup);
      final PopupsV3Shown? shown;
      try {
        shown = await presenter.present(popup, variables, actions);
      } catch (error) {
        actions.dispose();
        PopupsV3Slots.release(slot, this);
        rethrow;
      }
      if (shown == null) {
        actions.dispose();
        PopupsV3Slots.release(slot, this);
        _log('popup $id not shown: nothing to show it on', always: true);
        return;
      }
      _open[id] = (popup: popup, shown: shown, slot: slot);
      if (!manual) {
        await frequency.record(
          popup,
          now: clock.now(),
          sid: _sid,
          testMode: testMode,
        );
      }
      _log('popup $id shown');
      sendEvent(popup, PopupV3Event.show);
      unawaited(
        shown.closed.whenComplete(() {
          _open.remove(id);
          actions.dispose();
          PopupsV3Slots.release(slot, this);
        }),
      );
    } catch (error, stack) {
      _log('popup $id failed — $error\n$stack', always: true);
    } finally {
      _showing.remove(id);
    }
  }

  /// Почему попап триггера [popup] сейчас не показать: движок остановлен, приложение в
  /// фоне, экран не из целевых, попапа больше нет в ленте, хост выключил автопоказ;
  /// подходит — `null`.
  String? _unfit(PopupV3 popup) {
    if (!_active) return 'the engine stopped';
    if (!_foreground) return 'the app went to the background';
    if (!popup.matchesScreen(_screen)) {
      return 'screen $_screen is not in ${popup.targetScreens}';
    }
    if (!_popups.containsKey(popup.id)) return 'it left the list';
    if (!autoPresentation()) return 'automatic popup presentation went off';
    return null;
  }

  /// Отсчёт попапа закончился до показа (DEV-4954): попап не показывается, `show` не
  /// уходит.
  bool _countdownEnded(PopupV3 popup) {
    if (!popupV3CountdownExpired(popup.design, clock.now())) return false;
    _log('popup ${popup.id} skipped: the countdown has ended', always: true);
    return true;
  }

  void _postpone(PopupV3 popup, bool manual, String slot) {
    _log('popup ${popup.id} postponed: $slot is busy');
    if (_queue.any((item) => item.popup.id == popup.id)) return;
    _queue.add((popup: popup, manual: manual));
  }

  void _waitForGame(PopupV3 popup, bool manual) {
    _log('popup ${popup.id} postponed: a game is on the screen');
    _afterGame[popup.id] = (popup: popup, manual: manual, screen: _screenSeq);
  }

  void _onGame() {
    if (!GameScreen.busy.value) onGameClosed();
  }

  /// Игра закрылась: отложенные попапы показываются, если всё ещё подходят — тот же
  /// экран и передний план; попап триггера — ещё в ленте, частоту и лимиты проверяет
  /// показ. Игра снова на экране — ждут дальше.
  void onGameClosed() {
    if (_afterGame.isEmpty) return;
    final waiting = _afterGame.values.toList();
    _afterGame.clear();
    for (final item in waiting) {
      final id = item.popup.id;
      if (item.screen != _screenSeq) {
        _log(
          'popup $id skipped: the screen changed while a game was on the screen',
        );
      } else if (!_foreground) {
        _log('popup $id skipped: the app is in the background');
      } else if (item.manual) {
        unawaited(_show(item.popup, manual: true));
      } else {
        final current = _popups[id];
        if (current == null) {
          _log('popup $id skipped: it is no longer in the list');
        } else {
          unawaited(_show(current, manual: false));
        }
      }
    }
  }

  void _processQueue() {
    if (_queue.isEmpty) return;
    final queued = _queue.toList();
    _queue.clear();
    for (final item in queued) {
      final current = item.manual ? item.popup : _popups[item.popup.id];
      if (current != null) unawaited(_show(current, manual: item.manual));
    }
  }

  Future<String?> _promoCode(PopupV3 popup) async {
    try {
      final identity = await platform.identity();
      return await api.promoCode(apiHost, identity, popup.promoCodeListId!);
    } catch (error) {
      _log('promo code of popup ${popup.id} — $error', always: true);
      return null;
    }
  }

  /// Событие [event] попапа [popup] — «выстрелил и забыл». Завершается, когда запрос
  /// кончился (никогда не падает).
  Future<void> sendEvent(PopupV3 popup, PopupV3Event event, {String? channel}) {
    // Слушателям событий SDK — сразу, как в вебе: событие о посетителе, не о сервере.
    emitSdkEvent(
      source: SdkEventSource.popup,
      type: event.wire,
      campaignId: popup.id,
      params: <String, Object?>{'channel': channel},
    );
    return () async {
      try {
        final identity = await platform.identity();
        final status = await api.event(
          appHost,
          popup.id,
          identity,
          event,
          channel: channel,
          stream: stream(),
        );
        _log(
          'event ${event.wire}${channel == null ? '' : ' ($channel)'} of popup '
          '${popup.id}: ${status == null ? 'not sent' : 'HTTP $status'}',
        );
      } catch (error) {
        _log('event ${event.wire} of popup ${popup.id} — $error', always: true);
      }
    }();
  }

  /// Закрыть все показанные попапы этого движка без событий.
  void dismissAll() {
    for (final open in _open.values.toList()) {
      open.shown.dismiss();
    }
  }

  void _log(String message, {bool always = false}) {
    // The app's log handler hears it by the shop's `logLevel`: a failure as a
    // warning, each decision of the engine as debug.
    SdkLogs.log(
      always ? LogLevel.warning : LogLevel.debug,
      'popups_v3',
      _withoutDetails(message),
      shopId: logTag.isEmpty ? null : logTag,
    );
    if (!always && !debug) return;
    debugPrint(
      'PersonalizationPopupsV3${logTag.isEmpty ? '' : ' [$logTag]'}: $message',
    );
  }

  /// The message without the error after it: an error of a request can carry the
  /// answer's body, which the log handler never gets.
  static String _withoutDetails(String message) {
    var text = message.split('\n').first;
    final dash = text.indexOf(' — ');
    if (dash >= 0) text = text.substring(0, dash);
    final failed = text.indexOf('failed: ');
    if (failed >= 0) text = text.substring(0, failed + 'failed'.length);
    return text;
  }

  /// Запись в лог от действий попапа.
  void log(String message, {bool always = false}) =>
      _log(message, always: always);
}

final RegExp _unsafeScheme = RegExp(
  r'^\s*(javascript|data|vbscript):',
  caseSensitive: false,
);

/// Ссылка, которую можно открыть: не пустая и не `javascript:`/`data:`.
String? popupV3SafeLink(String? url) {
  final link = url?.trim() ?? '';
  if (link.isEmpty || _unsafeScheme.hasMatch(link)) return null;
  return link;
}

class _EngineActions implements PopupV3Actions {
  _EngineActions(this.engine, this.popup);

  final PopupsV3Engine engine;
  final PopupV3 popup;

  final ValueNotifier<Map<String, String>> _runtime =
      ValueNotifier<Map<String, String>>(const <String, String>{});

  /// «Сначала форма»: в этом показе ушло событие `submit` / `subscribe` (форма, подписка,
  /// опрос — как отметку ставит сервер).
  bool _formSubmitted = false;

  /// Запрос последнего события формы: попытка колеса идёт после его ответа (DEV-4972).
  /// На 409 `form_required` отметка не сбрасывается.
  Future<void>? _formSent;
  final Map<String, PopupV3Wheel> _wheels = <String, PopupV3Wheel>{};
  bool _disposed = false;

  @override
  PersonalizationSdk get sdk => engine.sdk;

  @override
  void event(PopupV3Event event, {String? channel}) {
    final sent = engine.sendEvent(popup, event, channel: channel);
    if (event == PopupV3Event.submit || event == PopupV3Event.subscribe) {
      _formSubmitted = true;
      _formSent = sent;
    }
  }

  @override
  ValueListenable<Map<String, String>> get runtime => _runtime;

  @override
  PopupV3Wheel wheel(String elementId, PopupV3WheelConfig config) {
    final existing = _wheels[elementId];
    if (existing != null) return existing;
    final wheel = PopupV3Wheel(
      config: config,
      spin: () => _spin(elementId),
      formSubmitted: () => _formSubmitted,
      onPrize: _prize,
      log: (message) => engine.log('popup ${popup.id}: $message'),
      timer: engine.clock.timer,
    );
    if (_disposed) {
      wheel.dispose();
    } else {
      _wheels[elementId] = wheel;
    }
    return wheel;
  }

  Future<PopupV3WheelReply> _spin(String elementId) async {
    // Попытка ждёт ответа на событие формы, но не дольше 3 с; упавшее событие её не
    // держит.
    final formSent = _formSent;
    if (formSent != null) {
      await popupV3SettleWithin(
        formSent,
        popupV3WheelFormWait,
        timer: engine.clock.timer,
      );
    }
    try {
      final identity = await engine.platform.identity();
      final reply = await engine.api.wheelSpin(
        engine.appHost,
        popup.id,
        identity,
        elementId,
        testMode: engine.testMode,
      );
      final spin = reply.spin;
      engine.log(
        spin == null
            ? 'wheel spin of popup ${popup.id} failed: '
                  '${reply.failure?.name} (HTTP ${reply.status})'
            : 'wheel spin of popup ${popup.id}: sector ${spin.sectorIndex}'
                  '${spin.repeat ? ' (repeat)' : ''}',
        always: spin == null,
      );
      return reply;
    } catch (error) {
      engine.log('wheel spin of popup ${popup.id} — $error', always: true);
      return const PopupV3WheelReply.failed(PopupV3WheelFailure.error);
    }
  }

  /// Приз колеса: `{{wheel_prize}}`, у промокода ещё `{{promo_code}}` во всём попапе, затем
  /// событие `prize`.
  void _prize(PopupV3WheelPrize prize) {
    if (_disposed) return;
    _runtime.value = <String, String>{
      ..._runtime.value,
      'wheel_prize': prize.prize,
      if (prize.promo && prize.prize.isNotEmpty) 'promo_code': prize.prize,
    };
    event(PopupV3Event.prize);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final wheel in _wheels.values) {
      wheel.dispose();
    }
    _wheels.clear();
  }

  /// Переход из попапа (DEV-4945): источник `popup` + id попапа на 48 ч для следующих
  /// `view` / `cart`.
  void _attribute() =>
      PopupsV3Attribution.remember(engine.sdk.shopId ?? '', '${popup.id}');

  @override
  bool openLink(String url) {
    final safe = popupV3SafeLink(url);
    if (safe == null) return false;
    _attribute();
    // Адрес приложению — с метками попапа, если своего `recommended_by` в нём нет.
    final link = PopupsV3Attribution.mark(safe, popup.id);
    final handler = engine.onLink;
    if (handler != null) {
      try {
        if (handler(link)) return true;
      } catch (error) {
        engine.log('link handler, $link — $error', always: true);
      }
    }
    unawaited(_openUrl(link));
    return false;
  }

  Future<void> _openUrl(String link) async {
    try {
      final opened = await engine.platform.openUrl(link);
      if (!opened) engine.log('nothing opens $link', always: true);
    } catch (error) {
      engine.log('link $link — $error', always: true);
    }
  }

  @override
  Future<bool>? openGame(String code) {
    final open = engine.openGame;
    if (open == null) return null;
    engine.log('popup ${popup.id} opens game $code');
    return Future<bool>.sync(() => open(code, popup.id)).then(
      (opened) {
        if (!opened) engine.log('game $code not opened', always: true);
        return opened;
      },
      onError: (Object error) {
        engine.log('game $code — $error', always: true);
        return false;
      },
    );
  }

  @override
  bool openProduct(PersonalizationProduct product) {
    // Товар, открытый хостом сам, — тоже переход из попапа: источник уйдёт в его `view`.
    _attribute();
    final handler = engine.onProductClick;
    if (handler != null) {
      try {
        if (handler(product)) return true;
      } catch (error) {
        engine.log('product ${product.id} — $error', always: true);
      }
    }
    final deeplink = product.deeplink?.trim() ?? '';
    final link = deeplink.isNotEmpty ? deeplink : product.url;
    return link != null && openLink(link);
  }

  @override
  Future<void> subscribeEmail({
    required String email,
    required List<String> consentFields,
    String? segmentId,
  }) async {
    await engine.platform.manageSubscription(
      _consent(consentFields, email: email),
    );
    await _segment(segmentId);
    event(PopupV3Event.subscribe, channel: 'email');
    event(PopupV3Event.submit);
  }

  @override
  Future<void> submitProfile(PopupV3ProfileSubmission submission) async {
    await engine.platform.setProfile(
      ProfileParams(
        email: submission.email,
        phone: submission.phone,
        firstName: submission.firstName,
        lastName: submission.lastName,
        birthday: submission.birthday,
        gender: switch (submission.gender) {
          'm' => Gender.male,
          'f' => Gender.female,
          _ => null,
        },
        customProperties: submission.custom.isEmpty ? null : submission.custom,
      ),
    );
    if (submission.consentFields.isNotEmpty) {
      if (submission.email != null || submission.phone != null) {
        await engine.platform.manageSubscription(
          _consent(
            submission.consentFields,
            email: submission.email,
            phone: submission.phone,
          ),
        );
      } else {
        engine.log('form of popup ${popup.id}: consent without a contact');
      }
    }
    await _segment(submission.segmentId);
    event(PopupV3Event.submit);
  }

  @override
  Future<void> review({
    required String kind,
    required String code,
    required int rate,
    String? comment,
  }) async {
    await engine.platform.review(kind, <String, Object>{
      'channel': 'popup',
      kind == 'nps' ? 'category' : 'campaign': code,
      'rate': rate,
      if (comment != null && comment.trim().isNotEmpty)
        'comment': comment.trim(),
    });
    event(PopupV3Event.submit);
  }

  Future<void> _segment(String? segmentId) async {
    final id = segmentId?.trim() ?? '';
    if (id.isEmpty) return;
    try {
      final identity = await engine.platform.identity();
      await engine.api.segmentAdd(engine.apiHost, identity, id);
      engine.onContextChanged('segment', 'add', <String, String>{
        'segment_id': id,
      });
    } catch (error) {
      engine.log('segment $id of popup ${popup.id} — $error', always: true);
    }
  }

  static ManageSubscriptionParams _consent(
    List<String> fields, {
    String? email,
    String? phone,
  }) => ManageSubscriptionParams(
    email: email,
    phone: phone,
    emailBulk: fields.contains('email_bulk') ? true : null,
    emailChain: fields.contains('email_chain') ? true : null,
    emailTransactional: fields.contains('email_transactional') ? true : null,
  );
}
