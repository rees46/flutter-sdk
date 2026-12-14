import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../popups_v3/popup_v3.dart';
import '../../popups_v3/popups_v3_engine.dart';
import 'popup_v3_design.dart';
import 'popup_v3_view.dart';

/// Боттомшит и тост (DEV-4952): свайп-закрытие, автоскрытие тоста, появление и слой
/// над приложением. Пороги свайпа — как у скрипта сайта (контракт, «Боттомшит и тост»).

/// Закрывает смещение больше min([popupV3SwipeDistance], [popupV3SwipeShare] высоты
/// рамки) …
const double popupV3SwipeDistance = 80;
const double popupV3SwipeShare = 0.25;

/// … или быстрый свайп: больше [popupV3SwipeFastDistance] и быстрее
/// [popupV3SwipeFastSpeed] pt/мс.
const double popupV3SwipeFastDistance = 30;
const double popupV3SwipeFastSpeed = 0.5;

/// Сдвиг, после которого ось жеста зафиксирована.
const double popupV3GestureSlop = 8;

/// Появление и уход рамки.
const Duration popupV3EdgeTransition = Duration(milliseconds: 250);

/// Закрывает ли свайп: смещение [shift] к краю рамки высотой [frameHeight] за
/// [durationMs] от касания.
bool popupV3SwipeCloses(double shift, double frameHeight, int durationMs) {
  final limit = frameHeight > 0
      ? math.min(popupV3SwipeDistance, frameHeight * popupV3SwipeShare)
      : popupV3SwipeDistance;
  if (shift > limit) return true;
  return shift > popupV3SwipeFastDistance &&
      shift / math.max(1, durationMs) > popupV3SwipeFastSpeed;
}

/// Ось жеста по первому заметному сдвигу [delta]; `null` — ещё не сдвинулся.
/// Горизонтальный жест (лента карусели) свайп-закрытие не начинает.
Axis? popupV3GestureAxis(Offset delta, {double slop = popupV3GestureSlop}) {
  if (delta.dx.abs() < slop && delta.dy.abs() < slop) return null;
  return delta.dx.abs() > delta.dy.abs() ? Axis.horizontal : Axis.vertical;
}

/// Докручено ли содержимое до края закрытия: вниз ([down]) — до начала, вверх — до
/// конца. Не прокручивается или прокрутки нет — да.
bool popupV3ScrollAtEdge(ScrollMetrics? metrics, {required bool down}) {
  if (metrics == null ||
      !metrics.hasContentDimensions ||
      metrics.maxScrollExtent <= metrics.minScrollExtent + 0.5) {
    return true;
  }
  return down
      ? metrics.pixels <= metrics.minScrollExtent
      : metrics.pixels >= metrics.maxScrollExtent - 1;
}

/// Таймер автоскрытия тоста: через [seconds] с зовёт [onHide]. Пока есть хоть одна
/// причина паузы (палец на тосте, фокус в поле), стоит; потом идёт оставшееся время.
/// 0 секунд — не скрывает.
class PopupV3AutoHide {
  PopupV3AutoHide({
    required int seconds,
    required this.onHide,
    PopupsV3Clock? clock,
  }) : _left = Duration(seconds: math.max(0, seconds)),
       _clock = clock ?? PopupsV3Clock.system,
       _done = seconds <= 0;

  final VoidCallback onHide;
  final PopupsV3Clock _clock;
  final Set<Object> _pauses = <Object>{};
  Duration _left;
  Timer? _timer;
  DateTime? _startedAt;
  bool _done;
  bool _running = false;

  /// Стоит ли на паузе.
  bool get paused => _pauses.isNotEmpty;

  /// Сработал или остановлен.
  bool get done => _done;

  /// Сколько осталось.
  Duration get remaining {
    final startedAt = _startedAt;
    if (_timer == null || startedAt == null) return _left;
    final left = _left - _clock.now().difference(startedAt);
    return left.isNegative ? Duration.zero : left;
  }

  /// Тост на экране: отсчёт пошёл.
  void start() {
    _running = true;
    _run();
  }

  void pause(Object reason) {
    _pauses.add(reason);
    _halt();
  }

  void resume(Object reason) {
    _pauses.remove(reason);
    _run();
  }

  /// Тост закрыт: таймер больше не сработает.
  void stop() {
    _halt();
    _done = true;
  }

  void _run() {
    if (_done || !_running || _timer != null || _pauses.isNotEmpty) return;
    _startedAt = _clock.now();
    _timer = _clock.timer(_left, () {
      _timer = null;
      _done = true;
      onHide();
    });
  }

  void _halt() {
    final timer = _timer;
    if (timer == null) return;
    _left = remaining;
    timer.cancel();
    _timer = null;
  }
}

