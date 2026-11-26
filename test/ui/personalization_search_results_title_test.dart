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
    // At the end of the title row; the switch is in the row under it.
    expect(arrow.right, group.right);
    expect(arrow.center.dy, title.center.dy);
    expect(arrow.left, greaterThan(tester.getRect(find.text('Shoes')).right));
  });

  Widget full({
    int view = 0,
    ValueChanged<int>? onViewChanged,
    PersonalizationSearchResults? results = const PersonalizationSearchResults(
      prefix: 'Found',
      count: 128,
      suffix: 'products',
    ),
    List<PersonalizationSearchFilter>? filters,
  }) => SizedBox(
    width: 370,
    child: PersonalizationSearchResultsTitle(
      title: 'Shoes',
      selectedViewIndex: view,
      onViewChanged: onViewChanged,
      onBack: () {},
      onFilters: () {},
      onSort: () {},
      results: results,
      filters:
          filters ??
          [
            PersonalizationSearchFilter(label: 'Nike', onRemove: () {}),
            PersonalizationSearchFilter(label: 'Size 42', onRemove: () {}),
          ],
      iconBuilder: kitIcon,
    ),
  );

  Finder button(String icon) => find.ancestor(
    of: kitIconFinder(icon),
    matching: find.byType(PersonalizationButton),
  );

  for (final (brightness, colors) in kitSchemes) {
    testWidgets('three rows 4 apart as drawn, ${brightness.name}', (
      tester,
    ) async {
      await tester.pumpWidget(kitHost(full(), brightness: brightness));
      await tester.pumpAndSettle();
      final drawn = tester.getRect(
        find.byType(PersonalizationSearchResultsTitle),
      );

      // Row 1: the back button, the title 20/32.
      final back = tester.getRect(button(PersonalizationIcons.angleLargeLeft));
      expect(back, drawn.topLeft & const Size(40, 40));
      expect(
        tester
            .widget<PersonalizationButton>(
              button(PersonalizationIcons.angleLargeLeft),
            )
            .view,
        PersonalizationButtonView.ghost,
      );
      expect(
        kitIconOf(tester, PersonalizationIcons.angleLargeLeft).color,
        colors.textPrimary,
      );
      expect(kitIconFinder(PersonalizationIcons.arrowLeft), findsNothing);
      final title = kitTextStyle(tester, 'Shoes');
      expect(title.fontSize, 20);
      expect(kitLineHeight(title), 32);
      expect(title.fontWeight, FontWeight.w600);
      expect(title.color, colors.textPrimary);
      expect(tester.getRect(find.text('Shoes')).left, back.right + 4);

      // Row 2, 4 under it: filters and sort 4 apart, the count after 12, the
      // switch at the end.
      final filters = tester.getRect(
        button(PersonalizationIcons.equalizerHorizontal),
      );
      final sort = tester.getRect(button(PersonalizationIcons.arrowsUpDown));
      final group = tester.getRect(find.byType(PersonalizationButtonGroup));
      expect(filters.topLeft, Offset(drawn.left, back.bottom + 4));
      expect(filters.size, const Size(40, 40));
      expect(sort.left, filters.right + 4);
      expect(sort.top, filters.top);
      expect(group.right, drawn.right);
      expect(group.center.dy, filters.center.dy);
      expect(tester.getRect(find.text('Found')).left, sort.right + 12);
      for (final icon in [
        PersonalizationIcons.equalizerHorizontal,
        PersonalizationIcons.arrowsUpDown,
      ]) {
        expect(kitIconOf(tester, icon).color, colors.textPrimary);
      }
      final found = kitTextStyle(tester, 'Found');
      expect(found.fontSize, 14);
      expect(kitLineHeight(found), closeTo(20, 0.001));
      expect(found.color, colors.textSecondary);
      expect(found.fontWeight, FontWeight.w400);
      for (final text in ['128', 'products']) {
        expect(kitTextStyle(tester, text).fontWeight, FontWeight.w600);
        expect(kitTextStyle(tester, text).color, colors.textSecondary);
      }

      // Row 3, 4 under it: the tags with a cross of the hint colour.
      final tag = tester.getRect(find.byType(PersonalizationTag).first);
      expect(tag.topLeft, Offset(drawn.left, filters.bottom + 4));
      expect(tag.height, 24);
      final crosses = tester.widgetList<KitIcon>(
        kitIconFinder(PersonalizationIcons.cross),
      );
      expect(crosses, hasLength(2));
      for (final cross in crosses) {
        expect(cross.color, colors.textHint);
        expect(cross.size, 16);
      }
      expect(drawn.height, 40 + 4 + 40 + 4 + 24);
    });
  }

  testWidgets('rows without content are not drawn; the switch keeps its row '
      'and works there', (tester) async {
    final views = <int>[];
    await tester.pumpWidget(
      kitHost(full(results: null, filters: const [], onViewChanged: views.add)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PersonalizationTag), findsNothing);
    expect(
      kitIconFinder(PersonalizationIcons.equalizerHorizontal),
      findsNothing,
    );
    expect(kitIconFinder(PersonalizationIcons.arrowsUpDown), findsNothing);
    final drawn = tester.getRect(
      find.byType(PersonalizationSearchResultsTitle),
    );
    final group = tester.getRect(find.byType(PersonalizationButtonGroup));
    expect(drawn.height, 40 + 4 + 40);
    expect(group.right, drawn.right);
    await tester.tap(kitIconFinder(PersonalizationIcons.list));
    expect(views, [1]);

    // The number is not known yet: the buttons stay, no "Found 0".
    await tester.pumpWidget(
      kitHost(
        full(
          results: const PersonalizationSearchResults(
            prefix: 'Found',
            count: null,
            suffix: 'products',
          ),
        ),
      ),
    );
    expect(find.text('Found'), findsNothing);
    expect(kitIconFinder(PersonalizationIcons.arrowsUpDown), findsOneWidget);
  });

  testWidgets('a long count on a narrow screen with a large font wraps and '
      'does not push the switch out', (tester) async {
    await tester.pumpWidget(
      kitHost(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          // Taller than the test screen: a page scrolls.
          child: SingleChildScrollView(
            child: SizedBox(
              width: 320,
              child: PersonalizationSearchResultsTitle(
                title: 'Shoes with a long name of the category',
                onBack: () {},
                results: const PersonalizationSearchResults(
                  prefix: 'Found',
                  count: 1234567,
                  suffix: 'products',
                ),
                iconBuilder: kitIcon,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final drawn = tester.getRect(
      find.byType(PersonalizationSearchResultsTitle),
    );
    expect(
      tester.getRect(find.byType(PersonalizationButtonGroup)).right,
      drawn.right,
    );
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

  testWidgets('the back button is "Back" for the reader, replaceable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var backs = 0;
    for (final label in ['Back', 'Назад']) {
      await tester.pumpWidget(
        kitHost(
          SizedBox(
            width: 402,
            child: label == 'Back'
                ? PersonalizationSearchResultsTitle(
                    title: 'Shoes',
                    onBack: () => backs++,
                    iconBuilder: kitIcon,
                  )
                : PersonalizationSearchResultsTitle(
                    title: 'Shoes',
                    onBack: () => backs++,
                    backLabel: label,
                    iconBuilder: kitIcon,
                  ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(kitIconFinder(PersonalizationIcons.angleLargeLeft));
    }
    expect(backs, 2);
    semantics.dispose();
  });

  testWidgets('the switch shows plain grid-2x2 and list in both states', (
    tester,
  ) async {
    for (final view in [0, 1]) {
      await tester.pumpWidget(
        kitHost(
          SizedBox(
            width: 402,
            child: PersonalizationSearchResultsTitle(
              title: 'Shoes',
              selectedViewIndex: view,
              onViewChanged: (_) {},
              iconBuilder: kitIcon,
            ),
          ),
        ),
      );
      expect(kitIconFinder(PersonalizationIcons.grid2x2), findsOneWidget);
      expect(kitIconFinder(PersonalizationIcons.list), findsOneWidget);
      expect(kitIconFinder(PersonalizationIcons.grid2x2Fill), findsNothing);
      expect(kitIconFinder(PersonalizationIcons.listFill), findsNothing);
    }
  });
}
