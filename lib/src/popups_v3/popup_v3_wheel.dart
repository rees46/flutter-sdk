import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'popup_v3_values.dart';

/// Колесо фортуны попапов v3 (элемент `wheel`, DEV-4955; контракт «Колесо фортуны» и
/// «In-app → Колесо фортуны»). Сектор и приз выбирает сервер
/// (`POST …/popups/:id/wheel_spins`), приложение только крутит колесо к `sector_index`
/// и показывает результат. Порядок — как у скрипта сайта (`design_compiler/runtime.rb`,
/// WHEEL) и RN SDK; колесо рисует `PopupV3WheelView`.
///
/// «Сначала форма» (`wheelRequireForm`, DEV-4972): колесо не крутится, пока в этом показе
/// попапа не ушло событие `submit` / `subscribe`; попытка ждёт ответа на него не дольше
/// [popupV3WheelFormWait] (действия движка). На 409 `form_required` — общий текст
/// ошибки, отметка «форма отправлена» не сбрасывается, кнопку можно нажать снова.

/// Секторов не больше (`WHEEL_SECTORS_LIMIT`) и не меньше (`MIN_SECTORS` компилятора).
const int popupV3WheelSectorsLimit = 12;
const int popupV3WheelMinSectors = 2;

/// Без ответа сервера столько — текст ошибки, кнопку можно нажать снова.
const Duration popupV3WheelTimeout = Duration(seconds: 10);

/// Попытка ждёт ответа на событие формы попапа не дольше (`FORM_WAIT_TIMEOUT` JS SDK).
const Duration popupV3WheelFormWait = Duration(seconds: 3);

/// Оборот медленного вращения, пока ждём ответ.
const Duration popupV3WheelIdleTurn = Duration(milliseconds: 900);

/// Полных оборотов до выпавшего сектора.
const int popupV3WheelTurns = 6;

const List<String> _prizeTypes = <String>['promo', 'text', 'none'];

/// Сектор колеса: только то, что сервер отдаёт клиенту.
typedef PopupV3WheelSector = ({
  String id,
  String label,
  String color,
  String prizeType,
});

/// Секторы как `Wheel#normalized_sectors` компилятора: объекты, не больше 12, по часовой
/// стрелке от указателя сверху; меньше двух — добиваются пустыми серыми (по
/// `sector_index` сервера они не выпадут). Цвет — строкой CSS, разбирает рисунок.
List<PopupV3WheelSector> popupV3WheelSectors(Object? raw) {
  final list = <PopupV3WheelSector>[];
  for (final item in raw is List ? raw : const <Object?>[]) {
    if (item is! Map) continue;
    if (list.length == popupV3WheelSectorsLimit) break;
    final index = list.length;
    final type = item['prizeType'];
    list.add((
      id: cssPresent(item['id'])?.trim() ?? 'sector-$index',
      label: cssString(item['label']),
      color: cssPresent(item['color'])?.trim() ?? '#f97316',
      prizeType: type is String && _prizeTypes.contains(type) ? type : 'text',
    ));
  }
  for (var index = 0; list.length < popupV3WheelMinSectors; index++) {
    list.add((
      id: 'empty-$index',
      label: '',
      color: '#e5e7eb',
      prizeType: 'none',
    ));
  }
  return list;
}

/// Настройки колеса из `style` элемента (умолчания — `Wheel::DEFAULTS` компилятора).
class PopupV3WheelConfig {
  const PopupV3WheelConfig({
    required this.sectors,
    this.size = 280,
    this.durationMs = 4000,
    this.resultTemplate = '{{wheel_prize}}',
    this.loseTemplate = '',
    this.requireForm = false,
    this.buttonText = '',
    this.errorText = '',
    this.noPrizesText = '',
    this.formFirstText = '',
  });