/// Текст попапа для скринридера: тексты и кнопки по порядку, без разметки.
String popupV3SpokenText(PopupV3Design design) => <String>[
  for (final element in design.elements)
    if (element.type == 'text' ||
        element.type == 'box' ||
        element.type == 'button')
      design.variables
          .rich(
            element.text(element.type == 'button' ? 'buttonText' : 'message'),
          )
          .map((span) => span.text)
          .join()
          .trim(),
].where((text) => text.isNotEmpty).join('\n');

/// Слой боттомшита или тоста: появляется от своего края за 0,25 с (с «Уменьшить
/// движение» — сразу), идёт за пальцем к краю и закрывается свайпом по порогам; иначе
/// пружиной возвращается. Свайп, начатый в поле ввода или вбок (лента карусели), и
/// свайп внутри недокрученного содержимого не закрывают. Тост скрывается сам через
/// `autoHideSeconds`, пока на нём нет пальца и фокуса.
class PopupV3EdgeLayer extends StatefulWidget {
  const PopupV3EdgeLayer({
    super.key,
    required this.popup,
    required this.design,
    required this.onClose,
    required this.onRemoved,
    this.clock,
    this.barrierLabel,
  });

  final PopupV3 popup;
  final PopupV3Design design;

  /// Закрыть пользователем (свайп, затемнение, автоскрытие): событие `close`.
  final VoidCallback onClose;

  /// Слой ушёл с экрана.
  final VoidCallback onRemoved;

  /// Часы автоскрытия; `null` — системные.
  final PopupsV3Clock? clock;

  /// Подпись затемнения для скринридера.
  final String? barrierLabel;

  @override
  State<PopupV3EdgeLayer> createState() => PopupV3EdgeLayerState();
}

