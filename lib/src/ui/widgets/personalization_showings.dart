import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Показы экрана кита: первый и каждый следующий после того, как экран был скрыт. По
/// ним экраны кабинета сообщают себя попапам v3, избранное перезапрашивает блок, а
/// подписки повторяют неудачную загрузку. Из пакета не экспортируется.
///
/// Скрыт — поддерево экрана не тикает ([TickerMode] выключен). Так Overlay навигатора
/// выключает маршрут под непрозрачной страницей, когда её переход закончился, — какой
/// бы ни была страница (`MaterialPageRoute`, `PageRouteBuilder`, `fullscreenDialog`,
/// страница корневого навигатора над вложенным), — и вкладки `CupertinoTabScaffold`,
/// `TickerMode` и `Visibility` хоста без `maintainAnimation`. Диалог, шит и прозрачный
/// маршрут экран не скрывают: их закрытие — не показ. `IndexedStack` тикеры скрытых
/// детей не выключает: переключение его вкладок показом не считается.
///
/// Показ засчитывается, когда экран снова тикает и его маршрут — верхний в своём
/// навигаторе: жест «назад», отпущенный на полпути, на время приоткрывает экран, но
/// показом не считается. И после кадра: попап, который вызовет показ, не встаёт посреди
/// сборки.
mixin PersonalizationShowings<T extends StatefulWidget> on State<T> {
  ValueListenable<TickerModeData>? _ticker;
  ModalRoute<Object?>? _route;
  bool _shown = false;
  bool _hidden = false;
  bool _checking = false;

  /// Экран показан; [first] — впервые за жизнь экрана.
  @protected
  void shown({required bool first});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Зависимость и от маршрута: стал ли он верхним, этот метод узнаёт сразу.
    _route = ModalRoute.of(context);
    final ticker = TickerMode.getValuesNotifier(context);
    if (!identical(ticker, _ticker)) {
      _ticker?.removeListener(_changed);
      _ticker = ticker..addListener(_changed);
    }
    _changed();
  }

  @override
  void dispose() {
    _ticker?.removeListener(_changed);
    super.dispose();
  }

  bool get _ticking => _ticker?.value.enabled ?? true;

  /// Зовётся посреди сборки: скрытие помечается сразу, показ проверяется после кадра.
  void _changed() {
    if (!_ticking) _hidden = true;
    if (_checking) return;
    _checking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (mounted) _check();
    });
  }

  void _check() {
    if (!_ticking) {
      _hidden = true;
      return;
    }
    if (!(_route?.isCurrent ?? true) || (_shown && !_hidden)) return;
    final first = !_shown;
    _shown = true;
    _hidden = false;
    shown(first: first);
  }
}
