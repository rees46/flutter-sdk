import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

const List<PersonalizationRadioGroupItem> _items = [
  PersonalizationRadioGroupItem(id: 'courier', title: 'Courier'),
  PersonalizationRadioGroupItem(id: 'pickup', title: 'Pickup point'),
  PersonalizationRadioGroupItem(id: 'post', title: 'Post', disabled: true),
];

/// A group whose choice the host keeps.
class _Host extends StatefulWidget {
  const _Host({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String? _value;

  @override
  Widget build(BuildContext context) => PersonalizationRadioGroup(
    items: _items,
    value: _value,
    onChanged: (id) {
      widget.onChanged(id);
      setState(() => _value = id);
    },
  );
}

List<bool> _checked(WidgetTester tester) => [
  for (final radio in tester.widgetList<PersonalizationRadio>(
    find.byType(PersonalizationRadio),
  ))
    radio.checked,
];

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the rows, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        kitHost(
          PersonalizationRadioGroup(
            items: _items,
            value: 'pickup',
            onChanged: (_) {},
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(_checked(tester), [false, true, false]);
      expect(kitTextStyle(tester, 'Courier').color, colors.textPrimary);
      expect(kitTextStyle(tester, 'Pickup point').color, colors.textPrimary);
      expect(kitTextStyle(tester, 'Post').color, colors.textHint);
    });
  }

  testWidgets('a column with a gap of 12, in both sizes', (tester) async {
    for (final (size, fontSize) in [
      (PersonalizationRadioWithLabelSize.md, 16.0),
      (PersonalizationRadioWithLabelSize.sm, 14.0),
    ]) {
      await tester.pumpWidget(
        kitHost(
          PersonalizationRadioGroup(
            items: _items,
            size: size,
            onChanged: (_) {},
          ),
        ),
      );
      final rows = find.byType(PersonalizationRadioWithLabel);
      expect(
        tester.getRect(rows.at(1)).top - tester.getRect(rows.at(0)).bottom,
        12,
      );
      expect(
        tester.getRect(rows.at(2)).top - tester.getRect(rows.at(1)).bottom,
        12,
      );
      for (int index = 0; index < 3; index++) {
        expect(
          tester.getRect(rows.at(index)).left,
          tester.getRect(find.byType(PersonalizationRadioGroup)).left,
        );
      }
      expect(
        tester.getSize(find.byType(PersonalizationRadioGroup)).height,
        20 * 3 + 12 * 2,
      );
      expect(kitTextStyle(tester, 'Courier').fontSize, fontSize);
      expect(_checked(tester), [false, false, false]);
    }
  });

  testWidgets('one choice at a time; the chosen and the disabled are not '
      'chosen again', (tester) async {
    final chosen = <String>[];
    await tester.pumpWidget(kitHost(_Host(onChanged: chosen.add)));
    await tester.tap(find.text('Courier'));
    await tester.pump();
    expect(_checked(tester), [true, false, false]);
    await tester.tap(find.text('Pickup point'));
    await tester.pump();
    expect(_checked(tester), [false, true, false]);
    await tester.tap(find.text('Pickup point'));
    await tester.tap(find.text('Post'), warnIfMissed: false);
    await tester.pump();
    expect(_checked(tester), [false, true, false]);
    expect(chosen, ['courier', 'pickup']);
  });

  testWidgets('the space between the rows belongs to a row', (tester) async {
    final chosen = <String>[];
    await tester.pumpWidget(kitHost(_Host(onChanged: chosen.add)));
    final row = tester.getRect(
      find.byType(PersonalizationRadioWithLabel).at(1),
    );
    await tester.tapAt(row.topLeft + const Offset(10, -11));
    expect(chosen, ['pickup']);
    // The row above keeps all of its own height.
    chosen.clear();
    final first = tester.getRect(
      find.byType(PersonalizationRadioWithLabel).at(0),
    );
    await tester.tapAt(first.bottomLeft + const Offset(10, -1));
    expect(chosen, ['courier']);
  });

  testWidgets('the reader gets a group with its label and the choices of it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      kitHost(
        PersonalizationRadioGroup(
          items: _items,
          value: 'courier',
          onChanged: (_) {},
          semanticLabel: 'Delivery',
        ),
      ),
    );
    final group = tester.getSemantics(find.byType(PersonalizationRadioGroup));
    expect(group.label, 'Delivery');
    expect(group.role, SemanticsRole.radioGroup);
    expect(group.childrenCount, 3);
    for (final (title, checked, enabled) in [
      ('Courier', true, true),
      ('Pickup point', false, true),
      ('Post', false, false),
    ]) {
      expect(
        tester.getSemantics(find.text(title)),
        matchesSemantics(
          label: title,
          hasCheckedState: true,
          isChecked: checked,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: enabled,
          hasTapAction: enabled,
        ),
        reason: title,
      );
    }
    expect(tester.takeException(), isNull);

    // Without onChanged it is only shown.
    await tester.pumpWidget(
      kitHost(const PersonalizationRadioGroup(items: _items, value: 'pickup')),
    );
    expect(
      tester.getSemantics(find.text('Courier')),
      matchesSemantics(
        label: 'Courier',
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });
}
