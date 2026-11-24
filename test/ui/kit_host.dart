import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

/// The two schemes of the kit with their colours from the design file.
const List<(Brightness, PersonalizationColors)> kitSchemes = [
  (Brightness.light, PersonalizationColors.light),
  (Brightness.dark, PersonalizationColors.dark),
];

/// [child] in the middle of an app in the light or the dark scheme.
Widget kitHost(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: ThemeData(),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Scaffold(body: Center(child: child)),
    );

/// What the kit asked the host to draw: the asset, its size and its colour.
class KitIcon extends StatelessWidget {
  const KitIcon(this.asset, this.size, this.color, {super.key});

  final String asset;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ColoredBox(color: color),
  );
}

/// The host's icon renderer of the tests.
Widget kitIcon(BuildContext context, String asset, double size, Color color) =>
    KitIcon(asset, size, color);

/// The icons asked for by the kit, in the order of the tree.
List<KitIcon> kitIcons(WidgetTester tester) =>
    tester.widgetList<KitIcon>(find.byType(KitIcon)).toList();

/// The only icon of [asset].
KitIcon kitIconOf(WidgetTester tester, String asset) =>
    tester.widget<KitIcon>(kitIconFinder(asset));

Finder kitIconFinder(String asset) => find.byWidgetPredicate(
  (widget) => widget is KitIcon && widget.asset == asset,
);

/// The style [text] is drawn with.
TextStyle kitTextStyle(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!;

/// The height of a line of [style], as in the design file.
double kitLineHeight(TextStyle style) => style.fontSize! * style.height!;

/// The decoration of the container of [finder] (its first one with a decoration).
BoxDecoration kitDecoration(WidgetTester tester, Finder finder) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: finder, matching: find.byType(DecoratedBox)),
  );
  return boxes.first.decoration as BoxDecoration;
}
