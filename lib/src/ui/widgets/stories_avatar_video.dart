import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import 'stories_media_cache.dart';

/// Пользователь просит меньше движения: системная настройка «уменьшить движение» (iOS
/// Reduce Motion, Android «Удалить анимации» — [MediaQueryData.disableAnimations]) или
/// включён скринридер ([MediaQueryData.accessibleNavigation]). Видео-превью тогда не
/// играют — видна картинка.
bool storiesReducedMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true ||
    MediaQuery.maybeAccessibleNavigationOf(context) == true;

/// Видео-превью кампании в ленте сторис (`avatar_video`, как `stories-avatar` веба): mp4
/// без звука, по кругу, в ячейке обложки ([PersonalizationStoryCover.video]); под ним —
/// картинка `avatar`, она видна, пока видео не готово, и остаётся при ошибке.
///
/// - Плеер есть, только пока ячейка на экране: пересекает экран и все прокрутки над ней
///   (лента и, например, страница хоста). Ушла за край — плеер освобождается, вернулась —
///   создаётся заново, файл уже в кэше ([StoriesMediaCache]). Так плееров не больше, чем
///   видимых ячеек.
/// - Видео грузится в дисковый кэш целиком (до 2 МБ) и играет из файла; не вышло — по
///   сети.
/// - Приложение в фоне — пауза, вернулось — играет дальше. Экран ленты закрыт другим
///   маршрутом (плеер сторис, другая страница) — плеер освобождается, как за краем.
/// - «Уменьшить движение» ([storiesReducedMotion]) — плеера нет.
/// - Ошибка загрузки или воспроизведения — плеер освобождается, до пересоздания виджета
///   видна картинка.
///
/// Звук выключен, плеер — `mixWithOthers`: музыка пользователя не прерывается, звук и
/// аудиофокус приложения не трогаются.
class StoriesAvatarVideo extends StatefulWidget {
  const StoriesAvatarVideo({super.key, required this.url});

  /// http(s)-адрес mp4 ([Story.avatarVideo]).
  final String url;

  @override
  State<StoriesAvatarVideo> createState() => _StoriesAvatarVideoState();
}

