import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

const List<PersonalizationButtonGroupItem> _texts = [
  PersonalizationButtonGroupItem.text('Current'),
  PersonalizationButtonGroupItem.text('Finished'),
];

const List<PersonalizationButtonGroupItem> _icons = [
  PersonalizationButtonGroupItem(
    icon: PersonalizationIcons.grid2x2,
    activeIcon: PersonalizationIcons.grid2x2Fill,
  ),
  PersonalizationButtonGroupItem(
    icon: PersonalizationIcons.list,
    activeIcon: PersonalizationIcons.listFill,
  ),
];

BoxDecoration _segment(WidgetTester tester, String label) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('text segments of both views, ${brightness.name}', (
      tester,
    ) async {
      for (final (view, fill, text) in [
        (
          PersonalizationButtonGroupView.primary,
          colors.brandPrimary,
          colors.textLightPrimary,
        ),
        (
          PersonalizationButtonGroupView.secondary,
          colors.buttonSecondaryFocus,
          colors.textPrimary,
        ),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationButtonGroup(items: _texts, view: view),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final group = kitDecoration(
          tester,
          find.byType(PersonalizationButtonGroup),
        );
        expect(group.color, colors.buttonSecondary);
        expect(_segment(tester, 'Current').color, fill, reason: view.name);
        expect(kitTextStyle(tester, 'Current').color, text, reason: view.name);
        expect(
          _segment(tester, 'Finished').color,
          colors.backgroundTransparent,
          reason: view.name,
        );
        expect(kitTextStyle(tester, 'Finished').color, colors.textHint);
      }
    });

    testWidgets('icon segments of both views, ${brightness.name}', (
      tester,
    ) async {
      for (final (view, tint) in [
        (PersonalizationButtonGroupView.primary, colors.textLightPrimary),
        (PersonalizationButtonGroupView.secondary, colors.textPrimary),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationButtonGroup(
              items: _icons,
              view: view,
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          kitIcons(tester).map((icon) => (icon.asset, icon.size, icon.color)),
          [
            (PersonalizationIcons.grid2x2Fill, 24.0, tint),
            (PersonalizationIcons.list, 24.0, colors.textHint),
          ],
          reason: view.name,
        );
      }
    });
  }

  testWidgets('sizes of the group, of its segments and of the text', (
    tester,
  ) async {
    for (final (size, height, radius, segment, segmentRadius, padding, type)
        in [
          (
            PersonalizationButtonGroupSize.md,
            40.0,
            PersonalizationRadius.buttonMd,
            36.0,
            PersonalizationRadius.segmentedMd,
            16.0,
            16.0,
          ),
          (
            PersonalizationButtonGroupSize.sm,
            32.0,
            PersonalizationRadius.buttonSm,
            28.0,
            PersonalizationRadius.segmentedSm,
            12.0,
            14.0,
          ),
        ]) {
      await tester.pumpWidget(
        kitHost(PersonalizationButtonGroup(items: _texts, size: size)),
      );
      final group = find.byType(PersonalizationButtonGroup);
      expect(tester.getSize(group).height, height, reason: size.name);
      expect(
        kitDecoration(tester, group).borderRadius,
        BorderRadius.circular(radius),
      );
      expect(
        _segment(tester, 'Current').borderRadius,
        BorderRadius.circular(segmentRadius),
      );
      final text = tester.getRect(find.text('Current'));
      final box = tester.getRect(
        find
            .ancestor(
              of: find.text('Current'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(box.height, segment);
      expect(text.left - box.left, padding);
      expect(box.right - text.right, padding);
      final style = kitTextStyle(tester, 'Current');
      expect(style.fontSize, type);
      expect(kitLineHeight(style), 24);
      expect(style.fontWeight, FontWeight.w600);
      // 2 between the segments and around them.
      expect(box.left - tester.getRect(group).left, 2);
    }
  });

  testWidgets('expanded: the group takes the width, the segments share it '
      'equally, the text in the middle and cut with an ellipsis', (
    tester,
  ) async {
    await tester.pumpWidget(
      kitHost(
        SizedBox(
          width: 370,
          child: PersonalizationButtonGroup(
            items: _texts,
            view: PersonalizationButtonGroupView.secondary,
            expanded: true,
          ),
        ),
      ),
    );
    final group = tester.getRect(find.byType(PersonalizationButtonGroup));
    expect(group.size, const Size(370, 40));
    Rect segment(String label) => tester.getRect(
      find
          .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
          .first,
    );
    // 2 around and between: (370 - 2 - 2 - 2) / 2 = 182, as in the layout.
    expect(segment('Current').size, const Size(182, 36));
    expect(segment('Finished').size, const Size(182, 36));
    expect(segment('Current').left - group.left, 2);
    expect(segment('Finished').left - segment('Current').right, 2);
    expect(
      tester.getCenter(find.text('Current')).dx,
      moreOrLessEquals(segment('Current').center.dx, epsilon: 0.5),
    );
    expect(
      tester.widget<Text>(find.text('Current')).overflow,
      TextOverflow.ellipsis,
    );

    // Too narrow for the texts: cut, nothing overflows.
    await tester.pumpWidget(
      kitHost(
        const SizedBox(
          width: 120,
          child: PersonalizationButtonGroup(items: _texts, expanded: true),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(PersonalizationButtonGroup)).width, 120);

    // Not expanded: by its texts, as before.
    await tester.pumpWidget(
      kitHost(
        const SizedBox(
          width: 370,
          child: Align(child: PersonalizationButtonGroup(items: _texts)),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(PersonalizationButtonGroup)).width,
      lessThan(370),
    );
  });

  testWidgets('expanded icon segments share the width too', (tester) async {
    await tester.pumpWidget(
      kitHost(
        SizedBox(
          width: 200,
          child: PersonalizationButtonGroup(
            items: _icons,
            expanded: true,
            iconBuilder: kitIcon,
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(PersonalizationButtonGroup)),
      const Size(200, 40),
    );
    final icons = kitIcons(tester);
    expect(icons, hasLength(2));
    final left = tester.getTopLeft(find.byType(PersonalizationButtonGroup)).dx;
    final first = tester.getCenter(find.byWidget(icons.first)).dx - left;
    final second = tester.getCenter(find.byWidget(icons.last)).dx - left;
    // Each in the middle of its half: (200 - 6) / 2 = 97 wide.
    expect(first, moreOrLessEquals(2 + 97 / 2, epsilon: 0.5));
    expect(second, moreOrLessEquals(2 + 97 + 2 + 97 / 2, epsilon: 0.5));
  });

  testWidgets('icon segments keep their sizes', (tester) async {
    for (final (size, drawn) in [
      (PersonalizationButtonGroupSize.md, const Size(78, 40)),
      (PersonalizationButtonGroupSize.sm, const Size(54, 28)),
    ]) {
      await tester.pumpWidget(
        kitHost(
          PersonalizationButtonGroup(
            items: _icons,
            size: size,
            iconBuilder: kitIcon,
          ),
        ),
      );
      expect(tester.getSize(find.byType(PersonalizationButtonGroup)), drawn);
    }
  });

  testWidgets('a tap selects; the reader gets the role, the label, the state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final taps = <int>[];
    await tester.pumpWidget(
      kitHost(PersonalizationButtonGroup(items: _texts, onSelected: taps.add)),
    );
    await tester.tap(find.text('Finished'));
    expect(taps, [1]);

    expect(
      tester.getSemantics(find.text('Current')),
      matchesSemantics(
        label: 'Current',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Finished')),
      matchesSemantics(
        label: 'Finished',
        isButton: true,
        hasSelectedState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    await tester.pumpWidget(
      kitHost(
        PersonalizationButtonGroup(
          items: const [
            PersonalizationButtonGroupItem(
              icon: PersonalizationIcons.list,
              semanticLabel: 'List',
            ),
          ],
          iconBuilder: kitIcon,
        ),
      ),
    );
    expect(find.bySemanticsLabel('List'), findsOneWidget);
    semantics.dispose();
  });
}