  /// Из `style`; [spin], [error], [noPrizes], [formFirst] — тексты SDK по языку.
  factory PopupV3WheelConfig.parse(
    Map<Object?, Object?> style, {
    String spin = '',
    String error = '',
    String noPrizes = '',
    String formFirst = '',
  }) => PopupV3WheelConfig(
    sectors: popupV3WheelSectors(style['wheelSectors']),
    size: cssNum(style['wheelSize'], 280).clamp(120, 560).toDouble(),
    durationMs: cssSeconds(
      math.max(1000, cssNum(style['wheelSpinDurationMs'], 4000)) / 1000,
    ).inMilliseconds,
    resultTemplate:
        cssPresent(style['wheelResultTemplate']) ?? '{{wheel_prize}}',
    loseTemplate: cssString(style['wheelLoseTemplate']),
    requireForm: cssBool(style['wheelRequireForm']) == true,
    buttonText: cssPresent(style['wheelButtonText']) ?? spin,
    errorText: error,
    noPrizesText: noPrizes,
    formFirstText: formFirst,
  );

  final List<PopupV3WheelSector> sectors;

  /// Диаметр колеса, 120–560.
  final double size;

  /// Вращение к сектору, мс (не меньше 1000).
  final int durationMs;

  /// Шаблон результата с призом и без него (разметка текста, `{{wheel_prize}}`).
  final String resultTemplate;
  final String loseTemplate;

  /// «Сначала форма».
  final bool requireForm;

  /// Подпись кнопки (разметка текста).
  final String buttonText;
  final String errorText;
  final String noPrizesText;

  /// Подсказка на нажатие без отправленной формы.
  final String formFirstText;
}

/// Поворот диска (градусы по часовой), при котором сектор [index] стоит центром под
/// указателем.
double popupV3WheelAngle(int index, int count) {
  final step = 360 / math.max(1, count);
  return 360 - (index * step + step / 2);
}

/// Конечный поворот анимации: от [current] — ещё [popupV3WheelTurns] оборотов и центр
/// сектора [index].
double popupV3WheelTarget(double current, int index, int count) =>
    (current / 360).floor() * 360 +
    360 * popupV3WheelTurns +
    popupV3WheelAngle(index, count);

/// Промокод — витринная переменная: без `<`, `>`, `"`, `'`, `&` (`sanitizeVar` JS SDK).
String popupV3SanitizeVar(Object? value) =>
    (value == null ? '' : '$value').replaceAll(RegExp(r'''[<>"'&]'''), '');

/// Таймер: `Timer.new` или часы движка (тесты подменяют).
typedef PopupV3WheelTimer =
    Timer Function(Duration delay, void Function() callback);

/// Ждёт [future], но не дольше [timeout]; никогда не падает (`settleWithin` JS SDK).
Future<void> popupV3SettleWithin(
  Future<Object?> future,
  Duration timeout, {
  PopupV3WheelTimer timer = Timer.new,
}) {
  final done = Completer<void>();
  final timeoutTimer = timer(timeout, () {
    if (!done.isCompleted) done.complete();
  });
  void settle() {
    timeoutTimer.cancel();
    if (!done.isCompleted) done.complete();
  }

  future.then((_) => settle(), onError: (Object _) => settle());
  return done.future;
}

/// Ответ `wheel_spins`: `payload` попытки.
class PopupV3WheelSpin {
  const PopupV3WheelSpin({
    this.sectorId,
    this.sectorIndex,
    this.prizeType,
    this.prize = '',
    this.repeat = false,
  });

  factory PopupV3WheelSpin.parse(Map<Object?, Object?> payload) {
    final raw = payload['sector_index'];
    final index = raw is num
        ? (raw.isFinite && raw == raw.roundToDouble() ? raw.toInt() : null)
        : raw is String
        ? int.tryParse(raw.trim())
        : null;
    final prize = payload['prize'];
    return PopupV3WheelSpin(
      sectorId: cssPresent(payload['sector_id']),
      sectorIndex: index,
      prizeType: cssPresent(payload['prize_type']),
      prize: prize == null ? '' : (prize is String ? prize : '$prize'),
      repeat: payload['repeat'] == true,
    );
  }

  final String? sectorId;

  /// Сектор под указателем; `null` — сектора прошлой попытки больше нет в колесе.
  final int? sectorIndex;
  final String? prizeType;

  /// Приз как есть: код, текст или пусто.
  final String prize;

  /// Посетитель уже крутил колесо: ответ повторяет прошлую попытку.
  final bool repeat;