class _StoriesAvatarVideoState extends State<StoriesAvatarVideo>
    with WidgetsBindingObserver {
  VideoPlayerController? _video;
  bool _ready = false;

  /// Плеер создаётся (файл качается, `initialize`): второй раз не создаётся.
  bool _creating = false;
  bool _failed = false;
  bool _onScreen = false;
  bool _playing = false;
  bool _checkScheduled = false;

  /// Номер создания плеера: прошлые загрузки и `initialize` по нему отбрасываются.
  int _seq = 0;

  final List<ScrollPosition> _positions = <ScrollPosition>[];
  final List<ScrollableState> _scrollables = <ScrollableState>[];

  bool _foreground = true;
  bool _covered = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = storiesReducedMotion(context);
    final route = ModalRoute.of(context);
    _covered =
        !TickerMode.valuesOf(context).enabled ||
        (route != null && !route.isCurrent);
    _listenScrolls();
    _scheduleCheck();
    // Сборка и так будет: без setState.
    _sync(building: true);
  }

  @override
  void didUpdateWidget(StoriesAvatarVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _failed = false;
      _release();
    }
    _scheduleCheck();
    _sync(building: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final position in _positions) {
      position.removeListener(_check);
    }
    _release();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeMetrics() => _scheduleCheck();

  /// Слушать все прокрутки над ячейкой: ленту и прокрутку страницы хоста.
  void _listenScrolls() {
    final scrollables = <ScrollableState>[];
    for (
      var scrollable = Scrollable.maybeOf(context);
      scrollable != null;
      scrollable = Scrollable.maybeOf(scrollable.context)
    ) {
      scrollables.add(scrollable);
    }
    for (final position in _positions) {
      position.removeListener(_check);
    }
    _positions
      ..clear()
      ..addAll(scrollables.map((scrollable) => scrollable.position));
    _scrollables
      ..clear()
      ..addAll(scrollables);
    for (final position in _positions) {
      position.addListener(_check);
    }
  }

  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted) _check();
    });
  }

  /// Ячейка на экране: её прямоугольник пересекает экран и каждую прокрутку над ней.
  void _check() {
    // Прокрутку поправили посреди раскладки — проверка после кадра.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return _scheduleCheck();
    }
    final onScreen = _visible();
    if (onScreen == _onScreen) return;
    _onScreen = onScreen;
    _sync();
  }

  bool _visible() {
    Rect? global(RenderObject? object) {
      if (object is! RenderBox || !object.attached || !object.hasSize) {
        return null;
      }
      return MatrixUtils.transformRect(
        object.getTransformTo(null),
        Offset.zero & object.size,
      );
    }

    var rect = global(context.findRenderObject());
    if (rect == null) return false;
    final view = View.maybeOf(context);
    if (view != null) {
      rect = rect.intersect(
        Offset.zero & (view.physicalSize / view.devicePixelRatio),
      );
    }
    for (final scrollable in _scrollables) {
      final viewport = global(scrollable.context.findRenderObject());
      if (viewport != null) rect = rect!.intersect(viewport);
    }
    return rect!.width > 0 && rect.height > 0;
  }

  /// Плеер нужен: ячейка видна, видео не упало и движение не выключено.
  bool get _wanted => _onScreen && !_covered && !_reduced && !_failed;

  /// Создать или освободить плеер и пустить или остановить видео по состоянию.
  /// [building] — вызов перед сборкой: перерисовывать не нужно.
  void _sync({bool building = false}) {
    if (!_wanted) {
      if (_video != null || _creating) _release(rebuild: !building);
      return;
    }
    final video = _video;
    if (video == null && !_creating) {
      unawaited(_create());
      return;
    }
    if (!_ready || video == null) return;
    final play = _foreground;
    if (play == _playing) return;
    _playing = play;
    play ? video.play() : video.pause();
  }

  Future<void> _create() async {
    final seq = ++_seq;
    _creating = true;
    File? file;
    try {
      file = await StoriesMediaCache.instance.fetch(widget.url);
    } catch (_) {
      // Кэша нет — по сети.
    }
    if (!mounted || seq != _seq) return;
    final options = VideoPlayerOptions(mixWithOthers: true);
    final player = file != null
        ? VideoPlayerController.file(file, videoPlayerOptions: options)
        : VideoPlayerController.networkUrl(
            Uri.parse(widget.url),
            videoPlayerOptions: options,
          );
    _video = player;
    player.addListener(_onValue);
    try {
      await player.initialize();
      if (seq != _seq) return;
      await player.setVolume(0);
      await player.setLooping(true);
      if (!mounted || seq != _seq) return;
      _creating = false;
      setState(() => _ready = true);
      _playing = false;
      _sync();
    } catch (error) {
      if (!mounted || seq != _seq) return;
      _fail(error);
    }
  }

  void _onValue() {
    final video = _video;
    if (video == null || !video.value.hasError) return;
    _fail(video.value.errorDescription);
  }

  void _fail(Object? error) {
    debugPrint('PersonalizationStories: avatar video ${widget.url} — $error');
    _failed = true;
    _release(rebuild: true);
  }

  /// Освободить плеер; видна картинка.
  void _release({bool rebuild = false}) {
    _seq++;
    _creating = false;
    final video = _video;
    _video = null;
    _playing = false;
    final wasReady = _ready;
    _ready = false;
    if (video != null) {
      video.removeListener(_onValue);
      unawaited(video.dispose());
    }
    if (rebuild && wasReady && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _scheduleCheck();
    final video = _video;
    if (!_ready || video == null || !video.value.isInitialized) {
      return const SizedBox.expand();
    }
    final size = video.value.size;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size.width > 0 ? size.width : 1,
          height: size.height > 0 ? size.height : 1,
          child: VideoPlayer(video),
        ),
      ),
    );
  }
}
