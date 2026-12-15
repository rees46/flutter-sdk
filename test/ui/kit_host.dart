import 'dart:typed_data';
import 'dart:ui' as ui;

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

/// A picture of one colour, `width` x `height`, as the host would give it.
Future<MemoryImage> kitPicture(
  WidgetTester tester, {
  int width = 8,
  int height = 8,
  Color color = Colors.green,
}) async {
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint()..color = color);
    final image = await recorder.endRecording().toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  return MemoryImage(bytes!);
}

/// A picture that does not load.
final MemoryImage kitBrokenPicture = MemoryImage(
  Uint8List.fromList(<int>[1, 2, 3]),
);

/// [image] loaded, so that it is drawn in the next frame.
Future<void> kitLoad(WidgetTester tester, ImageProvider image) async {
  await tester.runAsync(
    () => precacheImage(image, tester.element(find.byType(Scaffold).first)),
  );
  await tester.pumpAndSettle();
}
