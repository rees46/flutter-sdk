// The host's source of codes for the tests of the sign-in and registration screens:
// every call waits for the answer the test gives it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/ui/widgets/personalization_auth_steps.dart'
    show AuthCodeStep;

typedef AuthSend = ({String phone, PersonalizationAuthPurpose purpose});
typedef AuthCheck = ({
  String phone,
  String code,
  PersonalizationAuthPurpose purpose,
  PersonalizationRegistrationForm? form,
});

/// A source whose calls are kept and answered by the test: [answerSend] and
/// [answerCheck] complete the last call of each.
class FakeAuth {
  final List<AuthSend> sends = <AuthSend>[];
  final List<AuthCheck> checks = <AuthCheck>[];
  final List<Completer<PersonalizationAuthResult>> _sendAnswers =
      <Completer<PersonalizationAuthResult>>[];
  final List<Completer<PersonalizationAuthResult>> _checkAnswers =
      <Completer<PersonalizationAuthResult>>[];

  late final PersonalizationAuthSource source = PersonalizationAuthSource(
    sendCode: (phone, purpose) {
      sends.add((phone: phone, purpose: purpose));
      return (_sendAnswers..add(Completer<PersonalizationAuthResult>()))
          .last
          .future;
    },
    checkCode: (phone, code, purpose, form) {
      checks.add((phone: phone, code: code, purpose: purpose, form: form));
      return (_checkAnswers..add(Completer<PersonalizationAuthResult>()))
          .last
          .future;
    },
  );

  void answerSend(PersonalizationAuthResult result) =>
      _sendAnswers.last.complete(result);

  void failSend(Object error) => _sendAnswers.last.completeError(error);

  void answerCheck(PersonalizationAuthResult result) =>
      _checkAnswers.last.complete(result);

  void failCheck(Object error) => _checkAnswers.last.completeError(error);
}

/// The clock of the code step in a test: the test's own, moved by `tester.pump`, and
/// [ahead] of it by what passed with no timer running — a phone asleep, an app in the
/// background.
class AuthClock {
  Duration ahead = Duration.zero;
}

/// Puts the code step on the test's clock for every test of the file.
AuthClock useTestAuthClock() {
  final clock = AuthClock();
  setUp(() {
    clock.ahead = Duration.zero;
    AuthCodeStep.clock = () =>
        TestWidgetsFlutterBinding.instance.clock.now().add(clock.ahead);
  });
  tearDown(() => AuthCodeStep.clock = DateTime.now);
  return clock;
}

/// [screen] as the body of a page of an app.
Widget authHost(Widget screen, {GlobalKey<NavigatorState>? navigator}) =>
    MaterialApp(
      navigatorKey: navigator,
      home: Scaffold(body: screen),
    );

/// The system's input field of the code field.
Finder get codeInput => find.descendant(
  of: find.byType(PersonalizationCodeField),
  matching: find.byType(EditableText),
);

/// The system's input field of the kit's field labelled [label].
Finder inputOf(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is PersonalizationInputField && widget.label == label,
  ),
  matching: find.byType(EditableText),
);

/// The kit's field labelled [label].
PersonalizationInputField fieldOf(WidgetTester tester, String label) =>
    tester.widget<PersonalizationInputField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is PersonalizationInputField && widget.label == label,
      ),
    );

/// The kit's button labelled [label].
PersonalizationButton buttonOf(WidgetTester tester, String label) =>
    tester.widget<PersonalizationButton>(
      find.byWidgetPredicate(
        (widget) => widget is PersonalizationButton && widget.label == label,
      ),
    );

/// The button labelled [label] is busy: no press and the kit's loader in it.
bool busy(WidgetTester tester, String label) {
  final finder = find.byWidgetPredicate(
    (widget) => widget is PersonalizationButton && widget.label == label,
  );
  return tester.widget<PersonalizationButton>(finder).onPressed == null &&
      find
          .descendant(of: finder, matching: find.byType(PersonalizationLoader))
          .evaluate()
          .isNotEmpty;
}

/// Lets the toast of the screen go.
Future<void> toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 1));
}
