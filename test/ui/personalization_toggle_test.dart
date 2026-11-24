import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _parts => find.descendant(
  of: find.byType(PersonalizationToggle),
  matching: find.byType(DecoratedBox),
);

Color? _color(WidgetTester tester, Finder finder) =>
    (tester.widget<DecoratedBox>(finder).decoration as BoxDecoration).color;

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the track and the knob, ${brightness.name}', (tester) async {
      for (final (checked, track, knob) in [
        (true, colors.brandPrimary, colors.textLightPrimary),
        (false, colors.neutralSubtle, colors.textHint),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationToggle(checked: checked),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(_color(tester, _parts.first), track, reason: '$checked');
        expect(_color(tester, _parts.last), knob, reason: '$checked');
      }
    });
  }

  testWidgets('sizes, and the knob at its end', (tester) async {
    for (final (size, track, knob) in [
      (PersonalizationToggleSize.md, const Size(56, 32), 24.0),
      (PersonalizationToggleSize.sm, const Size(42, 24), 16.0),
    ]) {
      for (final checked in [true, false]) {
        await tester.pumpWidget(
          kitHost(PersonalizationToggle(checked: checked, size: size)),
        );
        await tester.pumpAndSettle();
        final drawn = tester.getRect(find.byType(PersonalizationToggle));
        expect(drawn.size, track);
        final circle = tester.getRect(_parts.last);
        expect(circle.size, Size.square(knob));
        expect(
          checked ? drawn.right - circle.right : circle.left - drawn.left,
          4,
        );
        expect(circle.center.dy, drawn.center.dy);
      }
    }
  });

  testWidgets('the knob moves', (tester) async {
    Widget toggle(bool checked) =>
        kitHost(PersonalizationToggle(checked: checked));
    await tester.pumpWidget(toggle(false));
    final start = tester.getCenter(_parts.last).dx;
    await tester.pumpWidget(toggle(true));
    await tester.pump(PersonalizationToggle.duration ~/ 2);
    final between = tester.getCenter(_parts.last).dx;
    await tester.pumpAndSettle();
    final end = tester.getCenter(_parts.last).dx;
    expect(between, greaterThan(start));
    expect(between, lessThan(end));
    expect(end - start, 24);
  });

  testWidgets('disabled: the whole control at 55 %, no press', (tester) async {
    await tester.pumpWidget(
      kitHost(
        PersonalizationToggle(
          checked: true,
          disabled: true,
          onChanged: (_) => fail('a disabled toggle was pressed'),
        ),
      ),
    );
    expect(
      tester
          .widget<Opacity>(
            find.descendant(
              of: find.byType(PersonalizationToggle),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      0.55,
    );
    await tester.tap(find.byType(PersonalizationToggle));

    await tester.pumpWidget(
      kitHost(const PersonalizationToggle(checked: true)),
    );
    expect(
      find.descendant(
        of: find.byType(PersonalizationToggle),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });

  testWidgets('a press gives the other state, also from the touch target', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final changes = <bool>[];
    await tester.pumpWidget(
      kitHost(
        PersonalizationToggle(
          checked: false,
          size: PersonalizationToggleSize.sm,
          onChanged: changes.add,
          semanticLabel: 'SMS',
        ),
      ),
    );
    final drawn = tester.getRect(find.byType(PersonalizationToggle));
    await tester.tapAt(drawn.center);
    // 9 under the drawn control, 10 above it and 1 beside: 44 in total.
    await tester.tapAt(drawn.bottomCenter + const Offset(0, 9));
    await tester.tapAt(drawn.topLeft + const Offset(-0.5, -9));
    expect(changes, [true, true, true]);
    await tester.tapAt(drawn.bottomCenter + const Offset(0, 11));
    expect(changes, hasLength(3));

    final node = tester.getSemantics(find.byType(PersonalizationToggle));
    expect(node.rect.size, const Size(44, 44));
    expect(
      node,
      matchesSemantics(
        label: 'SMS',
        hasToggledState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    await tester.pumpWidget(
      kitHost(
        const PersonalizationToggle(
          checked: true,
          disabled: true,
          semanticLabel: 'SMS',
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(PersonalizationToggle)),
      matchesSemantics(
        label: 'SMS',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });
}
