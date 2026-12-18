import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'kit_host.dart';
import 'showings_support.dart';

/// The finished order of the mock-up 686:7267.
const PersonalizationOrder _received = PersonalizationOrder(
  id: 'o-345',
  number: '345',
  statusText: 'Received on September 30',
  delivery: 'Courier',
  status: PersonalizationOrderStatus.success,
  finished: true,
  items: [
    PersonalizationOrderItem(id: 'a', price: '500 ₽', quantity: 2),
    PersonalizationOrderItem(id: 'b', price: '1 500 ₽'),
  ],
  totals: PersonalizationOrderTotals(
    title: '2 items',
    rows: [
      PersonalizationOrderTotalsRow(label: 'Subtotal', value: '2 000 ₽'),
      PersonalizationOrderTotalsRow(
        label: 'Delivery',
        note: 'Courier:',
        value: '250 ₽',
      ),
    ],
    total: PersonalizationOrderTotalsRow(label: 'Paid', value: '1 250 ₽'),
  ),
);

/// The screen in a 400×600 box (or [width]×600) at the top of an app (the test
/// window is 800×600).
Widget _host(
  Widget screen, {
  EdgeInsets padding = EdgeInsets.zero,
  double width = 400,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), padding: padding),
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, height: 600, child: screen),
    ),
  ),
);

Finder get _buttons => find.byType(PersonalizationButton);

List<String?> _labels(WidgetTester tester) => [
  for (final button in tester.widgetList<PersonalizationButton>(_buttons))
    button.label,
];

