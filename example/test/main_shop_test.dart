import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/main_shop.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_cart.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The shop's cart and favorites read the platform's storage: here, from memory.
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  testWidgets('the shop-only demo opens the shop, without the tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const ShopApp());

    // No app bar: the kit's Header starts under the status bar.
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(PersonalizationHeader), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('REES46 SDK init demo'), findsNothing);
    expect(REES46.isInitialized(demoShopId), isTrue);
    await _unmount(tester);
  });

  testWidgets('home searches from the field under its Header', (tester) async {
    await tester.pumpWidget(const ShopApp());
    expect(find.byType(PersonalizationInstantSearchField), findsNothing);
    // The field at rest; the round search button is gone.
    final rest = find.byType(PersonalizationInputField);
    expect(rest, findsOneWidget);
    expect(_round('Search'), findsNothing);

    await tester.tap(rest);
    await tester.pump();
    await tester.pump();
    // The search field takes the row's place, focused, the rest of home steps aside,
    // and the Header stays.
    expect(find.byType(PersonalizationHeader), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.byType(PersonalizationInstantSearchField), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(find.byType(PersonalizationStories).hitTestable(), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.byType(PersonalizationInstantSearchField), findsNothing);
    expect(find.byType(PersonalizationInputField), findsOneWidget);

    // Back closes the search, not the screen.
    await tester.tap(find.byType(PersonalizationInputField));
    await tester.pump();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(find.byType(PersonalizationInstantSearchField), findsNothing);
    expect(find.text('Shop'), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('the Header\'s cart from the search mode leaves the mode first; '
      'back finds home without it', (tester) async {
    await tester.pumpWidget(const ShopApp());
    await tester.tap(find.byType(PersonalizationInputField));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PersonalizationInstantSearchField), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Cart'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ShopCartScreen), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>(),
      isNull,
    );

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ShopCartScreen), findsNothing);
    expect(find.byType(PersonalizationInstantSearchField), findsNothing);
    expect(find.byType(PersonalizationInputField), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('the popups menu of the header lists the demo popups', (
    tester,
  ) async {
    await tester.pumpWidget(const ShopApp());

    // The home's loaders keep animating: pumps of a set length, not until it settles.
    await tester.tap(_round('Show popup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (final popup in demoManualPopups) {
      expect(find.text(popup.label), findsOneWidget);
    }

    // A pick closes the menu; the popup itself comes from the server.
    await tester.tap(find.text(demoManualPopups.first.label));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(demoManualPopups.first.label), findsNothing);
    await _unmount(tester);
  });

  testWidgets('the shop home stories share over API v3 in the demo scheme', (
    tester,
  ) async {
    await tester.pumpWidget(const ShopApp());

    // The home's block runs under PersonalizationStoriesV3 with the demo's API v3 host.
    final stories = tester.widget<PersonalizationStoriesV3>(
      find.ancestor(
        of: find.byType(PersonalizationStories),
        matching: find.byType(PersonalizationStoriesV3),
      ),
    );
    expect(stories.ownApiV3Domain, demoStoriesApiV3Domain);
    expect(
      stories.shareUrlTransform!(
        'https://demo.rees46.ru/?r46_stories=c&r46_story=40&r46_slide=37',
      ),
      'rees46flutter://demo.rees46.ru/?r46_stories=c&r46_story=40&r46_slide=37',
    );
    await _unmount(tester);
  });
}

/// The round button of the shop's header called [label].
Finder _round(String label) => find.byWidgetPredicate(
  (widget) => widget is ShopRoundButton && widget.label == label,
);

/// Drops the shop and runs out the timeouts of its requests, which have no host here.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(minutes: 1));
}
