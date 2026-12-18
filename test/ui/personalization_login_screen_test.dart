import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'auth_support.dart';
import 'kit_host.dart';
import 'showings_support.dart';

void main() {
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side: popups v3 live per
  /// shop for the whole process. Nothing goes to a server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'login-shop-${shops++}');

  late FakeAuth auth;
  late List<String> signedIn;
  late List<Object> errors;

  setUp(() {
    auth = FakeAuth();
    signedIn = <String>[];
    errors = <Object>[];
  });

  Widget login({
    PersonalizationAuthSource? source,
    bool noSource = false,
    VoidCallback? onRegister,
    VoidCallback? onBack,
    String? Function(String)? validatePhone,
    String Function(String)? formatPhone,
    String? noteText,
    PersonalizationSdk? sdk,
    String? screenName = PersonalizationLoginScreen.defaultScreenName,
  }) => PersonalizationLoginScreen(
    sdk: sdk ?? newSdk(),
    screenName: screenName,
    source: noSource ? null : source ?? auth.source,
    onSignedIn: signedIn.add,
    onRegister: onRegister,
    onBack: onBack,
    onError: errors.add,
    validatePhone: validatePhone,
    formatPhone: formatPhone,
    noteText: noteText,
    iconBuilder: kitIcon,
  );

  /// Types [phone], taps "Get code" and answers ok: the code step.
  Future<void> toCode(WidgetTester tester, {String phone = '+7 999'}) async {
    await tester.enterText(inputOf('Phone'), phone);
    await tester.tap(find.text('Get code'));
    await tester.pump();
    auth.answerSend(PersonalizationAuthResult.ok);
    await tester.pump();
    await tester.pump();
  }

  group('the phone step', () {
    testWidgets('"Log in", the Phone field with the phone keyboard and its '
        'autofill, "Get code"; "Create an account" only with onRegister', (
      tester,
    ) async {
      await tester.pumpWidget(authHost(login()));
      expect(find.text('Log in'), findsOneWidget);
      final field = fieldOf(tester, 'Phone');
      expect(field.type, PersonalizationInputFieldType.input);
      expect(field.size, PersonalizationInputFieldSize.lg);
      expect(field.keyboardType, TextInputType.phone);
      expect(field.autofillHints, [AutofillHints.telephoneNumber]);
      expect(buttonOf(tester, 'Get code').size, PersonalizationButtonSize.lg);
      expect(find.text('Create an account'), findsNothing);
      // No password, no "Forgot password?": the sign-in is by the SMS code only.
      expect(find.byType(PersonalizationInputField), findsOneWidget);

      var registers = 0;
      await tester.pumpWidget(authHost(login(onRegister: () => registers++)));
      await tester.tap(find.text('Create an account'));
      expect(registers, 1);
    });

    testWidgets('an empty phone is Danger "Enter your phone number" and sends '
        'nothing; editing the phone takes it off', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await tester.enterText(inputOf('Phone'), '   ');
      await tester.tap(find.text('Get code'));
      await tester.pump();
      expect(auth.sends, isEmpty);
      final field = fieldOf(tester, 'Phone');
      expect(field.danger, isTrue);
      expect(field.message, 'Enter your phone number');
      expect(find.text('Enter your phone number'), findsOneWidget);

      await tester.enterText(inputOf('Phone'), '+7');
      await tester.pump();
      expect(fieldOf(tester, 'Phone').danger, isFalse);
      expect(find.text('Enter your phone number'), findsNothing);
    });

    testWidgets('validatePhone of the host: its text keeps the phone back; '
        'null lets it go, without the spaces at the ends', (tester) async {
      final asked = <String>[];
      await tester.pumpWidget(
        authHost(
          login(
            validatePhone: (phone) {
              asked.add(phone);
              return phone.length < 5 ? 'Too short' : null;
            },
          ),
        ),
      );
      await tester.enterText(inputOf('Phone'), ' 123 ');
      await tester.tap(find.text('Get code'));
      await tester.pump();
      expect(asked, ['123']);
      expect(fieldOf(tester, 'Phone').message, 'Too short');
      expect(auth.sends, isEmpty);

      await tester.enterText(inputOf('Phone'), ' +7 999 123 ');
      await tester.tap(find.text('Get code'));
      await tester.pump();
      expect(auth.sends, [
        (phone: '+7 999 123', purpose: PersonalizationAuthPurpose.login),
      ]);
      auth.answerSend(PersonalizationAuthResult.ok);
      await tester.pump();
    });

    testWidgets('"Get code" is busy until the answer; ok opens the code step '
        'with the phone as formatPhone shows it', (tester) async {
      await tester.pumpWidget(
        authHost(login(formatPhone: (phone) => 'formatted $phone')),
      );
      await tester.enterText(inputOf('Phone'), '79991234567');
      await tester.tap(find.text('Get code'));
      await tester.pump();
      expect(busy(tester, 'Get code'), isTrue);
      // A second tap while busy sends nothing more.
      await tester.tap(find.text('Get code'), warnIfMissed: false);
      expect(auth.sends, hasLength(1));
      auth.answerSend(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(find.byType(PersonalizationCodeField), findsOneWidget);
      expect(
        find.text(
          'We sent an SMS with a confirmation code to formatted 79991234567',
        ),
        findsOneWidget,
      );
      expect(kitIconOf(tester, PersonalizationIcons.checkRosette).size, 80);
      expect(
        kitIconOf(tester, PersonalizationIcons.checkRosette).color,
        PersonalizationColors.light.brandPrimary,
      );
      // Still "Log in", with back now.
      expect(find.text('Log in'), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      // The code field is "Confirmation code" to the reader, as on the other
      // platforms.
      expect(find.bySemanticsLabel('Confirmation code'), findsOneWidget);
    });

    testWidgets('a send answered with an error: its message in a toast at the '
        'top and onError; thrown: the default text and the exception; the phone '
        'step stays', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await tester.enterText(inputOf('Phone'), '+7');
      await tester.tap(find.text('Get code'));
      await tester.pump();
      auth.answerSend(const PersonalizationAuthResult.error('Too many codes'));
      await tester.pump();
      expect(find.text('Too many codes'), findsOneWidget);
      expect(errors, [const PersonalizationAuthError('Too many codes')]);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      expect(busy(tester, 'Get code'), isFalse);
      await toastGone(tester);

      await tester.tap(find.text('Get code'));
      await tester.pump();
      final failure = Exception('offline');
      auth.failSend(failure);
      await tester.pump();
      await tester.pump();
      expect(find.text('Something went wrong. Try again.'), findsOneWidget);
      expect(errors.last, same(failure));
      await toastGone(tester);

      // wrongCode is no answer to a send: an error with no message.
      await tester.tap(find.text('Get code'));
      await tester.pump();
      auth.answerSend(PersonalizationAuthResult.wrongCode);
      await tester.pump();
      expect(find.text('Something went wrong. Try again.'), findsOneWidget);
      expect(errors.last, const PersonalizationAuthError());
      expect(find.byType(PersonalizationCodeField), findsNothing);
      await toastGone(tester);
    });
  });

  group('the code step', () {
    testWidgets('the mock-up\'s layout: check-rosette 80 in Brand 16 under the '
        'title, the text 16 under it in the width less 16 a side, the cells '
        '16 under it in the middle, "Confirm" 48 high 16 under the cells or '
        '"Wrong code", the resend line 28 high 16 under the button', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const colors = PersonalizationColors.light;
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);

      final title = tester.getRect(find.byType(PersonalizationPageTitle));
      final iconFinder = kitIconFinder(PersonalizationIcons.checkRosette);
      final icon = tester.getRect(iconFinder);
      expect(
        kitIconOf(tester, PersonalizationIcons.checkRosette).color,
        colors.brandPrimary,
      );
      expect(icon.size, const Size(80, 80));
      expect(icon.top - title.bottom, 16);
      expect(icon.center.dx, 200);

      final sent = tester.getRect(
        find.text('We sent an SMS with a confirmation code to +7 999'),
      );
      expect(sent.top - icon.bottom, 16);
      expect(sent.left, 16);
      expect(sent.right, 400 - 16);
      expect(
        tester
            .widget<Text>(
              find.text('We sent an SMS with a confirmation code to +7 999'),
            )
            .textAlign,
        TextAlign.center,
      );

      Rect cells() {
        final boxes = [
          for (final element
              in find
                  .descendant(
                    of: find.byType(PersonalizationCodeField),
                    matching: find.byType(DecoratedBox),
                  )
                  .evaluate())
            (element.renderObject! as RenderBox).localToGlobal(Offset.zero) &
                (element.renderObject! as RenderBox).size,
        ];
        return boxes.reduce((a, b) => a.expandToInclude(b));
      }

      expect(cells().top - sent.bottom, 16);
      expect(cells().center.dx, 200);

      Rect confirm() => tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is PersonalizationButton && widget.label == 'Confirm',
        ),
      );
      expect(confirm().top - cells().bottom, 16);
      expect(confirm().height, 48);
      expect(confirm().left, 16);
      expect(confirm().right, 400 - 16);

      final timer = tester.getRect(find.text('Resend code in 30 s'));
      expect(timer.top - confirm().bottom, 16);
      expect(timer.height, 28);
      expect(timer.center.dx, 200);

      // The link is a line of 28 as the timer: nothing under it moves.
      await tester.pump(const Duration(seconds: 30));
      final link = tester.getRect(find.text('Send the code again'));
      expect(link.center.dy - confirm().bottom, 16 + 14);
      expect(link.center.dx, 200);

      // "Wrong code" 16 under the cells, 28 high; "Confirm" 16 under it.
      await tester.enterText(codeInput, '000000');
      await tester.pump();
      auth.answerCheck(PersonalizationAuthResult.wrongCode);
      await tester.pump();
      final wrong = tester.getRect(find.text('Wrong code'));
      expect(wrong.top - cells().bottom, 16);
      expect(wrong.height, 28);
      expect(wrong.center.dx, 200);
      expect(confirm().top - wrong.bottom, 16);
    });

    testWidgets('"Resend code in 30 s" counting down, then "Send the code '
        'again": it sends again and starts over from 30', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      expect(find.text('Resend code in 30 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Resend code in 29 s'), findsOneWidget);
      expect(find.text('Send the code again'), findsNothing);
      await tester.pump(const Duration(seconds: 28));
      expect(find.text('Resend code in 1 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Resend code in'), findsNothing);

      await tester.tap(find.text('Send the code again'));
      await tester.pump();
      expect(auth.sends, [
        (phone: '+7 999', purpose: PersonalizationAuthPurpose.login),
        (phone: '+7 999', purpose: PersonalizationAuthPurpose.login),
      ]);
      auth.answerSend(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(find.text('Resend code in 30 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Resend code in 20 s'), findsOneWidget);
    });

    testWidgets('a failed resend: a toast and onError, the link stays', (
      tester,
    ) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      await tester.pump(const Duration(seconds: 30));
      await tester.tap(find.text('Send the code again'));
      await tester.pump();
      auth.answerSend(const PersonalizationAuthResult.error('SMS is down'));
      await tester.pump();
      expect(find.text('SMS is down'), findsOneWidget);
      expect(errors, [const PersonalizationAuthError('SMS is down')]);
      expect(find.text('Send the code again'), findsOneWidget);
      await toastGone(tester);
    });

    testWidgets('"Confirm" is on once the code is full; a full code goes at '
        'once: checkCode(phone, code, login, null); busy, and the field takes '
        'no input while it is checked', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      expect(buttonOf(tester, 'Confirm').onPressed, isNull);
      await tester.enterText(codeInput, '12345');
      await tester.pump();
      expect(buttonOf(tester, 'Confirm').onPressed, isNull);
      expect(auth.checks, isEmpty);
      await tester.enterText(codeInput, '123456');
      await tester.pump();
      expect(auth.checks, [
        (
          phone: '+7 999',
          code: '123456',
          purpose: PersonalizationAuthPurpose.login,
          form: null,
        ),
      ]);
      expect(busy(tester, 'Confirm'), isTrue);
      expect(
        tester
            .widget<PersonalizationCodeField>(
              find.byType(PersonalizationCodeField),
            )
            .enabled,
        isFalse,
      );
      // Typing is not taken while the code is checked.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '12345',
          selection: TextSelection.collapsed(offset: 5),
        ),
      );
      await tester.pump();
      expect(tester.widget<EditableText>(codeInput).controller.text, '123456');
      auth.answerCheck(PersonalizationAuthResult.wrongCode);
      await tester.pump();
      expect(busy(tester, 'Confirm'), isFalse);

      // "Confirm" sends the same code again.
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      expect(auth.checks, hasLength(2));
      expect(auth.checks.last.code, '123456');
      auth.answerCheck(PersonalizationAuthResult.wrongCode);
      await tester.pump();
    });

    testWidgets('wrongCode: the field\'s error "Wrong code"; the next digit '
        'takes it off', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      await tester.enterText(codeInput, '000000');
      await tester.pump();
      auth.answerCheck(PersonalizationAuthResult.wrongCode);
      await tester.pump();
      expect(find.text('Wrong code'), findsOneWidget);
      expect(signedIn, isEmpty);
      expect(errors, isEmpty);
      await tester.enterText(codeInput, '00000');
      await tester.pump();
      expect(find.text('Wrong code'), findsNothing);
    });

    testWidgets('error: the message in a toast, onError and the field emptied; '
        'a thrown check: the default text', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      await tester.enterText(codeInput, '123456');
      await tester.pump();
      auth.answerCheck(const PersonalizationAuthResult.error('Code expired'));
      await tester.pump();
      expect(find.text('Code expired'), findsOneWidget);
      expect(errors, [const PersonalizationAuthError('Code expired')]);
      expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);
      expect(find.text('Wrong code'), findsNothing);
      await toastGone(tester);

      await tester.enterText(codeInput, '654321');
      await tester.pump();
      final failure = StateError('backend');
      auth.failCheck(failure);
      await tester.pump();
      await tester.pump();
      expect(find.text('Something went wrong. Try again.'), findsOneWidget);
      expect(errors.last, same(failure));
      expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);
      await toastGone(tester);
    });

    testWidgets('ok: onSignedIn with the phone; no success step of its own', (
      tester,
    ) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester, phone: ' +7 (999) 123 ');
      await tester.enterText(codeInput, '123456');
      await tester.pump();
      auth.answerCheck(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(signedIn, ['+7 (999) 123']);
      expect(find.byType(PersonalizationState), findsNothing);
      // Signed in: nothing more goes.
      expect(buttonOf(tester, 'Confirm').onPressed, isNull);
    });

    testWidgets('the back of the title returns to the phone, kept; a check '
        'answered after that is dropped', (tester) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      await tester.enterText(codeInput, '123456');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pump();
      expect(find.byType(PersonalizationCodeField), findsNothing);
      expect(
        tester.widget<EditableText>(inputOf('Phone')).controller.text,
        '+7 999',
      );
      auth.answerCheck(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(signedIn, isEmpty);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      expect(tester.takeException(), isNull);

      // A new code: a new step, its timer from 30 again.
      await tester.tap(find.text('Get code'));
      await tester.pump();
      auth.answerSend(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(find.text('Resend code in 30 s'), findsOneWidget);
    });

    testWidgets('the system\'s back returns to the phone instead of closing; '
        'on the phone step it closes the page', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(authHost(const SizedBox(), navigator: navigator));
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => Scaffold(body: login())),
      );
      await tester.pumpAndSettle();
      await toCode(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(PersonalizationLoginScreen), findsOneWidget);
      expect(find.byType(PersonalizationCodeField), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PersonalizationLoginScreen), findsNothing);
    });

    testWidgets('an answer after the screen is gone is dropped', (
      tester,
    ) async {
      await tester.pumpWidget(authHost(login()));
      await toCode(tester);
      await tester.enterText(codeInput, '123456');
      await tester.pump();
      await tester.pumpWidget(authHost(const SizedBox()));
      auth.answerCheck(PersonalizationAuthResult.ok);
      await tester.pump();
      expect(signedIn, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('no source: the field is there, "Get code" is off, one warning, '
      'nothing breaks', (tester) async {
    final logs = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    try {
      await tester.pumpWidget(authHost(login(noSource: true)));
      await tester.pumpWidget(authHost(login(noSource: true)));
      expect(find.byType(PersonalizationInputField), findsOneWidget);
      expect(buttonOf(tester, 'Get code').onPressed, isNull);
      await tester.enterText(inputOf('Phone'), '+7');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(logs.where((log) => log!.contains('no source')), hasLength(1));
    } finally {
      debugPrint = print;
    }
  });

  testWidgets('noteText of the host under the phone and under the code', (
    tester,
  ) async {
    await tester.pumpWidget(authHost(login(noteText: 'Demo: 000000 is wrong')));
    expect(find.text('Demo: 000000 is wrong'), findsOneWidget);
    await toCode(tester);
    expect(find.text('Demo: 000000 is wrong'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Demo: 000000 is wrong')).dy,
      greaterThan(tester.getBottomLeft(find.text('Resend code in 30 s')).dy),
    );
  });

  testWidgets('the screen reports "login" when shown and again when a page '
      'over it is closed; null reports nothing', (tester) async {
    final sdk = newSdk();
    final engine = PopupsV3.of(sdk).engine;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(authHost(login(sdk: sdk), navigator: navigator));
    await tester.pump();
    expect(engine.screen, 'login');
    engine.screenOpened('elsewhere');
    await openAndClose(
      tester,
      navigator.currentState!,
      pagesOver.values.first(),
    );
    expect(engine.screen, 'login');

    final other = newSdk();
    await tester.pumpWidget(
      authHost(login(sdk: other, screenName: null), navigator: navigator),
    );
    await tester.pump();
    expect(PopupsV3.of(other).engine.screen, isNull);
  });

  testWidgets('with no bound on the height it lays out by its content', (
    tester,
  ) async {
    await tester.pumpWidget(
      authHost(ListView(children: [login(), const Text('below')])),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('below'), findsOneWidget);
    await toCode(tester);
    expect(tester.takeException(), isNull);
  });
}
