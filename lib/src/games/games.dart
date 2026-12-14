import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/sdk_logs.dart';
import '../events/sdk_events.dart';
import '../multi_instance/rees46.dart';
import '../personalization_sdk.dart';
import '../popups_v3/popups_v3.dart';
import '../popups_v3/popups_v3_hooks.dart';
import '../ui/popups_v3/popup_v3_host.dart';
import '../ui/widgets/stories_api_v3.dart';
import 'games_protocol.dart';

export 'games_protocol.dart' show PersonalizationGameSource;

/// Игры (DEV-4889): HTML5-страница игры с CDN во весь экран поверх приложения, в
/// WebView. Страница сама ходит в API ЛК — грузит настройки, стартует попытку, получает
/// приз; контейнер только открывает её и пробрасывает устройство (вибрация, «Поделиться»,
/// ссылки). Новые игры и механики выходят без релиза приложения.
///
/// Открыть — [open] по коду игры из ЛК (Витрина → Игры), в том числе по своему диплинку.
/// Кнопки «Игра» слайда сторис (лента API v3) и in-app попапа v3 открывают игру сами.
/// Одновременно открыта одна игра: новая закрывает прежнюю. Закрывает её кнопка страницы,
/// системное «назад» и [close].
///
/// События игры — слушателю SDK (`REES46.addEventListener(…, source:
/// SdkEventSource.game)`): `game_open`, `game_start` (`session_id`), `game_finish`
/// (`session_id`, `won`, `outcome`, `value`, `score`), `game_close`; у всех `campaign_id`
/// — код игры, `params.source` (`story` / `popup` / `sdk`) и `params.source_id`.
///
/// Игра — над попапами v3 SDK: пока она открывается, открыта или уходит, попапы по
/// триггерам и ручной `sdk.popups.show` ждут её закрытия, а показанные до неё остаются
/// под ней и не ловят касания.
abstract final class PersonalizationGames {
  /// CDN страницы игры без схемы (`cdn.rees46.ru`). `null` — по API-хосту init
  /// магазина: `api.<домен>` → `cdn.<домен>`, без него — `cdn.rees46.ru`.
  static String? cdnHost;

  /// Хост API ЛК для страницы (`api=` страницы, только https на домене ЛК) без схемы.
  /// `null` — хост ленты сторис v3 (`PersonalizationStories.apiV3Domain`), без него —
  /// хост попапов v3 магазина (`sdk.popups.appHost`), иначе `app.rees46.ru`.
  static String? apiHost;

  /// Как контейнер работает с устройством; тесты подменяют.
  @visibleForTesting
  static GameDevice Function(PersonalizationSdk sdk)? debugDevice;

  /// Платформа страницы; тесты подменяют.
  @visibleForTesting
  static TargetPlatform? debugPlatform;

  static _OpenedGame? _current;
  static int _opening = 0;

  /// Открытие, которое ждёт `did` (его номер в [_opening]); `null` — не ждёт ни одно.
  static int? _pending;
  static bool _settling = false;

  /// Игра на экране — [GameScreen]: «на экран» сразу, «ушла» — после кадра, когда её
  /// маршрут снят с оверлея.
  static void _syncScreen() {
    final open = _current != null;
    final busy = open || _pending != null;
    if (open) GameScreen.covering.value = true;
    if (busy) GameScreen.busy.value = true;
    final leaving =
        (GameScreen.covering.value && !open) ||
        (GameScreen.busy.value && !busy);
    if (!leaving || _settling) return;
    _settling = true;
    try {
      SchedulerBinding.instance
        ..addPostFrameCallback((_) => _settle())
        ..ensureVisualUpdate();
    } catch (_) {
      // Без привязки Flutter кадров нет — сразу.
      _settle();
    }
  }

  static void _settle() {
    _settling = false;
    if (_current == null) GameScreen.covering.value = false;
    if (_current == null && _pending == null) GameScreen.busy.value = false;
  }

  /// Открытие [ticket] не состоялось.
  static void _cancelPending(int ticket) {
    if (_pending != ticket) return;
    _pending = null;
    _syncScreen();
  }

  /// Открыта ли сейчас игра.
  static bool get isOpen => _current != null;

  /// Код открытой игры.
  static String? get openCode => _current?.code;

