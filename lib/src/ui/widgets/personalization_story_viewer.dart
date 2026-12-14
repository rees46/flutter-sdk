import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../games/games.dart';
import '../../events/sdk_events.dart';
import '../../personalization_sdk.dart';
import '../../stories/stories_response.dart';
import 'stories_api_v3.dart';
import 'stories_gif.dart';
import 'stories_gif_player.dart';
import 'stories_image.dart';
import 'stories_media_cache.dart';
import 'stories_playback.dart';
import 'stories_player_behavior.dart';
import 'stories_poll.dart';
import 'stories_polls_api.dart';
import 'stories_seen_store.dart';
import 'stories_slide_view.dart';
import 'stories_sound.dart';
import 'stories_support.dart';
import 'stories_v3_scope.dart';

/// Полноэкранный просмотр сторис: слайды по таймеру, листание, товары, ссылки.
///
/// Источник: Figma Mobile SDK UI Kit, страница Stories (1:32), фреймы Card/Story
/// (Product, Promo, Discount, Action, Slide, Text) 402×874. Как рисуется слайд — см.
/// [StorySlideView]; логика без UI — [StoriesPlayback].
///
/// Поведение (общие правила всех платформ):
/// - касание левой трети — назад, правой — вперёд, середина ничего не делает; в RTL края
///   меняются местами. Удержание от 200 мс — пауза, отпускание её снимает и никуда не
///   листает. Назад на первом слайде первой сторис перезапускает слайд — прогресс и видео
///   с нуля, без перезагрузки (у новой ленты, как в вебе, закрывает просмотр); вперёд на
///   последнем слайде последней — закрывает просмотр;
/// - свайп вбок листает сторис (у новой ленты свайп назад на первой сторис дальше 100,
///   как в вебе, закрывает просмотр, а вперёд на последней — отмечает её просмотренной и
///   закрывает); заход на сторис (просмотр слайда, трекинг `view`) — только когда страница
///   осела, подглядывание соседней не считается. Свайп вниз дальше 120 или быстрее 800 в
///   секунду закрывает (у новой ленты, как в вебе, — вверх или вниз дальше 100), иначе
///   слайд пружинит назад; пока тянут — пауза;
/// - раскрытая шторка товаров ставит паузу и блокирует листание; тап мимо неё и системное
///   «назад» её закрывают; смена слайда её сбрасывает;
/// - пауза и когда приложение свёрнуто или потеряло фокус, и когда просмотр закрыт другим
///   экраном, и по [paused] от хоста; время слайда в паузе не идёт;
/// - часы слайда стартуют, когда медиа готово; не загрузилось или не успело за 10 с — пауза
///   и кнопка [retryText]; видео ещё и само повторяет загрузку через 15 с. Оба отсчёта в
///   фоне и под другим экраном стоят и потом досчитывают остаток;
/// - видео длится по своей реальной длине, прогресс идёт за воспроизведением и стоит на
///   подгрузке; видео не ждёт загрузки целиком: играет по сети, пока кэш на диске
///   ([StoriesMediaCache]) заполняется в фоне, и из файла в следующий раз; следующий слайд
///   подгружается заранее. Звук выключен при первом открытии, выбор помнится до конца
///   процесса, кнопка громкости «вверх» включает звук ([StoriesSound]);
/// - GIF на фоне слайда (узнаётся по байтам) играет по своим задержкам, а слайд длится
///   время из админки или один круг GIF — что дольше. Стоит слайд — стоит и GIF на
///   текущем кадре; перезапуск и новый заход начинают его с первого кадра без новой
///   загрузки ([StoryGifPlayer]). Обложки, постеры и картинки товаров показывают первый
///   кадр. С картинками хоста ([imageProvider]) GIF рисует хост, слайд — время админки.
///
/// Трекинг через [sdk] с кодом [code]: `view` — на каждый слайд, ставший текущим на
/// осевшей странице; `click` — кнопка, товар карусели, копирование промокода. Id, которые
/// не целые положительные числа (`39_0`), не трекаются. С API v3 ещё `complete` (досмотрен
/// последний слайд сторис — таймером или тапом, не свайпом), `view_time` (ушли со слайда,
/// закрыли просмотр, приложение ушло в фон: мс на экране и процент показа) и `close`
/// (просмотр закрыт чем угодно). Все события с [sdk] получают и слушатели событий SDK
/// (`REES46.addEventListener`) — с любой лентой. Просмотренные слайды с [sdk]
/// запоминаются на устройстве по магазину ([StoriesSeenStore]); хосту о показе слайда
/// сообщает [onSlideShown].
///
/// Кнопки и товары карусели сначала закрывают просмотр, потом зовут [onLinkClick] /
/// [onProductClick]; не заданы — ссылку открывает система через SDK. Кнопка без ссылки
/// на медиа-слайде ничего не открывает и просмотр не закрывает — только `click`.
///
/// Открывается маршрутом [route] или встраивается как обычный виджет с [onClose].
class PersonalizationStoryViewer extends StatefulWidget {
  const PersonalizationStoryViewer({
    super.key,
    required this.stories,
    this.initialStory = 0,
    this.initialSlide,
    this.seen = const <String, Set<String>>{},
    this.code,
    this.sdk,
    this.paused,
    this.storyRequests,
    this.onSlideShown,
    this.onClose,
    this.onLinkClick,
    this.onProductClick,
    this.onPromoCopied,
    this.productButtonText = 'More info',
    this.promoCaption = 'Promo code',
    this.promoCopiedText = 'Copied',
    this.showProductsText = 'Used products',
    this.hideProductsText = 'Hide products',
    this.retryText = 'Retry',
    this.closeLabel = 'Close',
    this.soundOnLabel = 'Sound on',
    this.soundOffLabel = 'Sound off',
    this.imageProvider,
    this.iconBuilder,
    this.settings = const StoriesSettings(),
    this.likeLabel = 'Like',
    this.dislikeLabel = 'Dislike',
    this.saveLabel = 'Save',
    this.onFavoriteChanged,
  });

  /// Сторис блока; сторис без слайдов пропускаются.
  final List<Story> stories;

  /// С какой сторис начать — индекс в [stories].
  final int initialStory;

  /// Слайд начальной сторис в обход правила «первый непросмотренный»; `null` — по
  /// правилам. Так ссылка «Поделиться» открывает свой слайд. У новой ленты — только слайд
  /// первого открытия: дальше сторис открывается по её правилам.
  final int? initialSlide;

  /// Уже просмотренные слайды: id слайдов по id сторис. По ним выбирается стартовый слайд
  /// сторис (первый непросмотренный). С [sdk] к ним добавляется сохранённое на устройстве.
  final Map<String, Set<String>> seen;

  /// Код блока для трекинга.
  final String? code;

  /// Инстанс для трекинга, хранения просмотренного и системных ссылок; `null` — без них.
  final PersonalizationSdk? sdk;

  /// Пауза от хоста: пока `true`, слайд стоит.
  final ValueListenable<bool>? paused;

  /// Просьбы хоста перелистнуть открытый просмотр на сторис — индекс в [stories].
  /// Сторис без слайдов и текущая просьбы пропускают.
  final Stream<int>? storyRequests;

