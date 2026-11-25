import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk_example/ui_kit_pane.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'every exhibit of Components fits a phone, ${brightness.name}',
      (tester) async {
        // Wide enough for the test font, whose letters are squares.
        tester.view.physicalSize = const Size(412, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const UiKitPane(shopId: 'shop'),
          ),
        );
        final titles = <String>{};
        // The loader turns forever: no settling here.
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(ListView).first,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        while (true) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          titles.addAll(
            tester
                .widgetList<Text>(find.byType(Text))
                .map((text) => text.data ?? ''),
          );
          if (position.pixels >= position.maxScrollExtent) break;
          position.jumpTo(
            (position.pixels + 400).clamp(0, position.maxScrollExtent),
          );
        }
        for (final name in [
          'Button Group',
          'Input Field',
          'Field Label, Field Message',
          'Toggle',
          'Radio',
          'Radio with Label',
          'Radio Group',
          'Page Title',
          'Section Title',
          'Message Date',
          'Header',
          'Drawer',
          'Menu Item',
          'Dropdown',
          'Badge',
          'Status',
          'Avatar',
          'Checkbox',
          'Rating Full',
          'Review Stars',
          'Progress Bar',
          'State',
          'Modal Bar, Alert Bar',
          'Icons',
        ]) {
          expect(
            titles.where(
              (title) => title.startsWith('$name —') || title == name,
            ),
            isNotEmpty,
            reason: name,
          );
        }
      },
    );
  }
}