  bool get promo => prizeType == 'promo';
}

/// Почему попытка не удалась.
enum PopupV3WheelFailure {
  /// 409 `no_prizes` — призы закончились.
  noPrizes,

  /// 409 `form_required` — сервер не получил форму попапа (DEV-4972).
  formRequired,

  /// 429, 404, сеть, неожиданный ответ.
  error,
}

/// Итог `wheel_spins`: [spin] или [failure].
class PopupV3WheelReply {
  const PopupV3WheelReply.success(PopupV3WheelSpin this.spin)
    : failure = null,
      status = null;

  const PopupV3WheelReply.failed(
    PopupV3WheelFailure this.failure, {
    this.status,
  }) : spin = null;

  final PopupV3WheelSpin? spin;
  final PopupV3WheelFailure? failure;

  /// Код ответа неудачи; `null` — ответа не было.
  final int? status;
}

/// Фазы колеса.
enum PopupV3WheelPhase {
  /// Можно крутить.
  idle,

  /// Ждём ответ: кнопка заблокирована, колесо медленно крутится.
  waiting,

  /// 10 с без ответа: текст ошибки, кнопка активна; ответ до нового нажатия примем.
  late,

  /// Крутится к сектору.
  spinning,

  /// Результат; кнопка остаётся заблокированной.
  done,
}

/// Что под колесом.
enum PopupV3WheelMessageKind { result, error, locked }

typedef PopupV3WheelMessage = ({PopupV3WheelMessageKind kind, String text});

/// Где встать: [index] `null` — колесо не двигается; [animate] — крутить к сектору.
typedef PopupV3WheelLanding = ({int? index, bool animate});

/// Чем кончилось нажатие.
enum PopupV3WheelPress { spinning, locked, busy }

/// Приз попытки: текст (у промокода — очищенный код) и ответ сервера.
typedef PopupV3WheelPrize = ({String prize, bool promo, PopupV3WheelSpin spin});

/// Состояние одного колеса показанного попапа. [press] — нажатие «Крутить».
///
/// Фазы: `idle` → `waiting` → `spinning` (к сектору за `durationMs`) → `done`. Ошибка —
/// снова `idle`; 10 с без ответа — `late`: текст ошибки, кнопка активна, а ответ,
/// пришедший до нового нажатия, принимается без анимации. Ответ на прежнее нажатие после
/// нового отбрасывается. `repeat` и `sector_index: null` — без анимации.
class PopupV3Wheel extends ChangeNotifier {
  PopupV3Wheel({
    required this.config,
    required Future<PopupV3WheelReply> Function() spin,
    bool Function()? formSubmitted,
    void Function(PopupV3WheelPrize prize)? onPrize,
    void Function(String message)? log,
    PopupV3WheelTimer timer = Timer.new,
    this.timeout = popupV3WheelTimeout,
  }) : _spin = spin,
       _formSubmitted = formSubmitted ?? _always,
       _onPrize = onPrize,
       _log = log,
       _timer = timer;

  static bool _always() => true;

  final PopupV3WheelConfig config;
  final Duration timeout;
  final Future<PopupV3WheelReply> Function() _spin;
  final bool Function() _formSubmitted;
  final void Function(PopupV3WheelPrize prize)? _onPrize;
  final void Function(String message)? _log;
  final PopupV3WheelTimer _timer;

  PopupV3WheelPhase _phase = PopupV3WheelPhase.idle;
  int _request = 0;
  PopupV3WheelMessage? _message;
  PopupV3WheelLanding? _landing;
  String? _prize;
  Timer? _waitTimer;
  Timer? _finishTimer;
  bool _disposed = false;

  PopupV3WheelPhase get phase => _phase;

  /// Номер нажатия.
  int get request => _request;

  /// Текст под колесом: результат (шаблон), ошибка или подсказка формы.
  PopupV3WheelMessage? get message => _message;

  /// Куда встать по ответу.
  PopupV3WheelLanding? get landing => _landing;

  /// Приз после результата.
  String? get prize => _prize;

  /// Кнопку можно нажать.
  bool get enabled =>
      !_disposed &&
      (_phase == PopupV3WheelPhase.idle || _phase == PopupV3WheelPhase.late);

