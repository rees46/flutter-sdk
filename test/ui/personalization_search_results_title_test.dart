import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onSubcategories,
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    kitHost(
      SizedBox(
        width: 402,
        child: PersonalizationSearchResultsTitle(
          title: 'Shoes',
          onBack: () {},
          onSubcategories: onSubcategories,
          iconBuilder: kitIcon,
        ),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _arrow => kitIconFinder(PersonalizationIcons.angleLargeDown);

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the arrow is a hint of 24 in a ghost button, '
        '${brightness.name}', (tester) async {
      await _pump(tester, onSubcategories: () {}, brightness: brightness);
      final arrow = kitIconOf(tester, PersonalizationIcons.angleLargeDown);
      expect(arrow.size, 24);
      expect(arrow.color, colors.textHint);
      final button = find.ancestor(
        of: _arrow,
        matching: find.byType(PersonalizationButton),
      );
      expect(
        tester.widget<PersonalizationButton>(button).view,
        PersonalizationButtonView.ghost,
      );
      expect(tester.getSize(button), const Size(40, 40));
    });
  }

  testWidgets('without the callback there is no arrow and the title is as '
      'before', (tester) async {
    await _pump(tester);
    expect(_arrow, findsNothing);
    final group = tester.getRect(find.byType(PersonalizationButtonGroup));
    final title = tester.getRect(find.text('Shoes'));

    await _pump(tester, onSubcategories: () {});
    expect(tester.getRect(find.byType(PersonalizationButtonGroup)), group);
    final arrow = tester.getRect(
      find.ancestor(of: _arrow, matching: find.byType(PersonalizationButton)),
    );
    expect(tester.getRect(find.text('Shoes')).left, title.left);
    expect(arrow.right, group.left - 4);
    expect(arrow.center.dy, group.center.dy);
    expect(arrow.left, greaterThan(tester.getRect(find.text('Shoes')).right));
  });

  testWidgets('the title alone takes the arrow too, before its trailing part', (
    tester,
  ) async {
    var presses = 0;
    Widget title(VoidCallback? onSubcategories) => kitHost(
      SizedBox(
        width: 402,
        child: PersonalizationTitle(
          title: 'Shoes',
          trailing: const SizedBox(key: Key('trailing'), width: 60, height: 40),
          onSubcategories: onSubcategories,
          iconBuilder: kitIcon,
        ),
      ),
    );
    await tester.pumpWidget(title(null));
    expect(_arrow, findsNothing);
    final trailing = tester.getRect(find.byKey(const Key('trailing')));

    await tester.pumpWidget(title(() => presses++));
    expect(tester.getRect(find.byKey(const Key('trailing'))), trailing);
    final arrow = tester.getRect(
      find.ancestor(of: _arrow, matching: find.byType(PersonalizationButton)),
    );
    expect(arrow.right, trailing.left - 4);
    await tester.tap(_arrow);
    expect(presses, 1);
  });

  testWidgets('a press goes to the host, the reader gets a button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var presses = 0;
    await _pump(tester, onSubcategories: () => presses++);
    await tester.tap(_arrow);
    expect(presses, 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Subcategories')),
      matchesSemantics(
        label: 'Subcategories',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
