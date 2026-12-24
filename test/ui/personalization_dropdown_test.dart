import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';
import 'showings_support.dart';

List<PersonalizationDropdownItem> _items(int count) => [
  for (int index = 1; index <= count; index++)
    PersonalizationDropdownItem(label: 'Item $index', enabled: index != 3),
];

BoxDecoration _itemDecoration(WidgetTester tester, String label) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

Finder get _menu => find.byType(PersonalizationDropdownMenu);

/// A dropdown whose choice the host keeps, aligned in the screen.
class _Host extends StatefulWidget {
  const _Host({
    required this.items,
    this.alignment = Alignment.topLeft,
    this.onSelected,
    this.textDirection = TextDirection.ltr,
    this.initial,
  });

  final List<PersonalizationDropdownItem> items;
  final Alignment alignment;
  final ValueChanged<int>? onSelected;
  final TextDirection textDirection;
  final int? initial;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int? _selected = widget.initial;

  @override
  Widget build(BuildContext context) => Align(
    alignment: widget.alignment,
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Directionality(
        textDirection: widget.textDirection,
        child: PersonalizationDropdown(
          items: widget.items,
          selectedIndex: _selected,
          onSelected: (index) {
            widget.onSelected?.call(index);
            setState(() => _selected = index);
          },
          iconBuilder: kitIcon,
          builder: (context, open) => GestureDetector(
            onTap: open,
            child: const ColoredBox(
              color: Colors.amber,
              child: SizedBox(width: 160, height: 40, child: Text('Open')),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the menu and its items, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        kitHost(
          PersonalizationDropdownMenu(
            items: _items(3),
            selectedIndex: 0,
            onSelected: (_) {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      final menu = kitDecoration(tester, _menu);
      expect(menu.color, colors.backgroundModal);
      expect(
        menu.borderRadius,
        BorderRadius.circular(PersonalizationRadius.buttonMd),
      );
      expect(menu.boxShadow, hasLength(PersonalizationElevation.e2.length));
      for (final (index, shadow) in menu.boxShadow!.indexed) {
        expect(shadow.color, colors.shadowHeavy);
        expect(shadow.offset, PersonalizationElevation.e2[index].offset);
      }

      expect(_itemDecoration(tester, 'Item 1').color, colors.textBrand);
      expect(kitTextStyle(tester, 'Item 1').color, colors.textLightPrimary);
      final check = kitIcons(tester).single;
      expect(check.asset, PersonalizationIcons.checkLarge);
      expect(check.size, 20);
      expect(check.color, colors.textLightPrimary);

      expect(_itemDecoration(tester, 'Item 2').color, isNull);
      expect(kitTextStyle(tester, 'Item 2').color, colors.textSecondary);
      expect(kitTextStyle(tester, 'Item 3').color, colors.textHint);
    });
  }

  testWidgets('sizes: items of 32 with 2 between them, 4 around', (
    tester,
  ) async {
    await tester.pumpWidget(
      kitHost(
        PersonalizationDropdownMenu(
          items: _items(5),
          selectedIndex: 0,
          onSelected: (_) {},
          iconBuilder: kitIcon,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final menu = tester.getRect(_menu);
    expect(menu.height, 176);
    Rect item(String label) => tester.getRect(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    expect(item('Item 1').height, 32);
    expect(item('Item 1').top - menu.top, 4);
    expect(item('Item 2').top - item('Item 1').bottom, 2);
    expect(item('Item 1').left - menu.left, 4);
    expect(item('Item 1').width, item('Item 2').width);
    expect(tester.getRect(find.text('Item 2')).left - item('Item 2').left, 12);
    expect(
      _itemDecoration(tester, 'Item 1').borderRadius,
      BorderRadius.circular(6),
    );
    final style = kitTextStyle(tester, 'Item 2');
    expect(style.fontSize, 16);
    expect(kitLineHeight(style), 24);
  });

  testWidgets('opens under its anchor, not narrower than it', (tester) async {
    await tester.pumpWidget(kitHost(_Host(items: _items(2))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final anchor = tester.getRect(
      find
          .ancestor(of: find.text('Open'), matching: find.byType(ColoredBox))
          .first,
    );
    final menu = tester.getRect(_menu);
    expect(menu.left, anchor.left);
    expect(menu.top, anchor.bottom + 4);
    expect(menu.width, 160);
    // The text is not drawn with the app's emergency style.
    expect(
      tester
          .widget<RichText>(
            find.descendant(
              of: find.text('Item 1'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .decoration,
      isNull,
    );
  });

  testWidgets('right to left it stands by the right edge of the anchor', (
    tester,
  ) async {
    await tester.pumpWidget(
      kitHost(
        _Host(
          items: const [
            PersonalizationDropdownItem(
              label: 'An item wider than the anchor is',
            ),
          ],
          alignment: Alignment.topRight,
          textDirection: TextDirection.rtl,
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.getRect(_menu).right, 800 - 40);
    expect(tester.getRect(_menu).width, greaterThan(160));
  });

  testWidgets('a selection closes the menu and reaches the host', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      kitHost(_Host(items: _items(4), onSelected: selected.add)),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(kitIcons(tester), isEmpty);

    // A disabled item is not selected and does not close the menu.
    await tester.tap(find.text('Item 3'));
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget);
    expect(selected, isEmpty);

    await tester.tap(find.text('Item 2'));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(selected, [1]);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      kitTextStyle(tester, 'Item 2').color,
      PersonalizationColors.light.textLightPrimary,
    );
  });

  testWidgets('a tap outside and the system back close it without a choice', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      kitHost(_Host(items: _items(2), onSelected: selected.add)),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(selected, isEmpty);
  });

  testWidgets('without room under the anchor it opens over it', (tester) async {
    await tester.pumpWidget(
      kitHost(_Host(items: _items(4), alignment: Alignment.bottomLeft)),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final anchor = tester.getRect(
      find
          .ancestor(of: find.text('Open'), matching: find.byType(ColoredBox))
          .first,
    );
    expect(tester.getRect(_menu).bottom, anchor.top - 4);
  });

  testWidgets(
    'longer than the screen it scrolls, opened at the selected item',
    (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(
        kitHost(
          _Host(
            items: _items(60),
            alignment: Alignment.center,
            initial: 49,
            onSelected: selected.add,
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final menu = tester.getRect(_menu);
      expect(menu.top, 8);
      expect(menu.bottom, 592);
      final item = tester.getRect(find.text('Item 50'));
      expect(item.top, greaterThan(menu.top));
      expect(item.bottom, lessThan(menu.bottom));

      await tester.drag(_menu, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Item 60'));
      await tester.pumpAndSettle();
      expect(selected, [59]);
    },
  );

  testWidgets('placed in a page the menu does not scroll the page', (
    tester,
  ) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          controller: controller,
          children: [
            const SizedBox(height: 550),
            PersonalizationDropdownMenu(items: _items(9), selectedIndex: 8),
            const SizedBox(height: 900),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
  });

  testWidgets('the reader gets the items as choices of one group', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(kitHost(_Host(items: _items(3), initial: 1)));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Item 2')),
      matchesSemantics(
        label: 'Item 2',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Item 3')),
      matchesSemantics(
        label: 'Item 3',
        isButton: true,
        hasSelectedState: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });

  group('the menu does not outlive its anchor', () {
    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(_menu, findsOneWidget);
    }

    testWidgets('the anchor goes from the screen, or its page from under the '
        'menu', (tester) async {
      final key = GlobalKey<NavigatorState>();
      final anchor = ValueNotifier<bool>(true);
      addTearDown(anchor.dispose);
      final selected = <int>[];
      final page = MaterialPageRoute<void>(
        builder: (_) => ValueListenableBuilder<bool>(
          valueListenable: anchor,
          builder: (_, there, _) => there
              ? _Host(items: _items(2), onSelected: selected.add)
              : const SizedBox(),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(navigatorKey: key, home: const SizedBox()),
      );
      key.currentState!.push(page);
      await tester.pumpAndSettle();
      await open(tester);
      anchor.value = false;
      await tester.pumpAndSettle();
      expect(_menu, findsNothing);

      anchor.value = true;
      await tester.pumpAndSettle();
      await open(tester);
      key.currentState!.removeRoute(page);
      await tester.pumpAndSettle();
      expect(_menu, findsNothing);
      expect(key.currentState!.canPop(), isFalse);
      expect(selected, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page over the screen closes it for good, a dialog or a '
        'sheet does not', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: _Host(items: _items(2)),
        ),
      );
      for (final page in pagesOver.values) {
        await open(tester);
        await openAndClose(tester, key.currentState!, page());
        expect(_menu, findsNothing);
      }
      for (final over in notPagesOver.values) {
        await open(tester);
        await showAndClose(tester, key.currentState!, over);
        expect(_menu, findsOneWidget);
        key.currentState!.pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('another tab closes it, in the navigator of the app and in '
        "the tab's own", (tester) async {
      for (final own in [false, true]) {
        final tab = ValueNotifier<int>(0);
        addTearDown(tab.dispose);
        final host = _Host(items: _items(2));
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: ValueListenableBuilder<int>(
              valueListenable: tab,
              builder: (_, index, _) => IndexedStack(
                index: index,
                children: [
                  if (own)
                    Navigator(
                      onGenerateRoute: (_) =>
                          MaterialPageRoute<void>(builder: (_) => host),
                    )
                  else
                    host,
                  const SizedBox(),
                ],
              ),
            ),
          ),
        );
        await open(tester);
        tab.value = 1;
        await tester.pumpAndSettle();
        tab.value = 0;
        await tester.pumpAndSettle();
        expect(_menu, findsNothing);
        await open(tester);
      }
    });
  });
}
