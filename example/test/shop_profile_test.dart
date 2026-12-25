import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_auth.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'profile-test';

/// The system's input field of the kit's field labelled [label].
Finder _input(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is PersonalizationInputField && widget.label == label,
  ),
  matching: find.byType(EditableText),
);

String _text(WidgetTester tester, String label) =>
    tester.widget<EditableText>(_input(label)).controller.text;

Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late List<(String, ProfileUpdateRequest)> profiles;
  late Future<void> Function(String, ProfileUpdateRequest) realSetProfile;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    ShopStores.reset();
    // A handle of the shop that sends nothing: the channel has no native side here.
    REES46.debugFactory = (config) => PersonalizationSdk(shopId: config.shopId);
    REES46.initialize(const REES46Config(shopId: _shop));
    profiles = <(String, ProfileUpdateRequest)>[];
    realSetProfile = shopSetProfile;
    shopSetProfile = (shopId, request) async => profiles.add((shopId, request));
  });

  tearDown(() {
    shopSetProfile = realSetProfile;
    REES46.reset();
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  /// [stored] on the device, the shop's Header in a tall window, the account open.
  Future<void> openAccount(WidgetTester tester, String? stored) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      shopCustomerKey: ?stored,
    });
    SharedPreferences.resetStatic();
    ShopStores.reset();
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: demoTheme(Brightness.light),
        home: const Scaffold(
          body: SafeArea(child: ShopHeader(shopId: _shop)),
        ),
      ),
    );
    await tester.runAsync(() => ShopStores.customer(_shop).ready);
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsOneWidget);
  }

  Future<void> openProfile(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopProfileScreen), findsOneWidget);
  }

  testWidgets('the pencil of the card opens "Personal info" with the stored '
      'customer: a record of the registration\'s one name gives the first '
      'name; the phone verified as the sign-in shows it, the e-mail not, no '
      '"Confirm e-mail"; it reports "profile" to popups v3 itself', (
    tester,
  ) async {
    await openAccount(tester, '{"phone":"+79991234567","name":"Anna Lee"}');
    final card = tester.widget<PersonalizationProfileCard>(
      find.byType(PersonalizationProfileCard),
    );
    expect(card.name, 'Anna Lee');
    expect(card.onEdit, isNotNull);
    await openProfile(tester);

    final screen = tester.widget<PersonalizationProfileEditScreen>(
      find.byType(PersonalizationProfileEditScreen),
    );
    expect(screen.shopId, _shop);
    expect(screen.screenName, 'profile');
    expect(
      screen.profile,
      const PersonalizationProfileForm(
        firstName: 'Anna Lee',
        phone: '+79991234567',
      ),
    );
    expect(screen.phoneVerified, isTrue);
    expect(screen.emailVerified, isFalse);
    expect(screen.onConfirmEmail, isNull);
    expect(_text(tester, 'First name'), 'Anna Lee');
    expect(_text(tester, 'Last name'), '');
    expect(_text(tester, 'Phone'), '+7 (999) 123-45-67');
    expect(_text(tester, 'E-mail'), '');
    expect(
      tester
          .widget<PersonalizationInputField>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PersonalizationInputField &&
                  widget.label == 'Phone',
            ),
          )
          .iconEnd,
      PersonalizationIcons.checkRosetteFill,
    );
    await tester.enterText(_input('E-mail'), 'anna@shop.io');
    await tester.pump();
    expect(find.text('Confirm e-mail'), findsNothing);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'profile');
    // Unnamed: the shop's navigator observer does not report it a second time.
    expect(
      ModalRoute.of(
        tester.element(find.byType(ShopProfileScreen)),
      )!.settings.name,
      isNull,
    );

    await tester.tap(find.bySemanticsLabel('Back').last);
    await tester.pumpAndSettle();
    expect(find.byType(ShopProfileScreen), findsNothing);
    expect(find.byType(ShopAccountScreen), findsOneWidget);
  });

  testWidgets('Save writes the SDK\'s profile — the first and the last name, '
      'the e-mail, the phone as the demo keeps it — and the customer on the '
      'device; "Changes saved"; back, the card has the new name and phone', (
    tester,
  ) async {
    await openAccount(
      tester,
      '{"phone":"+79991234567","firstName":"Anna","email":"old@shop.io"}',
    );
    await openProfile(tester);
    await tester.enterText(_input('First name'), 'Olga');
    await tester.enterText(_input('Last name'), 'Lee');
    await tester.enterText(_input('Phone'), '8 999 765 43 21');
    await tester.enterText(_input('E-mail'), 'olga@shop.io');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.runAsync(() => ShopStores.customer(_shop).ready);
    await tester.pump();
    expect(find.text('Changes saved'), findsOneWidget);

    final (shopId, request) = profiles.single;
    expect(shopId, _shop);
    expect(request.firstName, 'Olga');
    expect(request.lastName, 'Lee');
    expect(request.email, 'olga@shop.io');
    expect(request.phone, '+79997654321');
    const customer = ShopCustomer(
      phone: '+79997654321',
      firstName: 'Olga',
      lastName: 'Lee',
      email: 'olga@shop.io',
      verifiedPhone: '+79991234567',
    );
    expect(ShopStores.customer(_shop).customer, customer);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(shopCustomerKey)!), customer.toJson());
    // The store's newer data are the fields: the phone as the demo keeps it, not
    // verified — it is not the one confirmed by a code.
    expect(_text(tester, 'Phone'), '+7 (999) 765-43-21');
    expect(
      tester
          .widget<PersonalizationInputField>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PersonalizationInputField &&
                  widget.label == 'Phone',
            ),
          )
          .iconEnd,
      isNull,
    );
    await _toastGone(tester);

    await tester.tap(find.bySemanticsLabel('Back').last);
    await tester.pumpAndSettle();
    final card = tester.widget<PersonalizationProfileCard>(
      find.byType(PersonalizationProfileCard),
    );
    expect(card.name, 'Olga Lee');
    expect(card.details, '+7 (999) 765-43-21');
    expect(card.initials, 'OL');
  });

  testWidgets('a profile the server does not take: the screen\'s error, the '
      'customer on the device as it was, the log with the kind only', (
    tester,
  ) async {
    await openAccount(tester, '{"phone":"+79991234567","firstName":"Anna"}');
    await openProfile(tester);
    shopSetProfile = (_, _) async =>
        throw StateError('+79991234567 anna@shop.io');
    await tester.enterText(_input('E-mail'), 'anna@shop.io');
    await tester.pump();
    final logs = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    try {
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump();
    } finally {
      debugPrint = print;
    }
    expect(find.text('Could not save the changes. Try again.'), findsOneWidget);
    expect(
      ShopStores.customer(_shop).customer,
      const ShopCustomer(phone: '+79991234567', firstName: 'Anna'),
    );
    final lines = logs.whereType<String>().join('\n');
    expect(lines, contains('StateError'));
    expect(lines, isNot(contains('9991234567')));
    expect(lines, isNot(contains('anna@shop.io')));
    await _toastGone(tester);
  });

  test(
    'P12: an emptied phone or e-mail is not sent and dropped from the '
    'record, an emptied last name goes as "" and erases it; the save is ok',
    () async {
      await ShopStores.customer(_shop).signIn(
        const ShopCustomer(
          phone: '+79991234567',
          firstName: 'Anna',
          lastName: 'Lee',
          email: 'anna@shop.io',
        ),
      );
      final result = await shopSaveProfile(
        _shop,
        const PersonalizationProfileForm(firstName: 'Anna'),
      );
      expect(result, PersonalizationProfileSaveResult.ok);
      final request = profiles.single.$2;
      expect(request.firstName, 'Anna');
      expect(request.lastName, '');
      expect(request.email, isNull);
      expect(request.phone, isNull);
      expect(
        ShopStores.customer(_shop).customer,
        const ShopCustomer(
          phone: '',
          firstName: 'Anna',
          verifiedPhone: '+79991234567',
        ),
      );
    },
  );

  testWidgets('a customer with no phone: the card has the name and nothing '
      'under it', (tester) async {
    await openAccount(tester, '{"phone":"","firstName":"Anna"}');
    final card = tester.widget<PersonalizationProfileCard>(
      find.byType(PersonalizationProfileCard),
    );
    expect(card.name, 'Anna');
    expect(card.details, isNull);
  });

  testWidgets('signed out there is no card, so no "Personal info"', (
    tester,
  ) async {
    await openAccount(tester, null);
    expect(find.byType(PersonalizationProfileCard), findsNothing);
    expect(find.bySemanticsLabel('Edit'), findsNothing);
  });

  group('P2: the server answers after the customer changed', () {
    for (final (what, change) in <(String, Future<void> Function())>[
      ('signed out', () => ShopStores.customer(_shop).signOut()),
      (
        'another customer signed in',
        () => ShopStores.customer(
          _shop,
        ).signIn(const ShopCustomer(phone: '+79990000000', firstName: 'Ivan')),
      ),
    ]) {
      test('$what: the old customer is not written back, the answer is an '
          'error', () async {
        final store = ShopStores.customer(_shop);
        await store.signIn(
          const ShopCustomer(phone: '+79991234567', firstName: 'Anna'),
        );
        final answer = Completer<void>();
        shopSetProfile = (shopId, request) => answer.future;
        final result = shopSaveProfile(
          _shop,
          const PersonalizationProfileForm(
            firstName: 'Olga',
            phone: '+79991234567',
          ),
        );
        await change();
        final after = store.customer;
        answer.complete();
        expect(await result, const PersonalizationProfileSaveResult.error());
        expect(store.customer, after);
        final prefs = await SharedPreferences.getInstance();
        final stored = prefs.getString(shopCustomerKey);
        expect(
          stored == null ? null : ShopCustomer.fromJson(jsonDecode(stored)),
          after,
        );
      });
    }
  });

  testWidgets('P10: the phone is verified only while it is the one confirmed '
      'by a code: changed and saved it is not after reopening, changed back it '
      'is again; a record of before the field counts as confirmed', (
    tester,
  ) async {
    await openAccount(tester, '{"phone":"+79991234567","firstName":"Anna"}');
    PersonalizationProfileEditScreen screen() =>
        tester.widget<PersonalizationProfileEditScreen>(
          find.byType(PersonalizationProfileEditScreen),
        );
    Future<void> saveAndReopen() async {
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump();
      await _toastGone(tester);
      await tester.tap(find.bySemanticsLabel('Back').last);
      await tester.pumpAndSettle();
      await openProfile(tester);
    }

    await openProfile(tester);
    expect(screen().phoneVerified, isTrue);
    await tester.enterText(_input('Phone'), '8 999 765 43 21');
    await tester.pump();
    await saveAndReopen();
    expect(screen().profile.phone, '+79997654321');
    expect(screen().phoneVerified, isFalse);

    await tester.enterText(_input('Phone'), '+7 999 123 45 67');
    await tester.pump();
    await saveAndReopen();
    expect(screen().profile.phone, '+79991234567');
    expect(screen().phoneVerified, isTrue);
  });

  testWidgets('P11: an open Personal info closes once the customer signs out '
      'or another one signs in, and never shows the first one\'s data; the '
      'same customer\'s newer data replace the fields', (tester) async {
    await openAccount(tester, '{"phone":"+79991234567","firstName":"Anna"}');
    final store = ShopStores.customer(_shop);
    await openProfile(tester);
    await tester.enterText(_input('Last name'), 'Lee');
    await tester.pump();
    // Newer data of the same customer.
    await tester.runAsync(
      () => store.update(
        const ShopCustomer(phone: '+79991234567', firstName: 'Anna Maria'),
      ),
    );
    await tester.pump();
    expect(_text(tester, 'First name'), 'Anna Maria');
    expect(_text(tester, 'Last name'), '');

    await tester.runAsync(store.signOut);
    await tester.pump();
    expect(find.text('Anna Maria'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(ShopProfileScreen), findsNothing);
    expect(find.byType(ShopAccountScreen), findsOneWidget);

    await tester.runAsync(
      () => store.signIn(
        const ShopCustomer(phone: '+79991234567', firstName: 'Anna'),
      ),
    );
    await tester.pumpAndSettle();
    await openProfile(tester);
    await tester.runAsync(
      () => store.signIn(
        const ShopCustomer(phone: '+79990000000', firstName: 'Ivan'),
      ),
    );
    await tester.pump();
    expect(find.byType(PersonalizationProfileEditScreen), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(ShopProfileScreen), findsNothing);
    // The answer of the stub of messages: the account asks for the unread.
    await tester.pump(const Duration(seconds: 1));
  });
}
