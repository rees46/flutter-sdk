import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Показы экрана кита: первый и каждый следующий после того, как экран был скрыт. По
/// ним экраны кабинета сообщают себя попапам v3, избранное перезапрашивает блок, а
/// подписки повторяют неудачную загрузку. Из пакета не экспортируется.
///
/// Скрыт — поддерево экрана не тикает ([TickerMode] выключен) или спрятано
/// [Visibility]. Так Overlay навигатора выключает маршрут под непрозрачной страницей,
/// когда её переход закончился, — какой бы ни была страница (`MaterialPageRoute`,
/// `PageRouteBuilder`, `fullscreenDialog`, страница корневого навигатора над вложенным),
/// — и вкладки `CupertinoTabScaffold`, `TickerMode` и `Visibility` хоста. `IndexedStack`
/// прячет скрытых детей [Visibility]: возврат на его вкладку — показ. Диалог, шит и
/// прозрачный маршрут экран не скрывают: их закрытие — не показ.
///
/// Показ засчитывается, когда экран снова на виду и его маршрут — верхний в своём
/// навигаторе: жест «назад», отпущенный на полпути, на время приоткрывает экран, но
/// показом не считается. И после кадра: попап, который вызовет показ, не встаёт посреди
/// сборки.
///
/// Тот же признак — [showing]: пока экран не показан, экраны входа и регистрации не
/// перехватывают «назад», не ставят фокус и не ведут таймер.
mixin PersonalizationShowings<T extends StatefulWidget> on State<T> {
  ValueListenable<TickerModeData>? _ticker;
  ModalRoute<Object?>? _route;
  bool _visible = true;
  bool _shown = false;
  bool _hidden = false;
  bool _checking = false;
  bool? _wasShowing;

  /// Экран показан; [first] — впервые за жизнь экрана.
  @protected
  void shown({required bool first});

  /// Экран сейчас показан: на виду (тикает, не спрятан [Visibility]) и его маршрут —
  /// верхний. Читается в `build`: смену видимости и маршрута сборка видит сама, смену
  /// [TickerMode] — через [showingChanged].
  @protected
  bool get showing => _onScreen && (_route?.isCurrent ?? true);

  /// Экран на виду — тикает, не спрятан и не закрывается; в отличие от [showing], и под
  /// диалогом или шитом, которые его не скрывают.
  @protected
  bool get onScreen => _onScreen && (_route?.isActive ?? true);

  /// [showing] изменился, а сборки от этого не было (выключили или включили
  /// [TickerMode]); зовётся после кадра. По умолчанию ничего.
  @protected
  void showingChanged() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Зависимость и от маршрута: стал ли он верхним, этот метод узнаёт сразу. И от
    // Visibility: вкладку IndexedStack спрятали или показали — тоже.
    _route = ModalRoute.of(context);
    _visible = Visibility.of(context);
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

  bool get _onScreen => _ticking && _visible;

  /// Зовётся посреди сборки: скрытие помечается сразу, показ проверяется после кадра.
  void _changed() {
    if (!_onScreen) _hidden = true;
    if (_checking) return;
    _checking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (mounted) _check();
    });
  }

  void _check() {
    final now = showing;
    final was = _wasShowing;
    _wasShowing = now;
    if (was != null && was != now) showingChanged();
    if (!_onScreen) {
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
