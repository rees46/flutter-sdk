import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'auth_support.dart';
import 'kit_host.dart';

/// The host's save of the tests: the forms kept, each call answered by the test.
class _FakeSave {
  final List<PersonalizationProfileForm> forms = <PersonalizationProfileForm>[];
  final List<Completer<PersonalizationProfileSaveResult>> _answers =
      <Completer<PersonalizationProfileSaveResult>>[];

  Future<PersonalizationProfileSaveResult> call(
    PersonalizationProfileForm form,
  ) {
    forms.add(form);
    return (_answers..add(Completer<PersonalizationProfileSaveResult>()))
        .last
        .future;
  }

  void answer(PersonalizationProfileSaveResult result) =>
      _answers.last.complete(result);

  void fail(Object error) => _answers.last.completeError(error);
}

const PersonalizationProfileForm _mockUp = PersonalizationProfileForm(
  firstName: 'User',
  lastName: 'Name',
  phone: '+71231234568',
  email: 'username@mail.ru',
);

void main() {
  var shops = 0;

  /// A handle of a shop of its own per test, with no native side. Nothing goes to a
  /// server.
  PersonalizationSdk newSdk() =>
      PersonalizationSdk(shopId: 'profile-shop-${shops++}');

  late _FakeSave save;
  late List<PersonalizationProfileForm> saved;
  late List<String> confirms;

  setUp(() {
    save = _FakeSave();
    saved = <PersonalizationProfileForm>[];
    confirms = <String>[];
  });

  Widget profile({
    PersonalizationProfileForm form = _mockUp,
    bool phoneVerified = true,
    bool emailVerified = false,
    bool noSave = false,
    bool confirm = true,
    String? Function(String)? validatePhone,
    String Function(String)? formatPhone,
    ValueChanged<PersonalizationProfileForm>? onSaved,
    ValueChanged<String>? onConfirmEmail,
    PersonalizationSdk? sdk,
    String? screenName = PersonalizationProfileEditScreen.defaultScreenName,
  }) => PersonalizationProfileEditScreen(
    sdk: sdk ?? newSdk(),
    screenName: screenName,
    profile: form,
    phoneVerified: phoneVerified,
    emailVerified: emailVerified,
    save: noSave ? null : save.call,
    onSaved: onSaved ?? saved.add,
    onConfirmEmail: confirm ? onConfirmEmail ?? confirms.add : null,
    onBack: () {},
    validatePhone: validatePhone,
    formatPhone: formatPhone ?? (phone) => 'f $phone',
    iconBuilder: kitIcon,
  );

  /// The test window is tall enough for the whole screen.
  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(402, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(authHost(screen));
  }

  String text(WidgetTester tester, String label) =>
      tester.widget<EditableText>(inputOf(label)).controller.text;

  bool saveOn(WidgetTester tester) =>
      buttonOf(tester, 'Save').onPressed != null;

  Finder confirmButton() => find.byWidgetPredicate(
    (widget) =>
        widget is PersonalizationButton && widget.label == 'Confirm e-mail',
  );

  /// The rosette of the field labelled [label], if it has one.
  Finder rosetteOf(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is PersonalizationInputField && widget.label == label,
    ),
    matching: kitIconFinder(PersonalizationIcons.checkRosetteFill),
  );

  testWidgets(
    'the mock-up: "Personal info" with back, the avatar LG with the '
    'initials, First name, Last name, Phone by formatPhone, E-mail, fields MD '
    'with the keyboards and autofill of the registration; "Save" off',
    (tester) async {
      await pump(tester, profile());
      expect(find.text('Personal info'), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      final avatar = tester.widget<PersonalizationAvatar>(
        find.byType(PersonalizationAvatar),
      );
      expect(avatar.size, PersonalizationAvatarSize.lg);
      expect(avatar.initials, 'UN');
      final fields = tester
          .widgetList<PersonalizationInputField>(
            find.byType(PersonalizationInputField),
          )
          .toList();
      expect(fields.map((field) => field.label), [
        'First name',
        'Last name',
        'Phone',
        'E-mail',
      ]);
      for (final field in fields) {
        expect(field.size, PersonalizationInputFieldSize.md);
        expect(field.type, PersonalizationInputFieldType.input);
      }
      expect(text(tester, 'First name'), 'User');
      expect(text(tester, 'Last name'), 'Name');
      expect(text(tester, 'Phone'), 'f +71231234568');
      expect(text(tester, 'E-mail'), 'username@mail.ru');
      expect(fieldOf(tester, 'First name').keyboardType, TextInputType.name);
      expect(fieldOf(tester, 'First name').autofillHints, [
        AutofillHints.givenName,
      ]);
      expect(fieldOf(tester, 'Last name').autofillHints, [
        AutofillHints.familyName,
      ]);
      expect(fieldOf(tester, 'Phone').keyboardType, TextInputType.phone);
      expect(fieldOf(tester, 'Phone').autofillHints, [
        AutofillHints.telephoneNumber,
      ]);
      expect(
        fieldOf(tester, 'E-mail').keyboardType,
        TextInputType.emailAddress,
      );
      expect(fieldOf(tester, 'E-mail').autofillHints, [AutofillHints.email]);
      expect(find.text('Save'), findsOneWidget);
      expect(saveOn(tester), isFalse);
      // No password: the kit signs in by a code only.
      expect(find.textContaining('assword'), findsNothing);
    },
  );

  testWidgets('the initials follow the fields', (tester) async {
    await pump(tester, profile());
    await tester.enterText(inputOf('First name'), 'anna');
    await tester.enterText(inputOf('Last name'), '');
    await tester.pump();
    expect(
      tester
          .widget<PersonalizationAvatar>(find.byType(PersonalizationAvatar))
          .initials,
      'A',
    );
  });

  testWidgets('the geometry of the mock-up: the avatar 80 16 under the title, '
      'fields 68 with the label 16 apart, the confirm button 40 16 under the '
      'e-mail, the panel 80 with "Save" 48', (tester) async {
    await pump(tester, profile());
    final title = tester.getRect(find.byType(PersonalizationPageTitle));
    final avatar = tester.getRect(find.byType(PersonalizationAvatar));
    expect(avatar.size, const Size(80, 80));
    expect(avatar.top - title.bottom, 16);
    expect(avatar.center.dx, 201);
    final fields = find.byType(PersonalizationInputField);
    var above = avatar.bottom;
    for (var i = 0; i < 4; i++) {
      final field = tester.getRect(fields.at(i));
      expect(field.height, 68, reason: '$i');
      expect(field.left, 16, reason: '$i');
      expect(field.width, 370, reason: '$i');
      expect(field.top - above, 16, reason: '$i');
      above = field.bottom;
    }
    final confirm = tester.getRect(confirmButton());
    expect(confirm.height, 40);
    expect(confirm.width, 370);
    expect(confirm.top - above, 16);
    final button = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is PersonalizationButton && widget.label == 'Save',
      ),
    );
    expect(button.height, 48);
    expect(button.width, 370);
    // The panel: 16 around the button, at the bottom of the screen.
    expect(button.bottom, 1000 - 16);
  });

  testWidgets('"Save" is on only while something is changed; spaces at the '
      'ends are no change', (tester) async {
    await pump(tester, profile());
    await tester.enterText(inputOf('Last name'), ' Name ');
    await tester.pump();
    expect(saveOn(tester), isFalse);
    await tester.enterText(inputOf('Last name'), 'Lee');
    await tester.pump();
    expect(saveOn(tester), isTrue);
    await tester.enterText(inputOf('Last name'), 'Name');
    await tester.pump();
    expect(saveOn(tester), isFalse);
    await tester.enterText(inputOf('Phone'), '+7 999');
    await tester.pump();
    expect(saveOn(tester), isTrue);
  });

  testWidgets(
    'errors under the fields: no first name, the host\'s check of a '
    'phone, a bad e-mail; nothing goes; editing a field takes its error off',
    (tester) async {
      await pump(
        tester,
        profile(validatePhone: (phone) => phone == 'bad' ? 'Bad phone' : null),
      );
      await tester.enterText(inputOf('First name'), '  ');
      await tester.enterText(inputOf('Phone'), 'bad');
      await tester.enterText(inputOf('E-mail'), 'anna@');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(save.forms, isEmpty);
      expect(fieldOf(tester, 'First name').message, 'Enter your name');
      expect(fieldOf(tester, 'First name').danger, isTrue);
      expect(fieldOf(tester, 'Phone').message, 'Bad phone');
      expect(fieldOf(tester, 'E-mail').message, 'Enter a valid e-mail');
      expect(fieldOf(tester, 'Last name').danger, isFalse);

      await tester.enterText(inputOf('Phone'), '+7 999 123');
      await tester.pump();
      expect(fieldOf(tester, 'Phone').message, isNull);
      expect(fieldOf(tester, 'Phone').danger, isFalse);
      expect(fieldOf(tester, 'First name').message, 'Enter your name');
    },
  );

  testWidgets('the last name, the phone and the e-mail may be empty; an empty '
      'phone is not given to validatePhone', (tester) async {
    final checked = <String>[];
    await pump(
      tester,
      profile(
        validatePhone: (phone) {
          checked.add(phone);
          return 'Enter your phone number';
        },
      ),
    );
    await tester.enterText(inputOf('Last name'), '');
    await tester.enterText(inputOf('Phone'), '');
    await tester.enterText(inputOf('E-mail'), '');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(checked, isEmpty);
    expect(save.forms, [const PersonalizationProfileForm(firstName: 'User')]);
    save.answer(PersonalizationProfileSaveResult.ok);
    await tester.pump();
    await toastGone(tester);
  });

  testWidgets('the rosette of a verified phone: Semantic/Success, '
      'check-rosette-fill, read as "Verified"; gone once the phone is changed, '
      'back with the phone it was', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, profile());
    expect(rosetteOf('Phone'), findsOneWidget);
    final rosette = tester.widget<KitIcon>(rosetteOf('Phone'));
    expect(rosette.color, PersonalizationColors.light.semanticSuccess);
    expect(rosette.size, 24);
    expect(find.bySemanticsLabel('Verified'), findsOneWidget);
    // Right in the field, 12 from its edge, as the text from the other.
    final field = tester.getRect(
      find
          .descendant(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is PersonalizationInputField &&
                  widget.label == 'Phone',
            ),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(field.right - tester.getRect(rosetteOf('Phone')).right, 12);
    // The e-mail is not verified.
    expect(rosetteOf('E-mail'), findsNothing);

    await tester.enterText(inputOf('Phone'), '+7 999 123 45 67');
    await tester.pump();
    expect(rosetteOf('Phone'), findsNothing);
    await tester.enterText(inputOf('Phone'), 'f +71231234568');
    await tester.pump();
    expect(rosetteOf('Phone'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('no rosettes without the verified flags; a verified e-mail has '
      'one until changed', (tester) async {
    await pump(tester, profile(phoneVerified: false));
    expect(rosetteOf('Phone'), findsNothing);
    expect(rosetteOf('E-mail'), findsNothing);

    await pump(tester, profile(phoneVerified: false, emailVerified: true));
    expect(rosetteOf('E-mail'), findsOneWidget);
    await tester.enterText(inputOf('E-mail'), 'anna@shop.io');
    await tester.pump();
    expect(rosetteOf('E-mail'), findsNothing);
  });

  testWidgets('"Confirm e-mail": with the host\'s handler, an e-mail that is '
      'valid and not verified; it gives the e-mail of the field', (
    tester,
  ) async {
    await pump(tester, profile());
    expect(confirmButton(), findsOneWidget);
    await tester.tap(confirmButton());
    expect(confirms, ['username@mail.ru']);

    await tester.enterText(inputOf('E-mail'), ' anna@shop.io ');
    await tester.pump();
    await tester.tap(confirmButton());
    expect(confirms.last, 'anna@shop.io');

    // Empty or not x@y.z — none.
    await tester.enterText(inputOf('E-mail'), '');
    await tester.pump();
    expect(confirmButton(), findsNothing);
    await tester.enterText(inputOf('E-mail'), 'anna@shop');
    await tester.pump();
    expect(confirmButton(), findsNothing);
  });

  testWidgets('"Confirm e-mail" is not there without the handler, nor for a '
      'verified e-mail; a verified one changed has it', (tester) async {
    await pump(tester, profile(confirm: false));
    expect(confirmButton(), findsNothing);

    await pump(tester, profile(emailVerified: true));
    expect(confirmButton(), findsNothing);
    await tester.enterText(inputOf('E-mail'), 'anna@shop.io');
    await tester.pump();
    expect(confirmButton(), findsOneWidget);
  });

  testWidgets('saved: the form to the host (the phone it gave when untouched), '
      'busy meanwhile with the fields off; ok — "Changes saved", onSaved, '
      '"Save" off, the rosettes of what was kept', (tester) async {
    await pump(tester, profile(emailVerified: true));
    await tester.enterText(inputOf('First name'), ' Anna ');
    await tester.enterText(inputOf('E-mail'), 'anna@shop.io');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(save.forms, [
      const PersonalizationProfileForm(
        firstName: 'Anna',
        lastName: 'Name',
        phone: '+71231234568',
        email: 'anna@shop.io',
      ),
    ]);
    expect(busy(tester, 'Save'), isTrue);
    for (final label in ['First name', 'Last name', 'Phone', 'E-mail']) {
      expect(fieldOf(tester, label).enabled, isFalse, reason: label);
    }
    expect(
      tester.widget<PersonalizationButton>(confirmButton()).onPressed,
      isNull,
    );

    save.answer(PersonalizationProfileSaveResult.ok);
    await tester.pump();
    expect(find.text('Changes saved'), findsOneWidget);
    expect(saved, save.forms);
    expect(busy(tester, 'Save'), isFalse);
    expect(saveOn(tester), isFalse);
    expect(fieldOf(tester, 'First name').enabled, isTrue);
    // The phone was kept: still verified; the e-mail was changed: not.
    expect(rosetteOf('Phone'), findsOneWidget);
    expect(rosetteOf('E-mail'), findsNothing);
    expect(confirmButton(), findsOneWidget);
    // What was typed stays; the saved values are the new start.
    expect(text(tester, 'First name'), ' Anna ');
    await tester.enterText(inputOf('First name'), 'User');
    await tester.pump();
    expect(saveOn(tester), isTrue);
    await toastGone(tester);
  });

  testWidgets(
    'a changed phone goes as typed and loses its rosette once saved',
    (tester) async {
      await pump(tester, profile());
      await tester.enterText(inputOf('Phone'), ' 8 999 123 45 67 ');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(save.forms.single.phone, '8 999 123 45 67');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(rosetteOf('Phone'), findsNothing);
      expect(saveOn(tester), isFalse);
      // Back to the first phone: a change again, and not verified.
      await tester.enterText(inputOf('Phone'), 'f +71231234568');
      await tester.pump();
      expect(saveOn(tester), isTrue);
      expect(rosetteOf('Phone'), findsNothing);
      await toastGone(tester);
    },
  );

  testWidgets('an error: the host\'s message or the default, the fields as '
      'typed, "Save" on again; a thrown error is logged by its type only', (
    tester,
  ) async {
    await pump(tester, profile());
    await tester.enterText(inputOf('Last name'), 'Lee');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    save.answer(const PersonalizationProfileSaveResult.error('No network'));
    await tester.pump();
    expect(find.text('No network'), findsOneWidget);
    expect(saved, isEmpty);
    expect(text(tester, 'Last name'), 'Lee');
    expect(saveOn(tester), isTrue);
    await toastGone(tester);

    await tester.tap(find.text('Save'));
    await tester.pump();
    save.answer(const PersonalizationProfileSaveResult.error());
    await tester.pump();
    expect(find.text('Could not save the changes. Try again.'), findsOneWidget);
    await toastGone(tester);

    final logs = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    try {
      await tester.tap(find.text('Save'));
      await tester.pump();
      save.fail(StateError('+79991234567 anna@shop.io'));
      await tester.pump();
    } finally {
      debugPrint = print;
    }
    expect(find.text('Could not save the changes. Try again.'), findsOneWidget);
    expect(saved, isEmpty);
    expect(logs, hasLength(1));
    expect(logs.single, contains('StateError'));
    expect(logs.single, isNot(contains('9991234567')));
    expect(logs.single, isNot(contains('anna@')));
    expect(save.forms, hasLength(3));
    await toastGone(tester);
  });

  testWidgets('a double tap saves once', (tester) async {
    await pump(tester, profile());
    await tester.enterText(inputOf('Last name'), 'Lee');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pump();
    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pump();
    expect(save.forms, hasLength(1));
    save.answer(PersonalizationProfileSaveResult.ok);
    await tester.pump();
    await toastGone(tester);
  });

  testWidgets('an answer after the screen is gone is dropped', (tester) async {
    await pump(tester, profile());
    await tester.enterText(inputOf('Last name'), 'Lee');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pumpWidget(authHost(const SizedBox()));
    save.answer(PersonalizationProfileSaveResult.ok);
    await tester.pump();
    expect(find.text('Changes saved'), findsNothing);
    expect(saved, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new data of the host replace the fields, the start and the '
      'rosettes, and take the edits off; the same data rebuilt change nothing; '
      'only a flag new changes only its rosette (P14)', (tester) async {
    late StateSetter set;
    var form = _mockUp;
    var phoneVerified = true;
    final sdk = newSdk();
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return profile(form: form, phoneVerified: phoneVerified, sdk: sdk);
        },
      ),
    );
    await tester.enterText(inputOf('Last name'), 'Lee');
    await tester.pump();
    // The same data again: the edit stays.
    set(
      () => form = const PersonalizationProfileForm(
        firstName: 'User',
        lastName: 'Name',
        phone: '+71231234568',
        email: 'username@mail.ru',
      ),
    );
    await tester.pump();
    expect(text(tester, 'Last name'), 'Lee');

    set(() {
      form = const PersonalizationProfileForm(firstName: 'Olga', phone: '+7');
      phoneVerified = false;
    });
    await tester.pump();
    expect(text(tester, 'First name'), 'Olga');
    expect(text(tester, 'Last name'), '');
    expect(text(tester, 'Phone'), 'f +7');
    expect(text(tester, 'E-mail'), '');
    expect(saveOn(tester), isFalse);
    expect(rosetteOf('Phone'), findsNothing);

    // Only the flag is new: the edit stays, the rosette comes.
    await tester.enterText(inputOf('Last name'), 'Lee');
    set(() => phoneVerified = true);
    await tester.pump();
    expect(text(tester, 'Last name'), 'Lee');
    expect(saveOn(tester), isTrue);
    expect(rosetteOf('Phone'), findsOneWidget);
  });

  group('new data of the host in the middle of a save', () {
    late StateSetter set;
    late PersonalizationProfileForm form;
    late bool phoneVerified;

    /// The screen with the mock-up, "Lee" typed and saved: the save goes.
    Future<void> saving(WidgetTester tester) async {
      form = _mockUp;
      phoneVerified = true;
      final sdk = newSdk();
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return profile(form: form, phoneVerified: phoneVerified, sdk: sdk);
          },
        ),
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.enterText(inputOf('First name'), '');
      await tester.enterText(inputOf('First name'), 'User');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(busy(tester, 'Save'), isTrue);
      // The host's store took the save and gives its new data before the answer.
      set(() {
        form = const PersonalizationProfileForm(
          firstName: 'Olga',
          lastName: 'Lee',
          phone: '+79990001122',
          email: 'olga@shop.io',
        );
        phoneVerified = false;
      });
      await tester.pump();
    }

    testWidgets('the fields, the start, the rosettes and the errors are the '
        'host\'s at once; busy until the answer, no second save; ok — "Changes '
        'saved" and onSaved with the form sent, the start stays the host\'s', (
      tester,
    ) async {
      await saving(tester);
      expect(text(tester, 'First name'), 'Olga');
      expect(text(tester, 'Last name'), 'Lee');
      expect(text(tester, 'Phone'), 'f +79990001122');
      expect(text(tester, 'E-mail'), 'olga@shop.io');
      expect(rosetteOf('Phone'), findsNothing);
      expect(busy(tester, 'Save'), isTrue);
      for (final label in ['First name', 'Last name', 'Phone', 'E-mail']) {
        expect(fieldOf(tester, label).enabled, isFalse, reason: label);
      }
      await tester.tap(find.text('Save'), warnIfMissed: false);
      await tester.pump();
      expect(save.forms, hasLength(1));

      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(find.text('Changes saved'), findsOneWidget);
      expect(saved, [save.forms.single]);
      expect(saved.single.firstName, 'User');
      expect(busy(tester, 'Save'), isFalse);
      expect(fieldOf(tester, 'First name').enabled, isTrue);
      // The start is the host's new data, not the form sent.
      expect(text(tester, 'First name'), 'Olga');
      expect(saveOn(tester), isFalse);
      expect(rosetteOf('Phone'), findsNothing);
      await tester.enterText(inputOf('First name'), 'User');
      await tester.pump();
      expect(saveOn(tester), isTrue);
      await toastGone(tester);
    });

    testWidgets('an error or a thrown one is the error toast', (tester) async {
      await saving(tester);
      save.answer(const PersonalizationProfileSaveResult.error('No network'));
      await tester.pump();
      expect(find.text('No network'), findsOneWidget);
      expect(saved, isEmpty);
      expect(busy(tester, 'Save'), isFalse);
      expect(text(tester, 'First name'), 'Olga');
      await toastGone(tester);

      await saving(tester);
      save.fail(StateError('offline'));
      await tester.pump();
      expect(
        find.text('Could not save the changes. Try again.'),
        findsOneWidget,
      );
      expect(saved, isEmpty);
      await toastGone(tester);
    });
  });

  testWidgets('"Next" goes First name → Last name → Phone → E-mail; "Done" on '
      'the e-mail only closes the keyboard', (tester) async {
    await pump(tester, profile());
    FocusNode focusOf(String label) =>
        tester.widget<EditableText>(inputOf(label)).focusNode;

    Future<void> pressKey(TextInputAction expected) async {
      expect(
        tester.testTextInput.setClientArgs!['inputAction'],
        expected.toString(),
      );
      await tester.testTextInput.receiveAction(expected);
      await tester.pump();
    }

    await tester.showKeyboard(inputOf('First name'));
    await tester.enterText(inputOf('First name'), 'Anna');
    expect(focusOf('First name').hasFocus, isTrue);
    await pressKey(TextInputAction.next);
    expect(focusOf('Last name').hasFocus, isTrue);
    await pressKey(TextInputAction.next);
    expect(focusOf('Phone').hasFocus, isTrue);
    await pressKey(TextInputAction.next);
    expect(focusOf('E-mail').hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await pressKey(TextInputAction.done);
    expect(focusOf('E-mail').hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    // Done does not save.
    expect(save.forms, isEmpty);
  });

  testWidgets('without save the fields are there, "Save" stays off, a '
      'warning once', (tester) async {
    final logs = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    try {
      await pump(tester, profile(noSave: true));
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.pump();
    } finally {
      debugPrint = print;
    }
    expect(saveOn(tester), isFalse);
    expect(logs.where((log) => log!.contains('no save')), hasLength(1));
  });

  testWidgets('the screen reports "profile" when shown; null — nothing', (
    tester,
  ) async {
    final sdk = newSdk();
    await pump(tester, profile(sdk: sdk));
    await tester.pump();
    expect(PopupsV3.of(sdk).engine.screen, 'profile');

    final other = newSdk();
    await pump(tester, profile(sdk: other, screenName: null));
    await tester.pump();
    expect(PopupsV3.of(other).engine.screen, isNot('profile'));
  });

  testWidgets('back of the title is the host\'s', (tester) async {
    var backs = 0;
    await pump(
      tester,
      PersonalizationProfileEditScreen(
        sdk: newSdk(),
        profile: _mockUp,
        onBack: () => backs++,
      ),
    );
    await tester.tap(find.bySemanticsLabel('Back'));
    expect(backs, 1);

    await pump(
      tester,
      PersonalizationProfileEditScreen(
        key: UniqueKey(),
        sdk: newSdk(),
        profile: _mockUp,
      ),
    );
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });

  testWidgets('with no bound on the height it lays out by its content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      authHost(ListView(children: [profile(), const Text('below')])),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('below'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  test('the form and the result compare by value', () {
    expect(
      const PersonalizationProfileForm(firstName: 'A', email: 'a@b.c'),
      const PersonalizationProfileForm(firstName: 'A', email: 'a@b.c'),
    );
    expect(
      const PersonalizationProfileForm(firstName: 'A'),
      isNot(const PersonalizationProfileForm(firstName: 'A', lastName: 'B')),
    );
    expect(
      const PersonalizationProfileSaveResult.error('x'),
      const PersonalizationProfileSaveError('x'),
    );
    expect(
      PersonalizationProfileSaveResult.ok,
      isA<PersonalizationProfileSaveOk>(),
    );
  });

  group('the rules of the review', () {
    testWidgets('P1: a formatPhone that shows the phone otherwise re-formats '
        'an untouched phone only and resets no edits; the host\'s raw phone '
        'still goes to save', (tester) async {
      late StateSetter set;
      var format = (String phone) => 'f $phone';
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return profile(formatPhone: format);
          },
        ),
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      set(() => format = (phone) => 'g $phone');
      await tester.pump();
      expect(text(tester, 'Phone'), 'g +71231234568');
      expect(text(tester, 'Last name'), 'Lee');
      expect(rosetteOf('Phone'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(save.forms.single.phone, '+71231234568');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      await toastGone(tester);

      // A typed phone stays as typed.
      await tester.enterText(inputOf('Phone'), '+7 999');
      await tester.pump();
      set(() => format = (phone) => 'h $phone');
      await tester.pump();
      expect(text(tester, 'Phone'), '+7 999');
      expect(saveOn(tester), isTrue);
    });

    testWidgets('P3: while saving, text the keyboard sends after the tap does '
        'not get in; the names have autocorrection off', (tester) async {
      await pump(tester, profile());
      expect(fieldOf(tester, 'First name').autocorrect, isFalse);
      expect(fieldOf(tester, 'Last name').autocorrect, isFalse);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byWidgetPredicate(
                  (widget) =>
                      widget is PersonalizationInputField &&
                      widget.label == 'Last name',
                ),
                matching: find.byType(TextField),
              ),
            )
            .autocorrect,
        isFalse,
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      // The autocorrection commits when the focus goes.
      tester.widget<EditableText>(inputOf('Last name')).controller.text =
          'Leek';
      await tester.pump();
      expect(text(tester, 'Last name'), 'Lee');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(saveOn(tester), isFalse);
      // After the answer the fields take edits again.
      await tester.enterText(inputOf('Last name'), 'Leek');
      await tester.pump();
      expect(text(tester, 'Last name'), 'Leek');
      expect(saveOn(tester), isTrue);
      await toastGone(tester);
    });

    testWidgets('P4: onSaved is the one the screen has when the answer comes', (
      tester,
    ) async {
      late StateSetter set;
      final first = <PersonalizationProfileForm>[];
      final second = <PersonalizationProfileForm>[];
      var onSaved = first.add;
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return profile(onSaved: onSaved);
          },
        ),
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      set(() => onSaved = second.add);
      await tester.pump();
      expect(text(tester, 'Last name'), 'Lee');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(first, isEmpty);
      expect(second, hasLength(1));
      await toastGone(tester);
    });

    testWidgets('P5: Save with errors puts the focus on the first field with '
        'an error and scrolls it into view', (tester) async {
      tester.view.physicalSize = const Size(402, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(authHost(profile()));
      FocusNode focusOf(String label) =>
          tester.widget<EditableText>(inputOf(label)).focusNode;
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;

      await tester.enterText(inputOf('E-mail'), 'anna@');
      await tester.enterText(inputOf('First name'), '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump();
      expect(focusOf('First name').hasFocus, isTrue);
      final viewport = tester.getRect(find.byType(Scrollable).first);
      final field = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is PersonalizationInputField &&
              widget.label == 'First name',
        ),
      );
      expect(field.top, greaterThanOrEqualTo(viewport.top));
      expect(field.bottom, lessThanOrEqualTo(viewport.bottom));

      // Only the e-mail wrong: the focus goes there and it is in view.
      await tester.enterText(inputOf('First name'), 'Anna');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      scroll.jumpTo(0);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump();
      expect(focusOf('E-mail').hasFocus, isTrue);
      final email = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is PersonalizationInputField && widget.label == 'E-mail',
        ),
      );
      expect(email.bottom, lessThanOrEqualTo(viewport.bottom));
      expect(fieldOf(tester, 'E-mail').message, 'Enter a valid e-mail');
      expect(save.forms, isEmpty);
    });

    testWidgets('P7: a host\'s onSaved or onConfirmEmail that throws does not '
        'break the screen; the log has its type only', (tester) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      await pump(
        tester,
        profile(
          onSaved: (_) => throw StateError('+79991234567'),
          onConfirmEmail: (_) => throw StateError('anna@shop.io'),
        ),
      );
      await tester.tap(confirmButton());
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Changes saved'), findsOneWidget);
      expect(saveOn(tester), isFalse);
      final lines = logs.whereType<String>().join('\n');
      expect(lines, contains('onConfirmEmail threw — StateError'));
      expect(lines, contains('onSaved threw — StateError'));
      expect(lines, isNot(contains('9991234567')));
      expect(lines, isNot(contains('anna@')));
      debugPrint = print;
      await toastGone(tester);
    });

    testWidgets('P7: the host\'s error message is shown, not logged', (
      tester,
    ) async {
      final logs = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      await pump(tester, profile());
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      save.answer(
        const PersonalizationProfileSaveResult.error('+79991234567 is taken'),
      );
      await tester.pump();
      expect(find.text('+79991234567 is taken'), findsOneWidget);
      debugPrint = print;
      expect(logs.whereType<String>().join('\n'), isNot(contains('99912')));
      await toastGone(tester);
    });

    testWidgets('P8: with the keyboard open at a small height, Confirm e-mail '
        'that appears while typing and the error under the e-mail are above '
        'the panel', (tester) async {
      tester.view.physicalSize = const Size(402, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        authHost(
          profile(form: const PersonalizationProfileForm(firstName: 'A')),
        ),
      );
      await tester.showKeyboard(inputOf('E-mail'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      Rect panelButton() => tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is PersonalizationButton && widget.label == 'Save',
        ),
      );
      // The viewport ends 16 above the button.
      double viewportBottom() => panelButton().top - 16;

      await tester.enterText(inputOf('E-mail'), 'anna@shop.io');
      await tester.pumpAndSettle();
      expect(confirmButton(), findsOneWidget);
      expect(
        tester.getRect(confirmButton()).bottom,
        lessThanOrEqualTo(viewportBottom()),
      );

      await tester.enterText(inputOf('E-mail'), 'anna@');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final message = find.text('Enter a valid e-mail');
      expect(message, findsOneWidget);
      expect(
        tester.getRect(message).bottom,
        lessThanOrEqualTo(viewportBottom()),
      );
    });

    testWidgets('P9: validatePhone gets the phone that goes to save: the '
        'host\'s raw one while untouched, the typed one once changed', (
      tester,
    ) async {
      final checked = <String>[];
      await pump(
        tester,
        profile(
          validatePhone: (phone) {
            checked.add(phone);
            return null;
          },
        ),
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(checked, ['+71231234568']);
      expect(save.forms.single.phone, '+71231234568');
      save.answer(const PersonalizationProfileSaveResult.error());
      await tester.pump();
      await toastGone(tester);

      await tester.enterText(inputOf('Phone'), ' 8 999 ');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(checked.last, '8 999');
      expect(save.forms.last.phone, '8 999');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      await toastGone(tester);
    });
  });

  group('the independent review', () {
    Rect saveButton(WidgetTester tester) => tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is PersonalizationButton && widget.label == 'Save',
      ),
    );

    testWidgets('1: Next to a field whose error is already shown reveals the '
        'error above the panel, not only the caret', (tester) async {
      for (final height in <double>[600, 660, 680, 720, 780]) {
        tester.view.physicalSize = Size(402, height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          authHost(
            KeyedSubtree(
              key: ValueKey(height),
              child: profile(
                // No Confirm e-mail: the e-mail's scroll padding is the field's own.
                confirm: false,
                form: const PersonalizationProfileForm(
                  firstName: 'A',
                  phone: '123',
                ),
                validatePhone: (_) => 'Enter a valid phone number',
              ),
            ),
          ),
        );
        await tester.showKeyboard(inputOf('First name'));
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        await tester.enterText(inputOf('E-mail'), 'anna@');
        await tester.enterText(inputOf('First name'), '');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<EditableText>(inputOf('First name')).focusNode.hasFocus,
          isTrue,
        );
        for (final (label, message) in <(String, String?)>[
          ('Last name', null),
          ('Phone', 'Enter a valid phone number'),
          ('E-mail', 'Enter a valid e-mail'),
        ]) {
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          expect(
            tester.widget<EditableText>(inputOf(label)).focusNode.hasFocus,
            isTrue,
            reason: '$height $label',
          );
          if (message == null) continue;
          // The viewport ends 16 above the button.
          expect(
            tester.getRect(find.text(message)).bottom,
            lessThanOrEqualTo(saveButton(tester).top - 16),
            reason: '$height $label',
          );
        }
        tester.view.resetViewInsets();
      }
    });

    testWidgets('2: formatPhone changed during a save leaves an untouched '
        'phone untouched after ok: Save off, the rosette in place, the host\'s '
        'raw phone in the next save', (tester) async {
      late StateSetter setFormat;
      var format = (String phone) => 'f $phone';
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            setFormat = setState;
            return profile(formatPhone: format);
          },
        ),
      );
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      setFormat(() => format = (phone) => 'g $phone');
      await tester.pump();
      expect(text(tester, 'Phone'), 'g +71231234568');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(text(tester, 'Phone'), 'g +71231234568');
      expect(saveOn(tester), isFalse);
      expect(rosetteOf('Phone'), findsOneWidget);
      await toastGone(tester);

      await tester.enterText(inputOf('Last name'), 'Lee-Smith');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(save.forms.last.phone, '+71231234568');
      save.answer(PersonalizationProfileSaveResult.ok);
      await tester.pump();
      expect(rosetteOf('Phone'), findsOneWidget);
      await toastGone(tester);
    });

    testWidgets('4: below the height of the panel and one field the panel '
        'scrolls with the fields instead of overflowing; the focused field '
        'keeps its focus and its state as the layout changes; above it the '
        'panel stays pinned', (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.resetViewInsets);
      Finder savePanelInScroll() => find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.text('Save'),
      );
      await tester.pumpWidget(authHost(profile()));
      expect(savePanelInScroll(), findsNothing);
      await tester.showKeyboard(inputOf('First name'));
      final state = tester.state(inputOf('First name'));
      // Landscape with the keyboard: 140 left, less than the panel and a field.
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(savePanelInScroll(), findsOneWidget);
      expect(tester.state(inputOf('First name')), same(state));
      expect(
        tester.widget<EditableText>(inputOf('First name')).focusNode.hasFocus,
        isTrue,
      );
      // Under a header of 80 too: 60 left.
      await tester.pumpWidget(
        authHost(
          Column(
            children: <Widget>[
              const SizedBox(height: 80),
              Expanded(child: profile()),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(savePanelInScroll(), findsOneWidget);

      // The keyboard goes: the panel is pinned again, the field still focused.
      await tester.pumpWidget(authHost(profile()));
      await tester.showKeyboard(inputOf('First name'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(savePanelInScroll(), findsNothing);
      expect(saveButton(tester).bottom, 360 - 16);
    });
  });

  group('the re-review', () {
    ScrollPosition page(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(SingleChildScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('6: a keyboard that gets smaller leaves the page where the '
        'customer scrolled it; one that grows still reveals the focused '
        'field', (tester) async {
      tester.view.physicalSize = const Size(402, 520);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(authHost(profile()));
      await tester.showKeyboard(inputOf('First name'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      // The customer scrolls the field out of view.
      page(tester).jumpTo(page(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      final scrolled = page(tester).pixels;
      final field = tester.getRect(inputOf('First name'));
      expect(field.bottom, lessThan(0), reason: 'out of view');

      // A suggestion bar goes: the keyboard is 10 smaller.
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      expect(page(tester).pixels, page(tester).maxScrollExtent);
      expect(page(tester).pixels, greaterThanOrEqualTo(scrolled - 10));

      // It comes back: the focused field is in view again.
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(inputOf('First name')).top,
        greaterThanOrEqualTo(0),
      );
    });

    testWidgets('7: the height under which the panel scrolls grows with the '
        'text scale', (tester) async {
      tester.view.physicalSize = const Size(800, 200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Finder panelInScroll() => find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.text('Save'),
      );
      await tester.pumpWidget(authHost(profile()));
      // 200 fits the panel (80) and a field (68).
      expect(panelInScroll(), findsNothing);

      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(authHost(profile()));
      await tester.pumpAndSettle();
      // A field at 3x needs 204: the panel scrolls with the fields.
      expect(panelInScroll(), findsOneWidget);
    });
  });

  group('P14: a verified flag of the host is only its rosette', () {
    late StateSetter set;
    late PersonalizationProfileForm form;
    late bool phoneVerified;
    late bool emailVerified;

    Future<void> host(WidgetTester tester) async {
      form = _mockUp;
      phoneVerified = true;
      emailVerified = false;
      final sdk = newSdk();
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return profile(
              form: form,
              phoneVerified: phoneVerified,
              emailVerified: emailVerified,
              sdk: sdk,
            );
          },
        ),
      );
    }

    testWidgets('the e-mail confirmed while the last name is edited: the edit '
        'stays, Save on, the rosette on the e-mail', (tester) async {
      await host(tester);
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      expect(rosetteOf('E-mail'), findsNothing);
      set(() => emailVerified = true);
      await tester.pump();
      expect(text(tester, 'Last name'), 'Lee');
      expect(saveOn(tester), isTrue);
      expect(rosetteOf('E-mail'), findsOneWidget);
      expect(confirmButton(), findsNothing);
    });

    testWidgets('an error shown stays when a flag changes', (tester) async {
      await host(tester);
      await tester.enterText(inputOf('E-mail'), 'anna@');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Enter a valid e-mail'), findsOneWidget);
      set(() => phoneVerified = false);
      await tester.pump();
      expect(find.text('Enter a valid e-mail'), findsOneWidget);
      expect(text(tester, 'E-mail'), 'anna@');
      expect(rosetteOf('Phone'), findsNothing);
    });

    for (final verified in <bool>[false, true]) {
      testWidgets('the phone changed and saved, the host sets phoneVerified = '
          '$verified during the save, then ok: Save off, the new phone is the '
          'start, the rosette is the host\'s', (tester) async {
        await host(tester);
        phoneVerified = !verified;
        set(() {});
        await tester.pump();
        await tester.enterText(inputOf('Phone'), '+79990001122');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pump();
        set(() => phoneVerified = verified);
        await tester.pump();
        expect(text(tester, 'Phone'), '+79990001122');
        save.answer(PersonalizationProfileSaveResult.ok);
        await tester.pump();
        expect(save.forms.single.phone, '+79990001122');
        expect(text(tester, 'Phone'), '+79990001122');
        expect(saveOn(tester), isFalse);
        expect(rosetteOf('Phone'), verified ? findsOneWidget : findsNothing);
        await toastGone(tester);
      });
    }

    testWidgets('the flag and the profile new together still replace the '
        'fields', (tester) async {
      await host(tester);
      await tester.enterText(inputOf('Last name'), 'Lee');
      await tester.pump();
      set(() {
        form = const PersonalizationProfileForm(
          firstName: 'Olga',
          email: 'olga@shop.io',
        );
        emailVerified = true;
      });
      await tester.pump();
      expect(text(tester, 'First name'), 'Olga');
      expect(text(tester, 'Last name'), '');
      expect(saveOn(tester), isFalse);
      expect(rosetteOf('E-mail'), findsOneWidget);
    });
  });
}
