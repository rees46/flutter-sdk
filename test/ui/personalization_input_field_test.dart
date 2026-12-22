import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _base => find
    .descendant(
      of: find.byType(PersonalizationInputField),
      matching: find.byType(DecoratedBox),
    )
    .first;

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_base).decoration as BoxDecoration;

Color _border(WidgetTester tester) =>
    (_decoration(tester).border! as Border).top.color;

TextField _textField(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

Color? _valueColor(WidgetTester tester) => _textField(tester).style!.color;

Future<void> _pump(
  WidgetTester tester,
  Widget field, {
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    kitHost(SizedBox(width: 320, child: field), brightness: brightness),
  );
  await tester.pumpAndSettle();
}

void main() {
  const types = PersonalizationInputFieldType.values;

  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the border and the fill of every type, ${brightness.name}', (
      tester,
    ) async {
      for (final type in types) {
        for (final (enabled, danger, fill, border) in [
          (true, false, colors.backgroundInput, colors.lineInput),
          (true, true, colors.backgroundInput, colors.semanticDanger),
          (false, false, colors.backgroundInputDisabled, colors.lineInput),
          (false, true, colors.backgroundInputDisabled, colors.lineInput),
        ]) {
          await _pump(
            tester,
            PersonalizationInputField(
              key: UniqueKey(),
              type: type,
              enabled: enabled,
              danger: danger,
              controller: TextEditingController(text: '1'),
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
          );
          final reason = '${type.name} enabled $enabled danger $danger';
          expect(_decoration(tester).color, fill, reason: reason);
          expect(_border(tester), border, reason: reason);
          final value = type == PersonalizationInputFieldType.select
              ? kitTextStyle(tester, '1').color
              : _valueColor(tester);
          expect(
            value,
            enabled ? colors.textPrimary : colors.textHint,
            reason: reason,
          );
        }
      }
    });

    testWidgets('the icons of every type, ${brightness.name}', (tester) async {
      Future<List<(String, Color)>> icons(
        PersonalizationInputFieldType type, {
        String text = '1',
        bool enabled = true,
      }) async {
        await _pump(
          tester,
          PersonalizationInputField(
            key: UniqueKey(),
            type: type,
            enabled: enabled,
            controller: TextEditingController(text: text),
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        return [for (final icon in kitIcons(tester)) (icon.asset, icon.color)];
      }

      const search = PersonalizationInputFieldType.search;
      const magnifier = PersonalizationIcons.magnifier;
      expect(await icons(search, text: ''), [
        (magnifier, colors.textSecondary),
      ]);
      expect(await icons(search), [
        (magnifier, colors.textSecondary),
        (PersonalizationIcons.cross, colors.textHint),
      ]);
      expect(await icons(search, enabled: false), [
        (magnifier, colors.textSecondary),
      ]);
      expect(await icons(PersonalizationInputFieldType.input), isEmpty);
      for (final enabled in [true, false]) {
        expect(
          await icons(PersonalizationInputFieldType.select, enabled: enabled),
          [(PersonalizationIcons.angleDown, colors.textHint)],
        );
        expect(
          await icons(PersonalizationInputFieldType.password, enabled: enabled),
          [(PersonalizationIcons.eyeSlash, colors.textHint)],
        );
        final button = enabled ? colors.textSecondary : colors.textHint;
        expect(
          await icons(PersonalizationInputFieldType.number, enabled: enabled),
          [
            (PersonalizationIcons.minusLarge, button),
            (PersonalizationIcons.plusLarge, button),
          ],
        );
      }
    });

    testWidgets('a focused field: the focus border, the danger one stays, '
        '${brightness.name}', (tester) async {
      for (final (danger, border) in [
        (false, colors.lineInputFocus),
        (true, colors.semanticDanger),
      ]) {
        await _pump(
          tester,
          PersonalizationInputField(
            key: UniqueKey(),
            type: PersonalizationInputFieldType.input,
            danger: danger,
          ),
          brightness: brightness,
        );
        await tester.showKeyboard(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(_border(tester), border);
      }
    });

    testWidgets('the label and the message follow the state, '
        '${brightness.name}', (tester) async {
      for (final (enabled, danger, color) in [
        (true, false, colors.textSecondary),
        (true, true, colors.semanticDanger),
        (false, true, colors.textHint),
      ]) {
        await _pump(
          tester,
          PersonalizationInputField(
            type: PersonalizationInputFieldType.input,
            label: 'Email',
            message: 'We send the code here',
            enabled: enabled,
            danger: danger,
          ),
          brightness: brightness,
        );
        expect(kitTextStyle(tester, 'Email').color, color);
        expect(kitTextStyle(tester, 'We send the code here').color, color);
      }
    });
  }

  testWidgets('sizes and paddings of every type', (tester) async {
    for (final (size, height, input, other, select, icon) in [
      (PersonalizationInputFieldSize.lg, 56.0, 16.0, 12.0, 16.0, 32.0),
      (PersonalizationInputFieldSize.md, 40.0, 12.0, 8.0, 12.0, 24.0),
      (PersonalizationInputFieldSize.sm, 32.0, 12.0, 4.0, 8.0, 24.0),
    ]) {
      // Left of the text, right of it.
      final insets = {
        PersonalizationInputFieldType.input: (input, input),
        PersonalizationInputFieldType.search: (
          other + icon + 8,
          other + icon + 8,
        ),
        PersonalizationInputFieldType.number: (
          other + icon + 8,
          other + icon + 8,
        ),
        PersonalizationInputFieldType.select: (select, other + icon + 8),
        PersonalizationInputFieldType.password: (select, other + icon + 8),
      };
      for (final type in types) {
        await _pump(
          tester,
          PersonalizationInputField(
            key: UniqueKey(),
            type: type,
            size: size,
            controller: TextEditingController(text: '1'),
            iconBuilder: kitIcon,
          ),
        );
        final reason = '${type.name} ${size.name}';
        final base = tester.getRect(_base);
        expect(base.size, Size(320, height), reason: reason);
        final (left, right) = insets[type]!;
        if (type == PersonalizationInputFieldType.select) {
          final text = tester.getRect(find.text('1'));
          expect(text.left - base.left, left, reason: reason);
          final chevron = tester.getRect(
            kitIconFinder(PersonalizationIcons.angleDown),
          );
          expect(base.right - chevron.left, right - 8, reason: reason);
        } else {
          final body = tester.getRect(find.byType(EditableText));
          expect(body.left - base.left, left, reason: reason);
          expect(base.right - body.right, right, reason: reason);
        }
        for (final drawn in kitIcons(tester)) {
          expect(drawn.size, icon, reason: reason);
        }
      }
    }
  });

  testWidgets('without a label and a message the field is drawn alone, as '
      'before', (tester) async {
    await _pump(tester, const PersonalizationInputField());
    expect(
      tester.getSize(find.byType(PersonalizationInputField)),
      const Size(320, 56),
    );
    expect(find.byType(PersonalizationFieldLabel), findsNothing);
    expect(find.byType(PersonalizationFieldMessage), findsNothing);

    await _pump(
      tester,
      const PersonalizationInputField(label: 'Email', message: 'Hint'),
    );
    // Label 24 + 8, field 56, message 4 + 24.
    expect(
      tester.getSize(find.byType(PersonalizationInputField)),
      const Size(320, 116),
    );
  });

  testWidgets('an error that appears while typing keeps the focus', (
    tester,
  ) async {
    Widget field({String? message}) => PersonalizationInputField(
      type: PersonalizationInputFieldType.input,
      danger: message != null,
      message: message,
    );
    await _pump(tester, field());
    await tester.enterText(find.byType(TextField), 'abc');
    expect(_textField(tester).focusNode!.hasFocus, isTrue);

    await _pump(tester, field(message: 'Wrong'));
    expect(_textField(tester).focusNode!.hasFocus, isTrue);
    expect(_textField(tester).controller!.text, 'abc');
    expect(find.text('Wrong'), findsOneWidget);
    await _pump(tester, field());
    expect(_textField(tester).focusNode!.hasFocus, isTrue);
  });

  testWidgets('password: hidden, the icon reveals and hides it', (
    tester,
  ) async {
    const colors = PersonalizationColors.light;
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const PersonalizationInputField(
        type: PersonalizationInputFieldType.password,
        iconBuilder: kitIcon,
      ),
    );
    await tester.enterText(find.byType(TextField), 'secret');
    await tester.pump();
    expect(_textField(tester).obscureText, isTrue);
    expect(_textField(tester).enableSuggestions, isFalse);
    expect(_textField(tester).autocorrect, isFalse);

    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pump();
    expect(_textField(tester).obscureText, isFalse);
    expect(
      kitIconOf(tester, PersonalizationIcons.eyeSlash).color,
      colors.textBrand,
    );
    await tester.tap(find.bySemanticsLabel('Hide password'));
    await tester.pump();
    expect(_textField(tester).obscureText, isTrue);
    expect(
      kitIconOf(tester, PersonalizationIcons.eyeSlash).color,
      colors.textHint,
    );

    // The other types are never hidden.
    await _pump(
      tester,
      PersonalizationInputField(
        key: UniqueKey(),
        type: PersonalizationInputFieldType.input,
      ),
    );
    expect(_textField(tester).obscureText, isFalse);
    expect(_textField(tester).enableSuggestions, isTrue);
    semantics.dispose();
  });

  group('number', () {
    late List<num> numbers;
    late List<String> texts;
    late TextEditingController controller;

    Future<void> pump(
      WidgetTester tester, {
      String text = '',
      num? min,
      num? max,
      num step = 1,
      bool enabled = true,
    }) {
      numbers = [];
      texts = [];
      controller = TextEditingController(text: text);
      return _pump(
        tester,
        PersonalizationInputField(
          key: UniqueKey(),
          type: PersonalizationInputFieldType.number,
          controller: controller,
          min: min,
          max: max,
          step: step,
          enabled: enabled,
          onNumberChanged: numbers.add,
          onChanged: texts.add,
          iconBuilder: kitIcon,
        ),
      );
    }

    Finder plus() => kitIconFinder(PersonalizationIcons.plusLarge);
    Finder minus() => kitIconFinder(PersonalizationIcons.minusLarge);

    Future<void> press(WidgetTester tester, Finder button) async {
      await tester.tap(button);
      await tester.pump();
    }

    testWidgets('the buttons change the value by the step', (tester) async {
      await pump(tester, text: '1');
      expect(_textField(tester).textAlign, TextAlign.center);
      await press(tester, plus());
      await press(tester, plus());
      await press(tester, minus());
      expect(controller.text, '2');
      expect(numbers, [2, 3, 2]);
      expect(texts, ['2', '3', '2']);

      await pump(tester, text: '0.2', step: 0.1);
      await press(tester, plus());
      expect(controller.text, '0.3');
      expect(numbers, [0.3]);
      await press(tester, plus());
      expect(controller.text, '0.4');

      await pump(tester, text: '5', step: 2.5);
      await press(tester, plus());
      expect(controller.text, '7.5');
      await press(tester, plus());
      expect(controller.text, '10');
    });

    testWidgets('an empty field counts from zero, within the bounds', (
      tester,
    ) async {
      await pump(tester, min: 3, max: 9);
      await press(tester, plus());
      expect(controller.text, '3');

      await pump(tester);
      await press(tester, minus());
      expect(controller.text, '-1');
    });

    testWidgets('at a bound its button goes out', (tester) async {
      const colors = PersonalizationColors.light;
      await pump(tester, text: '2', min: 1, max: 2);
      expect(
        kitIconOf(tester, PersonalizationIcons.plusLarge).color,
        colors.textHint,
      );
      expect(
        kitIconOf(tester, PersonalizationIcons.minusLarge).color,
        colors.textSecondary,
      );
      await press(tester, plus());
      expect(numbers, isEmpty);
      await press(tester, minus());
      expect(numbers, [1]);
      expect(
        kitIconOf(tester, PersonalizationIcons.minusLarge).color,
        colors.textHint,
      );
      await press(tester, minus());
      expect(numbers, [1]);

      // A step over the bound stops at it.
      await pump(tester, text: '4', max: 5, step: 3);
      await press(tester, plus());
      expect(controller.text, '5');
    });

    testWidgets('typed: only a number, brought to the bounds at the end', (
      tester,
    ) async {
      await pump(tester, min: 1, max: 10);
      await tester.enterText(find.byType(TextField), '7a');
      expect(controller.text, '7');
      expect(numbers, [7]);
      // Out of the bounds while typing: the host hears it once it is brought to them.
      await tester.enterText(find.byType(TextField), '70');
      expect(numbers, [7]);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(controller.text, '10');
      expect(numbers, [7, 10]);

      await tester.enterText(find.byType(TextField), '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(controller.text, '');
      expect(numbers, [7, 10]);

      // Without a sign where it is not allowed, with a fraction where it is.
      await tester.enterText(find.byType(TextField), '-3');
      expect(controller.text, isNot(contains('-')));
      await pump(tester, step: 0.5);
      await tester.enterText(find.byType(TextField), '-1,5');
      expect(controller.text, '-1,5');
      expect(numbers, [-1.5]);
    });

    testWidgets('leaving the field brings the number to the bounds', (
      tester,
    ) async {
      await pump(tester, min: 5);
      await tester.enterText(find.byType(TextField), '2');
      expect(numbers, isEmpty);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(controller.text, '5');
      expect(numbers, [5]);
    });

    testWidgets('a disabled field does not change', (tester) async {
      await pump(tester, text: '1', enabled: false);
      await press(tester, plus());
      await press(tester, minus());
      expect(controller.text, '1');
      expect(numbers, isEmpty);
    });

    testWidgets('the buttons reach the edges of the field', (tester) async {
      await pump(tester, text: '1');
      final base = tester.getRect(_base);
      await tester.tapAt(base.bottomRight - const Offset(2, 2));
      await tester.pump();
      expect(numbers, [2]);
      await tester.tapAt(base.topLeft + const Offset(2, 2));
      await tester.pump();
      expect(numbers, [2, 1]);
    });
  });

  testWidgets('a press beside the line of text is a press on the field', (
    tester,
  ) async {
    for (final size in PersonalizationInputFieldSize.values) {
      await _pump(
        tester,
        PersonalizationInputField(
          key: UniqueKey(),
          type: PersonalizationInputFieldType.input,
          size: size,
        ),
      );
      final base = tester.getRect(_base);
      await tester.tapAt(base.topCenter + const Offset(0, 2));
      await tester.pumpAndSettle();
      expect(_textField(tester).focusNode!.hasFocus, isTrue, reason: size.name);
      _textField(tester).focusNode!.unfocus();
      await tester.pumpAndSettle();
      await tester.tapAt(base.bottomLeft + const Offset(3, -3));
      await tester.pumpAndSettle();
      expect(_textField(tester).focusNode!.hasFocus, isTrue, reason: size.name);
    }
  });

  group('many lines', () {
    Future<void> pump(
      WidgetTester tester, {
      PersonalizationInputFieldSize size = PersonalizationInputFieldSize.md,
      PersonalizationInputFieldType type = PersonalizationInputFieldType.input,
      bool enabled = true,
      bool danger = false,
      String? label,
      String text = '',
      Brightness brightness = Brightness.light,
    }) => _pump(
      tester,
      PersonalizationInputField(
        key: UniqueKey(),
        type: type,
        size: size,
        multiline: true,
        enabled: enabled,
        danger: danger,
        label: label,
        message: label == null ? null : 'Message',
        controller: TextEditingController(text: text),
      ),
      brightness: brightness,
    );

    testWidgets('two and a half lines high, the text at the top', (
      tester,
    ) async {
      for (final (size, height, top, left) in [
        (PersonalizationInputFieldSize.lg, 104.0, 12.0, 16.0),
        (PersonalizationInputFieldSize.md, 76.0, 8.0, 12.0),
        (PersonalizationInputFieldSize.sm, 68.0, 4.0, 12.0),
      ]) {
        await pump(tester, size: size, text: 'A');
        final base = tester.getRect(_base);
        expect(base.size, Size(320, height), reason: size.name);
        final text = tester.getRect(find.byType(EditableText));
        expect(text.top - base.top, top);
        expect(text.left - base.left, left);
      }
    });

    testWidgets('grows to six lines, then scrolls inside', (tester) async {
      for (final (lines, height) in [
        (1, 76.0),
        (2, 76.0),
        (3, 88.0),
        (6, 160.0),
        (9, 160.0),
      ]) {
        await pump(
          tester,
          text: [for (int line = 0; line < lines; line++) '$line'].join('\n'),
        );
        expect(tester.getSize(_base).height, height, reason: '$lines');
      }
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(TextField),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(position.maxScrollExtent, 3 * 24);
    });

    testWidgets('Return adds a line, a press anywhere is on the field', (
      tester,
    ) async {
      await pump(tester, text: 'A');
      await tester.tapAt(
        tester.getRect(_base).bottomRight - const Offset(5, 5),
      );
      await tester.pump();
      final field = _textField(tester);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.textInputAction, TextInputAction.newline);
      expect(field.keyboardType, TextInputType.multiline);
      await tester.enterText(find.byType(TextField), 'A\nB');
      expect(field.controller!.text, 'A\nB');
    });

    testWidgets('label, message, danger and disabled as for one line', (
      tester,
    ) async {
      for (final (brightness, colors) in kitSchemes) {
        for (final (enabled, danger, fill, border, text) in [
          (
            true,
            false,
            colors.backgroundInput,
            colors.lineInput,
            colors.textSecondary,
          ),
          (
            true,
            true,
            colors.backgroundInput,
            colors.semanticDanger,
            colors.semanticDanger,
          ),
          (
            false,
            true,
            colors.backgroundInputDisabled,
            colors.lineInput,
            colors.textHint,
          ),
        ]) {
          await pump(
            tester,
            enabled: enabled,
            danger: danger,
            label: 'Pros',
            text: 'A',
            brightness: brightness,
          );
          expect(_decoration(tester).color, fill);
          expect(_border(tester), border);
          expect(kitTextStyle(tester, 'Pros').color, text);
          expect(kitTextStyle(tester, 'Message').color, text);
          expect(
            tester.getSize(find.byType(PersonalizationInputField)).height,
            28 + 76 + 24,
          );
        }
      }
    });

    testWidgets('the other types stay of one line', (tester) async {
      for (final type in types) {
        if (type == PersonalizationInputFieldType.input) continue;
        await pump(tester, type: type, text: '1');
        expect(tester.getSize(_base).height, 40, reason: type.name);
      }
    });
  });

  testWidgets('the cross clears, as before', (tester) async {
    final controller = TextEditingController(text: 'shoes');
    final texts = <String>[];
    var cleared = 0;
    await _pump(
      tester,
      PersonalizationInputField(
        controller: controller,
        onChanged: texts.add,
        onClear: () => cleared++,
        iconBuilder: kitIcon,
      ),
    );
    await tester.tap(kitIconFinder(PersonalizationIcons.cross));
    await tester.pump();
    expect(controller.text, '');
    expect(texts, ['']);
    expect(cleared, 1);
  });

  testWidgets('a select is opened by a press anywhere; disabled it is not', (
    tester,
  ) async {
    var taps = 0;
    Widget select({required bool enabled}) => PersonalizationInputField(
      type: PersonalizationInputFieldType.select,
      controller: TextEditingController(text: '42'),
      enabled: enabled,
      onSelectTap: () => taps++,
      iconBuilder: kitIcon,
    );
    await _pump(tester, select(enabled: true));
    await tester.tap(find.text('42'));
    await tester.tap(kitIconFinder(PersonalizationIcons.angleDown));
    expect(taps, 2);
    await _pump(tester, select(enabled: false));
    await tester.tap(find.text('42'));
    await tester.tap(kitIconFinder(PersonalizationIcons.angleDown));
    expect(taps, 2);
  });

  testWidgets('for the reader the label belongs to the field', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      PersonalizationInputField(
        type: PersonalizationInputFieldType.number,
        label: 'Quantity',
        controller: TextEditingController(text: '2'),
        iconBuilder: kitIcon,
      ),
    );
    final field = tester.getSemantics(find.byType(TextField));
    expect(field.label, 'Quantity');
    expect(field.value, '2');
    expect(field.flagsCollection.isTextField, isTrue);
    expect(find.bySemanticsLabel('Quantity'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Increase')),
      matchesSemantics(
        label: 'Increase',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel('Decrease'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the host\'s keyboard, its action, autofill and scroll padding '
      'over those of the type', (tester) async {
    await _pump(
      tester,
      const PersonalizationInputField(
        type: PersonalizationInputFieldType.input,
        label: 'Phone',
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        autofillHints: [AutofillHints.telephoneNumber],
        scrollPadding: EdgeInsets.only(bottom: 120),
      ),
    );
    var field = _textField(tester);
    expect(field.keyboardType, TextInputType.phone);
    expect(field.textInputAction, TextInputAction.next);
    expect(field.autofillHints, [AutofillHints.telephoneNumber]);
    expect(field.scrollPadding, const EdgeInsets.only(bottom: 120));

    // Without them — the type's: done, the system's 20 around.
    await _pump(
      tester,
      PersonalizationInputField(
        key: UniqueKey(),
        type: PersonalizationInputFieldType.input,
      ),
    );
    field = _textField(tester);
    expect(field.keyboardType, TextInputType.text);
    expect(field.textInputAction, TextInputAction.done);
    expect(field.scrollPadding, const EdgeInsets.all(20));
  });

  testWidgets('a field given none of the new parameters is the field it was '
      'before them: the TextField\'s own autofill (on, no hints), keyboard, '
      'action and scroll padding', (tester) async {
    const plain = TextField();
    // Every type with a field to type in (Select has none).
    for (final type in [
      PersonalizationInputFieldType.search,
      PersonalizationInputFieldType.input,
      PersonalizationInputFieldType.number,
      PersonalizationInputFieldType.password,
    ]) {
      await _pump(
        tester,
        PersonalizationInputField(key: UniqueKey(), type: type),
      );
      final field = _textField(tester);
      expect(field.autofillHints, plain.autofillHints, reason: '$type');
      expect(field.scrollPadding, plain.scrollPadding, reason: '$type');
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(
        editable.textInputConfiguration.autofillConfiguration.enabled,
        isTrue,
        reason: '$type',
      );
    }
    // The type's keyboard and action, as before.
    Future<TextField> of(PersonalizationInputFieldType type) async {
      await _pump(
        tester,
        PersonalizationInputField(key: UniqueKey(), type: type),
      );
      return _textField(tester);
    }

    expect(
      (await of(PersonalizationInputFieldType.input)).keyboardType,
      TextInputType.text,
    );
    expect(
      (await of(PersonalizationInputFieldType.input)).textInputAction,
      TextInputAction.done,
    );
    expect(
      (await of(PersonalizationInputFieldType.search)).textInputAction,
      TextInputAction.search,
    );
    expect(
      (await of(PersonalizationInputFieldType.password)).keyboardType,
      TextInputType.visiblePassword,
    );

    // null turns the autofill off, as at the TextField.
    await _pump(
      tester,
      PersonalizationInputField(key: UniqueKey(), autofillHints: null),
    );
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .textInputConfiguration
          .autofillConfiguration
          .enabled,
      isFalse,
    );
  });

  group('iconEnd', () {
    testWidgets('an Input draws it on the right, the text\'s inset from the '
        'edge and 8 from the text, of the field\'s icon size, Text/Hint '
        'by default', (tester) async {
      for (final (size, inset, icon) in [
        (PersonalizationInputFieldSize.lg, 16.0, 32.0),
        (PersonalizationInputFieldSize.md, 12.0, 24.0),
        (PersonalizationInputFieldSize.sm, 12.0, 24.0),
      ]) {
        await _pump(
          tester,
          PersonalizationInputField(
            key: UniqueKey(),
            type: PersonalizationInputFieldType.input,
            size: size,
            controller: TextEditingController(text: '1'),
            iconEnd: PersonalizationIcons.checkRosetteFill,
            iconBuilder: kitIcon,
          ),
        );
        final reason = size.name;
        final base = tester.getRect(_base);
        final mark = tester.getRect(
          kitIconFinder(PersonalizationIcons.checkRosetteFill),
        );
        final drawn = kitIconOf(tester, PersonalizationIcons.checkRosetteFill);
        expect(drawn.size, icon, reason: reason);
        expect(drawn.color, PersonalizationColors.light.textHint);
        expect(base.right - mark.right, inset, reason: reason);
        expect(mark.center.dy, base.center.dy, reason: reason);
        final body = tester.getRect(find.byType(EditableText));
        expect(mark.left - body.right, 8, reason: reason);
        // The field keeps its height.
        expect(
          base.height,
          {
            PersonalizationInputFieldSize.lg: 56.0,
            PersonalizationInputFieldSize.md: 40.0,
            PersonalizationInputFieldSize.sm: 32.0,
          }[size],
          reason: reason,
        );
      }
    });

    testWidgets('its colour and its label for the reader; without the label '
        'the reader skips it', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        PersonalizationInputField(
          type: PersonalizationInputFieldType.input,
          label: 'Phone',
          controller: TextEditingController(text: '+7'),
          iconEnd: PersonalizationIcons.checkRosetteFill,
          iconEndColor: PersonalizationColors.light.semanticSuccess,
          iconEndLabel: 'Verified',
          iconBuilder: kitIcon,
        ),
      );
      expect(
        kitIconOf(tester, PersonalizationIcons.checkRosetteFill).color,
        PersonalizationColors.light.semanticSuccess,
      );
      expect(find.bySemanticsLabel('Verified'), findsOneWidget);
      expect(tester.getSemantics(find.byType(TextField)).label, 'Phone');

      await _pump(
        tester,
        PersonalizationInputField(
          key: UniqueKey(),
          type: PersonalizationInputFieldType.input,
          controller: TextEditingController(text: '+7'),
          iconEnd: PersonalizationIcons.checkRosetteFill,
          iconBuilder: kitIcon,
        ),
      );
      expect(
        kitIconFinder(PersonalizationIcons.checkRosetteFill),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Verified'), findsNothing);
      semantics.dispose();
    });

    testWidgets('the other types and a field of many lines do not draw it', (
      tester,
    ) async {
      for (final (type, multiline) in [
        (PersonalizationInputFieldType.search, false),
        (PersonalizationInputFieldType.select, false),
        (PersonalizationInputFieldType.number, false),
        (PersonalizationInputFieldType.password, false),
        (PersonalizationInputFieldType.input, true),
      ]) {
        await _pump(
          tester,
          PersonalizationInputField(
            key: UniqueKey(),
            type: type,
            multiline: multiline,
            controller: TextEditingController(text: '1'),
            iconEnd: PersonalizationIcons.checkRosetteFill,
            iconBuilder: kitIcon,
          ),
        );
        expect(
          kitIconFinder(PersonalizationIcons.checkRosetteFill),
          findsNothing,
          reason: '$type $multiline',
        );
      }
    });
  });

  testWidgets('the host\'s focus node drives the field and its focus border; '
      'autocorrect goes to the TextField, never on for a password', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      tester,
      PersonalizationInputField(
        type: PersonalizationInputFieldType.input,
        focusNode: focus,
        autocorrect: false,
      ),
    );
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode,
      focus,
    );
    expect(_textField(tester).autocorrect, isFalse);
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(_border(tester), PersonalizationColors.light.lineInputFocus);

    await _pump(
      tester,
      PersonalizationInputField(
        key: UniqueKey(),
        type: PersonalizationInputFieldType.password,
        autocorrect: true,
      ),
    );
    expect(_textField(tester).autocorrect, isFalse);
  });

  group('iconEnd after the review', () {
    Widget field({
      TextDirection direction = TextDirection.ltr,
      bool enabled = true,
      FocusNode? focusNode,
    }) => Directionality(
      textDirection: direction,
      child: PersonalizationInputField(
        type: PersonalizationInputFieldType.input,
        size: PersonalizationInputFieldSize.md,
        controller: TextEditingController(text: '+7 (123) 123-45-68'),
        focusNode: focusNode,
        enabled: enabled,
        iconEnd: PersonalizationIcons.checkRosetteFill,
        iconEndLabel: 'Verified',
        iconBuilder: kitIcon,
      ),
    );

    testWidgets('right to left the text and the icon are the mirror of left '
        'to right: the text keeps its inset from the border, the icon its 12', (
      tester,
    ) async {
      final rects = <TextDirection, (Rect, Rect, Rect)>{};
      for (final direction in TextDirection.values) {
        await _pump(tester, field(direction: direction));
        rects[direction] = (
          tester.getRect(_base),
          tester.getRect(find.byType(EditableText)),
          tester.getRect(kitIconFinder(PersonalizationIcons.checkRosetteFill)),
        );
      }
      final (box, text, icon) = rects[TextDirection.ltr]!;
      final (rtlBox, rtlText, rtlIcon) = rects[TextDirection.rtl]!;
      expect(rtlBox, box);
      Rect mirror(Rect rect) => Rect.fromLTRB(
        box.left + box.right - rect.right,
        rect.top,
        box.left + box.right - rect.left,
        rect.bottom,
      );
      expect(rtlText, mirror(text));
      expect(rtlIcon, mirror(icon));
      expect(rtlIcon.left - rtlBox.left, 12);
    });

    testWidgets('a tap on the icon focuses the field; disabled it does not', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await _pump(tester, field(focusNode: focus, enabled: false));
      await tester.tap(kitIconFinder(PersonalizationIcons.checkRosetteFill));
      await tester.pump();
      expect(focus.hasFocus, isFalse);

      await _pump(tester, field(focusNode: focus));
      await tester.tap(kitIconFinder(PersonalizationIcons.checkRosetteFill));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
    });
  });
}