/// Состояние слоя: [hide] — уехать к краю и убраться.
class PopupV3EdgeLayerState extends State<PopupV3EdgeLayer>
    with TickerProviderStateMixin {
  late final AnimationController _appear = AnimationController(
    vsync: this,
    duration: popupV3EdgeTransition,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _appear,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeIn,
  );
  late final AnimationController _spring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(() => setState(() => _shift = _springFrom * _spring.value));
  final GlobalKey _frameKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  PopupV3AutoHide? _autoHide;
  bool _hiding = false;
  bool _started = false;
  bool _reduceMotion = false;

  /// Смещение рамки к краю закрытия (не меньше 0).
  double _shift = 0;
  double _springFrom = 0;

  int? _pointer;
  Offset _start = Offset.zero;
  Duration _startTime = Duration.zero;
  Axis? _axis;
  bool _tracking = false;
  final Set<int> _touches = <int>{};

  bool get _toast => widget.popup.layout == PopupV3Layout.toast;

  bool get _top => widget.popup.placement == PopupV3Placement.top;

  /// Свайп к краю: боттомшит и тост снизу — вниз, тост сверху — вверх.
  bool get _down => !(_toast && _top);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _appear.value = 1;
    } else {
      _appear.forward();
    }
    if (_toast) {
      _autoHide = PopupV3AutoHide(
        seconds: widget.design.frame.autoHideSeconds,
        clock: widget.clock,
        onHide: _close,
      )..start();
      WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
    }
  }

  /// Тост объявляется скринридером: на Android — live region, на iOS — объявлением.
  void _announce() {
    if (!mounted || defaultTargetPlatform != TargetPlatform.iOS) return;
    final text = popupV3SpokenText(widget.design);
    if (text.isEmpty) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        text,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      ),
    );
  }

  void _close() {
    if (_hiding) return;
    widget.onClose();
  }

  /// Уехать к краю и убраться.
  void hide() {
    if (_hiding) return;
    _hiding = true;
    _autoHide?.stop();
    if (_reduceMotion || !mounted) {
      widget.onRemoved();
      return;
    }
    _appear.reverse().whenComplete(widget.onRemoved);
  }

  @override
  void dispose() {
    _autoHide?.stop();
    _appear.dispose();
    _spring.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // --- свайп ---

  /// Начато ли касание в поле ввода.
  bool _inTextField(Offset global) {
    final box = _frameKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final result = BoxHitTestResult();
    box.hitTest(result, position: box.globalToLocal(global));
    return result.path.any((entry) => entry.target is RenderEditable);
  }

  void _pointerDown(PointerDownEvent event) {
    _touches.add(event.pointer);
    if (_toast) _autoHide?.pause(#touch);
    if (_hiding || _pointer != null) return;
    _pointer = event.pointer;
    _start = event.position;
    _startTime = event.timeStamp;
    _axis = null;
    _tracking =
        !_inTextField(event.position) &&
        popupV3ScrollAtEdge(
          _scroll.hasClients ? _scroll.position : null,
          down: _down,
        );
    if (_tracking) _spring.stop();
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer || !_tracking) return;
    final delta = event.position - _start;
    _axis ??= popupV3GestureAxis(delta);
    if (_axis == null) return;
    if (_axis == Axis.horizontal) {
      _tracking = false;
      return;
    }
    setState(() => _shift = math.max(0, _down ? delta.dy : -delta.dy));
  }

  void _up(PointerEvent event) {
    _touches.remove(event.pointer);
    if (_toast && _touches.isEmpty) _autoHide?.resume(#touch);
    if (event.pointer != _pointer) return;
    _pointer = null;
    final tracked = _tracking && _axis == Axis.vertical;
    _tracking = false;
    if (!tracked || _shift <= 0) return;
    final height = _frameKey.currentContext?.size?.height ?? 0;
    final duration = (event.timeStamp - _startTime).inMilliseconds;
    if (event is PointerUpEvent &&
        popupV3SwipeCloses(_shift, height, duration)) {
      _close();
      return;
    }
    _springFrom = _shift;
    _spring.value = 1;
    _spring.animateTo(0, curve: Curves.easeOut);
  }

  // --- раскладка ---

  Widget _frame(BuildContext context) {
    final popup = widget.popup;
    final design = widget.design;
    final frame = design.frame;
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (!_toast) {
      // Боттомшит: у самого низа (`offsetY`) над клавиатурой; безопасная зона снизу —
      // в нижнем поле содержимого; не выше 90 % экрана.
      final bottom = frame.offsetY + keyboard;
      return PopupV3FrameView(
        key: _frameKey,
        design: design,
        layout: popup.layout,
        screen: size,
        maxWidth: size.width,
        maxHeight: math.max(
          0,
          math.min(
            size.height * PopupV3Frame.sheetMaxHeight,
            size.height - safe.top - bottom,
          ),
        ),
        bottomInset: keyboard > 0 ? 0 : safe.bottom,
        scrollController: _scroll,
      );
    }
    final bottomInset = math.max(safe.bottom, keyboard);
    final edge = (_top ? safe.top : bottomInset) + frame.offsetY;
    final opposite = (_top ? bottomInset : safe.top) + 16;
    return PopupV3FrameView(
      key: _frameKey,
      design: design,
      layout: popup.layout,
      screen: size,
      maxWidth: math.max(0, size.width - safe.horizontal),
      maxHeight: math.max(0, size.height - edge - opposite),
      scrollController: _scroll,
    );
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.design.frame;
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final sign = _down ? 1.0 : -1.0;
    Widget content = Listener(
      onPointerDown: _pointerDown,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Transform.translate(
        offset: Offset(0, _shift * sign),
        child: _frame(context),
      ),
    );
    if (_toast) {
      content = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (focused) =>
            focused ? _autoHide?.pause(#focus) : _autoHide?.resume(#focus),
        child: Semantics(container: true, liveRegion: true, child: content),
      );
    } else {
      content = Semantics(
        scopesRoute: frame.overlay.enabled,
        namesRoute: frame.overlay.enabled,
        explicitChildNodes: true,
        child: content,
      );
    }
    Widget slide = SlideTransition(
      position: Tween<Offset>(
        begin: Offset(0, sign),
        end: Offset.zero,
      ).animate(_curve),
      child: content,
    );
    if (_toast) slide = FadeTransition(opacity: _curve, child: slide);
    final double? top;
    final double? bottom;
    if (!_toast) {
      top = null;
      bottom = frame.offsetY + keyboard;
    } else if (_top) {
      top = safe.top + frame.offsetY;
      bottom = null;
    } else {
      top = null;
      bottom = math.max(safe.bottom, keyboard) + frame.offsetY;
    }
    final overlay = frame.overlay;
    // Боттомшит с затемнением — модальный диалог: приложение под ним скринридер не
    // читает.
    return BlockSemantics(
      blocking: overlay.enabled,
      child: IgnorePointer(
        ignoring: _hiding,
        child: Stack(
          children: <Widget>[
            if (overlay.enabled) ...<Widget>[
              Positioned.fill(
                child: Semantics(
                  label: widget.barrierLabel,
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    child: FadeTransition(
                      opacity: _curve,
                      child: ColoredBox(color: overlay.color),
                    ),
                  ),
                ),
              ),
            ] else if (frame.lockBackground)
              const Positioned.fill(child: AbsorbPointer()),
            Positioned(
              left: _toast ? safe.left : 0,
              right: _toast ? safe.right : 0,
              top: top,
              bottom: bottom,
              child: Align(
                alignment: _toast && _top
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                heightFactor: 1,
                child: slide,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
