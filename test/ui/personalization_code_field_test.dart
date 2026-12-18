import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// The field in a column of [width] at the top of an app.
Widget _host(Widget field, {double width = 400}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: width, child: field),
    ),
  ),
);

Finder get _input => find.descendant(
  of: find.byType(PersonalizationCodeField),
  matching: find.byType(EditableText),
);

/// The cells, left to right.
List<Rect> _cells(WidgetTester tester) {
  final cells = find.descendant(
    of: find.byType(PersonalizationCodeField),
    matching: find.byType(DecoratedBox),
  );
  return [
    for (final cell in cells.evaluate())
      (cell.renderObject! as RenderBox).localToGlobal(Offset.zero) &
          (cell.renderObject! as RenderBox).size,
  ]..sort((a, b) => a.left.compareTo(b.left));
}

List<BoxDecoration> _decorations(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(PersonalizationCodeField),
      matching: find.byType(DecoratedBox),
    ),
  ))
    box.decoration as BoxDecoration,
];

List<Color> _borders(WidgetTester tester) => [
  for (final decoration in _decorations(tester))
    (decoration.border! as Border).top.color,
];

/// What the cells show, left to right: a digit or "_".
List<Text> _cellTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(PersonalizationCodeField),
      matching: find.byType(Text),
    ),
  ))
    if (text.data!.length == 1) text,
];

/// The digits drawn in the cells.
String _drawn(WidgetTester tester) => [
  for (final text in _cellTexts(tester))
    if (text.data != '_') text.data!,
].join();

/// What the system's input field holds.
String _value(WidgetTester tester) =>
    tester.widget<EditableText>(_input).controller.text;

/// An edit from the keyboard: [text] put at the caret of what is there.
Future<void> _insert(WidgetTester tester, String text) async {
  final old = tester.widget<EditableText>(_input).controller.value;
  final at = old.selection.isValid ? old.selection.baseOffset : old.text.length;
  final next = old.text.substring(0, at) + text + old.text.substring(at);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: at + text.length),
    ),
  );
  await tester.pump();
}

/// A backspace at the end.
Future<void> _backspace(WidgetTester tester) async {
  final old = _value(tester);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: old.substring(0, old.length - 1),
      selection: TextSelection.collapsed(offset: old.length - 1),
    ),
  );
  await tester.pump();
}

