// What a host opens over a kit screen, for the tests of its showings: a page hides the
// screen and closing it is a showing; a dialog or a sheet does not hide it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opaque pages of every kind a host may push over a kit screen.
final Map<String, Route<void> Function()> pagesOver =
    <String, Route<void> Function()>{
      'MaterialPageRoute': () =>
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      'PageRouteBuilder': () =>
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
      'fullscreenDialog': () => MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const SizedBox(),
      ),
    };

/// What opens over a kit screen without hiding it.
final Map<String, void Function(BuildContext context)> notPagesOver =
    <String, void Function(BuildContext context)>{
      'showDialog': (context) =>
          showDialog<void>(context: context, builder: (_) => const SizedBox()),
      'showModalBottomSheet': (context) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => const SizedBox(height: 100),
      ),
    };

/// Pushes [route] on [navigator], lets it settle, runs [whileOpen], and closes it.
Future<void> openAndClose(
  WidgetTester tester,
  NavigatorState navigator,
  Route<void> route, {
  void Function()? whileOpen,
}) async {
  navigator.push(route);
  await tester.pumpAndSettle();
  whileOpen?.call();
  navigator.pop();
  await tester.pumpAndSettle();
}

/// Opens [open] over the screen of [navigator], lets it settle, and closes it.
Future<void> showAndClose(
  WidgetTester tester,
  NavigatorState navigator,
  void Function(BuildContext context) open,
) async {
  open(navigator.context);
  await tester.pumpAndSettle();
  navigator.pop();
  await tester.pumpAndSettle();
}

/// [screen] in a tab with a navigator of its own ([inner]), the first of two; what is
/// over it in the navigator of the app is not its neighbour.
Widget tabApp(
  GlobalKey<NavigatorState> inner,
  ValueNotifier<int> tab,
  Widget screen,
) => MaterialApp(
  home: ValueListenableBuilder<int>(
    valueListenable: tab,
    builder: (_, index, _) => IndexedStack(
      index: index,
      children: [
        Navigator(
          key: inner,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => Scaffold(body: screen)),
        ),
        const SizedBox(),
      ],
    ),
  ),
);

/// An app on iOS (its pages go back with a swipe from the left edge) with [home].
Widget iosApp(GlobalKey<NavigatorState> key, Widget home) => MaterialApp(
  theme: ThemeData(platform: TargetPlatform.iOS),
  navigatorKey: key,
  home: home,
);

/// A back swipe from the left edge of an iOS page: let go a fifth of the way in, it
/// springs back; [all] the way, the page goes.
Future<void> swipeBack(WidgetTester tester, {required bool all}) async {
  final gesture = await tester.startGesture(const Offset(5, 300));
  for (var i = 0; i < 4; i++) {
    await gesture.moveBy(Offset(all ? 150 : 20, 0));
    await tester.pump();
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

/// A page to swipe back from.
Route<void> iosPage() => MaterialPageRoute<void>(
  builder: (_) => const Scaffold(body: SizedBox.expand()),
);