  /// Открыть игру [code] во весь экран.
  ///
  /// [sdk] — инстанс магазина (без него — `REES46.getInstance(shopId)`), [context] — над
  /// каким навигатором (без него — корневой навигатор приложения). [source] и
  /// [sourceId] попадают в страницу и события игры. [onClose] — после закрытия.
  ///
  /// `true` — экран игры показан. `false` — пустой код, магазин неизвестен, SDK не дал
  /// `did` за 15 с, адрес страницы не собрался, навигатора нет или игру сменила другая,
  /// пока ждали `did`: ничего не открыто. Не бросает. Прежняя игра закрывается.
  static Future<bool> open(
    String code, {
    PersonalizationSdk? sdk,
    String? shopId,
    BuildContext? context,
    PersonalizationGameSource source = PersonalizationGameSource.sdk,
    Object? sourceId,
    VoidCallback? onClose,
  }) async {
    final game = code.trim();
    if (game.isEmpty) {
      _log('PersonalizationGames.open: empty code', always: true);
      return false;
    }
    final NavigatorState? fromContext = context != null && context.mounted
        ? Navigator.maybeOf(context, rootNavigator: true)
        : null;
    final PersonalizationSdk instance;
    try {
      instance = sdk ?? REES46.getInstance(shopId);
    } catch (error) {
      _log('PersonalizationGames.open($game): no SDK — $error', always: true);
      return false;
    }
    close();
    final ticket = ++_opening;
    // Игра уже открывается: попапы v3 её ждут.
    _pending = ticket;
    _syncScreen();
    final StoriesV3Identity identity;
    try {
      identity = await StoriesApiV3.identity(instance);
    } catch (error) {
      _log('PersonalizationGames.open($game): no did — $error', always: true);
      _cancelPending(ticket);
      return false;
    }
    // Пока ждали did, открыли другую игру.
    if (ticket != _opening) return false;
    final navigator = fromContext != null && fromContext.mounted
        ? fromContext
        : PopupV3Host.rootNavigator();
    if (navigator == null || !navigator.mounted) {
      _log(
        'PersonalizationGames.open($game): the app has no navigator',
        always: true,
      );
      _cancelPending(ticket);
      return false;
    }
    final _OpenedGame opened;
    final _GameRoute route;
    try {
      final platform = _platform;
      final lang = _lang;
      final url = gamePageUrl(
        cdnHost: _cdnHost(instance),
        shopId: identity.shopId,
        did: identity.did,
        sid: identity.sid,
        code: game,
        apiHost: _apiHost(instance),
        source: source,
        sourceId: sourceId,
        platform: platform,
        lang: lang,
        testMode: identity.testMode,
      );
      final page = opened = _OpenedGame(game, source, sourceId, onClose);
      route = _GameRoute(
        builder: (_) => GameView(
          url: url,
          platform: platform,
          locale: lang,
          device: (debugDevice ?? _SystemGameDevice.new)(instance),
          emit: page.emit,
          onClose: page.close,
          onGone: page.finish,
        ),
      );
      opened.route = route;
    } catch (error) {
      // Адрес страницы не собрался (хост с портом и т. п.): ничего не открыто.
      _log('PersonalizationGames.open($game): no page — $error', always: true);
      _cancelPending(ticket);
      return false;
    }
    _current = opened;
    _pending = null;
    _syncScreen();
    final Future<void> shown;
    try {
      shown = navigator.push(route);
    } catch (error) {
      _log(
        'PersonalizationGames.open($game): not shown — $error',
        always: true,
      );
      if (identical(_current, opened)) _current = null;
      _syncScreen();
      return false;
    }
    unawaited(shown.whenComplete(opened.finish));
    _log('game $game opened (${source.wire})');
    opened.emit('game_open', const <String, Object?>{});
    return true;
  }

  /// Закрыть открытую игру (событие `game_close`, колбэк закрытия).
  static void close() {
    _opening++;
    _pending = null;
    _current?.close();
    _syncScreen();
  }

  static String get _platform =>
      (debugPlatform ?? defaultTargetPlatform) == TargetPlatform.iOS
      ? 'ios'
      : 'android';

  static String get _lang =>
      PlatformDispatcher.instance.locale.languageCode.toLowerCase() == 'ru'
      ? 'ru'
      : 'en';