void main() {
  const colors = PersonalizationColors.light;

  testWidgets('six cells of 36×56 in two groups of three: 4 between the cells, '
      '16 between the groups; in the middle of the place', (tester) async {
    await tester.pumpWidget(_host(const PersonalizationCodeField()));
    final cells = _cells(tester);
    expect(cells, hasLength(6));
    for (final cell in cells) {
      expect(cell.size, const Size(36, 56));
    }
    final gaps = [
      for (var i = 1; i < cells.length; i++) cells[i].left - cells[i - 1].right,
    ];
    expect(gaps, [4, 4, 16, 4, 4]);
    final width = cells.last.right - cells.first.left;
    expect(width, 6 * 36 + 4 * 4 + 16);
    final field = tester.getRect(find.byType(PersonalizationCodeField));
    expect(cells.first.left - field.left, (400 - width) / 2);
  });

  testWidgets('an empty cell shows "_" in Text/Hint, a digit 2XL 24/36 in '
      'Text/Primary; both in the middle of the cell, rounded 12 as the Input '
      'Field LG', (tester) async {
    final controller = PersonalizationCodeFieldController(code: '12');
    await tester.pumpWidget(
      _host(PersonalizationCodeField(controller: controller)),
    );
    final texts = _cellTexts(tester);
    expect(
      [for (final text in texts) text.data],
      ['1', '2', '_', '_', '_', '_'],
    );
    expect(
      [for (final text in texts) text.style!.color],
      [
        colors.textPrimary,
        colors.textPrimary,
        ...List.filled(4, colors.textHint),
      ],
    );
    for (final text in texts) {
      expect(text.style!.fontSize, 24);
      expect(text.style!.height! * 24, closeTo(36, 0.01));
      expect(text.style!.fontWeight, FontWeight.w400);
    }
    final cells = _cells(tester);
    final drawn = find.descendant(
      of: find.byType(PersonalizationCodeField),
      matching: find.byWidgetPredicate(
        (widget) => widget is Text && widget.data!.length == 1,
      ),
    );
    final centres = [
      for (final element in drawn.evaluate())
        tester.getCenter(find.byElementPredicate((e) => e == element)),
    ]..sort((a, b) => a.dx.compareTo(b.dx));
    for (var i = 0; i < cells.length; i++) {
      expect(centres[i].dx, closeTo(cells[i].center.dx, 0.01));
      expect(centres[i].dy, closeTo(cells[i].center.dy, 0.01));
    }
    for (final decoration in _decorations(tester)) {
      expect(decoration.borderRadius, BorderRadius.circular(12));
    }
    expect(PersonalizationRadius.buttonLg, 12);

    // Typed full, no "_" is left; cleared, all six are back.
    await tester.showKeyboard(_input);
    await _insert(tester, '3456');
    expect(_cellTexts(tester).map((text) => text.data).join(), '123456');
    controller.clear();
    await tester.pump();
    expect(_cellTexts(tester).map((text) => text.data).join(), '______');
  });

  testWidgets(
    'the cells take the radius of the Input Field LG from the theme',
    (tester) async {
      PersonalizationTheme.configure(
        radius: const PersonalizationRadiusScale(buttonLg: 20),
      );
      addTearDown(PersonalizationTheme.configure);
      await tester.pumpWidget(_host(const PersonalizationCodeField()));
      for (final decoration in _decorations(tester)) {
        expect(decoration.borderRadius, BorderRadius.circular(20));
      }
    },
  );

  testWidgets('a length not a multiple of three is one group: 4 cells', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const PersonalizationCodeField(length: 4)));
    final cells = _cells(tester);
    expect(cells, hasLength(4));
    expect(
      [
        for (var i = 1; i < cells.length; i++)
          cells[i].left - cells[i - 1].right,
      ],
      [4, 4, 4],
    );
    expect(PersonalizationCodeField.groupsOf(4), [4]);
    expect(PersonalizationCodeField.groupsOf(3), [3]);
    expect(PersonalizationCodeField.groupsOf(6), [3, 3]);
    expect(PersonalizationCodeField.groupsOf(9), [3, 3, 3]);
    expect(PersonalizationCodeField.groupsOf(5), [5]);
  });

  testWidgets('in a narrow column the cells narrow evenly, nothing overflows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const PersonalizationCodeField(length: 9), width: 300),
    );
    expect(tester.takeException(), isNull);
    final cells = _cells(tester);
    expect(cells, hasLength(9));
    expect(cells.last.right - cells.first.left, closeTo(300, 0.01));
    for (final cell in cells) {
      expect(cell.width, closeTo(cells.first.width, 0.001));
    }
    expect(cells.first.height, 56);
  });

  testWidgets('only digits get in: letters and signs are dropped', (
    tester,
  ) async {
    final changes = <String>[];
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onChanged: changes.add,
        ),
      ),
    );
    await tester.enterText(_input, '1a2-b 3');
    await tester.pump();
    expect(controller.code, '123');
    expect(_value(tester), '123');
    expect(_drawn(tester), '123');
    expect(changes, ['123']);
    await _insert(tester, 'x');
    expect(controller.code, '123');
  });

  testWidgets('the keyboard is digits, with the SMS code autofill', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const PersonalizationCodeField()));
    final field = tester.widget<TextField>(
      find.descendant(
        of: find.byType(PersonalizationCodeField),
        matching: find.byType(TextField),
      ),
    );
    expect(field.keyboardType, TextInputType.number);
    expect(field.autofillHints, [AutofillHints.oneTimeCode]);
  });

  testWidgets('a pasted code of 6 digits fills the field and calls onComplete '
      'once', (tester) async {
    final completed = <String>[];
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onComplete: completed.add,
        ),
      ),
    );
    await tester.showKeyboard(_input);
    await _insert(tester, '123 456');
    expect(controller.code, '123456');
    expect(_drawn(tester), '123456');
    expect(completed, ['123456']);
    await tester.pump();
    expect(completed, ['123456']);
  });

  testWidgets('a code pasted over what is typed replaces it; more digits '
      'typed into a full field are dropped', (tester) async {
    final completed = <String>[];
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onComplete: completed.add,
        ),
      ),
    );
    await tester.showKeyboard(_input);
    await _insert(tester, '12');
    await _insert(tester, '654321');
    expect(controller.code, '654321');
    expect(completed, ['654321']);
    await _insert(tester, '7');
    expect(controller.code, '654321');
    expect(completed, ['654321']);
  });

  testWidgets('backspace takes the last digit; typed full again, onComplete '
      'comes again', (tester) async {
    final completed = <String>[];
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onComplete: completed.add,
        ),
      ),
    );
    await tester.showKeyboard(_input);
    await _insert(tester, '123456');
    await _backspace(tester);
    expect(controller.code, '12345');
    expect(_drawn(tester), '12345');
    await _backspace(tester);
    expect(controller.code, '1234');
    await _insert(tester, '56');
    expect(completed, ['123456', '123456']);
  });

  testWidgets('length 4: onComplete at the fourth digit', (tester) async {
    final completed = <String>[];
    await tester.pumpWidget(
      _host(PersonalizationCodeField(length: 4, onComplete: completed.add)),
    );
    await tester.showKeyboard(_input);
    await _insert(tester, '123');
    expect(completed, isEmpty);
    await _insert(tester, '4');
    expect(completed, ['1234']);
    await _insert(tester, '5');
    expect(_value(tester), '1234');
  });

  testWidgets('a code the host writes is shown and cut to the length, without '
      'onComplete', (tester) async {
    final completed = <String>[];
    final controller = PersonalizationCodeFieldController(code: '12');
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onComplete: completed.add,
        ),
      ),
    );
    expect(_drawn(tester), '12');
    controller.code = '12345678';
    await tester.pump();
    expect(controller.code, '123456');
    expect(_drawn(tester), '123456');
    expect(completed, isEmpty);
  });

  testWidgets('an error: every cell Danger and "Wrong code" under them, 18/28 '
      'Danger in the middle; the next input takes it off', (tester) async {
    final controller = PersonalizationCodeFieldController(code: '123456');
    await tester.pumpWidget(
      _host(PersonalizationCodeField(controller: controller)),
    );
    expect(_borders(tester).toSet(), {colors.lineInput});
    expect(find.text('Wrong code'), findsNothing);

    controller.showError();
    await tester.pump();
    expect(_borders(tester), List.filled(6, colors.semanticDanger));
    final message = tester.widget<Text>(find.text('Wrong code'));
    expect(message.style!.color, colors.semanticDanger);
    expect(message.style!.fontSize, 18);
    expect(message.style!.height! * 18, closeTo(28, 0.01));
    expect(message.textAlign, TextAlign.center);
    expect(
      tester.getTopLeft(find.text('Wrong code')).dy -
          _cells(tester).first.bottom,
      16,
    );

    await tester.showKeyboard(_input);
    await _backspace(tester);
    expect(controller.hasError, isFalse);
    expect(find.text('Wrong code'), findsNothing);
    expect(_borders(tester), isNot(contains(colors.semanticDanger)));
  });

  testWidgets('the host\'s message of the error, and its own default text', (
    tester,
  ) async {
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          errorText: 'Неверный код',
        ),
      ),
    );
    controller.showError();
    await tester.pump();
    expect(find.text('Неверный код'), findsOneWidget);
    controller.showError('Code expired');
    await tester.pump();
    expect(find.text('Code expired'), findsOneWidget);
    expect(find.text('Неверный код'), findsNothing);
  });

  testWidgets('clear() empties the field and takes the error off', (
    tester,
  ) async {
    final completed = <String>[];
    final controller = PersonalizationCodeFieldController();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: controller,
          onComplete: completed.add,
        ),
      ),
    );
    await tester.showKeyboard(_input);
    await _insert(tester, '123456');
    controller.showError();
    await tester.pump();
    controller.clear();
    await tester.pump();
    expect(controller.code, isEmpty);
    expect(controller.hasError, isFalse);
    expect(_value(tester), isEmpty);
    expect(_drawn(tester), isEmpty);
    expect(find.text('Wrong code'), findsNothing);
    // The same code typed again after clear() is a new code.
    await _insert(tester, '123456');
    expect(completed, ['123456', '123456']);
  });

  testWidgets('the cell of the next digit has the focus border', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const PersonalizationCodeField()));
    await tester.showKeyboard(_input);
    await _insert(tester, '12');
    expect(_borders(tester), [
      colors.lineInput,
      colors.lineInput,
      colors.lineInputFocus,
      colors.lineInput,
      colors.lineInput,
      colors.lineInput,
    ]);
  });

  testWidgets('a disabled field takes no input and keeps the focus; its cells '
      'are Disabled', (tester) async {
    final controller = PersonalizationCodeFieldController(code: '12');
    Widget field(bool enabled) => _host(
      PersonalizationCodeField(controller: controller, enabled: enabled),
    );
    await tester.pumpWidget(field(true));
    await tester.showKeyboard(_input);
    await tester.pumpWidget(field(false));
    await _insert(tester, '3');
    expect(controller.code, '12');
    expect(_decorations(tester).map((decoration) => decoration.color).toSet(), {
      colors.backgroundInputDisabled,
    });
    // Disabled, the digits are Text/Hint as the "_" of the empty cells.
    expect(_cellTexts(tester).map((text) => text.data).join(), '12____');
    expect(_cellTexts(tester).map((text) => text.style!.color).toSet(), {
      colors.textHint,
    });
    final node = tester.widget<EditableText>(_input).focusNode;
    expect(node.hasFocus, isTrue);
    await tester.pumpWidget(field(true));
    await _insert(tester, '3');
    expect(controller.code, '123');
  });

  testWidgets('the reader gets one field with its label and the digits, not '
      'the cells', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        PersonalizationCodeField(
          controller: PersonalizationCodeFieldController(code: '12'),
          semanticsLabel: 'SMS code',
        ),
      ),
    );
    expect(find.bySemanticsLabel('SMS code'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('SMS code'));
    // The field merges into one node: the label, the digits as its value.
    final data = node.getSemanticsData();
    expect(data.value, '12');
    expect(data.flagsCollection.isTextField, isTrue);
    // No node per cell: the digits are only the field's value.
    expect(find.bySemanticsLabel('1'), findsNothing);
    expect(find.bySemanticsLabel('2'), findsNothing);
    expect(find.bySemanticsLabel('_'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the reader\'s label by default is "Confirmation code", as on '
      'the other platforms', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(const PersonalizationCodeField()));
    expect(find.bySemanticsLabel('Confirmation code'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a tap on the cells focuses the field', (tester) async {
    await tester.pumpWidget(_host(const PersonalizationCodeField()));
    expect(tester.widget<EditableText>(_input).focusNode.hasFocus, isFalse);
    await tester.tapAt(tester.getCenter(find.byType(PersonalizationCodeField)));
    await tester.pump();
    expect(tester.widget<EditableText>(_input).focusNode.hasFocus, isTrue);
  });

  testWidgets('disabled, the field is not enabled to the reader either: its '
      'label, the digits and "not enabled"; enabled again, as before', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = PersonalizationCodeFieldController(code: '123456');
    Widget field(bool enabled) => _host(
      PersonalizationCodeField(controller: controller, enabled: enabled),
    );
    await tester.pumpWidget(field(true));
    await tester.showKeyboard(_input);
    var data = tester
        .getSemantics(find.bySemanticsLabel('Confirmation code'))
        .getSemanticsData();
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.pumpWidget(field(false));
    expect(find.bySemanticsLabel('Confirmation code'), findsOneWidget);
    data = tester
        .getSemantics(find.bySemanticsLabel('Confirmation code'))
        .getSemanticsData();
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.flagsCollection.isTextField, isTrue);
    expect(data.value, '123456');
    // Still one node: the cells are not read.
    expect(find.bySemanticsLabel('1'), findsNothing);
    // The keyboard stays.
    expect(tester.widget<EditableText>(_input).focusNode.hasFocus, isTrue);

    await tester.pumpWidget(field(true));
    data = tester
        .getSemantics(find.bySemanticsLabel('Confirmation code'))
        .getSemanticsData();
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    expect(data.value, '123456');
    semantics.dispose();
  });

  testWidgets('a tap anywhere on any cell focuses the field: the system\'s '
      'field is the whole row of cells', (tester) async {
    for (final point in <Offset Function(Rect)>[
      (cell) => cell.center,
      (cell) => cell.topLeft + const Offset(1, 1),
      (cell) => cell.bottomRight - const Offset(1, 1),
    ]) {
      for (final index in [0, 2, 3, 5]) {
        await tester.pumpWidget(
          _host(PersonalizationCodeField(key: UniqueKey())),
        );
        final cells = _cells(tester);
        expect(
          tester.getRect(
            find.descendant(
              of: find.byType(PersonalizationCodeField),
              matching: find.byType(TextField),
            ),
          ),
          cells.first.expandToInclude(cells.last),
        );
        await tester.tapAt(point(cells[index]));
        await tester.pump();
        expect(
          tester.widget<EditableText>(_input).focusNode.hasFocus,
          isTrue,
          reason: 'cell $index',
        );
        // Let the tap go before the next one: not a double tap.
        await tester.pump(const Duration(seconds: 1));
      }
    }
  });

  testWidgets('the host\'s focus node is the field\'s: requesting it opens the '
      'keyboard', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(_host(PersonalizationCodeField(focusNode: focus)));
    expect(tester.widget<EditableText>(_input).focusNode, same(focus));
    focus.requestFocus();
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  group('the caret is always after the last digit, no selection handles', () {
    // A tap on Android shows the handle of the caret over the text.
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    Finder handles() => find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          '${widget.painter.runtimeType}'.contains('Handle'),
    );

    testWidgets('a tap on the typed cells draws no handle; a tap on the first '
        'cell leaves the caret at the end, and the next digit goes there', (
      tester,
    ) async {
      final controller = PersonalizationCodeFieldController();
      await tester.pumpWidget(
        _host(PersonalizationCodeField(controller: controller)),
      );
      await tester.tapAt(_cells(tester)[3].center);
      await tester.pump();
      await _insert(tester, '123');
      await tester.pump(const Duration(seconds: 1));

      // Tap on the cells to bring the keyboard back, as the customer does.
      await tester.tapAt(_cells(tester)[1].center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(handles(), findsNothing);
      await tester.pump(const Duration(seconds: 1));

      await tester.tapAt(_cells(tester).first.centerLeft + const Offset(1, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(handles(), findsNothing);
      expect(
        tester.widget<EditableText>(_input).controller.selection,
        const TextSelection.collapsed(offset: 3),
      );
      // The keyboard puts the digit at the caret: the end.
      await _insert(tester, '4');
      expect(controller.code, '1234');
      expect(_drawn(tester), '1234');

      // A caret put in the middle by the keyboard goes back to the end too.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '1234',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<EditableText>(_input).controller.selection,
        const TextSelection.collapsed(offset: 4),
      );
      await tester.pump(const Duration(seconds: 1));
    }, variant: android);

    testWidgets('a long press still pastes: the code over the cells and '
        'onComplete', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => <String, Object?>{'text': '654321'},
          'Clipboard.hasStrings' => <String, Object?>{'value': true},
          _ => null,
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final completed = <String>[];
      final controller = PersonalizationCodeFieldController(code: '12');
      await tester.pumpWidget(
        _host(
          PersonalizationCodeField(
            controller: controller,
            onComplete: completed.add,
          ),
        ),
      );
      await tester.longPressAt(_cells(tester)[1].center);
      await tester.pumpAndSettle();
      expect(handles(), findsNothing);
      expect(find.text('Paste'), findsOneWidget);
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(controller.code, '654321');
      expect(_drawn(tester), '654321');
      expect(completed, ['654321']);
    }, variant: android);
  });

  testWidgets('the digits and the cells in the dark scheme', (tester) async {
    await tester.pumpWidget(
      kitHost(
        SizedBox(
          width: 400,
          child: PersonalizationCodeField(
            controller: PersonalizationCodeFieldController(code: '1'),
          ),
        ),
        brightness: Brightness.dark,
      ),
    );
    const dark = PersonalizationColors.dark;
    expect(_decorations(tester).map((decoration) => decoration.color).toSet(), {
      dark.backgroundInput,
    });
    final digit = tester.widget<Text>(
      find.descendant(
        of: find.byType(PersonalizationCodeField),
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == '1',
        ),
      ),
    );
    expect(digit.style!.color, dark.textPrimary);
  });
}
