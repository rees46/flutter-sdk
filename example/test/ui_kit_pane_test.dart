import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk_example/ui_kit_pane.dart';

/// Titles of the exhibits of the open tab, scrolled through from the top; an exhibit that
/// does not fit fails the test.
Future<Set<String>> _walk(WidgetTester tester) async {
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
      tester.widgetList<Text>(find.byType(Text)).map((text) => text.data ?? ''),
    );
    if (position.pixels >= position.maxScrollExtent) return titles;
    position.jumpTo((position.pixels + 400).clamp(0, position.maxScrollExtent));
  }
}

const Map<String, List<String>> _exhibits = {
  'Components': [
    'Button',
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
    'Search Results Title',
    'Badge',
    'Status',
    'Avatar',
    'Checkbox',
    'Dots — bar and round (on dark too), Count, Rating',
    'Rating Full',
    'Review Stars',
    'Progress Bar',
    'State',
    'Modal Bar, Alert Bar',
    'Icons',
  ],
  'Cards': [
    'Cart and orders: Cart Item',
    'Cart and orders: Cart Bar',
    'Cart and orders: Order Product',
    'Cart and orders: Order Card',
    'Cart and orders: Category Card',
    'Messages: Message Group',
    'Messages: Message',
    'Profile: Profile Card',
    'Product gallery',
    'Reviews: Rating Summary, Rating Bars',
    'Reviews: Reviewed Product',
    'Reviews: User Review',
    'Reviews: Product Review',
    'Reviews: Review Photos',
    'Reviews: Input Field with many lines',
  ],
};

void main() {
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: tab, value: names) in _exhibits.entries) {
      testWidgets('every exhibit of $tab fits a phone, ${brightness.name}', (
        tester,
      ) async {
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
        if (tab != 'Components') {
          await tester.tap(find.text(tab));
          // Past the swipe between the tabs.
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        final titles = await _walk(tester);
        for (final name in names) {
          expect(
            titles.where(
              (title) => title.startsWith('$name —') || title == name,
            ),
            isNotEmpty,
            reason: name,
          );
        }
      });
    }
  }
}
