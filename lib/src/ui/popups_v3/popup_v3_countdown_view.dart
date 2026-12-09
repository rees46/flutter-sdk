import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../popups_v3/popup_v3_countdown.dart';
import 'popup_v3_design.dart';
import 'popup_v3_view.dart';

/// Обратный отсчёт (DEV-4954): текст как у элемента `text`, обновляется раз в секунду
/// (на смене секунды оставшегося времени). В фоне и после закрытия таймер стоит, при
/// возврате значение пересчитывается. С `countdownCloseOnEnd` в момент окончания
/// попап закрывается с `close`; без него остаются нули.
class PopupV3Countdown extends StatefulWidget {
  const PopupV3Countdown({super.key, required this.element});

  final PopupV3Element element;

  @override
  State<PopupV3Countdown> createState() => _PopupV3CountdownState();
}

class _PopupV3CountdownState extends State<PopupV3Countdown>
    with WidgetsBindingObserver {
  late PopupV3CountdownConfig _config = PopupV3CountdownConfig.parse(
    widget.element.style,
  );
  Timer? _timer;
  bool _closed = false;
  bool _foreground = true;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _tick(repaint: false);
  }

  @override
  void didUpdateWidget(PopupV3Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.element != widget.element) {
      _config = PopupV3CountdownConfig.parse(widget.element.style);
      _tick(repaint: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (foreground) {
      _tick();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Пересчитать: закрыть попап в момент окончания или поставить следующий тик.
  void _tick({bool repaint = true}) {
    _timer?.cancel();
    _timer = null;
    if (!mounted || _closed) return;
    final scope = PopupV3Scope.of(context);
    final now = scope.clock.now();
    if (_config.closes(now)) {
      _closed = true;
      // Не посреди сборки: закрытие перестраивает слой попапа.
      scheduleMicrotask(scope.onClose);
      return;
    }
    if (repaint) setState(() {});
    final left = _config.left(now);
    if (left == null || left == Duration.zero || !_foreground) return;
    // Показ — целые секунды вниз, как на сайте: следующая смена — сразу, как остаток
    // станет меньше текущего целого числа секунд.
    final rest = left.inMicroseconds % Duration.microsecondsPerSecond;
    _timer = scope.clock.timer(Duration(microseconds: rest + 1), _tick);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = PopupV3Scope.of(context);
    final element = widget.element;
    return Text(
      popupV3CountdownText(_config, scope.clock.now(), scope.variables.apply),
      textAlign: element.messageAlign,
      style: popupV3TextStyle(
        element.box,
        fontSize: element.messageFontSize,
        fontWeight: element.messageFontWeight,
      ),
    );
  }
}
