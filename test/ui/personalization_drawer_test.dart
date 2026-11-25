import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

PersonalizationDrawerItem _leaf(String id) =>
    PersonalizationDrawerItem(id: id, title: id);

PersonalizationDrawerItem _node(
  String id,
  List<PersonalizationDrawerItem> children,
) => PersonalizationDrawerItem(id: id, title: id, children: children);

/// games -> consoles -> (xbox -> (one, series)), playstation; pads
/// garden (a leaf)
final List<PersonalizationDrawerItem> _tree = [
  _node('games', [
    _node('consoles', [
      _node('xbox', [
        _node('series', [_leaf('series x'), _leaf('series s')]),
        _leaf('one'),
      ]),
      _leaf('playstation'),
    ]),
    _leaf('pads'),
  ]),
  _leaf('garden'),
];

List<PersonalizationDrawerItem> _many(int count) => [
  for (int index = 0; index < count; index++) _leaf('item $index'),
];

Future<void> _pump(
  WidgetTester tester, {
  List<PersonalizationDrawerItem>? items,
  String? activeId,
  ValueChanged<PersonalizationDrawerItem>? onSelect,
  VoidCallback? onBack,
  VoidCallback? onClose,
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    kitHost(
      SizedBox(
        width: 402,
        height: 500,
        child: PersonalizationDrawer(
          title: 'Catalog',
          items: items ?? _tree,
          activeId: activeId,
          onSelect: onSelect,
          onBack: onBack,
          onClose: onClose,
          iconBuilder: kitIcon,
        ),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

Rect _row(WidgetTester tester, String title) => tester.getRect(
  find
      .ancestor(of: find.text(title), matching: find.byType(GestureDetector))
      .first,
);

Finder get _drawer => find.byType(PersonalizationDrawer);

/// The scrollbar, if it is drawn.
Finder get _scrollbar => find.descendant(
  of: find.byType(PositionedDirectional),
  matching: find.byType(CustomPaint),
);

/// The titles on the screen, the heading first.
List<String> _titles(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: _drawer, matching: find.byType(Text)),
  ))
    text.data!,
];

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('the ground, the heading and the rows of the first level, '
        '${brightness.name}', (tester) async {
      await _pump(tester, onClose: () {}, brightness: brightness);
      expect(
        tester
            .widgetList<ColoredBox>(
              find.descendant(of: _drawer, matching: find.byType(ColoredBox)),
            )
            .first
            .color,
        colors.backgroundGeneric,
      );
      final heading = kitTextStyle(tester, 'Catalog');
      expect(heading.color, colors.textPrimary);
      expect(heading.fontSize, 20);
      expect(kitLineHeight(heading), 24);
      expect(heading.fontWeight, FontWeight.w600);
      expect(
        kitIconOf(tester, PersonalizationIcons.crossLarge).color,
        colors.textHint,
      );
      expect(kitIconFinder(PersonalizationIcons.angleLargeLeft), findsNothing);

      for (final title in ['games', 'garden']) {
        final style = kitTextStyle(tester, title);
        expect(style.color, colors.textPrimary);
        expect(style.fontWeight, FontWeight.w600);
        expect(style.fontSize, 16);
        expect(kitLineHeight(style), 24);
        expect(_row(tester, title).height, 40);
      }
      // Only the row that opens has a chevron.
      final chevron = kitIconOf(tester, PersonalizationIcons.angleRight);
      expect(chevron.color, colors.textHint);
      expect(chevron.size, 24);
      expect(
        tester.getCenter(kitIconFinder(PersonalizationIcons.angleRight)).dy,
        _row(tester, 'games').center.dy,
      );
    });

    testWidgets('the rows of the deeper levels, ${brightness.name}', (
      tester,
    ) async {
      await _pump(tester, brightness: brightness, activeId: 'playstation');
      await _tap(tester, 'games');
      expect(_titles(tester), [
        'games',
        'consoles',
        'xbox',
        'playstation',
        'pads',
      ]);
      expect(
        kitIconOf(tester, PersonalizationIcons.angleLargeLeft).color,
        colors.textSecondary,
      );
      expect(kitTextStyle(tester, 'games').color, colors.textPrimary);
      final left = tester.getRect(_drawer).left + 16;
      for (final (title, indent, color, weight) in [
        // Level 2: a branch, then a leaf; level 3: a branch, then the active leaf.
        ('consoles', 32.0, colors.textPrimary, FontWeight.w600),
        ('pads', 32.0, colors.textSecondary, FontWeight.w400),
        ('xbox', 40.0, colors.textPrimary, FontWeight.w600),
        ('playstation', 40.0, colors.textBrand, FontWeight.w400),
      ]) {
        final style = kitTextStyle(tester, title);
        expect(style.color, color, reason: title);
        expect(style.fontWeight, weight, reason: title);
        expect(
          tester.getRect(find.text(title)).left - left,
          indent,
          reason: title,
        );
        expect(_row(tester, title).height, 32, reason: title);
      }
      // The active one has the angle before it, 8 to the text, and nothing else.
      final angle = kitIconOf(tester, PersonalizationIcons.angleRight);
      expect(angle.color, colors.textBrand);
      expect(
        tester.getRect(kitIconFinder(PersonalizationIcons.angleRight)).left -
            left,
        8,
      );

      // The fourth level, under its branch of the third.
      await _tap(tester, 'consoles');
      expect(_titles(tester), [
        'consoles',
        'xbox',
        'series',
        'one',
        'playstation',
      ]);
      expect(tester.getRect(find.text('xbox')).left - left, 40);
      expect(tester.getRect(find.text('series')).left - left, 48);
      expect(kitTextStyle(tester, 'series').fontWeight, FontWeight.w600);
      expect(kitTextStyle(tester, 'one').color, colors.textSecondary);
    });

    testWidgets('the scrollbar, ${brightness.name}', (tester) async {
      await _pump(tester, items: _many(40), brightness: brightness);
      await tester.pump();
      expect(_scrollbar, findsOneWidget);
      final drawn = tester.getRect(_scrollbar);
      final drawer = tester.getRect(_drawer);
      // In the right padding of 16, from the heading to the bottom padding.
      expect(drawn.width, 10);
      expect(drawn.right, drawer.right - 6);
      expect(drawn.bottom, drawer.bottom - 16);
      expect(drawn.top, drawer.top + 16 + 32);
      const pill = Radius.circular(PersonalizationRadius.rounded);
      final height = drawn.height;
      final thumb = (height - 4) * height / (40 * 40);
      expect(
        _scrollbar,
        paints
          ..rrect(
            rrect: RRect.fromRectAndRadius(Offset.zero & drawn.size, pill),
            color: colors.lineGenericSubtle,
          )
          ..rrect(
            rrect: RRect.fromRectAndRadius(Rect.fromLTWH(2, 2, 6, thumb), pill),
            color: colors.lineGeneric,
          ),
      );

      // At the end of the list the thumb is at the end of the track.
      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(
        _scrollbar,
        paints
          ..rrect(color: colors.lineGenericSubtle)
          ..rrect(
            rrect: RRect.fromRectAndRadius(
              Rect.fromLTWH(2, height - 2 - thumb, 6, thumb),
              pill,
            ),
            color: colors.lineGeneric,
          ),
      );
    });
  }

  testWidgets('a list that fits has no scrollbar', (tester) async {
    await _pump(tester);
    expect(_scrollbar, findsNothing);
  });

  testWidgets('the stack of screens: in, back and the host', (tester) async {
    final selected = <String>[];
    var back = 0;
    var closed = 0;
    await _pump(
      tester,
      onSelect: (item) => selected.add(item.id),
      onBack: () => back++,
      onClose: () => closed++,
    );
    await _tap(tester, 'garden');
    expect(selected, ['garden']);

    await _tap(tester, 'games');
    await _tap(tester, 'xbox');
    expect(_titles(tester), ['xbox', 'series', 'one']);
    // Their level is the fourth: no deeper rows under them.
    final left = tester.getRect(_drawer).left + 16;
    expect(tester.getRect(find.text('series')).left - left, 48);
    await _tap(tester, 'series');
    expect(_titles(tester), ['series', 'series x', 'series s']);
    expect(tester.getRect(find.text('series x')).left - left, 48);
    await _tap(tester, 'series s');
    expect(selected, ['garden', 'series s']);

    Future<void> goBack() async {
      await tester.tap(kitIconFinder(PersonalizationIcons.angleLargeLeft));
      await tester.pumpAndSettle();
    }

    await goBack();
    expect(_titles(tester).first, 'xbox');
    await goBack();
    expect(_titles(tester).first, 'games');
    await goBack();
    expect(_titles(tester).first, 'Catalog');
    expect(back, 3);
    expect(kitIconFinder(PersonalizationIcons.angleLargeLeft), findsNothing);

    await tester.tap(kitIconFinder(PersonalizationIcons.crossLarge));
    expect(closed, 1);
    expect(selected, ['garden', 'series s']);
  });

  testWidgets('the system back goes a screen up, then out', (tester) async {
    var back = 0;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('Shop')),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => PersonalizationDrawer(
          title: 'Catalog',
          items: _tree,
          onBack: () => back++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'games');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_titles(tester).first, 'Catalog');
    expect(back, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_drawer, findsNothing);
    expect(find.text('Shop'), findsOneWidget);
    expect(back, 1);
  });

  testWidgets('a screen opens at its top, back returns where the list was', (
    tester,
  ) async {
    final items = [
      for (int index = 0; index < 40; index++)
        _node('section $index', _many(60)),
    ];
    await _pump(tester, items: items);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final row = _row(tester, 'section 12');
    await _tap(tester, 'section 12');
    expect(find.text('item 0'), findsOneWidget);
    await tester.tap(kitIconFinder(PersonalizationIcons.angleLargeLeft));
    await tester.pumpAndSettle();
    expect(_row(tester, 'section 12'), row);
  });

  testWidgets('a new tree keeps the open screen, or closes what is gone', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, 'games');
    await _tap(tester, 'consoles');
    await _pump(
      tester,
      items: [
        _node('games', [
          _node('consoles', [_leaf('switch')]),
        ]),
      ],
    );
    expect(_titles(tester), ['consoles', 'switch']);
    await _pump(
      tester,
      items: [
        _node('games', [_leaf('pads')]),
      ],
    );
    expect(_titles(tester), ['games', 'pads']);
    await _pump(tester, items: [_leaf('garden')]);
    expect(_titles(tester), ['Catalog', 'garden']);
  });

  testWidgets('geometry of the heading; without onClose no cross', (
    tester,
  ) async {
    await _pump(tester, onClose: () {});
    await _tap(tester, 'games');
    final drawer = tester.getRect(_drawer);
    final back = tester.getRect(
      kitIconFinder(PersonalizationIcons.angleLargeLeft),
    );
    expect(back.topLeft, drawer.topLeft + const Offset(16, 16));
    expect(back.size, const Size(24, 24));
    expect(tester.getRect(find.text('games')).left, back.right + 8);
    final close = tester.getRect(
      kitIconFinder(PersonalizationIcons.crossLarge),
    );
    expect(close.topRight, drawer.topRight + const Offset(-16, 16));
    // 8 under the heading.
    expect(_row(tester, 'consoles').top, back.bottom + 8);

    await _pump(tester);
    expect(kitIconFinder(PersonalizationIcons.crossLarge), findsNothing);
  });

  testWidgets('the reader gets a heading, buttons and the active row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, onClose: () {}, activeId: 'pads');
    await _tap(tester, 'games');
    expect(
      tester.getSemantics(find.text('games')),
      matchesSemantics(label: 'games', isHeader: true),
    );
    for (final label in ['Back', 'Close']) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(node.rect.size, const Size(44, 44));
      expect(
        node,
        matchesSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
    }
    expect(
      tester.getSemantics(find.text('pads')),
      matchesSemantics(
        label: 'pads',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
