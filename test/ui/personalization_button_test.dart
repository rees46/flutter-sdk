import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Widget _host(Widget child) => MaterialApp(home: Center(child: child));

BorderRadiusGeometry? _radius(WidgetTester tester) {
  final container = tester.widget<Container>(
    find.descendant(
      of: find.byType(PersonalizationButton),
      matching: find.byType(Container),
    ),
  );
  return (container.decoration! as BoxDecoration).borderRadius;
}

void main() {
  testWidgets('an icon button is a square of 48, 40 or 32 with the icon in the '
      'middle, in every view and state', (tester) async {
    const sides = {
      PersonalizationButtonSize.lg: (48.0, 32.0),
      PersonalizationButtonSize.md: (40.0, 24.0),
      PersonalizationButtonSize.sm: (32.0, 20.0),
    };
    for (final MapEntry(key: size, value: (side, icon)) in sides.entries) {
      for (final view in PersonalizationButtonView.values) {
        for (final rounded in [false, true]) {
          for (final enabled in [false, true]) {
            for (final asEnd in [false, true]) {
              await tester.pumpWidget(
                _host(
                  PersonalizationButton(
                    size: size,
                    view: view,
                    rounded: rounded,
                    iconStart: asEnd ? null : PersonalizationIcons.crossLarge,
                    iconEnd: asEnd ? PersonalizationIcons.crossLarge : null,
                    onPressed: enabled ? () {} : null,
                    iconBuilder: kitIcon,
                  ),
                ),
              );
              final reason = '$size $view $rounded $enabled $asEnd';
              final button = tester.getRect(find.byType(PersonalizationButton));
              expect(button.size, Size.square(side), reason: reason);
              final drawn = tester.getRect(find.byType(KitIcon));
              expect(drawn.size, Size.square(icon), reason: reason);
              expect(drawn.center, button.center, reason: reason);
            }
          }
        }
      }
    }
  });

  testWidgets('a button with a label keeps its paddings', (tester) async {
    for (final (size, height, start, end) in [
      (PersonalizationButtonSize.lg, 48.0, 16.0, 24.0),
      (PersonalizationButtonSize.md, 40.0, 12.0, 16.0),
      (PersonalizationButtonSize.sm, 32.0, 8.0, 12.0),
    ]) {
      await tester.pumpWidget(
        _host(
          PersonalizationButton(
            label: 'Sort',
            size: size,
            iconStart: PersonalizationIcons.arrowsUpDown,
            onPressed: () {},
            iconBuilder: kitIcon,
          ),
        ),
      );
      final button = tester.getRect(find.byType(PersonalizationButton));
      expect(button.height, height);
      expect(tester.getRect(find.byType(KitIcon)).left - button.left, start);
      expect(button.right - tester.getRect(find.text('Sort')).right, end);
    }
  });

  testWidgets('a label next to an icon is cut with an ellipsis when the '
      'button is narrower than both; unbounded, it keeps its width', (
    tester,
  ) async {
    Widget button() => PersonalizationButton(
      label: 'Repeat the order',
      size: PersonalizationButtonSize.md,
      iconStart: PersonalizationIcons.arrowRotateCw,
      onPressed: () {},
      iconBuilder: kitIcon,
    );
    // In a horizontal row without Expanded: by its content, as before.
    await tester.pumpWidget(_host(Row(children: [button()])));
    expect(tester.takeException(), isNull);
    final free = tester.getRect(find.byType(PersonalizationButton));
    expect(
      free.width,
      12 + 24 + 8 + tester.getSize(find.byType(Text)).width + 16,
    );

    // Squeezed: no overflow, the icon stays, the label is cut.
    await tester.pumpWidget(_host(SizedBox(width: 120, child: button())));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(PersonalizationButton)).width, 120);
    expect(tester.getSize(find.byType(KitIcon)).width, 24);
    expect(
      tester.getSize(find.byType(Text)).width,
      lessThanOrEqualTo(120 - 12 - 24 - 8 - 16),
    );
    expect(
      tester.widget<Text>(find.byType(Text)).overflow,
      TextOverflow.ellipsis,
    );
  });

  testWidgets('a rounded icon button is a circle', (tester) async {
    await tester.pumpWidget(
      _host(
        const PersonalizationButton(
          size: PersonalizationButtonSize.md,
          view: PersonalizationButtonView.secondary,
          iconStart: PersonalizationIcons.crossLarge,
          rounded: true,
        ),
      ),
    );

    expect(
      _radius(tester),
      BorderRadius.circular(PersonalizationRadius.rounded),
    );
    final size = tester.getSize(find.byType(PersonalizationButton));
    expect(size.width, size.height);
  });

  testWidgets('without rounded the button keeps the radius of its size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const PersonalizationButton(
          size: PersonalizationButtonSize.md,
          iconStart: PersonalizationIcons.crossLarge,
        ),
      ),
    );

    expect(
      _radius(tester),
      BorderRadius.circular(PersonalizationRadius.buttonMd),
    );
  });
}
