import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_auth.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_otp.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'auth-test';

/// The system's input field of the kit's field labelled [label].
Finder _input(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is PersonalizationInputField && widget.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder get _code => find.descendant(
  of: find.byType(PersonalizationCodeField),
  matching: find.byType(EditableText),
);

/// The stub answers in half a second.
Future<void> _answer(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

/// The loyalty program's server of a test: the calls kept, a send and a check each
/// answered by the next of their answers. Nothing goes to a real server.
class _OtpServer {
  final List<ShopOtpRequest> calls = <ShopOtpRequest>[];
  final List<ShopOtpResponse> sends = <ShopOtpResponse>[];
  final List<ShopOtpResponse> checks = <ShopOtpResponse>[];

  List<ShopOtpRequest> get sendCalls =>
      calls.where((call) => call.method == 'POST').toList();
  List<ShopOtpRequest> get checkCalls =>
      calls.where((call) => call.method == 'GET').toList();

  Future<ShopOtpResponse> call(ShopOtpRequest request) async {
    calls.add(request);
    return (request.uri.path.endsWith('/send') ? sends : checks).removeAt(0);
  }
}

const ShopOtpResponse _otpOk = ShopOtpResponse(200, '{"status":"success"}');

ShopOtpResponse _otpError(String message) => ShopOtpResponse(
  400,
  jsonEncode(<String, String>{'status': 'error', 'message': message}),
);

/// The server's answers come at once; the toast of an error goes in 4 s.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late List<(String, ProfileUpdateRequest)> profiles;
  late Future<void> Function(String, ProfileUpdateRequest) realSetProfile;
  final demoAuth = ShopAuth.current;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    ShopStores.reset();
    REES46.debugFactory = (config) => PersonalizationSdk(shopId: config.shopId);
    REES46.initialize(const REES46Config(shopId: _shop));
    profiles = <(String, ProfileUpdateRequest)>[];
    realSetProfile = shopSetProfile;
    shopSetProfile = (shopId, request) async => profiles.add((shopId, request));
    // The stub, also when the tests are run with the local config: no SMS from a test.
    ShopAuth.current = ShopAuth.stub;
  });

  tearDown(() {
    ShopAuth.current = demoAuth;
    shopSetProfile = realSetProfile;
    REES46.reset();
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  /// The shop's Header, with the account behind its button, in a tall window.
  Future<void> pumpHome(WidgetTester tester) async {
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
  }

  Future<void> openAccount(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopAccountScreen), findsOneWidget);
  }

  /// The account's "Log in", the phone, "Get code": the code step.
  Future<void> toCode(
    WidgetTester tester, {
    String phone = '89991234567',
  }) async {
    await tester.tap(find.text('Log in').first);
    await tester.pumpAndSettle();
    expect(find.byType(ShopLoginScreen), findsOneWidget);
    await tester.enterText(_input('Phone'), phone);
    await tester.tap(find.text('Get code'));
    await tester.pump();
    await _answer(tester);
    expect(find.byType(PersonalizationCodeField), findsOneWidget);
  }

  group('the stub of codes', () {
    testWidgets('a code is sent in half a second; 000000 is a wrong code, any '
        'other is right', (tester) async {
      final source = shopAuthSource();
      PersonalizationAuthResult? sent;
      source
          .sendCode('+7', PersonalizationAuthPurpose.login)
          .then((result) => sent = result);
      await tester.pump(const Duration(milliseconds: 499));
      expect(sent, isNull);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent, PersonalizationAuthResult.ok);

      final checks = <PersonalizationAuthResult>[];
      for (final code in ['000000', '123456', '999999']) {
        source
            .checkCode('+7', code, PersonalizationAuthPurpose.login, null)
            .then(checks.add);
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(checks, [
        PersonalizationAuthResult.wrongCode,
        PersonalizationAuthResult.ok,
        PersonalizationAuthResult.ok,
      ]);
    });

    test('phones: a plus and the digits, a Russian 8 is 7; shown as +7 (999) '
        '123-45-67; 10 to 15 digits', () {
      expect(shopPhone('8 (999) 123-45-67'), '+79991234567');
      expect(shopPhone('+7 999 123 45 67'), '+79991234567');
      expect(shopPhone('+44 20 7946 0958'), '+442079460958');
      expect(shopPhoneText('89991234567'), '+7 (999) 123-45-67');
      expect(shopPhoneText('+44 20 7946 0958'), '+442079460958');
      expect(shopValidatePhone(''), 'Enter your phone number');
      expect(shopValidatePhone('12345'), 'Enter a valid phone number');
      expect(
        shopValidatePhone('1234567890123456'),
        'Enter a valid phone number',
      );
      expect(shopValidatePhone('8 999 123 45 67'), isNull);
    });
  });

  testWidgets('signed out, the account has "Log in" where the profile card '
      'goes, no Log out; the sign-in has the demo\'s note', (tester) async {
    await pumpHome(tester);
    await openAccount(tester);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.byType(PersonalizationProfileCard), findsNothing);
    expect(
      tester
          .widget<PersonalizationAccountScreen>(
            find.byType(PersonalizationAccountScreen),
          )
          .onLogout,
      isNull,
    );
    // Above the menu, under the page title.
    expect(
      tester.getBottomLeft(find.text('Log in')).dy,
      lessThan(tester.getTopLeft(find.text('Orders')).dy),
    );

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    final login = tester.widget<PersonalizationLoginScreen>(
      find.byType(PersonalizationLoginScreen),
    );
    expect(login.noteText, shopAuthNote);
    expect(login.screenName, 'login');
    expect(find.text(shopAuthNote), findsOneWidget);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'login');
  });

  testWidgets('000000 is a wrong code in the demo', (tester) async {
    await pumpHome(tester);
    await openAccount(tester);
    await toCode(tester);
    expect(
      find.text(
        'We sent an SMS with a confirmation code to +7 (999) 123-45-67',
      ),
      findsOneWidget,
    );
    await tester.enterText(_code, '000000');
    await tester.pump();
    await _answer(tester);
    expect(find.text('Wrong code'), findsOneWidget);
    expect(ShopStores.customer(_shop).customer, isNull);
    expect(profiles, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('signed in by the code: back on the account, the profile card '
      'with the phone, Log out; profile.set with the phone only', (
    tester,
  ) async {
    await pumpHome(tester);
    await openAccount(tester);
    await toCode(tester);
    await tester.enterText(_code, '123456');
    await tester.pump();
    await _answer(tester);
    await tester.pumpAndSettle();

    expect(find.byType(ShopLoginScreen), findsNothing);
    expect(find.byType(ShopAccountScreen), findsOneWidget);
    expect(find.text('Log in'), findsNothing);
    final card = tester.widget<PersonalizationProfileCard>(
      find.byType(PersonalizationProfileCard),
    );
    expect(card.name, '+7 (999) 123-45-67');
    expect(card.details, isNull);
    expect(card.initials, isEmpty);
    expect(find.text('Log out'), findsOneWidget);
    expect(
      ShopStores.customer(_shop).customer,
      const ShopCustomer(phone: '+79991234567'),
    );

    expect(profiles, hasLength(1));
    final (shopId, request) = profiles.single;
    expect(shopId, _shop);
    expect(request.phone, '+79991234567');
    expect(request.email, isNull);
    expect(request.firstName, isNull);
  });

  testWidgets('registered from the sign-in: back on the account with the name '
      'and the phone; profile.set with the phone, the e-mail and the name', (
    tester,
  ) async {
    await pumpHome(tester);
    await openAccount(tester);
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopRegistrationScreen), findsOneWidget);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'registration');

    await tester.enterText(_input('Name'), 'Anna Lee');
    await tester.enterText(_input('Phone'), '+7 999 765 43 21');
    await tester.enterText(_input('E-mail'), 'anna@rees46.com');
    await tester.tap(find.text('I agree to the processing of personal data'));
    await tester.pump();
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    await _answer(tester);
    await tester.enterText(_code, '111111');
    await tester.pump();
    await _answer(tester);
    expect(find.text('You are registered'), findsOneWidget);
    expect(profiles, isEmpty);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(ShopRegistrationScreen), findsNothing);
    expect(find.byType(ShopLoginScreen), findsNothing);
    expect(find.byType(ShopAccountScreen), findsOneWidget);
    final card = tester.widget<PersonalizationProfileCard>(
      find.byType(PersonalizationProfileCard),
    );
    expect(card.name, 'Anna Lee');
    expect(card.details, '+7 (999) 765-43-21');
    expect(card.initials, 'AL');

    final request = profiles.single.$2;
    expect(request.phone, '+79997654321');
    expect(request.email, 'anna@rees46.com');
    expect(request.firstName, 'Anna Lee');
    expect(request.lastName, isNull);
    // The registration's one name is the first name.
    expect(
      ShopStores.customer(_shop).customer,
      const ShopCustomer(
        phone: '+79997654321',
        firstName: 'Anna Lee',
        email: 'anna@rees46.com',
      ),
    );
  });

  testWidgets('Log out forgets the demo\'s customer only: "Log in" again, the '
      'stored customer gone, the favorites kept', (tester) async {
    final favorites = PersonalizationFavorites.of(REES46.getInstance(_shop));
    await ShopStores.customer(
      _shop,
    ).signIn(const ShopCustomer(phone: '+79991234567', firstName: 'Anna'));
    await pumpHome(tester);
    await openAccount(tester);
    expect(find.text('Anna'), findsOneWidget);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log in'), findsOneWidget);
    expect(find.byType(PersonalizationProfileCard), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(shopCustomerKey), isNull);
    expect(
      PersonalizationFavorites.of(REES46.getInstance(_shop)),
      same(favorites),
    );
  });

  testWidgets('a profile that cannot be written is only logged, by the kind '
      'of the error: still signed in, no phone or e-mail in the log', (
    tester,
  ) async {
    shopSetProfile = (_, _) async =>
        throw StateError('offline +79991234567 anna@shop.io');
    final logs = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    try {
      await shopSignedIn(_shop, const ShopCustomer(phone: '+79991234567'));
    } finally {
      debugPrint = print;
    }
    expect(ShopStores.customer(_shop).customer, isNotNull);
    expect(logs.where((log) => log!.contains('profile not set')), hasLength(1));
    final lines = logs.whereType<String>().join('\n');
    expect(lines, contains('StateError'));
    expect(lines, isNot(contains('9991234567')));
    expect(lines, isNot(contains('anna@shop.io')));
  });

  test('the signed-in customer is kept between launches', () async {
    final first = ShopCustomerStore(
      preferences: SharedPreferences.getInstance(),
    );
    await first.signIn(
      const ShopCustomer(
        phone: '+79991234567',
        firstName: 'Anna',
        lastName: 'Lee',
        email: 'anna@rees46.com',
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(shopCustomerKey)!), {
      'phone': '+79991234567',
      'firstName': 'Anna',
      'lastName': 'Lee',
      'email': 'anna@rees46.com',
    });
    final next = ShopCustomerStore(
      preferences: SharedPreferences.getInstance(),
    );
    await next.ready;
    expect(
      next.customer,
      const ShopCustomer(
        phone: '+79991234567',
        firstName: 'Anna',
        lastName: 'Lee',
        email: 'anna@rees46.com',
      ),
    );
    expect(next.customer!.name, 'Anna Lee');
    await next.signOut();
    final after = ShopCustomerStore(
      preferences: SharedPreferences.getInstance(),
    );
    await after.ready;
    expect(after.customer, isNull);
  });

  test('an unreadable stored customer is logged by the kind of the error '
      'only, not by what is in it', () async {
    for (final record in [
      // Cut short, as when the process is killed in the middle of a write.
      '{"phone":"+79991234567","name":"Anna","email":"anna@shop.io"',
      // Not a customer.
      '{"phone":79991234567,"name":"Anna","email":"anna@shop.io"}',
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        shopCustomerKey: record,
      });
      SharedPreferences.resetStatic();
      final logs = <String>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      try {
        await ShopCustomerStore(
          preferences: SharedPreferences.getInstance(),
        ).ready;
      } finally {
        debugPrint = print;
      }
      expect(logs, hasLength(1), reason: record);
      expect(logs.single, contains('unreadable'));
      for (final secret in ['9991234567', 'Anna', 'anna@shop.io']) {
        expect(logs.single, isNot(contains(secret)), reason: record);
      }
    }
  });

  testWidgets('after a cold start the account shows neither "Log in" nor the '
      'profile until the stored customer is read', (tester) async {
    for (final (stored, signedIn) in [
      ('{"phone":"+79991234567","name":"Anna"}', true),
      (null, false),
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        shopCustomerKey: ?stored,
      });
      SharedPreferences.resetStatic();
      ShopStores.reset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: demoTheme(Brightness.light),
          home: const ShopAccountScreen(shopId: _shop),
        ),
      );
      // The first frame, built before the store was read.
      expect(find.text(ShopAccountScreen.logInText), findsNothing);
      expect(find.byType(PersonalizationProfileCard), findsNothing);

      await ShopStores.customer(_shop).ready;
      await tester.pump();
      expect(
        find.byType(PersonalizationProfileCard),
        signedIn ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(ShopAccountScreen.logInText),
        signedIn ? findsNothing : findsOneWidget,
      );
      if (signedIn) expect(find.text('Anna'), findsOneWidget);
    }
    // The answer of the stub of messages: the account asks for the unread.
    await tester.pump(const Duration(seconds: 1));
  });

  test('an unreadable stored customer is dropped', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      shopCustomerKey: '{not json',
    });
    SharedPreferences.resetStatic();
    final store = ShopCustomerStore(
      preferences: SharedPreferences.getInstance(),
    );
    await store.ready;
    expect(store.customer, isNull);
    expect(
      (await SharedPreferences.getInstance()).getString(shopCustomerKey),
      isNull,
    );
  });
  group('with the shop\'s secret: the loyalty program\'s codes', () {
    late _OtpServer server;

    setUp(() {
      server = _OtpServer();
      ShopAuth.current = ShopAuth.server(
        ShopSecret.of(shopId: 'otp-shop', secret: 'otp-secret')!,
        transport: server.call,
      );
    });

    Future<void> openLogin(WidgetTester tester) async {
      await pumpHome(tester);
      await openAccount(tester);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
    }

    testWidgets('signed in by a code of 4 digits, with no note: a wrong one is '
        '"Wrong code", the right one signs in', (tester) async {
      await openLogin(tester);
      final login = tester.widget<PersonalizationLoginScreen>(
        find.byType(PersonalizationLoginScreen),
      );
      expect(login.codeLength, 4);
      expect(login.noteText, isNull);
      expect(find.text(shopAuthNote), findsNothing);

      server.sends.add(_otpOk);
      await tester.enterText(_input('Phone'), '8 (999) 123-45-67');
      await tester.tap(find.text('Get code'));
      await _settle(tester);
      final send = server.sendCalls.single;
      expect(send.uri.toString(), 'https://api.rees46.ru/loyalty/otp/send');
      expect(jsonDecode(send.body!), <String, String>{
        'shop_id': 'otp-shop',
        'shop_secret': 'otp-secret',
        'identifier': '89991234567',
        'event': 'login',
      });
      expect(
        tester
            .widget<PersonalizationCodeField>(
              find.byType(PersonalizationCodeField),
            )
            .length,
        4,
      );

      server.checks.add(_otpError('Value of `code` is not correct'));
      await tester.enterText(_code, '1234');
      await _settle(tester);
      expect(server.checkCalls.single.uri.queryParameters, <String, String>{
        'shop_id': 'otp-shop',
        'shop_secret': 'otp-secret',
        'identifier': '89991234567',
        'event': 'login',
        'code': '1234',
      });
      expect(find.text('Wrong code'), findsOneWidget);
      expect(ShopStores.customer(_shop).customer, isNull);

      server.checks.add(_otpOk);
      await tester.enterText(_code, '5678');
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(server.checkCalls.last.uri.queryParameters['code'], '5678');
      expect(find.byType(ShopLoginScreen), findsNothing);
      expect(find.byType(ShopAccountScreen), findsOneWidget);
      expect(
        ShopStores.customer(_shop).customer,
        const ShopCustomer(phone: '+79991234567'),
      );
      expect(profiles.single.$2.phone, '+79991234567');
    });

    testWidgets('a phone the server takes for none (ten zeros): its message in '
        'a toast, and no code step', (tester) async {
      await openLogin(tester);
      const message = 'Parameter `identifier` is missing or empty';
      server.sends.add(_otpError(message));
      await tester.enterText(_input('Phone'), '0000000000');
      await tester.tap(find.text('Get code'));
      await _settle(tester);
      expect(
        jsonDecode(server.sendCalls.single.body!)['identifier'],
        '0000000000',
      );
      expect(find.text(message), findsOneWidget);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      await _toastGone(tester);
    });

    testWidgets('no SMS campaign of the shop: the server\'s message as it is; '
        'a secret it does not take: "The shop\'s secret was not accepted"; no '
        'code step', (tester) async {
      await openLogin(tester);
      await tester.enterText(_input('Phone'), '+7 999 123 45 67');

      const campaign =
          'Transactional campaign for SMS notifications is not configured';
      server.sends.add(_otpError(campaign));
      await tester.tap(find.text('Get code'));
      await _settle(tester);
      expect(find.text(campaign), findsOneWidget);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      await _toastGone(tester);

      server.sends.add(const ShopOtpResponse(403, ''));
      await tester.tap(find.text('Get code'));
      await _settle(tester);
      expect(find.text("The shop's secret was not accepted"), findsOneWidget);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      await _toastGone(tester);
    });

    testWidgets(
      'the registration: the event "registration" in the send and the '
      'check, a code of 4 digits',
      (tester) async {
        await openLogin(tester);
        await tester.tap(find.text('Create an account'));
        await tester.pumpAndSettle();
        final registration = tester.widget<PersonalizationRegistrationScreen>(
          find.byType(PersonalizationRegistrationScreen),
        );
        expect(registration.codeLength, 4);
        expect(registration.noteText, isNull);

        await tester.enterText(_input('Name'), 'Anna Lee');
        await tester.enterText(_input('Phone'), '+7 999 765 43 21');
        await tester.tap(
          find.text('I agree to the processing of personal data'),
        );
        await tester.pump();
        server.sends.add(_otpOk);
        await tester.tap(find.text('Sign up').last);
        await _settle(tester);
        expect(jsonDecode(server.sendCalls.single.body!), <String, String>{
          'shop_id': 'otp-shop',
          'shop_secret': 'otp-secret',
          'identifier': '79997654321',
          'event': 'registration',
        });

        server.checks.add(_otpOk);
        await tester.enterText(_code, '2468');
        await _settle(tester);
        final check = server.checkCalls.single.uri.queryParameters;
        expect(check['event'], 'registration');
        expect(check['code'], '2468');
        expect(check['identifier'], '79997654321');
        expect(find.text('You are registered'), findsOneWidget);
      },
    );
  });
}
