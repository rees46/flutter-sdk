import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// Чекбокс в приложении светлой или тёмной темы.
Widget _host(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: ThemeData(),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Center(child: child),
    );

Finder get _box => find.descendant(
  of: find.byType(PersonalizationCheckbox),
  matching: find.byType(CustomPaint),
);

/// Пустой: заливка и рамка.
PaintPattern _unchecked(Color fill, Color border) => paints
  ..rrect(color: fill, style: PaintingStyle.fill)
  ..rrect(color: border, style: PaintingStyle.stroke);

/// Отмеченный: заливка и галка.
PaintPattern _checked(Color fill, Color glyph) => paints
  ..rrect(color: fill, style: PaintingStyle.fill)
  ..path(color: glyph);

void main() {
  for (final (brightness, colors) in <(Brightness, PersonalizationColors)>[
    (Brightness.light, PersonalizationColors.light),
    (Brightness.dark, PersonalizationColors.dark),
  ]) {
    testWidgets('without colors: the kit tokens of the ${brightness.name} '
        'theme', (tester) async {
      await tester.pumpWidget(
        _host(const PersonalizationCheckbox(), brightness: brightness),
      );
      await tester.pumpAndSettle();
      expect(_box, _unchecked(colors.backgroundInput, colors.lineInput));

      await tester.pumpWidget(
        _host(
          const PersonalizationCheckbox(
            state: PersonalizationCheckboxState.checked,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_box, _checked(colors.buttonPrimary, colors.textLightPrimary));
    });
  }

  testWidgets('with colors: the same in the light and the dark theme', (
    tester,
  ) async {
    const checked = Color(0xff16a34a);
    const checkmark = Color(0xff111827);
    const unchecked = Color(0xfffefce8);
    const border = Color(0xffa16207);
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        _host(
          const PersonalizationCheckbox(
            checkedColor: checked,
            checkmarkColor: checkmark,
            uncheckedColor: unchecked,
            borderColor: border,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_box, _unchecked(unchecked, border));

      await tester.pumpWidget(
        _host(
          const PersonalizationCheckbox(
            state: PersonalizationCheckboxState.checked,
            checkedColor: checked,
            checkmarkColor: checkmark,
            uncheckedColor: unchecked,
            borderColor: border,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_box, _checked(checked, checkmark));
    }
  });

  testWidgets('disabled with colors keeps the disabled fills of the kit', (
    tester,
  ) async {
    const colors = PersonalizationColors.light;
    await tester.pumpWidget(
      _host(
        const PersonalizationCheckbox(
          disabled: true,
          checkedColor: Color(0xff16a34a),
          uncheckedColor: Color(0xfffefce8),
        ),
      ),
    );
    expect(
      _box,
      paints..rrect(
        color: colors.backgroundInputDisabled,
        style: PaintingStyle.fill,
      ),
    );

    await tester.pumpWidget(
      _host(
        const PersonalizationCheckbox(
          state: PersonalizationCheckboxState.checked,
          disabled: true,
          checkedColor: Color(0xff16a34a),
          uncheckedColor: Color(0xfffefce8),
        ),
      ),
    );
    expect(
      _box,
      paints
        ..rrect(color: colors.buttonPrimaryDisabled, style: PaintingStyle.fill),
    );
  });

  for (final (brightness, colors) in kitSchemes) {
    testWidgets('disabled: the disabled fills, a light hint mark and a hint '
        'label, ${brightness.name}', (tester) async {
      for (final size in PersonalizationCheckboxWithLabelSize.values) {
        for (final state in PersonalizationCheckboxState.values) {
          await tester.pumpWidget(
            _host(
              PersonalizationCheckboxWithLabel(
                label: 'Label',
                state: state,
                size: size,
                disabled: true,
                onChanged: (_) => fail('a disabled checkbox was pressed'),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            _box,
            state == PersonalizationCheckboxState.unchecked
                ? _unchecked(colors.backgroundInputDisabled, colors.lineInput)
                : _checked(colors.buttonPrimaryDisabled, colors.textLightHint),
            reason: state.name,
          );
          expect(kitTextStyle(tester, 'Label').color, colors.textHint);
          await tester.tap(find.text('Label'));
        }
      }
    });
  }

  testWidgets('a custom mark colour stays in a disabled checkbox', (
    tester,
  ) async {
    const mark = Color(0xff111827);
    await tester.pumpWidget(
      _host(
        const PersonalizationCheckbox(
          state: PersonalizationCheckboxState.checked,
          disabled: true,
          checkmarkColor: mark,
        ),
      ),
    );
    expect(
      _box,
      _checked(PersonalizationColors.light.buttonPrimaryDisabled, mark),
    );
  });

  testWidgets('the label: 16/20 in MD (the default), 14/20 in SM', (
    tester,
  ) async {
    for (final (size, fontSize) in [
      (null, 16.0),
      (PersonalizationCheckboxWithLabelSize.md, 16.0),
      (PersonalizationCheckboxWithLabelSize.sm, 14.0),
    ]) {
      await tester.pumpWidget(
        _host(
          size == null
              ? const PersonalizationCheckboxWithLabel(label: 'Label')
              : PersonalizationCheckboxWithLabel(label: 'Label', size: size),
        ),
      );
      final style = kitTextStyle(tester, 'Label');
      expect(style.fontSize, fontSize);
      expect(kitLineHeight(style), 20);
      expect(style.color, PersonalizationColors.light.textPrimary);
      expect(
        tester.getRect(find.text('Label')).left - tester.getRect(_box).right,
        8,
      );
      expect(
        tester.getSize(find.byType(PersonalizationCheckboxWithLabel)).height,
        20,
      );
    }
  });

  testWidgets('with a label the reader gets the role, the label and the state, '
      'and a touch target of 44', (tester) async {
    final semantics = tester.ensureSemantics();
    final changes = <PersonalizationCheckboxState>[];
    await tester.pumpWidget(
      _host(
        PersonalizationCheckboxWithLabel(
          label: 'Label',
          state: PersonalizationCheckboxState.checked,
          onChanged: changes.add,
        ),
      ),
    );
    final node = tester.getSemantics(
      find.byType(PersonalizationCheckboxWithLabel),
    );
    expect(
      node,
      matchesSemantics(
        label: 'Label',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(node.rect.height, 44);

    // 10 above the box: outside of what is drawn, inside of the target.
    final box = tester.getRect(_box);
    await tester.tapAt(box.topCenter - const Offset(0, 10));
    expect(changes, [PersonalizationCheckboxState.unchecked]);

    await tester.pumpWidget(
      _host(
        const PersonalizationCheckboxWithLabel(
          label: 'Label',
          state: PersonalizationCheckboxState.indeterminate,
          disabled: true,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(PersonalizationCheckboxWithLabel)),
      matchesSemantics(
        label: 'Label',
        hasCheckedState: true,
        isCheckStateMixed: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a long label wraps in the width it has: the box at its first '
      'line, nothing overflows; unbounded, it stays on one line', (
    tester,
  ) async {
    const label =
        'I agree to the processing of personal data and accept the terms';
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          child: PersonalizationCheckboxWithLabel(label: label),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final text = tester.getRect(find.text(label));
    expect(text.height, greaterThanOrEqualTo(60));
    final whole = tester.getRect(find.byType(PersonalizationCheckboxWithLabel));
    expect(whole.width, lessThanOrEqualTo(200));
    expect(text.right, lessThanOrEqualTo(whole.right));
    expect(tester.getRect(_box).top, text.top);

    await tester.pumpWidget(
      _host(
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PersonalizationCheckboxWithLabel(label: label),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text(label)).height, 20);
  });

  group('the box in the middle of the label\'s first line at any scale of the '
      'system\'s text', () {
    Widget scaled(double scale, Widget child) => _host(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: child,
      ),
    );

    for (final (size, fontSize) in [
      (PersonalizationCheckboxWithLabelSize.md, 16.0),
      (PersonalizationCheckboxWithLabelSize.sm, 14.0),
    ]) {
      for (final scale in [0.85, 1.0, 1.3, 2.0]) {
        testWidgets('one line, ${size.name}, scale $scale', (tester) async {
          await tester.pumpWidget(
            scaled(
              scale,
              PersonalizationCheckboxWithLabel(
                label: 'I want news',
                size: size,
                onChanged: (_) {},
              ),
            ),
          );
          final box = tester.getRect(_box);
          final text = tester.getRect(find.text('I want news'));
          final line = TextScaler.linear(scale).scale(fontSize) * 20 / fontSize;
          expect(text.height, closeTo(line, 0.01));
          expect(box.center.dy, closeTo(text.center.dy, 0.01));
          expect(box.size, const Size(20, 20));
          if (scale == 1.0) expect(box.top, text.top);
        });
      }
    }

    testWidgets('a long label at 1.3: the box on the middle of its first line, '
        'the lines under it', (tester) async {
      const label =
          'I agree to the processing of personal data and accept the terms';
      await tester.pumpWidget(
        scaled(
          1.3,
          const SizedBox(
            width: 200,
            child: PersonalizationCheckboxWithLabel(label: label),
          ),
        ),
      );
      final box = tester.getRect(_box);
      final text = tester.getRect(find.text(label));
      expect(text.height, greaterThan(26 * 2));
      expect(box.center.dy, closeTo(text.top + 26 / 2, 0.01));
    });
  });
}