  /// Слайд [slideIndex] сторис [story] стал текущим.
  final void Function(Story story, int slideIndex)? onSlideShown;

  /// Закрыть просмотр; не задан — `Navigator.maybePop`.
  final VoidCallback? onClose;

  /// Ссылка кнопки; не задан — ссылку открывает система.
  final ValueChanged<String>? onLinkClick;

  /// Товар: кнопка товарного слайда без своей ссылки (или [productButtonText]) или
  /// карусель; картинка товара не нажимается. Не задан — открывается ссылка товара.
  final ValueChanged<StoryProduct>? onProductClick;

  /// Промокод скопирован.
  final ValueChanged<String>? onPromoCopied;

  /// Подпись кнопки товарного слайда старой ленты, когда у слайда своих кнопок нет; у
  /// новой ленты, как в вебе, такой кнопки нет.
  final String productButtonText;

  /// Подпись над промокодом, когда в админке у товара нет своей.
  final String promoCaption;

  /// Текст тоста после копирования промокода; тост всегда сверху.
  final String promoCopiedText;

  /// Подписи переключателя товаров, когда их не прислал сервер.
  final String showProductsText;
  final String hideProductsText;

  /// Подпись кнопки повтора загрузки медиа.
  final String retryText;

  /// Подписи для скринридера: крестик и кнопка звука — её текущее состояние (звук
  /// включён / выключен).
  final String closeLabel;
  final String soundOnLabel;
  final String soundOffLabel;

  /// Картинка по адресу; не задан — загрузчик SDK ([PersonalizationStoryImageProvider]).
  final PersonalizationStoryImageProvider? imageProvider;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Тема блока API v3 ([StoriesBlock.settings]): кнопки плеера «Нравится», «Не
  /// нравится», «Сохранить» и их цвета. Кнопки — только с лентой API v3 ([sdk], [code]
  /// и хост API v3): нажатие меняет [Story.reaction] / [Story.favorite] сразу и шлёт
  /// `like` / `dislike` / `unlike` (повторное нажатие снимает реакцию, другая —
  /// переключает) или `favorite` / `unfavorite` со слайдом на экране.
  final StoriesSettings settings;

  /// Подписи кнопок плеера для скринридера.
  final String likeLabel;
  final String dislikeLabel;
  final String saveLabel;

  /// Кнопкой «Сохранить» сторис [story] сохранили ([favorite] `true`) или убрали из
  /// сохранённых — лента пересчитывает папку «Сохранённые».
  final void Function(Story story, bool favorite)? onFavoriteChanged;

  /// Маршрут просмотра: во весь экран, с появлением. Непрозрачен только сам просмотр —
  /// при свайпе вниз под ним виден экран хоста.
  static Route<void> route(Widget viewer) => PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, animation, secondaryAnimation) => viewer,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );

  @override
  State<PersonalizationStoryViewer> createState() =>
      _PersonalizationStoryViewerState();
}