  static String _cdnHost(PersonalizationSdk sdk) {
    final own = StoriesApiV3.host(cdnHost ?? '');
    if (own != null) return own;
    final api =
        StoriesApiV3.host(
          PopupsV3Hooks.configOf(sdk.tracking)?.apiDomain ?? '',
        ) ??
        'api.rees46.ru';
    return api.startsWith('api.') ? 'cdn.${api.substring(4)}' : 'cdn.rees46.ru';
  }

  static String _apiHost(PersonalizationSdk sdk) =>
      StoriesApiV3.host(apiHost ?? '') ??
      StoriesApiV3.host(null) ??
      PopupsV3.appHostOf(sdk) ??
      'app.rees46.ru';

  static void _log(String message, {bool always = false}) {
    SdkLogs.log(
      always ? LogLevel.warning : LogLevel.debug,
      'games',
      message.split(' — ').first,
    );
    if (always) debugPrint('REES46 games: $message');
  }

  /// Тестам: забыть открытую игру и настройки.
  @visibleForTesting
  static void reset() {
    _current = null;
    _opening = 0;
    _pending = null;
    _settling = false;
    GameScreen.busy.value = false;
    GameScreen.covering.value = false;
    cdnHost = null;
    apiHost = null;
    debugDevice = null;
    debugPlatform = null;
  }
}

/// Игра SDK на экране — для попапов v3 (не публичное API).
abstract final class GameScreen {
  /// Игра открывается (ждёт `did`), открыта или уходит: оверлейные попапы v3 — по
  /// триггерам и ручные — ждут, пока станет `false`.
  static final ValueNotifier<bool> busy = ValueNotifier<bool>(false);

  /// Экран игры над приложением (до кадра, в котором его маршрут снят): показанные
  /// попапы v3 лежат под ним и не ловят касания.
  static final ValueNotifier<bool> covering = ValueNotifier<bool>(false);
}

class _OpenedGame {
  _OpenedGame(this.code, this.source, this.sourceId, this.onClose);

  final String code;
  final PersonalizationGameSource source;
  final Object? sourceId;
  final VoidCallback? onClose;
  _GameRoute? route;
  bool _closed = false;

  void emit(String type, Map<String, Object?> params) => emitSdkEvent(
    source: SdkEventSource.game,
    type: type,
    campaignId: code,
    params: <String, Object?>{
      'source': source.wire,
      'source_id': sourceId,
      ...params,
    },
  );

  /// Убрать экран игры и закончить.
  void close() {
    final route = this.route;
    if (route != null && route.isActive) {
      final navigator = route.navigator;
      if (navigator != null) {
        if (route.isCurrent) {
          navigator.pop();
        } else {
          navigator.removeRoute(route);
        }
      }
    }
    finish();
  }

  /// Экран игры ушёл — по любой причине: один раз `game_close` и колбэк.
  void finish() {
    if (_closed) return;
    _closed = true;
    if (identical(PersonalizationGames._current, this)) {
      PersonalizationGames._current = null;
      PersonalizationGames._syncScreen();
    }
    PersonalizationGames._log('game $code closed');
    emit('game_close', const <String, Object?>{});
    try {
      onClose?.call();
    } catch (error) {
      PersonalizationGames._log('game $code: onClose — $error', always: true);
    }
  }
}

/// Экран игры: непрозрачный, без анимации входа, закрывается системным «назад».
class _GameRoute extends PageRouteBuilder<void> {
  _GameRoute({required WidgetBuilder builder})
    : super(
        opaque: true,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => builder(context),
      );
}

/// Страница игры [url] во весь экран и её мост. Сообщения страницы приходят в канал
/// `R46GameAndroid` (`postMessage(String json)`) на обеих платформах: у
/// `webview_flutter` на iOS канал отдаёт объект сообщения строкой Dart, а не JSON, а
/// страница, у которой нет `webkit.messageHandlers.r46game`, шлёт в `R46GameAndroid`
/// JSON-строку. Ответы — `window.r46GameHost.receive(<json>)`. Переходы самой страницы
/// — только в пределах её хоста; внешние ссылки — сообщением `open_link`.
class GameView extends StatefulWidget {
  const GameView({
    super.key,
    required this.url,
    required this.platform,
    required this.locale,
    required this.device,
    required this.emit,
    required this.onClose,
    required this.onGone,
  });

