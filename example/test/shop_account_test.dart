import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_subscriptions.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'account-test';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    ShopStores.reset();
    // A handle of the shop that sends nothing: the channel has no native side here.
    REES46.debugFactory = (config) => PersonalizationSdk(shopId: config.shopId);
    REES46.initialize(const REES46Config(shopId: _shop));
  });

  tearDown(() {
    REES46.reset();
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: demoTheme(Brightness.light),
        home: const Scaffold(
          body: SafeArea(child: ShopHeader(shopId: _shop)),
        ),
      ),
    );
  }

  testWidgets('the account of the Header opens the kit\'s account screen: '
      'Orders, Favorites and Subscriptions only, no profile, card or Log '
      'out; it reports "account" to popups v3 itself', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsOneWidget);
    final screen = tester.widget<PersonalizationAccountScreen>(
      find.byType(PersonalizationAccountScreen),
    );
    expect(screen.shopId, _shop);
    expect(screen.screenName, 'account');
    expect(screen.profile, isNull);
    expect(screen.loyalty, isNull);
    expect(screen.onLogout, isNull);
    expect(
      tester
          .widgetList<PersonalizationMenuItem>(
            find.byType(PersonalizationMenuItem),
          )
          .map((item) => item.label),
      ['Orders', 'Favorites', 'Subscriptions'],
    );
    expect(find.byType(PersonalizationProfileCard), findsNothing);
    expect(find.byType(PersonalizationLoyaltyCard), findsNothing);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'account');
    // Unnamed: the shop's navigator observer does not report it a second time.
    expect(
      ModalRoute.of(
        tester.element(find.byType(ShopAccountScreen)),
      )!.settings.name,
      isNull,
    );

    // The account's own account button does nothing; the system's back returns.
    await tester.tap(
      find.descendant(
        of: find.byType(ShopHeader),
        matching: find.bySemanticsLabel('Account'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsNothing);
  });

  testWidgets(
    'the kit\'s page title "Account" with back stands over the kit\'s '
    'screen; back returns',
    (tester) async {
      await pumpHome(tester);
      await tester.tap(find.bySemanticsLabel('Account'));
      await tester.pumpAndSettle();
      final title = find.byType(PersonalizationPageTitle);
      expect(title, findsOneWidget);
      expect(tester.widget<PersonalizationPageTitle>(title).title, 'Account');
      expect(
        find.descendant(of: title, matching: find.text('Account')),
        findsOneWidget,
      );
      // Over the screen, the Header above it.
      expect(
        tester.getBottomLeft(title).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byType(PersonalizationAccountScreen)).dy,
        ),
      );
      expect(
        tester.getTopLeft(title).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byType(ShopHeader).last).dy,
        ),
      );
      // As the other screens of the account: the kit's side margin.
      expect(tester.getTopLeft(title).dx, PersonalizationSpacing.paddingX);

      await tester.tap(
        find.descendant(of: title, matching: find.bySemanticsLabel('Back')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ShopAccountScreen), findsNothing);
    },
  );

  testWidgets('Subscriptions open the kit\'s screen with the shop\'s links and '
      'contact; it reports "subscriptions" to popups v3 itself', (
    tester,
  ) async {
    await pumpHome(tester);
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscriptions'));
    // The check never answers here (no native side): the kit's loader spins, so no
    // settling — the page's transition is let run out.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ShopSubscriptionsScreen), findsOneWidget);
    final screen = tester.widget<PersonalizationSubscriptionsScreen>(
      find.byType(PersonalizationSubscriptionsScreen),
    );
    expect(screen.links.map((link) => link.title), [
      'Mailing rules',
      'Privacy policy',
      'Advertising consent',
    ]);
    expect(screen.links.map((link) => link.url).toSet(), {'https://rees46.ru'});
    expect(screen.contacts, 'support@demostore.ru');
    expect(screen.onContactClick, isNotNull);
    expect(screen.customRows, isEmpty);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'subscriptions');
    // Unnamed: the shop's navigator observer does not report it a second time.
    expect(
      ModalRoute.of(
        tester.element(find.byType(PersonalizationSubscriptionsScreen)),
      )!.settings.name,
      isNull,
    );

    expect(find.byType(PersonalizationLoader), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back').last);
    await tester.pumpAndSettle();
    expect(find.byType(ShopSubscriptionsScreen), findsNothing);
    expect(find.byType(ShopAccountScreen), findsOneWidget);
  });
}