// Режим API v3 — [StoriesV3Scope] над просмотром (его ставит шлюз v3), без него —
// глобальный хост [StoriesApiV3.domain]:
// - события уходят из Dart на v3 — и у слайдов с id не числом тоже ([StoriesApiV3]);
// - «Поделиться» — с `sdk` и `code`: у слайда со ссылкой ([storySlideShareUrl]) в шапке
//   кнопка. Нажатие — пауза, событие `share` и системное окно с ссылкой; закрыли окно —
//   пауза снята, слайд идёт дальше, если шёл;
// - опросы слайдов (мини-опросы, NPS, CSAT, CES): ответы уходят через транспорт режима,
//   без него — на хост API v3 просмотра ([StoriesPollsApi], нужен `sdk`); нет ни того ни
//   другого — опросы не рисуются. Свой транспорт рисует их и без API v3. Пока карточку
//   держат пальцем, в фокусе её поле или идёт отправка — пауза; касания карточки слайд не
//   листают. Ответы опросов и виджетов слайда помнятся на устройстве по did 90 дней
//   ([StoryPollStore]).
class _PersonalizationStoryViewerState extends State<PersonalizationStoryViewer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final StoriesPlayback _playback = StoriesPlayback(
    stories: widget.stories,
    initialStory: widget.initialStory,
    initialSlide: widget.initialSlide,
    seen: _initialSeen(),
    // Новая лента — стартовый слайд и просмотренность по серверу, как в вебе. Режим —
    // без подписки: создаётся до didChangeDependencies.
    serverStart:
        StoriesApiV3.host(StoriesV3Scope.peek(context)?.apiV3Domain) != null,
  );
  late final PageController _pages = PageController(
    initialPage: _playback.storyIndex,
  );
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  /// Доля прошедшего времени слайда — для прогресса; перестраивает только шапку.
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  /// Время слайда для анимаций появления элементов: идёт вместе с [_progress].
  final ValueNotifier<Duration> _clock = ValueNotifier<Duration>(Duration.zero);

  /// Показать прогресс и время слайда машины.
  void _showProgress() {
    _progress.value = _playback.progress;
    _clock.value = _playback.elapsed;
  }

  /// Насколько просмотр стянут вниз; перестраивает только сдвиг, не страницы.
  final ValueNotifier<double> _drag = ValueNotifier<double>(0);

  StreamSubscription<int>? _requests;

  /// Звук этого просмотра: у новой ленты — свой, у старой — общий процесса.
  ValueNotifier<bool> get _sound =>
      StoriesSound.instance.of(v3: _playback.serverStart);

  /// Выбор кнопки звука магазина взят с устройства (новая лента).
  Future<void> _soundRestored = Future<void>.value();
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _videoPlaying = false;

  /// GIF фона текущего слайда; кадр у него есть — когда готов.
  StoryGifPlayer? _gif;

  /// 10 с на готовность медиа и 15 с до самоповтора видео; в фоне замирают.
  StoriesTimer? _timeout;
  StoriesTimer? _autoRetry;
  bool _closing = false;

  /// Открыто окно «Поделиться»: второе не открывается.
  bool _sharing = false;

  // Режим API v3 над просмотром; `null` — его нет.
  StoriesV3Options? _v3;

  /// Время на слайде: `view_time`, когда со слайда ушли, закрыли плеер или приложение
  /// ушло в фон.
  late final StoriesViewTimer _viewTime = StoriesViewTimer(
    (story, slide, duration, progress) => _report(
      StoriesV3Event.viewTime,
      story,
      slide,
      <String, Object>{'duration': duration, 'progress': progress},
    ),
  );

  static const Duration _turn = Duration(milliseconds: 300);
  static const Duration _readyTimeout = Duration(seconds: 10);
  static const Duration _videoRetry = Duration(seconds: 15);
  static const double _closeDistance = 120;
  static const double _closeVelocity = 800;

  Map<String, Set<String>> _initialSeen() {
    final sdk = widget.sdk;
    final stored = sdk == null
        ? const <String, Set<String>>{}
        : StoriesSeenStore.instance.seen(sdk);
    return <String, Set<String>>{
      for (final entry in stored.entries) entry.key: entry.value,
      for (final entry in widget.seen.entries)
        entry.key: <String>{...?stored[entry.key], ...entry.value},
    };
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StoriesSound.instance.attach(v3: _playback.serverStart);
    // Новая лента, как веб, берёт выбор кнопки звука с устройства — свой у магазина.
    if (_playback.serverStart && _shopId.isNotEmpty) {
      _soundRestored = StoriesSound.instance.restore(_shopId);
    }
    _sound.addListener(_onMuted);
    storyStateChanges.addListener(_onStoryState);
    widget.paused?.addListener(_onHostPause);
    _onHostPause();
    _requests = widget.storyRequests?.listen(_onStoryRequest);
    _onLifecycle(WidgetsBinding.instance.lifecycleState);
    // Первая страница осела сразу: заход после кадра — загрузка картинки читает контекст.
    // Показать нечего (у новой ленты все сторис с начальной досмотрены) — просмотр
    // закрывается, пустым он не стоит.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _playback.isEmpty ? _close() : _settled(_playback.storyIndex);
    });
  }

  @override
  void didUpdateWidget(PersonalizationStoryViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) {
      oldWidget.paused?.removeListener(_onHostPause);
      widget.paused?.addListener(_onHostPause);
      _onHostPause();
    }
    if (oldWidget.storyRequests != widget.storyRequests) {
      _requests?.cancel();
      _requests = widget.storyRequests?.listen(_onStoryRequest);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // До первого захода: initState его откладывает на после кадра.
    _v3 = StoriesV3Scope.of(context);
    // Просмотр закрыт непрозрачным экраном — навигатор глушит тикеры его поддерева.
    _setPaused(
      StoriesPauseReason.covered,
      !TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _onLifecycle(state);

  void _onLifecycle(AppLifecycleState? state) {
    // Ушли в фон — `view_time` сразу, вернулись — слайд считается заново.
    switch (state) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _viewTime.suspend();
      case AppLifecycleState.resumed:
        _viewTime.resume();
      case AppLifecycleState.inactive || null:
        break;
    }
    _setPaused(
      StoriesPauseReason.background,
      state != null && state != AppLifecycleState.resumed,
    );
  }

  void _onHostPause() =>
      _setPaused(StoriesPauseReason.host, widget.paused?.value ?? false);

  @override
  void dispose() {
    // Закрыли не сам просмотр (системное «назад», маршрут убрали) — `close` здесь.
    _closed();
    WidgetsBinding.instance.removeObserver(this);
    widget.paused?.removeListener(_onHostPause);
    _requests?.cancel();
    _sound.removeListener(_onMuted);
    storyStateChanges.removeListener(_onStoryState);
    _timeout?.cancel();
    _autoRetry?.cancel();
    _widgetGoto?.cancel();
    _ticker.dispose();
    _disposeVideo();
    _disposeGif();
    StoriesSound.instance.detach(v3: _playback.serverStart);
    _pages.dispose();
    _progress.dispose();
    _clock.dispose();
    _drag.dispose();
    super.dispose();
  }

  /// Поставить или снять паузу [reason]; часы и видео меняются только на переходе.
  void _setPaused(StoriesPauseReason reason, bool paused) {
    final changed = paused ? _playback.pause(reason) : _playback.resume(reason);
    if (reason == StoriesPauseReason.background ||
        reason == StoriesPauseReason.covered) {
      _freezeTimers();
    }
    if (changed) _sync();
  }

  /// Просмотра не видно: приложение в фоне или сверху другой экран.
  bool get _hidden =>
      _playback.pausedBy(StoriesPauseReason.background) ||
      _playback.pausedBy(StoriesPauseReason.covered);

  /// Пока просмотра не видно, таймеры готовности и самоповтора стоят; потом
  /// досчитывают остаток.
  void _freezeTimers() {
    for (final timer in <StoriesTimer?>[_timeout, _autoRetry]) {
      if (timer == null) continue;
      _hidden ? timer.freeze() : timer.resume();
    }
    final watch = _watch;
    if (watch != null) _hidden ? watch.freeze() : watch.resume();
  }

  StoriesTimer _timer(Duration duration, void Function() onFire) =>
      StoriesTimer(duration, onFire, frozen: _hidden);

  /// Часы и видео идут, только пока слайд не стоит. Вызывается на переходах, не на кадре.
  void _sync() {
    final running = _playback.running;
    if (running && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!running && _ticker.isActive) {
      _ticker.stop();
    }
    final video = _video;
    if (video == null || !_videoReady || running == _videoPlaying) return;
    _videoPlaying = running;
    running ? video.play() : video.pause();
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastTick;
    _lastTick = elapsed;
    final video = _video?.value;
    // У видео время идёт, только пока оно играет, а не подгружается.
    if (_playback.followsVideo &&
        (video == null || !video.isPlaying || video.isBuffering)) {
      return;
    }
    // GIF идёт теми же шагами, что часы слайда: стоят часы — стоит и он.
    _gif?.advance(
      delta > StoriesPlayback.maxTick ? StoriesPlayback.maxTick : delta,
    );
    final ended = _playback.tick(delta);
    _showProgress();
    if (ended) _step(_forward());
  }

  // --- Навигация ----------------------------------------------------------------------

  /// Страница осела на [index]: заход на сторис, просто конец листания или — у новой
  /// ленты на сторис, которую не открыть, — листание дальше или закрытие.
  void _settled(int index) {
    switch (_playback.settle(index)) {
      case StoriesStep.slide:
        _entered();
      case StoriesStep.none:
        _sync();
      case final step:
        // Не посреди уведомления прокрутки: листание и закрытие — следом.
        scheduleMicrotask(() {
          if (mounted) _step(step);
        });
    }
    setState(() {});
  }

  /// Исполнить шаг машины.
  void _step(StoriesStep step) {
    switch (step) {
      case StoriesStep.none:
        return;
      case StoriesStep.slide:
        _entered();
      case StoriesStep.restart:
        // Тот же заход: медиа не перезагружается, `view` не повторяется. Только у старой
        // ленты: новая, как веб, здесь закрывает просмотр.
        _showProgress();
        if (_videoReady) _video?.seekTo(Duration.zero);
        _gif?.restart();
      case StoriesStep.turn:
        _sync();
        final target = _playback.turnTarget!;
        if (_pages.hasClients) {
          _pages.animateToPage(
            target,
            duration: _turn,
            curve: Curves.easeInOut,
          );
        } else {
          _settled(target);
        }
      case StoriesStep.close:
        _close();
    }
    if (mounted) setState(() {});
  }

  /// Хост просит сторис [index] исходного списка: листаем к ней, шторка сворачивается.
  void _onStoryRequest(int index) {
    if (_closing || index < 0 || index >= widget.stories.length) return;
    final target = _playback.stories.indexOf(widget.stories[index]);
    if (target >= 0) _step(_playback.turnTo(target));
  }

  /// Плеер закрыт — чем угодно: крестик, свайп, «назад», конец ленты, другая ссылка:
  /// `view_time` слайда на экране и `close` с ним, один раз.
  void _closed() {
    if (_closeReported || !_playback.entered || _playback.isEmpty) return;
    _closeReported = true;
    _viewTime.stop();
    _report(StoriesV3Event.close, _playback.story, _playback.slide);
  }

  bool _closeReported = false;

  void _close() {
    if (_closing) return;
    _closing = true;
    _closed();
    _ticker.stop();
    _video?.pause();
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
      return;
    }
    // Не maybePop: при раскрытой шторке PopScope держит маршрут, а закрыть просмотр
    // нужно и из карусели товаров.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  /// Закрыть просмотр, потом [action] — переход по ссылке или к товару.
  void _closeThen(VoidCallback action) {
    _close();
    action();
  }

  /// Новый заход на слайд: прогресс с нуля, медиа, просмотренное, трекинг, хост.
  void _entered() {
    // Заход снимает паузу опросов: карточки прошлого слайда её больше не держат.
    _pollHolds.clear();
    final story = _playback.story;
    final slide = _playback.slide;
    // Прежний слайд — `view_time` с его прогрессом: он ещё не сброшен.
    _viewTime.start(story, slide, () => _progress.value);
    final index = _playback.slideIndex;
    final generation = _playback.generation;
    _showProgress();
    _load(generation);
    final sdk = widget.sdk;
    if (sdk != null) {
      // Новой ленте просмотренное устройства не нужно: её ведёт сервер.
      if (!_playback.serverStart) {
        StoriesSeenStore.instance.mark(sdk, story.id, slide.id);
      }
      _emit('view', story, slide);
      if (_v3Code != null) {
        _trackV3(StoriesV3Event.view, story, slide);
      } else if (storyTrackableId(story.id) && storyTrackableId(slide.id)) {
        sdk.tracking
            .storyView(story.id, slide.id, code: widget.code)
            .catchError((Object error) {
              debugPrint('PersonalizationStoryViewer: storyView — $error');
            });
      }
    }
    // Хосту — после кадра: заход бывает посреди сборки, а хост в ответ перестраивает
    // свой экран под маршрутом.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _playback.generation) {
        widget.onSlideShown?.call(story, index);
      }
    });
  }

  /// `click` слайда: [url] — ссылка, по которой идёт переход, [productId] — товар;
  /// слушателям событий SDK — с ними.
  void _clicked({String? url, String? productId}) {
    final sdk = widget.sdk;
    final story = _playback.story;
    final slide = _playback.slide;
    if (sdk != null) {
      _emit('click', story, slide, <String, Object?>{
        'url': url,
        'product_id': productId,
      });
    }
    if (sdk != null && _v3Code != null) {
      return _trackV3(StoriesV3Event.click, story, slide);
    }
    if (sdk == null ||
        !storyTrackableId(story.id) ||
        !storyTrackableId(slide.id)) {
      return;
    }
    sdk.tracking.storyClick(story.id, slide.id, code: widget.code).catchError((
      Object error,
    ) {
      debugPrint('PersonalizationStoryViewer: storyClick — $error');
    });
  }

  // Хост API v3 просмотра: режима над ним, без него — глобальный; `null` — старый API.
  String? get _v3Host => StoriesApiV3.host(_v3?.apiV3Domain);

  // Сторис новой ленты: правила веба — медиа по типу слайда, кнопка без ссылки ничего не
  // открывает, копирование промокода без `click`, шапка `header`.
  bool get _byType => _v3Host != null;

  StoryMedia _mediaOf(StorySlide slide) => storyMediaOf(slide, byType: _byType);

  // Код блока для событий v3: у просмотра есть хост API v3, SDK и код; иначе `null` —
  // старый трекинг через мост.
  String? get _v3Code {
    final code = widget.code;
    if (_v3Host == null || widget.sdk == null) return null;
    return code == null || code.isEmpty ? null : code;
  }

  /// Вперёд по таймеру или тапу. С последнего слайда сторис — досмотр: `complete` с
  /// её последним слайдом, как в вебе. Свайп на следующую сторис — не досмотр. Просмотр
  /// уже закрывается — никуда: досмотр уже ушёл.
  StoriesStep _forward() {
    if (_closing) return StoriesStep.none;
    final story = _playback.story;
    final last = _playback.atLastSlide;
    final step = _playback.next();
    if (last && step != StoriesStep.none) {
      _report(StoriesV3Event.complete, story, story.slides.last);
    }
    return step;
  }

  /// Событие [event], которое знает только API v3 (`preview_click`, `complete`, `close`,
  /// `view_time`…): слушателям событий SDK — с любой лентой, на сервер — с API v3.
  void _report(
    StoriesV3Event event,
    Story story,
    StorySlide slide, [
    Map<String, Object> fields = const <String, Object>{},
  ]) {
    final sdk = widget.sdk;
    if (sdk == null) return;
    unawaited(
      StoriesApiV3.report(
        sdk,
        _v3Code == null ? null : _v3Host,
        code: widget.code ?? '',
        event: event,
        storyId: story.id,
        slideId: slide.id,
        fields: fields,
      ),
    );
  }

  /// Событие [event] (внутреннее имя API) слайда [slide] — слушателям событий SDK
  /// (`REES46.addEventListener`), с любой лентой, как в вебе.
  void _emit(
    String event,
    Story story,
    StorySlide slide, [
    Map<String, Object?> params = const <String, Object?>{},
  ]) => emitSdkEvent(
    source: SdkEventSource.stories,
    type: storiesEventType(event),
    blockId: widget.code,
    campaignId: story.id,
    slideId: slide.id,
    params: params,
  );

  void _trackV3(StoriesV3Event event, Story story, StorySlide slide) {
    final sdk = widget.sdk;
    final code = _v3Code;
    final host = _v3Host;
    if (sdk == null || code == null || host == null) return;
    unawaited(
      StoriesApiV3.track(
        sdk,
        host,
        code: code,
        event: event,
        storyId: story.id,
        slideId: slide.id,
      ),
    );
  }

  // --- Виджеты слайда ---------------------------------------------------------------

  /// Пауза перед переходом по `goto_slide_id`: виден выбранный вариант, с долями — и
  /// они, как в вебе.
  static const Duration widgetGotoDelay = Duration(milliseconds: 400);
  static const Duration widgetGotoResultsDelay = Duration(milliseconds: 1500);

  Timer? _widgetGoto;

  /// Отправка ответов виджетов слайда [slide] кампании [story]: только с лентой API v3
  /// (хост, SDK и код блока); иначе `null` — виджеты не рисуются.
  Future<StoryWidgetReply> Function(StoryWidgetElement, StoryWidgetAnswer)?
  _widgetSend(Story story, StorySlide slide) {
    final sdk = widget.sdk;
    final code = _v3Code;
    final host = _v3Host;
    if (sdk == null || code == null || host == null) return null;
    return (element, params) => StoriesApiV3.answerWidget(
      sdk,
      host,
      code: code,
      storyId: story.id,
      slideId: slide.id,
      widgetId: element.uniqid,
      optionIds: params.optionIds.isEmpty ? null : params.optionIds,
      value: params.value,
      text: params.text,
    );
  }

  /// Сервер принял ответ виджета слайда [slide] (заход [generation]): баллы кампании,
  /// `widget_answer` слушателям (не у прежнего ответа с `409`) и переход по
  /// `goto_slide_id` — через [widgetGotoDelay], при долях — [widgetGotoResultsDelay],
  /// если зритель ещё на этом слайде.
  void Function(StoryWidgetElement, StoryWidgetReply, StoryWidgetAnswer?)
  _widgetAnswered(Story story, StorySlide slide, int generation) =>
      (element, reply, params) {
        final score = reply.widgetScore;
        if (score != null) storyWidgetScoreRemember(story, score);
        if (params != null && widget.sdk != null) {
          final answer = reply.answer != null && reply.answer!.isNotEmpty
              ? reply.answer!
              : params;
          _emit('widget_answer', story, slide, <String, Object?>{
            'widget_type': element.widgetType,
            'widget_id': element.uniqid,
            'option_ids': answer.optionIds.isEmpty ? null : answer.optionIds,
            'value': answer.value,
            'text': answer.text,
            'score': reply.score,
          });
        }
        final target = storyWidgetGotoOf(element, reply, params);
        if (target == null) return;
        _widgetGoto?.cancel();
        _widgetGoto = Timer(
          element.showResults && reply.results != null
              ? widgetGotoResultsDelay
              : widgetGotoDelay,
          () {
            if (!mounted || _closing || _playback.generation != generation) {
              return;
            }
            _step(_playback.goToSlide(target));
          },
        );
      };

  StoriesPollsApi? _pollsApi;

  /// Карточки опросов, которые держат слайд: их может быть несколько на слайде.
  final Set<Object> _pollHolds = <Object>{};

  void _pollHold(Object card, bool held) {
    held ? _pollHolds.add(card) : _pollHolds.remove(card);
    if (mounted) _setPaused(StoriesPauseReason.poll, _pollHolds.isNotEmpty);
  }

  // Куда отправлять ответы опросов: транспорт режима v3, иначе HTTP API v3 хоста
  // просмотра; без транспорта, API v3 или [PersonalizationStoryViewer.sdk] — `null`,
  // опросы не рисуются.
  StoryPollsTransport? get _polls {
    final transport = _pollsTransport;
    if (transport == null) return null;
    // Принятые сервером ответы — слушателям событий SDK (`widget_answer`).
    final events = _pollsEvents;
    if (events != null && events.transport == transport) return events;
    return _pollsEvents = StoryPollAnswerEvents(
      transport,
      code: widget.code ?? '',
    );
  }

  StoryPollAnswerEvents? _pollsEvents;

  StoryPollsTransport? get _pollsTransport {
    final own = _v3?.pollsTransport;
    if (own != null) return own;
    final host = _v3Host;
    final sdk = widget.sdk;
    if (host == null || sdk == null) return null;
    final api = _pollsApi;
    if (api != null && api.sdk == sdk && api.host == host) return api;
    return _pollsApi = StoriesPollsApi(sdk, host);
  }

  /// «Поделиться»: своя пауза, `share` сразу, до результата, системное окно; закрыли —
  /// пауза снята (остальные причины паузы держат слайд, как держали).
  void _share(String url, Rect anchor) {
    final sdk = widget.sdk;
    if (sdk == null || _sharing || _closing) return;
    _sharing = true;
    _setPaused(StoriesPauseReason.share, true);
    _emit('share', _playback.story, _playback.slide);
    _trackV3(StoriesV3Event.share, _playback.story, _playback.slide);
    sdk
        .shareUrl(_shareLink(url), anchor)
        .catchError((Object error) {
          debugPrint('PersonalizationStoryViewer: share $url — $error');
        })
        .whenComplete(() {
          _sharing = false;
          if (mounted) _setPaused(StoriesPauseReason.share, false);
        });
  }

  // Ссылка для окна «Поделиться» после `shareUrlTransform` режима v3; он упал — ссылка
  // как есть.
  String _shareLink(String url) {
    final transform = _v3?.shareUrlTransform;
    if (transform == null) return url;
    try {
      return transform(url);
    } catch (error) {
      debugPrint('PersonalizationStoryViewer: shareUrlTransform — $error');
      return url;
    }
  }

  // --- Медиа --------------------------------------------------------------------------

  /// Загрузка медиа захода [generation]. Готово — часы пошли; ошибка или 10 с без
  /// готовности — пауза и «Повторить». Ответы прошлых заходов отбрасываются.
  void _load(int generation) {
    _timeout?.cancel();
    _autoRetry?.cancel();
    _disposeVideo();
    _disposeGif();
    _sync();
    final slide = _playback.slide;
    // Новая лента решает медиа по типу: у слайда без адреса грузить нечего.
    if (slide.background.trim().isEmpty) return _ready(generation);
    switch (_mediaOf(slide)) {
      case StoryMedia.none:
        _ready(generation);
      case StoryMedia.image:
        _timeout = _timer(_readyTimeout, () => _failed(generation));
        _loadImage(slide.background, generation);
      case StoryMedia.video:
        if (_usePoster(slide)) return _showPoster(generation);
        // Видео, которое можно заменить постером, сторожит наблюдение за стартом: его
        // 10 с вместо таймаута готовности.
        if (!_posterAllowed(slide)) {
          _timeout = _timer(_readyTimeout, () => _failed(generation));
        }
        _loadVideo(slide.background, generation);
    }
  }

  // --- Медленная сеть (тема `slow_network_video`) -------------------------------------

  /// Сеть медленная в этом открытии плеера: платформа так сказала или данные видео не
  /// пришли 3 с. Видео-слайды дальше — сразу постером; закрыли плеер — забыто.
  bool _slowNetwork = false;

  /// Ответ платформы о медленной сети — один раз на открытие плеера.
  Future<bool>? _knownSlow;

  /// Слайды, которые в этом открытии уже показаны постером (видео не стартовало за 10 с).
  final Set<StorySlide> _posterSlides = Set<StorySlide>.identity();

  /// Наблюдение за стартом видео текущего захода.
  StoriesVideoWatch? _watch;

  /// Отписка наблюдения от байтов кэша и буфера плеера текущего видео. Видео убрали до
  /// готовности (закрыли, постер) — его `initialize` может не кончиться никогда, и
  /// отписывает [_disposeVideo].
  VoidCallback? _videoUnlisten;

  void _stopVideoData() {
    final unlisten = _videoUnlisten;
    _videoUnlisten = null;
    unlisten?.call();
  }

  /// Видео-слайд новой ленты, который тема разрешает показать постером.
  bool _posterAllowed(StorySlide slide) =>
      _byType && storiesPosterAllowed(widget.settings, slide);

  /// Видео-слайд показывается постером сразу.
  bool _usePoster(StorySlide slide) =>
      _posterAllowed(slide) && (_slowNetwork || _posterSlides.contains(slide));

  /// Постер вместо видео: картинка `preview`, время слайда — из админки.
  void _showPoster(int generation) {
    if (!_current(generation)) return;
    _timeout?.cancel();
    _timeout = _timer(_readyTimeout, () => _failed(generation));
    _loadImage(_playback.slide.preview, generation);
    setState(() {});
  }

  /// Видео захода [generation] не стартовало: постер. [noData] — данные не шли вовсе,
  /// сеть медленная: следующие видео — сразу постером.
  void _giveUpVideo(int generation, String url, bool noData) {
    if (!_current(generation)) return;
    if (noData) _slowNetwork = true;
    _posterSlides.add(_playback.slide);
    StoriesMediaCache.instance.cancel(url);
    _disposeVideo();
    _showPoster(generation);
  }

  /// Картинка хоста — как есть, время слайда из админки. Своя — байты один раз: GIF
  /// играет [StoryGifPlayer] (готов с первым кадром, слайд не короче круга), прочее —
  /// фото как у [NetworkImage].
  Future<void> _loadImage(String url, int generation) async {
    final custom = widget.imageProvider;
    if (custom != null) return _precache(custom(url), generation);
    try {
      final bytes = await StoriesImageBytes.instance.load(url, keep: true);
      if (!_current(generation)) return;
      final gif = StoryGif.parse(bytes);
      if (gif == null) return _precache(StoryImage(url), generation);
      final player = StoryGifPlayer(bytes, gif, limit: _slideLimit());
      _gif = player;
      await player.start();
      if (!_current(generation) || _gif != player) return;
      _playback.useGifLoop(gif.loop);
      _ready(generation);
    } catch (error) {
      debugPrint('PersonalizationStoryViewer: image $url — $error');
      _failed(generation);
    }
  }

  void _precache(ImageProvider image, int generation) {
    var failed = false;
    precacheImage(
      image,
      context,
      onError: (_, _) => failed = true,
    ).then((_) => failed ? _failed(generation) : _ready(generation));
  }

  /// Площадь слайда в пикселях: больше неё кадры GIF не держатся. Слайд — во весь экран.
  Size? _slideLimit() {
    final size = View.maybeOf(context)?.physicalSize;
    return size == null || size.isEmpty ? null : size;
  }

  void _disposeGif() {
    _gif?.dispose();
    _gif = null;
  }

  /// Видео из кэша, а нет файла — сразу по сети, пока кэш заполняется в фоне: загрузка
  /// целиком не ждётся. Готово — когда плеер готов играть.
  /// Новая лента: у видео живого слайда есть звук (или его не прочитать) — кнопка звука.
  bool _videoSound = false;

  /// Звук видео захода [generation]: из файла кэша [file], а не было его — из файла, если
  /// кэш уже заполнился, иначе по адресу [url]. Кнопки звука новой ленты нет, только
  /// когда платформа подтвердила, что дорожки звука нет; не прочитать или не успели за
  /// [StoriesSound.probeTimeout] — кнопка есть.
  Future<void> _probeSound(String url, String? file, int generation) async {
    var source = file;
    if (source == null) {
      try {
        source = (await StoriesMediaCache.instance.cached(url))?.path;
      } catch (_) {
        // Кэша нет — по адресу.
      }
    }
    if (!_current(generation)) return;
    final sound = await StoriesSound.instance.hasAudio(source ?? url);
    if (!_current(generation) || _videoSound == (sound ?? true)) return;
    setState(() => _videoSound = sound ?? true);
  }

  Future<void> _loadVideo(String url, int generation) async {
    VideoPlayerController? video;
    try {
      final slide = _playback.slide;
      final watched = _posterAllowed(slide);
      if (watched) {
        // Платформа знает, что сеть медленная (экономия трафика, 2G): видео не грузится.
        if (await (_knownSlow ??= StoriesNetwork.isSlow())) _slowNetwork = true;
        if (!_current(generation)) return;
        if (_slowNetwork) return _showPoster(generation);
      }
      await StoriesSound.instance.beforeVideo();
      final cache = StoriesMediaCache.instance;
      final file = await cache.cached(url);
      if (!_current(generation)) return;
      final options = VideoPlayerOptions(mixWithOthers: true);
      video = file != null
          ? VideoPlayerController.file(file, videoPlayerOptions: options)
          : VideoPlayerController.networkUrl(
              Uri.parse(url),
              videoPlayerOptions: options,
            );
      _video = video;
      if (watched) {
        final watch = _watch = StoriesVideoWatch(
          (noData) => _giveUpVideo(generation, url, noData),
          timer: _timer,
        );
        // Данные видео: байты загрузки в кэш и буфер плеера.
        final remove = cache.onData(url, watch.data);
        var buffered = Duration.zero;
        final player = video;
        void onBuffer() {
          final ranges = player.value.buffered;
          final end = ranges.isEmpty ? Duration.zero : ranges.last.end;
          if (end > buffered) {
            buffered = end;
            watch.data();
          }
        }

        player.addListener(onBuffer);
        _videoUnlisten = () {
          remove();
          player.removeListener(onBuffer);
        };
      }
      if (file == null) cache.fill(url);
      await video.initialize();
      // Видео уже убрали — его отписал [_disposeVideo].
      if (_video != video) return;
      _stopVideoData();
      if (!_current(generation)) return;
      // Видео готово играть — наблюдение кончилось.
      _watch?.stop();
      await video.setLooping(false);
      await _soundRestored;
      if (!_current(generation) || _video != video) return;
      await video.setVolume(_sound.value ? 0 : 1);
      await StoriesSound.instance.afterVideo();
      if (!_current(generation) || _video != video) return;
      video.addListener(_onVideo);
      _playback.useVideoDuration(video.value.duration);
      _videoReady = true;
      _videoPlaying = false;
      if (_byType) unawaited(_probeSound(url, file?.path, generation));
      _ready(generation);
    } catch (error) {
      // Видео уже заменили постером (или другим заходом) — его ошибка не наша.
      if (video != null && _video != video) return;
      if (video != null) _stopVideoData();
      debugPrint('PersonalizationStoryViewer: video $url — $error');
      _watch?.stop();
      _failed(generation);
    }
  }

  bool _current(int generation) =>
      mounted && generation == _playback.generation;

  void _ready(int generation) {
    if (!_current(generation) || _playback.pausedBy(StoriesPauseReason.error)) {
      return;
    }
    _timeout?.cancel();
    _playback.mediaReady(generation);
    _sync();
    _preloadNext();
    setState(() {});
  }

  void _failed(int generation) {
    if (!_current(generation)) return;
    _timeout?.cancel();
    _playback.mediaFailed(generation);
    _sync();
    if (_mediaOf(_playback.slide) == StoryMedia.video) {
      // Видео повторяет загрузку и само.
      _autoRetry?.cancel();
      _autoRetry = _timer(_videoRetry, _retry);
    }
    setState(() {});
  }

  void _retry() {
    final slide = _playback.slide;
    if (_mediaOf(slide) == StoryMedia.image) {
      storyImage(slide.background, widget.imageProvider)?.evict();
      StoriesImageBytes.instance.evict(slide.background);
    }
    final generation = _playback.retry();
    _showProgress();
    _load(generation);
    setState(() {});
  }

  void _onVideo() {
    final video = _video;
    // Закрытие ставит видео на паузу, и плеер снова зовёт слушателя с тем же концом.
    if (video == null || _closing) return;
    final value = video.value;
    if (value.hasError) {
      video.removeListener(_onVideo);
      return _failed(_playback.generation);
    }
    _playback.syncVideoPosition(value.position);
    _showProgress();
    final ended =
        value.isCompleted ||
        (value.duration > Duration.zero && value.position >= value.duration);
    if (ended && _playback.running) _step(_forward());
  }

  void _disposeVideo() {
    _watch?.stop();
    _watch = null;
    _stopVideoData();
    final video = _video;
    _video = null;
    _videoReady = false;
    _videoPlaying = false;
    _videoSound = false;
    if (video == null) return;
    video.removeListener(_onVideo);
    video.dispose();
  }

  /// Реакцию или сохранение поменяли (кнопка, контроллер) — кнопки по новому состоянию.
  void _onStoryState() {
    if (mounted) setState(() {});
  }

  /// Кнопка плеера: реакция или сохранение сторис на экране — сразу, событие следом.
  void _action(StoryAction action) {
    if (_closing || _playback.isEmpty || !_playback.entered) return;
    final story = _playback.story;
    final slide = _playback.slide;
    if (action == StoryAction.save) {
      final favorite = !story.favorite;
      setStoryFavorite(story, favorite);
      _report(
        favorite ? StoriesV3Event.favorite : StoriesV3Event.unfavorite,
        story,
        slide,
      );
      widget.onFavoriteChanged?.call(story, favorite);
      return;
    }
    final tapped = action == StoryAction.like
        ? StoryReaction.like
        : StoryReaction.dislike;
    final reaction = story.reaction == tapped ? null : tapped;
    setStoryReaction(story, reaction);
    _report(
      switch (reaction) {
        StoryReaction.like => StoriesV3Event.like,
        StoryReaction.dislike => StoriesV3Event.dislike,
        null => StoriesV3Event.unlike,
      },
      story,
      slide,
    );
  }

  void _onMuted() {
    _video?.setVolume(_sound.value ? 0 : 1);
    if (mounted) setState(() {});
  }

  /// Следующий слайд — тот же сторис или стартовый следующей — грузится заранее.
  void _preloadNext() {
    final stories = _playback.stories;
    final story = _playback.storyIndex;
    final StorySlide next;
    if (_playback.slideIndex < _playback.story.slides.length - 1) {
      next = _playback.story.slides[_playback.slideIndex + 1];
    } else if (story < stories.length - 1) {
      next = stories[story + 1].slides[_playback.startSlideFor(story + 1)];
    } else {
      return;
    }
    if (next.background.trim().isEmpty) return;
    switch (_mediaOf(next)) {
      case StoryMedia.none:
        break;
      case StoryMedia.image:
        // Байты своего загрузчика остаются в памяти: GIF следующего слайда не качается
        // второй раз, а его первый кадр уже готов.
        if (widget.imageProvider == null) {
          StoriesImageBytes.instance
              .load(next.background, keep: true)
              .then((_) {}, onError: (Object _) {});
        }
        final image = storyImage(next.background, widget.imageProvider);
        if (image != null) precacheImage(image, context, onError: (_, _) {});
      case StoryMedia.video:
        // Постером его покажут и так — видео не качается.
        if (!_usePoster(next)) {
          StoriesMediaCache.instance.preload(next.background);
        }
        final poster = storyImage(next.preview, widget.imageProvider);
        if (poster != null) precacheImage(poster, context, onError: (_, _) {});
    }
  }

  // --- Действия -----------------------------------------------------------------------

  /// Касание: левая треть — назад, правая — вперёд, середина — ничего; в RTL зеркально.
  void _tap(double dx, double width) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (dx < width / 3) {
      _step(rtl ? _forward() : _playback.previous());
    } else if (dx > width * 2 / 3) {
      _step(rtl ? _playback.previous() : _forward());
    }
  }

  void _sheet(bool open) {
    final changed = open ? _playback.openSheet() : _playback.closeSheet();
    if (!changed) return;
    _sync();
    setState(() {});
  }

  /// Кнопка слайда: своя ссылка, у товарного слайда без неё — товар. Кнопка без ссылки на
  /// медиа-слайде — только `click`: просмотр остаётся открытым. У новой ленты, как в
  /// вебе, кнопка без ссылки — только `click` и на товарном слайде.
  void _button(StoryButtonElement button) {
    if (button.opensGame && widget.sdk != null) return _game(button);
    final product = storyProductElement(_playback.slide)?.item;
    final own = storyButtonLink(button);
    final goes = own.isEmpty && product != null && !_byType ? product : null;
    _clicked(
      url: own.isNotEmpty || goes == null ? own : storyProductLink(goes),
      productId: goes?.id,
    );
    if (own.isNotEmpty) return _closeThen(() => _openLink(own));
    if (goes != null) _closeThen(() => _goTo(goes));
  }

  /// Кнопка «Игра» (DEV-4968): `click` (со ссылкой кнопки, если она есть), пауза,
  /// игра поверх плеера с `source=story` и id кампании; после закрытия игры плеер идёт
  /// дальше. Игра не открылась — ссылка кнопки, как у старых SDK.
  void _game(StoryButtonElement button) {
    if (_closing || _playback.pausedBy(StoriesPauseReason.game)) return;
    final link = storyButtonLink(button);
    _clicked(url: link.isEmpty ? null : link);
    _setPaused(StoriesPauseReason.game, true);
    void resume() {
      if (mounted) _setPaused(StoriesPauseReason.game, false);
    }

    unawaited(
      PersonalizationGames.open(
            button.gameCode,
            sdk: widget.sdk,
            context: context,
            source: PersonalizationGameSource.story,
            sourceId: _playback.story.id,
            onClose: resume,
          )
          .catchError((Object error) {
            debugPrint(
              'PersonalizationStoryViewer: game ${button.gameCode} — $error',
            );
            return false;
          })
          .then((opened) {
            if (opened) return;
            resume();
            if (link.isNotEmpty && mounted) _closeThen(() => _openLink(link));
          }),
    );
  }

  /// Шапка слайда новой ленты: `click`, потом её ссылка, если она есть.
  void _header(StoryHeaderElement header) {
    final link = storyHeaderLink(header);
    _clicked(url: link);
    if (link.isNotEmpty) _closeThen(() => _openLink(link));
  }

  void _product(StoryProduct product) {
    _clicked(url: storyProductLink(product), productId: product.id);
    _closeThen(() => _goTo(product));
  }

  /// Промокод скопирован: хосту; старая лента ещё и шлёт `click`, новая, как веб, — нет.
  void _promo(String code) {
    if (!_byType) _clicked();
    widget.onPromoCopied?.call(code);
  }

  void _goTo(StoryProduct product) {
    final onProduct = widget.onProductClick;
    if (onProduct != null) return onProduct(product);
    _openUrl(storyProductLink(product));
  }

  void _openLink(String url) {
    if (url.isEmpty) return;
    final onLink = widget.onLinkClick;
    if (onLink != null) return onLink(url);
    _openUrl(url);
  }

  void _openUrl(String url) {
    if (url.isEmpty) return;
    widget.sdk?.openUrl(url).catchError((Object error) {
      debugPrint('PersonalizationStoryViewer: cannot open $url — $error');
      return false;
    });
  }

  // --- Сборка -------------------------------------------------------------------------

  /// Свайп у новой ленты, как в вебе (`swipeLength`): путь пальца от касания до
  /// отпускания дальше этого. Назад на первой сторис (`i <= 0` — `close()`) и вперёд на
  /// последней (`next` — просмотрена и `close()`) закрывают просмотр; вертикальный свайп
  /// вверх или вниз — тоже.
  static const double _swipe = 100;

  /// Палец текущего свайпа: где коснулся и где сейчас (путь — как в вебе, от касания,
  /// вместе с порогом распознавания жеста).
  int? _finger;
  Offset _fingerDown = Offset.zero;
  Offset _fingerAt = Offset.zero;

  /// В текущем свайпе лента упиралась в начало (первая страница) или в конец.
  bool _atStart = false;
  bool _atEnd = false;

  /// Путь пальца с касания.
  Offset get _swiped => _fingerAt - _fingerDown;

  void _onPointerDown(PointerDownEvent event) {
    if (_finger != null) return;
    _finger = event.pointer;
    _fingerDown = _fingerAt = event.position;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer == _finger) _fingerAt = event.position;
  }

  void _onPointerUp(PointerEvent event) {
    if (event.pointer != _finger) return;
    _fingerAt = event.position;
    _finger = null;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _atStart = _atEnd = false;
      _setPaused(StoriesPauseReason.drag, true);
    } else if (notification is ScrollUpdateNotification) {
      _edge(notification.metrics, notification.dragDetails);
    } else if (notification is OverscrollNotification) {
      _edge(notification.metrics, notification.dragDetails);
    } else if (notification is ScrollEndNotification && _pages.hasClients) {
      if (_closeOnEdgeSwipe()) return false;
      _settled(_pages.page?.round() ?? _playback.storyIndex);
    }
    return false;
  }

  /// Палец тянет ленту, упёртую в край, — запоминается край. Палец отпустили (дальше
  /// пружина без него) — решается, закрыть ли просмотр.
  void _edge(ScrollMetrics metrics, DragUpdateDetails? drag) {
    if (drag == null) {
      _closeOnEdgeSwipe();
      return;
    }
    if (metrics.pixels <= metrics.minScrollExtent) _atStart = true;
    if (metrics.pixels >= metrics.maxScrollExtent) _atEnd = true;
  }

  /// Свайп за край ленты у новой ленты, как в вебе: назад на первой сторис закрывает
  /// просмотр, вперёд на последней — отмечает её просмотренной и закрывает; `true` —
  /// закрыт.
  bool _closeOnEdgeSwipe() {
    final atStart = _atStart;
    final atEnd = _atEnd;
    _atStart = _atEnd = false;
    if (!_playback.serverStart || !_playback.entered) return false;
    final swiped = _swiped;
    if (swiped.dx.abs() <= swiped.dy.abs()) return false;
    // Назад — палец к началу ленты: вправо в LTR, влево в RTL.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final back = rtl ? -swiped.dx : swiped.dx;
    final index = _playback.storyIndex;
    if (atStart && back > _swipe && index == 0) {
      _close();
      return true;
    }
    if (atEnd && -back > _swipe && index == _playback.stories.length - 1) {
      _playback.leaveForward();
      _close();
      return true;
    }
    return false;
  }

  /// Конец вертикального свайпа: у новой ленты, как в вебе, путь пальца дальше
  /// [_swipe] (вертикальнее, чем вбок) в направлении темы (`close_swipe`: вверх или вниз,
  /// только вниз, только вверх) закрывает просмотр; у старой — вниз дальше 120 или
  /// быстрее 800 в секунду.
  void _dragEnd(double velocity) {
    final swiped = _swiped;
    final close = _playback.serverStart
        ? storiesClosesBySwipe(widget.settings, swiped.dx, swiped.dy)
        : _drag.value > _closeDistance || velocity > _closeVelocity;
    if (close) {
      _close();
      return;
    }
    _drag.value = 0;
    _setPaused(StoriesPauseReason.drag, false);
  }

  @override
  Widget build(BuildContext context) {
    // Показать нечего — просмотр закрывается после кадра; пустого экрана нет.
    if (_playback.isEmpty) return const SizedBox.shrink();
    final sheet = _playback.sheetOpen;
    return PopScope(
      // Системное «назад» сперва сворачивает шторку товаров.
      canPop: !sheet,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _sheet(false);
      },
      // В корневом маршруте нет Material: без этого Text взял бы аварийный стиль
      // приложения — с жёлтым подчёркиванием.
      child: DefaultTextStyle(
        style: const TextStyle(),
        // Путь пальца свайпа — от касания, как в вебе.
        child: Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerUp,
          child: GestureDetector(
            onVerticalDragStart: sheet
                ? null
                : (_) => _setPaused(StoriesPauseReason.drag, true),
            onVerticalDragUpdate: sheet
                ? null
                : (details) =>
                      _drag.value = math.max(0, _drag.value + details.delta.dy),
            onVerticalDragEnd: sheet
                ? null
                : (details) => _dragEnd(details.primaryVelocity ?? 0),
            onVerticalDragCancel: sheet ? null : () => _dragEnd(0),
            child: ValueListenableBuilder<double>(
              valueListenable: _drag,
              builder: (context, drag, child) => Transform.translate(
                offset: Offset(0, drag),
                child: Transform.scale(
                  scale: 1 - math.min(drag / 2000, 0.1),
                  child: child,
                ),
              ),
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: PageView.builder(
                  controller: _pages,
                  physics: sheet ? const NeverScrollableScrollPhysics() : null,
                  itemCount: _playback.stories.length,
                  itemBuilder: _page,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Магазин просмотра (`''` — без SDK): его ответы опросов и выбор кнопки звука.
  String get _shopId =>
      widget.sdk == null ? '' : StoriesSeenStore.shopOf(widget.sdk!);

  Widget _page(BuildContext context, int index) {
    final story = _playback.stories[index];
    final live = _playback.entered && index == _playback.storyIndex;
    return StorySlideView(
      key: ValueKey<String>('story-${story.id}-$index'),
      story: story,
      slideIndex: live ? _playback.slideIndex : _playback.startSlideFor(index),
      config: widget,
      live: live,
      generation: live ? _playback.generation : 0,
      progress: live ? _progress : null,
      clock: live ? _clock : null,
      video: live && _videoReady ? _video : null,
      gif: live ? _gif : null,
      muted: _sound.value,
      sheetOpen: live && _playback.sheetOpen,
      failed: live && _playback.pausedBy(StoriesPauseReason.error),
      onTap: _tap,
      onHold: (held) => _setPaused(StoriesPauseReason.hold, held),
      onClose: _close,
      onShare: _v3Code == null ? null : _share,
      shareLabel: _v3?.shareLabel ?? 'Share',
      onToggleMute: () => _playback.serverStart
          ? StoriesSound.instance.toggleV3(_shopId)
          : StoriesSound.instance.toggle(),
      onSheet: _sheet,
      onButton: _button,
      onProduct: _product,
      onPromoCopied: _promo,
      onRetry: _retry,
      pollsTransport: _polls,
      pollTexts: _v3?.pollTexts ?? const StoryPollTexts(),
      pollShopId: _shopId,
      pollDid: widget.sdk == null ? '' : StoriesApiV3.knownDid(widget.sdk!),
      onPollHold: _pollHold,
      v3: _byType,
      hasAudio: live && _videoSound,
      onHeader: _header,
      // Кнопки плеера — только с лентой API v3, как в вебе (`v3 && api`).
      actions: _v3Code == null ? null : widget.settings,
      onAction: _action,
      skipped: _playback.skippedOf(story),
      widgetSend: live ? _widgetSend(story, _playback.slide) : null,
      onWidgetAnswer: live
          ? _widgetAnswered(story, _playback.slide, _playback.generation)
          : null,
    );
  }
}