  final Uri url;
  final String platform;
  final String locale;
  final GameDevice device;
  final void Function(String type, Map<String, Object?> params) emit;
  final VoidCallback onClose;
  final VoidCallback onGone;

  /// Канал сообщений страницы.
  static const String channel = 'R46GameAndroid';

  /// Возможности контейнера: ускорение не отдаётся (см. отчёт: нет источника без новой
  /// зависимости), механика показывает свою замену.
  static const GameCapabilities capabilities = (
    vibrate: true,
    share: true,
    openLink: true,
    motion: false,
  );

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView> {
  late final WebViewController _page;
  late final GameBridge _bridge;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _bridge = GameBridge(
      platform: widget.platform,
      locale: widget.locale,
      capabilities: GameView.capabilities,
      device: widget.device,
      send: _send,
      emit: widget.emit,
      onClose: widget.onClose,
      onReady: () {
        if (mounted && !_ready) setState(() => _ready = true);
      },
    );
    final host = widget.url.host;
    _page = WebViewController();
    unawaited(_setUp(host));
  }

  Future<void> _setUp(String host) async {
    try {
      await _page.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _page.setBackgroundColor(const Color(0xff000000));
      await _page.addJavaScriptChannel(
        GameView.channel,
        onMessageReceived: (message) => _bridge.receive(message.message),
      );
      await _page.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final own =
                uri != null &&
                (uri.scheme == 'about' ||
                    (uri.scheme == 'https' && uri.host == host));
            return own
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      );
      await _page.loadRequest(widget.url);
    } catch (error) {
      PersonalizationGames._log('game page not loaded — $error', always: true);
    }
  }

  void _send(Map<String, Object?> message) {
    _page.runJavaScript(gameReceiveScript(message)).catchError((Object error) {
      PersonalizationGames._log('message to the game — $error');
    });
  }

  @override
  void dispose() {
    widget.onGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ru = widget.locale == 'ru';
    return ColoredBox(
      color: const Color(0xff000000),
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: WebViewWidget(controller: _page)),
          // Своя кнопка страницы появляется с `ready`; эта — для страницы, которая не
          // загрузилась.
          if (!_ready)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              right: 8,
              child: Semantics(
                button: true,
                label: ru ? 'Закрыть' : 'Close',
                child: GestureDetector(
                  key: const ValueKey<String>('r46-game-close'),
                  onTap: widget.onClose,
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0x66000000),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '×',
                      style: TextStyle(
                        color: Color(0xffffffff),
                        fontSize: 28,
                        height: 1,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Устройство через SDK: вибрация — системная (длительность ОС), «Поделиться» и ссылки —
/// мостом SDK.
class _SystemGameDevice implements GameDevice {
  _SystemGameDevice(this.sdk);

  final PersonalizationSdk sdk;

  @override
  void vibrate(int ms) {
    unawaited(
      ms < 50 ? HapticFeedback.lightImpact() : HapticFeedback.vibrate(),
    );
  }

  @override
  void share(String text, String? url) {
    // iOS делится адресом (`URL`), Android — текстом.
    final ios =
        (PersonalizationGames.debugPlatform ?? defaultTargetPlatform) ==
        TargetPlatform.iOS;
    final content = ios
        ? (url ?? text.trim())
        : <String>[
            text.trim(),
            ?url,
          ].where((part) => part.isNotEmpty).join(' ');
    final view = PlatformDispatcher.instance.implicitView;
    final size = view == null
        ? Size.zero
        : view.physicalSize / view.devicePixelRatio;
    sdk
        .shareUrl(
          content,
          Rect.fromCenter(
            center: size.center(Offset.zero),
            width: 1,
            height: 1,
          ),
        )
        .catchError((Object error) {
          PersonalizationGames._log('game share — $error', always: true);
        });
  }

  @override
  void openLink(String url) {
    sdk.openUrl(url).catchError((Object error) {
      PersonalizationGames._log('game link — $error', always: true);
      return false;
    });
  }

  @override
  void subscribeMotion(void Function(double x, double y, double z) onMotion) {}
}