  bool get disposed => _disposed;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  /// Нажатие «Крутить». [animate] `false` («Уменьшить движение») — колесо встаёт на
  /// сектор сразу.
  PopupV3WheelPress press({bool animate = true}) {
    if (!enabled) return PopupV3WheelPress.busy;
    if (config.requireForm && !_formSubmitted()) {
      _message = (
        kind: PopupV3WheelMessageKind.locked,
        text: config.formFirstText,
      );
      _update();
      return PopupV3WheelPress.locked;
    }
    final request = ++_request;
    _phase = PopupV3WheelPhase.waiting;
    _message = null;
    _landing = null;
    _waitTimer?.cancel();
    _waitTimer = _timer(timeout, () {
      _waitTimer = null;
      if (_disposed ||
          request != _request ||
          _phase != PopupV3WheelPhase.waiting) {
        return;
      }
      _log?.call('wheel spin: no answer in ${timeout.inSeconds} s');
      _phase = PopupV3WheelPhase.late;
      _message = (kind: PopupV3WheelMessageKind.error, text: config.errorText);
      _update();
    });
    _update();
    Future<PopupV3WheelReply>.sync(_spin).then(
      (reply) => _answered(request, reply, animate),
      onError: (Object error) => _answered(
        request,
        const PopupV3WheelReply.failed(PopupV3WheelFailure.error),
        animate,
      ),
    );
    return PopupV3WheelPress.spinning;
  }

  void _answered(int request, PopupV3WheelReply reply, bool animate) {
    if (_disposed || request != _request) return;
    final spin = reply.spin;
    if (spin == null) {
      // После таймаута ошибка уже показана; поздняя ошибка ничего не меняет.
      if (_phase != PopupV3WheelPhase.waiting) return;
      _waitTimer?.cancel();
      _waitTimer = null;
      final failure = reply.failure ?? PopupV3WheelFailure.error;
      _log?.call('wheel spin failed: ${failure.name}');
      // form_required (DEV-4972): событие формы ещё не дошло до сервера — общий текст,
      // кнопка активна, отметка формы остаётся.
      _phase = PopupV3WheelPhase.idle;
      _message = (
        kind: PopupV3WheelMessageKind.error,
        text: failure == PopupV3WheelFailure.noPrizes
            ? config.noPrizesText
            : config.errorText,
      );
      _update();
      return;
    }
    if (_phase != PopupV3WheelPhase.waiting &&
        _phase != PopupV3WheelPhase.late) {
      return;
    }
    _waitTimer?.cancel();
    _waitTimer = null;
    final prize = spin.promo ? popupV3SanitizeVar(spin.prize) : spin.prize;
    final raw = spin.sectorIndex;
    // Сектора прошлой попытки нет в колесе (перепубликация) — только результат.
    final index = raw != null && raw >= 0 && raw < config.sectors.length
        ? raw
        : null;
    final spins =
        index != null &&
        animate &&
        !spin.repeat &&
        _phase == PopupV3WheelPhase.waiting;
    _landing = (index: index, animate: spins);
    if (spins) {
      _phase = PopupV3WheelPhase.spinning;
      _update();
      _finishTimer = _timer(
        Duration(milliseconds: config.durationMs + 50),
        () => _finish(prize, spin),
      );
    } else {
      _finish(prize, spin);
    }
  }

  void _finish(String prize, PopupV3WheelSpin spin) {
    _finishTimer = null;
    if (_disposed) return;
    final template = prize.isNotEmpty
        ? config.resultTemplate
        : config.loseTemplate;
    _phase = PopupV3WheelPhase.done;
    _prize = prize;
    _message = (kind: PopupV3WheelMessageKind.result, text: template);
    _update();
    try {
      _onPrize?.call((prize: prize, promo: spin.promo, spin: spin));
    } catch (error) {
      _log?.call('wheel prize handler failed: $error');
    }
  }

  /// Попап закрыт: таймеры снимаются, поздний ответ ничего не делает.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _waitTimer?.cancel();
    _finishTimer?.cancel();
    _waitTimer = null;
    _finishTimer = null;
    super.dispose();
  }
}