void main() {
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side: popups v3 live per
  /// shop for the whole process. Nothing goes to a server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'order-shop-${shops++}');

  group('title', () {
    testWidgets('"Order #" and the number', (tester) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(order: _received, screenName: null),
        ),
      );
      expect(find.text('Order #345'), findsOneWidget);
      expect(find.byType(PersonalizationPageTitle), findsOneWidget);
    });

    testWidgets('no number, or an empty one: the id', (tester) async {
      for (final number in [null, '']) {
        await tester.pumpWidget(
          _host(
            PersonalizationOrderScreen(
              order: PersonalizationOrder(
                id: 'demo-17',
                number: number,
                statusText: 'Placed',
              ),
              screenName: null,
            ),
          ),
        );
        expect(find.text('Order #demo-17'), findsOneWidget);
      }
    });

    testWidgets('the host\'s format', (tester) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            titleFormat: 'Заказ №%s',
          ),
        ),
      );
      expect(find.text('Заказ №345'), findsOneWidget);
      expect(
        PersonalizationOrderScreen.titleOf(_received, 'Order %s of %s'),
        'Order 345 of 345',
      );
    });

    testWidgets('back', (tester) async {
      var backs = 0;
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            onBack: () => backs++,
            iconBuilder: kitIcon,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(backs, 1);
    });
  });

  group('content', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the header: the status bar, the status 20/28, the delivery '
          '16/20 Text/Hint, 16 under the title, ${brightness.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 600,
                // Short: the test font draws every letter as wide as it is high.
                child: PersonalizationOrderScreen(
                  order: PersonalizationOrder(
                    id: '1',
                    statusText: 'Received',
                    delivery: 'Courier',
                    status: PersonalizationOrderStatus.success,
                  ),
                  screenName: null,
                ),
              ),
            ),
          ),
        );
        final status = kitTextStyle(tester, 'Received');
        expect(status.fontSize, 20);
        expect(kitLineHeight(status), 28);
        expect(status.color, colors.textPrimary);
        final delivery = kitTextStyle(tester, 'Courier');
        expect(delivery.fontSize, 16);
        expect(kitLineHeight(delivery), 20);
        expect(delivery.color, colors.textHint);
        final bar = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(IntrinsicHeight),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect((bar.decoration as BoxDecoration).color, colors.semanticSuccess);
        final header = tester.getRect(find.byType(IntrinsicHeight));
        expect(header.top, PersonalizationPageTitle.height + 16);
        expect(header.left, 16);
        expect(header.height, 48);
        expect(
          tester.getTopLeft(find.text('Received')).dx - header.left,
          4 + 12,
        );
      });
    }

    testWidgets('the products 4 apart from the side margin, 16 under the '
        'header, with "2 pcs" and "1 pc"; a tap gives the order and the '
        'product', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            onProductClick: (order, item) => taps.add('${order.id}/${item.id}'),
          ),
        ),
      );
      final products = find.byType(PersonalizationOrderProduct);
      expect(products, findsNWidgets(2));
      final first = tester.getRect(products.first);
      final second = tester.getRect(products.last);
      expect(first.left, 16);
      expect(second.left - first.right, 4);
      expect(
        first.top - tester.getRect(find.byType(IntrinsicHeight)).bottom,
        16,
      );
      expect(find.text('2 pcs'), findsOneWidget);
      expect(find.text('1 pc'), findsOneWidget);
      await tester.tap(products.last);
      expect(taps, ['o-345/b']);
    });

    testWidgets('the badge takes the host\'s text; no quantity, no badge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: const PersonalizationOrder(
              id: '1',
              statusText: 'Placed',
              items: [
                PersonalizationOrderItem(id: 'a', price: '1', quantity: 3),
                PersonalizationOrderItem(id: 'b', price: '2', quantity: 0),
              ],
            ),
            screenName: null,
            quantityText: (quantity) => '× $quantity',
          ),
        ),
      );
      expect(
        [
          for (final product in tester.widgetList<PersonalizationOrderProduct>(
            find.byType(PersonalizationOrderProduct),
          ))
            product.quantityText,
        ],
        ['× 3', null],
      );
      expect(PersonalizationOrderScreen.defaultQuantityText(1), '1 pc');
      expect(PersonalizationOrderScreen.defaultQuantityText(5), '5 pcs');
    });

    testWidgets('the strip goes under the right edge and scrolls', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: PersonalizationOrder(
              id: '1',
              statusText: 'Placed',
              items: [
                for (var i = 0; i < 6; i++)
                  PersonalizationOrderItem(id: '$i', price: '$i'),
              ],
            ),
            screenName: null,
          ),
        ),
      );
      final strip = find.ancestor(
        of: find.byType(PersonalizationOrderProduct).first,
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getRect(strip.first).left, 0);
      expect(tester.getRect(strip.first).right, 400);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the totals 16 under the products; none, no block', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(order: _received, screenName: null),
        ),
      );
      final totals = find.byType(PersonalizationOrderTotalsView);
      expect(totals, findsOneWidget);
      expect(
        tester.widget<PersonalizationOrderTotalsView>(totals).totals,
        same(_received.totals),
      );
      final strip = find.ancestor(
        of: find.byType(PersonalizationOrderProduct).first,
        matching: find.byType(SingleChildScrollView),
      );
      expect(
        tester.getTopLeft(totals).dy - tester.getBottomLeft(strip.first).dy,
        16,
      );
      expect(tester.getRect(totals).left, 16);
      expect(tester.getRect(totals).right, 400 - 16);
      expect(find.text('Paid'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(
            order: PersonalizationOrder(id: '1', statusText: 'Placed'),
            screenName: null,
          ),
        ),
      );
      expect(totals, findsNothing);
      expect(find.byType(PersonalizationOrderProduct), findsNothing);

      // Empty totals are no block either: the content ends 16 under the header.
      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(
            order: PersonalizationOrder(
              id: '1',
              statusText: 'Placed',
              totals: PersonalizationOrderTotals(),
            ),
            screenName: null,
          ),
        ),
      );
      expect(totals, findsNothing);
      expect(tester.getSize(find.byType(SingleChildScrollView)).height, 600);
    });
  });

  group('buttons', () {
    testWidgets('none of the handlers: no panel', (tester) async {
      await tester.pumpWidget(
        _host(
          const PersonalizationOrderScreen(order: _received, screenName: null),
        ),
      );
      expect(_buttons, findsNothing);
    });

    testWidgets('only those with a handler, Secondary MD with their icons, '
        'equal and 16 apart, pinned at the bottom; each gives the order', (
      tester,
    ) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            onRepeat: (order) => taps.add('repeat ${order.id}'),
            onReturn: (order) => taps.add('return ${order.id}'),
            iconBuilder: kitIcon,
          ),
        ),
      );
      expect(_labels(tester), ['Repeat', 'Return']);
      final buttons = tester.widgetList<PersonalizationButton>(_buttons);
      expect(
        [for (final button in buttons) button.iconStart],
        [
          PersonalizationIcons.arrowRotateCw,
          PersonalizationIcons.arrowToTopBar,
        ],
      );
      for (final button in buttons) {
        expect(button.size, PersonalizationButtonSize.md);
        expect(button.view, PersonalizationButtonView.secondary);
      }
      final repeat = tester.getRect(_buttons.first);
      final ret = tester.getRect(_buttons.last);
      expect(repeat.left, 16);
      expect(ret.right, 400 - 16);
      expect(ret.left - repeat.right, 16);
      expect(repeat.width, ret.width);
      expect(repeat.bottom, 600 - 16);
      expect(repeat.height, 40);

      await tester.tap(find.text('Repeat'));
      await tester.tap(find.text('Return'));
      expect(taps, ['repeat o-345', 'return o-345']);

      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            onRepeat: (_) {},
            onReturn: (_) {},
            onCancel: (order) => taps.add('cancel ${order.id}'),
            iconBuilder: kitIcon,
          ),
        ),
      );
      expect(_labels(tester), ['Repeat', 'Return', 'Cancel']);
      expect(
        tester.widget<PersonalizationButton>(_buttons.last).iconStart,
        PersonalizationIcons.crossLarge,
      );
      await tester.tap(find.text('Cancel'));
      expect(taps.last, 'cancel o-345');

      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            screenName: null,
            onCancel: (_) {},
            repeatText: 'Повторить',
            cancelText: 'Отменить',
          ),
        ),
      );
      expect(_labels(tester), ['Отменить']);
      expect(tester.getRect(_buttons).width, 400 - 32);
    });

    for (final width in [360.0, 402.0]) {
      testWidgets('three buttons fit in $width: the icon next to the label in '
          'the middle of each, a long label cut with an ellipsis', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            PersonalizationOrderScreen(
              order: _received,
              screenName: null,
              onRepeat: (_) {},
              onReturn: (_) {},
              onCancel: (_) {},
              repeatText: 'Repeat the whole order',
              returnText: 'Go',
              iconBuilder: kitIcon,
            ),
            width: width,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(_buttons, findsNWidgets(3));
        for (var i = 0; i < 3; i++) {
          final button = tester.getRect(_buttons.at(i));
          expect(button.width, moreOrLessEquals((width - 32 - 32) / 3));
          final icon = tester.getRect(
            find.descendant(of: _buttons.at(i), matching: find.byType(KitIcon)),
          );
          final label = tester.getRect(
            find.descendant(of: _buttons.at(i), matching: find.byType(Text)),
          );
          expect(icon.left, greaterThanOrEqualTo(button.left + 12));
          expect(label.right, lessThanOrEqualTo(button.right - 16 + 0.01));
          expect(label.left - icon.right, 8);
          // In the middle of the button's content box (12 at the start, 16 at the
          // end).
          expect(
            (icon.left + label.right) / 2,
            moreOrLessEquals(
              (button.left + 12 + button.right - 16) / 2,
              epsilon: 0.5,
            ),
          );
        }
        // "Go" fits with room to spare; the long one is cut.
        final go = tester.getRect(find.text('Go'));
        expect(go.width, 2 * 16);
        final long = find.text('Repeat the whole order');
        expect(tester.widget<Text>(long).overflow, TextOverflow.ellipsis);
        expect(tester.widget<Text>(long).maxLines, 1);
        expect(
          tester.getSize(long).width,
          lessThan('Repeat the whole order'.length * 16),
        );
      });
    }

    testWidgets('the content scrolls over the panel; the panel keeps clear of '
        'the bottom safe area', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: PersonalizationOrder(
              id: '1',
              statusText: 'Placed',
              items: const [PersonalizationOrderItem(id: 'a', price: '1')],
              totals: PersonalizationOrderTotals(
                rows: [
                  for (var i = 0; i < 20; i++)
                    PersonalizationOrderTotalsRow(label: 'Row $i', value: '$i'),
                ],
                total: const PersonalizationOrderTotalsRow(
                  label: 'Total',
                  value: '9',
                ),
              ),
            ),
            screenName: null,
            onRepeat: (_) {},
          ),
          padding: const EdgeInsets.only(bottom: 34),
        ),
      );
      expect(tester.getRect(_buttons).bottom, 600 - 34 - 16);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      // The end of the content right above the panel: 16 under the total.
      final panelTop = tester.getRect(_buttons).top - 16;
      expect(tester.getBottomLeft(find.text('Total')).dy, panelTop - 16);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without a panel the content keeps clear of the bottom safe '
        'area itself', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: PersonalizationOrder(
              id: '1',
              statusText: 'Placed',
              totals: PersonalizationOrderTotals(
                rows: [
                  for (var i = 0; i < 20; i++)
                    PersonalizationOrderTotalsRow(label: 'Row $i', value: '$i'),
                ],
              ),
            ),
            screenName: null,
          ),
          padding: const EdgeInsets.only(bottom: 34),
        ),
      );
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Row 19')).dy, 600 - 34 - 16);
    });

    testWidgets(
      'with no bound on the height (in a list) it takes its content',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  PersonalizationOrderScreen(
                    order: _received,
                    screenName: null,
                    onRepeat: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Repeat'), findsOneWidget);
        expect(
          tester.getTopLeft(_buttons).dy,
          greaterThan(
            tester
                .getBottomLeft(find.byType(PersonalizationOrderTotalsView))
                .dy,
          ),
        );
      },
    );
  });

  group('popups v3', () {
    testWidgets('the screen reports "order" when shown and again when a page '
        'over it is closed, not after a dialog', (tester) async {
      final sdk = newSdk();
      final engine = PopupsV3.of(sdk).engine;
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationOrderScreen(order: _received, sdk: sdk),
        ),
      );
      expect(engine.screen, 'order');
      for (final page in pagesOver.values) {
        engine.screenOpened('product');
        await openAndClose(tester, key.currentState!, page());
        expect(engine.screen, 'order');
      }
      for (final open in notPagesOver.values) {
        engine.screenOpened('elsewhere');
        await showAndClose(tester, key.currentState!, open);
        expect(engine.screen, 'elsewhere');
      }
    });

    testWidgets('a code of the host\'s; null reports nothing', (tester) async {
      final sdk = newSdk();
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            sdk: sdk,
            screenName: 'order_details',
          ),
        ),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, 'order_details');

      final other = newSdk();
      await tester.pumpWidget(
        _host(
          PersonalizationOrderScreen(
            order: _received,
            sdk: other,
            screenName: null,
          ),
        ),
      );
      await tester.pump();
      expect(PopupsV3.of(other).engine.screen, isNull);
    });

    testWidgets('no SDK: the screen works and says so once', (tester) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      try {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: key,
            home: const PersonalizationOrderScreen(
              order: _received,
              shopId: 'no-such-shop',
            ),
          ),
        );
        await tester.pump();
        await openAndClose(tester, key.currentState!, pagesOver.values.first());
        expect(tester.takeException(), isNull);
        expect(find.text('Order #345'), findsOneWidget);
        expect(
          logs.where((log) => log!.contains('the screen is not reported')),
          hasLength(1),
        );
      } finally {
        debugPrint = print;
      }
    });
  });
}
