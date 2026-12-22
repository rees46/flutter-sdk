import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'auth_support.dart';
import 'kit_host.dart';

void main() {
  useTestAuthClock();
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side. Nothing goes to a
  /// server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'registration-shop-${shops++}');

  late FakeAuth auth;
  late List<PersonalizationRegistrationForm> registered;
  late List<Object> errors;

  setUp(() {
    auth = FakeAuth();
    registered = <PersonalizationRegistrationForm>[];
    errors = <Object>[];
  });

  Widget registration({
    PersonalizationAuthController? controller,
    bool noSource = false,
    bool noRegistered = false,
    String? Function(String)? validatePhone,
    PersonalizationSdk? sdk,
    int codeLength = PersonalizationRegistrationScreen.defaultCodeLength,
  }) => PersonalizationRegistrationScreen(
    sdk: sdk ?? newSdk(),
    source: noSource ? null : auth.source,
    controller: controller,
    onRegistered: noRegistered ? null : registered.add,
    onError: errors.add,
    validatePhone: validatePhone,
    formatPhone: (phone) => 'formatted $phone',
    codeLength: codeLength,
    iconBuilder: kitIcon,
  );

  /// The test window is tall enough for the whole form.
  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(authHost(screen));
  }

  PersonalizationCheckboxWithLabel checkbox(WidgetTester tester, String text) =>
      tester.widget<PersonalizationCheckboxWithLabel>(
        find.byWidgetPredicate(
          (widget) =>
              widget is PersonalizationCheckboxWithLabel &&
              widget.label == text,
        ),
      );

  const consent = 'I agree to the processing of personal data';
  const newsletter = 'I want to receive news and offers';

  Future<void> fill(
    WidgetTester tester, {
    String name = 'Anna',
    String phone = '+7 999',
    String email = '',
    bool agree = true,
  }) async {
    await tester.enterText(inputOf('Name'), name);
    await tester.enterText(inputOf('Phone'), phone);
    await tester.enterText(inputOf('E-mail'), email);
    if (agree) await tester.tap(find.text(consent));
    await tester.pump();
  }

  /// Fills the form, signs up and answers the send ok: the code step.
  Future<void> toCode(
    WidgetTester tester, {
    String email = 'anna@shop.io',
    bool news = true,
  }) async {
    await fill(tester, email: email);
    if (news) await tester.tap(find.text(newsletter));
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    auth.answerSend(PersonalizationAuthResult.ok);
    await tester.pump();
  }

  testWidgets('the form: Name, Phone with the phone keyboard, E-mail with the '
      'e-mail keyboard, both checkboxes off; "Sign up" off until the consent', (
    tester,
  ) async {
    await pump(tester, registration());
    expect(find.text('Sign up'), findsNWidgets(2));
    expect(
      tester
          .widgetList<PersonalizationInputField>(
            find.byType(PersonalizationInputField),
          )
          .map((field) => field.label),
      ['Name', 'Phone', 'E-mail'],
    );
    expect(fieldOf(tester, 'Phone').keyboardType, TextInputType.phone);
    expect(fieldOf(tester, 'E-mail').keyboardType, TextInputType.emailAddress);
    expect(fieldOf(tester, 'Name').textInputAction, TextInputAction.next);
    expect(
      checkbox(tester, consent).state,
      PersonalizationCheckboxState.unchecked,
    );
    expect(
      checkbox(tester, newsletter).state,
      PersonalizationCheckboxState.unchecked,
    );
    expect(buttonOf(tester, 'Sign up').onPressed, isNull);

    await fill(tester, agree: false);
    expect(buttonOf(tester, 'Sign up').onPressed, isNull);
    await tester.tap(find.text('Sign up').last, warnIfMissed: false);
    await tester.pump();
    expect(auth.sends, isEmpty);

    await tester.tap(find.text(consent));
    await tester.pump();
    expect(
      checkbox(tester, consent).state,
      PersonalizationCheckboxState.checked,
    );
    expect(buttonOf(tester, 'Sign up').onPressed, isNotNull);
    await tester.tap(find.text(consent));
    await tester.pump();
    expect(buttonOf(tester, 'Sign up').onPressed, isNull);
  });

  testWidgets('errors under the fields: no name, no phone, a bad e-mail; '
      'nothing is sent; editing a field takes its error off', (tester) async {
    await pump(tester, registration());
    await fill(tester, name: '  ', phone: '', email: 'anna@shop');
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    expect(auth.sends, isEmpty);
    for (final (label, message) in [
      ('Name', 'Enter your name'),
      ('Phone', 'Enter your phone number'),
      ('E-mail', 'Enter a valid e-mail'),
    ]) {
      final field = fieldOf(tester, label);
      expect(field.danger, isTrue, reason: label);
      expect(field.message, message, reason: label);
      expect(find.text(message), findsOneWidget);
    }

    await tester.enterText(inputOf('Name'), 'Anna');
    await tester.pump();
    expect(fieldOf(tester, 'Name').danger, isFalse);
    expect(fieldOf(tester, 'Phone').danger, isTrue);
    expect(fieldOf(tester, 'E-mail').danger, isTrue);
  });

  testWidgets('an e-mail is not needed; one typed must be x@y.z', (
    tester,
  ) async {
    expect(PersonalizationRegistrationScreen.isEmail('a@b.c'), isTrue);
    expect(PersonalizationRegistrationScreen.isEmail('anna@shop.io'), isTrue);
    expect(PersonalizationRegistrationScreen.isEmail('anna@shop'), isFalse);
    expect(PersonalizationRegistrationScreen.isEmail('anna shop@a.b'), isFalse);
    expect(PersonalizationRegistrationScreen.isEmail('@shop.io'), isFalse);

    await pump(tester, registration());
    await fill(tester);
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    expect(auth.sends, [
      (phone: '+7 999', purpose: PersonalizationAuthPurpose.registration),
    ]);
    auth.answerSend(PersonalizationAuthResult.ok);
    await tester.pump();
  });

  testWidgets('validatePhone of the host checks the phone', (tester) async {
    await pump(
      tester,
      registration(
        validatePhone: (phone) => phone.startsWith('+') ? null : 'With +',
      ),
    );
    await fill(tester, phone: '8999');
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    expect(fieldOf(tester, 'Phone').message, 'With +');
    expect(auth.sends, isEmpty);
  });

  testWidgets('sign up, the code with the form, success: check-rosette, "You '
      'are registered", Continue gives the form with the newsletter', (
    tester,
  ) async {
    await pump(tester, registration());
    await toCode(tester);
    expect(find.byType(PersonalizationCodeField), findsOneWidget);
    expect(
      find.text('We sent an SMS with a confirmation code to formatted +7 999'),
      findsOneWidget,
    );
    await tester.enterText(codeInput, '123456');
    await tester.pump();
    const form = PersonalizationRegistrationForm(
      name: 'Anna',
      phone: '+7 999',
      email: 'anna@shop.io',
      newsletter: true,
    );
    expect(auth.checks, [
      (
        phone: '+7 999',
        code: '123456',
        purpose: PersonalizationAuthPurpose.registration,
        form: form,
      ),
    ]);
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();

    final state = tester.widget<PersonalizationState>(
      find.byType(PersonalizationState),
    );
    expect(state.icon, PersonalizationIcons.checkRosette);
    // check-rosette 80 in Semantic/Success, as on the code step.
    final icon = kitIconOf(tester, PersonalizationIcons.checkRosette);
    expect(icon.size, 80);
    expect(icon.color, PersonalizationColors.light.semanticSuccess);
    expect(state.title, 'You are registered');
    expect(registered, isEmpty);
    // The success has no page title, as in the mock-up.
    expect(find.byType(PersonalizationPageTitle), findsNothing);
    await tester.tap(find.text('Continue'));
    expect(registered, [form]);
  });

  testWidgets('without the newsletter and the e-mail the form says so', (
    tester,
  ) async {
    await pump(tester, registration());
    await toCode(tester, email: '', news: false);
    await tester.enterText(codeInput, '123456');
    await tester.pump();
    expect(
      auth.checks.single.form,
      const PersonalizationRegistrationForm(name: 'Anna', phone: '+7 999'),
    );
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    await tester.tap(find.text('Continue'));
    expect(registered.single.newsletter, isFalse);
    expect(registered.single.email, isNull);
  });

  testWidgets('wrongCode and error on the code step, as at the sign-in', (
    tester,
  ) async {
    await pump(tester, registration());
    await toCode(tester);
    await tester.enterText(codeInput, '000000');
    await tester.pump();
    auth.answerCheck(PersonalizationAuthResult.wrongCode);
    await tester.pump();
    expect(find.text('Wrong code'), findsOneWidget);
    await tester.enterText(codeInput, '111111');
    await tester.pump();
    auth.answerCheck(const PersonalizationAuthResult.error('Try later'));
    await tester.pump();
    expect(find.text('Try later'), findsOneWidget);
    expect(errors, [const PersonalizationAuthError('Try later')]);
    expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);
    expect(find.byType(PersonalizationState), findsNothing);
    await toastGone(tester);
  });

  testWidgets('a failed send: a toast, onError, the form stays', (
    tester,
  ) async {
    await pump(tester, registration());
    await fill(tester);
    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    auth.answerSend(const PersonalizationAuthResult.error('Phone is taken'));
    await tester.pump();
    expect(find.text('Phone is taken'), findsOneWidget);
    expect(errors, [const PersonalizationAuthError('Phone is taken')]);
    expect(find.byType(PersonalizationCodeField), findsNothing);
    await toastGone(tester);
  });

  testWidgets('back from the code returns to the form with what was typed; '
      'the system\'s back too', (tester) async {
    await pump(tester, registration());
    await toCode(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    expect(find.byType(PersonalizationCodeField), findsNothing);
    expect(
      tester.widget<EditableText>(inputOf('Name')).controller.text,
      'Anna',
    );
    expect(
      checkbox(tester, newsletter).state,
      PersonalizationCheckboxState.checked,
    );

    await tester.tap(find.text('Sign up').last);
    await tester.pump();
    auth.answerSend(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.byType(PersonalizationCodeField), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(PersonalizationCodeField), findsNothing);
    expect(find.byType(PersonalizationRegistrationScreen), findsOneWidget);
  });

  testWidgets('the system\'s back on the success is Continue', (tester) async {
    await pump(tester, registration());
    await toCode(tester);
    await tester.enterText(codeInput, '123456');
    await tester.pump();
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(registered, hasLength(1));
  });

  testWidgets('no success while a resend goes, so no ok of a resend comes '
      'after it; the success has no focus, no keyboard and no countdown', (
    tester,
  ) async {
    await pump(tester, registration());
    await toCode(tester);
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Send the code again'));
    await tester.pump();
    expect(auth.sends, hasLength(2));
    // The old code from the SMS, pasted while the resend goes: not taken.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '123456',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    await tester.pump();
    expect(auth.checks, isEmpty);
    auth.answerSend(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('Resend code in 30 s'), findsOneWidget);
    expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);

    await tester.enterText(codeInput, '123456');
    await tester.pump();
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('You are registered'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('You are registered'), findsOneWidget);
    expect(find.textContaining('Resend code'), findsNothing);
    expect(auth.sends, hasLength(2));
    expect(auth.checks, hasLength(1));
  });

  /// Fills the form, signs up, types a code and answers ok: the success.
  Future<void> toSuccess(WidgetTester tester) async {
    await toCode(tester);
    await tester.enterText(codeInput, '123456');
    await tester.pump();
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('You are registered'), findsOneWidget);
  }

  testWidgets('Continue is taken once: a double tap and the system\'s back '
      'after it give one onRegistered', (tester) async {
    await pump(tester, registration());
    await toSuccess(tester);
    await tester.tap(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(registered, hasLength(1));
    // Back after Continue does nothing: the screen stays for the host to leave.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(registered, hasLength(1));
    expect(find.text('You are registered'), findsOneWidget);
  });

  testWidgets('the system\'s back on the success, then Continue: one '
      'onRegistered', (tester) async {
    await pump(tester, registration());
    await toSuccess(tester);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(registered, hasLength(1));
  });

  testWidgets('on a hidden tab of an IndexedStack the success takes no back: '
      'no onRegistered, the app would leave; shown again, back is Continue', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var index = 0;
    late StateSetter set;
    await tester.pumpWidget(
      authHost(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return IndexedStack(
              index: index,
              children: [registration(), const Text('another tab')],
            );
          },
        ),
      ),
    );
    await toSuccess(tester);
    set(() => index = 1);
    await tester.pump();
    await tester.pump();
    expect(await tester.binding.handlePopRoute(), isFalse);
    expect(await tester.binding.handlePopRoute(), isFalse);
    expect(registered, isEmpty);

    set(() => index = 0);
    await tester.pump();
    await tester.pump();
    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(registered, hasLength(1));
  });

  testWidgets('"Next" goes Name → Phone → E-mail; "Done" on the e-mail closes '
      'the keyboard', (tester) async {
    await pump(tester, registration());
    FocusNode focusOf(String label) =>
        tester.widget<EditableText>(inputOf(label)).focusNode;

    /// The key the keyboard of the focused field shows, pressed.
    Future<void> pressKey(TextInputAction expected) async {
      expect(
        tester.testTextInput.setClientArgs!['inputAction'],
        expected.toString(),
      );
      await tester.testTextInput.receiveAction(expected);
      await tester.pump();
    }

    await tester.showKeyboard(inputOf('Name'));
    expect(focusOf('Name').hasFocus, isTrue);
    await pressKey(TextInputAction.next);
    expect(focusOf('Phone').hasFocus, isTrue);
    await pressKey(TextInputAction.next);
    expect(focusOf('E-mail').hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await pressKey(TextInputAction.done);
    expect(focusOf('E-mail').hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('fillCode of the controller on the code step is typing: the code '
      'with the form goes to the check', (tester) async {
    final controller = PersonalizationAuthController();
    await pump(tester, registration(controller: controller));
    controller.fillCode('123456');
    await toCode(tester);
    expect(auth.checks, isEmpty);
    controller.fillCode('123456');
    await tester.pump();
    expect(auth.checks.single.code, '123456');
    expect(auth.checks.single.form?.name, 'Anna');
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('You are registered'), findsOneWidget);
    controller.fillCode('654321');
    await tester.pump();
    expect(auth.checks, hasLength(1));
  });

  testWidgets('codeLength 4: four cells; "Confirm" is on at 4 digits; the 4th '
      'digit sends the code with the form; fillCode cuts to 4; 6 by default', (
    tester,
  ) async {
    expect(PersonalizationRegistrationScreen.defaultCodeLength, 6);
    final controller = PersonalizationAuthController();
    await pump(tester, registration(controller: controller, codeLength: 4));
    await toCode(tester);
    expect(
      tester
          .widget<PersonalizationCodeField>(
            find.byType(PersonalizationCodeField),
          )
          .length,
      4,
    );
    expect(find.text(PersonalizationCodeField.emptyCellText), findsNWidgets(4));

    await tester.enterText(codeInput, '123');
    await tester.pump();
    expect(buttonOf(tester, 'Confirm').onPressed, isNull);
    expect(auth.checks, isEmpty);
    await tester.enterText(codeInput, '1234');
    await tester.pump();
    expect(auth.checks.single.code, '1234');
    expect(auth.checks.single.purpose, PersonalizationAuthPurpose.registration);
    expect(auth.checks.single.form?.name, 'Anna');
    auth.answerCheck(PersonalizationAuthResult.wrongCode);
    await tester.pump();
    expect(find.text('Wrong code'), findsOneWidget);
    expect(buttonOf(tester, 'Confirm').onPressed, isNotNull);
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    expect(auth.checks.map((check) => check.code), ['1234', '1234']);
    auth.answerCheck(PersonalizationAuthResult.wrongCode);
    await tester.pump();

    controller.fillCode('987654');
    await tester.pump();
    expect(tester.widget<EditableText>(codeInput).controller.text, '9876');
    expect(auth.checks.map((check) => check.code), ['1234', '1234', '9876']);
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('You are registered'), findsOneWidget);
  });

  testWidgets('without onRegistered the success has no button', (tester) async {
    await pump(tester, registration(noRegistered: true));
    await toCode(tester);
    await tester.enterText(codeInput, '123456');
    await tester.pump();
    auth.answerCheck(PersonalizationAuthResult.ok);
    await tester.pump();
    expect(find.text('You are registered'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('no source: the form is there, "Sign up" stays off, nothing '
      'breaks', (tester) async {
    await pump(tester, registration(noSource: true));
    await fill(tester);
    expect(buttonOf(tester, 'Sign up').onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the screen reports "registration" when shown', (tester) async {
    final sdk = newSdk();
    await pump(tester, registration(sdk: sdk));
    await tester.pump();
    expect(PopupsV3.of(sdk).engine.screen, 'registration');
  });

  testWidgets('with no bound on the height it lays out by its content', (
    tester,
  ) async {
    await tester.pumpWidget(
      authHost(ListView(children: [registration(), const Text('below')])),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('below'), findsOneWidget);
  });
}
