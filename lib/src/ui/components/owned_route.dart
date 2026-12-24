import 'package:flutter/widgets.dart';

/// Маршрут, который виджет открыл над своим экраном — меню, просмотр фото — и который без
/// него не остаётся: владелец закрывает его, когда уходит сам. Содержимое маршрута
/// оборачивает [ClosesWhenCovered]. Из пакета не экспортируется.
class OwnedRoute {
  Route<Object?>? _route;

  /// Открывает [route] вместо прежнего.
  Future<T?> push<T>(NavigatorState navigator, Route<T> route) {
    close();
    _route = route;
    return navigator.push(route);
  }

  /// Зовётся из `didChangeDependencies` владельца: его страница закрывается, спрятана
  /// ([Visibility], вкладка `IndexedStack`) или в её навигаторе открыли другую, а маршрут
  /// стоит в корневом, — маршрут закрывается.
  void check(BuildContext context) {
    final route = _route;
    // Зависимости — всегда: иначе смена, случившаяся позже, сюда не придёт.
    final page = ModalRoute.of(context);
    final visible = Visibility.of(context);
    if (route == null || !route.isActive) return;
    if (!visible ||
        page != null &&
            (!page.isActive ||
                !page.isCurrent && page.navigator != route.navigator)) {
      close();
    }
  }

  /// Закрывает маршрут, где бы он ни был в стеке; закрытый — ничего.
  void close() {
    final route = _route;
    _route = null;
    if (route != null) _remove(route);
  }

  /// После кадра: зовут и посреди сборки, и из `dispose`, а навигатор её меняет.
  static void _remove(Route<Object?> route) {
    if (!route.isActive) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      })
      ..scheduleFrame();
  }
}

/// Содержимое маршрута, который не ждёт под другим экраном: закрыла его непрозрачная
/// страница — маршрут убирается и потом сам не появится. Диалог и шит поверх его не
/// закрывают; за вкладкой и страницей самого владельца смотрит [OwnedRoute.check].
class ClosesWhenCovered extends StatelessWidget {
  const ClosesWhenCovered({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final covered = !TickerMode.valuesOf(context).enabled;
    final route = ModalRoute.of(context);
    if (covered && route != null) OwnedRoute._remove(route);
    return child;
  }
}
