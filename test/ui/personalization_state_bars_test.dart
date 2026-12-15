import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 381,
}) async {
  await tester.pumpWidget(
    kitHost(
      SizedBox(width: width, child: child),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

/// [bar] stands on [color] with the top corners of the radius Modal, its content cut by
/// them.
void _expectSurface(WidgetTester tester, Finder bar, Color color) {
  final clip = find.descendant(of: bar, matching: find.byType(ClipRRect));
  final widget = tester.widget<ClipRRect>(clip);
  expect(
    widget.borderRadius,
    const BorderRadius.vertical(
      top: Radius.circular(PersonalizationRadius.modal),
    ),
  );
  expect(widget.clipBehavior, isNot(Clip.none));
  expect(
    tester
        .widgetList<ColoredBox>(
          find.descendant(of: clip, matching: find.byType(ColoredBox)),
        )
        .first
        .color,
    color,
  );
}

/// The opacity the icon of [asset] is drawn with.
double _opacity(WidgetTester tester, String asset) => tester
    .widgetList<Opacity>(
      find.ancestor(of: kitIconFinder(asset), matching: find.byType(Opacity)),
    )
    .fold(1, (value, widget) => value * widget.opacity);

void main() {
  group('progress bar', () {
    final bar = find.byType(PersonalizationProgressBar);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the track and the fill, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationProgressBar(value: 0.5),
          brightness: brightness,
          width: 189,
        );
        final boxes = tester
            .widgetList<ColoredBox>(
              find.descendant(of: bar, matching: find.byType(ColoredBox)),
            )
            .toList();
        expect(boxes.first.color, colors.lineGenericSubtle);
        expect(boxes.last.color, colors.semanticInfo);
      });
    }

    testWidgets('8 high with a radius of 8, filled by the value', (
      tester,
    ) async {
      for (final (value, filled, spoken) in [
        (0.0, 0.0, '0%'),
        (0.25, 50.0, '25%'),
        (0.333, 66.6, '33%'),
        (1.0, 200.0, '100%'),
        (1.7, 200.0, '100%'),
        (-1.0, 0.0, '0%'),
        (double.nan, 0.0, '0%'),
      ]) {
        final semantics = tester.ensureSemantics();
        await _pump(
          tester,
          PersonalizationProgressBar(value: value, semanticLabel: 'Bonuses'),
          width: 200,
        );
        expect(tester.getSize(bar), const Size(200, 8));
        expect(
          tester
              .widget<ClipRRect>(
                find.descendant(of: bar, matching: find.byType(ClipRRect)),
              )
              .borderRadius,
          BorderRadius.circular(PersonalizationRadius.buttonSm),
        );
        final fill = tester.getRect(
          find.descendant(of: bar, matching: find.byType(ColoredBox)).last,
        );
        expect(fill.width, closeTo(filled, 0.001), reason: '$value');
        expect(fill.left, tester.getRect(bar).left);
        expect(
          tester.getSemantics(bar),
          matchesSemantics(label: 'Bonuses', value: spoken),
        );
        semantics.dispose();
      }
    });
  });

  group('state', () {
    final state = find.byType(PersonalizationState);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('colours and texts, ${brightness.name}', (tester) async {
        for (final (view, tint) in [
          (PersonalizationStateView.neutral, colors.neutralSubtle),
          (PersonalizationStateView.success, colors.semanticSuccess),
        ]) {
          await _pump(
            tester,
            PersonalizationState(
              icon: PersonalizationIcons.checkCircle,
              view: view,
              title: 'Order placed',
              message: 'We will call you',
              actionText: 'My orders',
              onAction: () {},
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
            width: 402,
          );
          final icon = kitIcons(tester).single;
          expect(icon.asset, PersonalizationIcons.checkCircle);
          expect(icon.size, 80);
          expect(icon.color, tint);
          final title = kitTextStyle(tester, 'Order placed');
          expect(title.color, colors.textPrimary);
          expect(title.fontSize, 24);
          expect(kitLineHeight(title), 36);
          expect(title.fontWeight, FontWeight.w600);
          final message = kitTextStyle(tester, 'We will call you');
          expect(message.color, colors.textSecondary);
          expect(message.fontSize, 18);
          expect(kitLineHeight(message), 28);
          final button = tester.widget<PersonalizationButton>(
            find.byType(PersonalizationButton),
          );
          expect(button.size, PersonalizationButtonSize.md);
          expect(button.view, PersonalizationButtonView.primary);
        }
      });
    }

    testWidgets('geometry: paddings 16/16/64, 8 inside, 24 to the button', (
      tester,
    ) async {
      var pressed = 0;
      await tester.pumpWidget(
        kitHost(
          ListView(
            children: [
              PersonalizationState(
                icon: PersonalizationIcons.checkCircle,
                title: 'Title',
                message: 'Message',
                actionText: 'Action',
                onAction: () => pressed++,
                iconBuilder: kitIcon,
              ),
            ],
          ),
        ),
      );
      final drawn = tester.getRect(state);
      final icon = tester.getRect(find.byType(KitIcon));
      final title = tester.getRect(find.text('Title'));
      final message = tester.getRect(find.text('Message'));
      final button = tester.getRect(find.byType(PersonalizationButton));
      // 16 + 80 + 8 + 36 + 8 + 28 + 24 + 40 + 64.
      expect(drawn.height, 304);
      expect(icon.top - drawn.top, 16);
      expect(title.top - icon.bottom, 8);
      expect(message.top - title.bottom, 8);
      expect(button.top - message.bottom, 24);
      expect(drawn.bottom - button.bottom, 64);
      for (final part in [icon, title, message, button]) {
        expect(part.center.dx, closeTo(drawn.center.dx, 0.001));
      }
      await tester.tap(find.text('Action'));
      expect(pressed, 1);
    });

    testWidgets('every part may be left out', (tester) async {
      await _pump(tester, const PersonalizationState(message: 'Nothing here'));
      expect(find.byType(Text), findsOneWidget);
      expect(find.byType(PersonalizationButton), findsNothing);

      await _pump(
        tester,
        PersonalizationState(actionText: 'Retry', onAction: () {}),
      );
      expect(find.byType(Text), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _pump(tester, const PersonalizationState());
      expect(find.byType(Text), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('modal bar', () {
    final bar = find.byType(PersonalizationModalBar);

    for (final (brightness, _) in kitSchemes) {
      testWidgets('dark in the ${brightness.name} theme too, with what stands '
          'on it', (tester) async {
        const dark = PersonalizationColors.dark;
        late PersonalizationColors inside;
        await _pump(
          tester,
          PersonalizationModalBar(
            children: [
              Builder(
                builder: (context) {
                  inside = PersonalizationColors.of(context);
                  return const SizedBox(height: 56);
                },
              ),
              PersonalizationButton(
                label: 'Later',
                view: PersonalizationButtonView.secondary,
                onPressed: () {},
              ),
            ],
          ),
          brightness: brightness,
        );
        _expectSurface(tester, bar, dark.backgroundModal);
        expect(inside, same(dark));
        expect(kitTextStyle(tester, 'Later').color, dark.textPrimary);
      });
    }

    testWidgets('it takes the dark colours of the host', (tester) async {
      addTearDown(PersonalizationTheme.configure);
      const surface = Color(0xFF102030);
      PersonalizationTheme.configure(
        darkColors: PersonalizationColors.dark.copyWith(
          backgroundModal: surface,
        ),
      );
      await _pump(
        tester,
        const PersonalizationModalBar(children: [SizedBox(height: 56)]),
      );
      _expectSurface(tester, bar, surface);
    });

    testWidgets('paddings 16 and 20, 20 between the parts', (tester) async {
      await _pump(
        tester,
        const PersonalizationModalBar(
          children: [
            Expanded(child: SizedBox(key: Key('total'), height: 56)),
            SizedBox(key: Key('button'), width: 116, height: 40),
          ],
        ),
      );
      final drawn = tester.getRect(bar);
      expect(drawn.size, const Size(381, 88));
      final total = tester.getRect(find.byKey(const Key('total')));
      final button = tester.getRect(find.byKey(const Key('button')));
      expect(total.topLeft, drawn.topLeft + const Offset(20, 16));
      expect(button.left - total.right, 20);
      expect(drawn.right - button.right, 20);
      expect(button.center.dy, drawn.center.dy);
    });

    testWidgets('the safe area under it is covered by the surface', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: const EdgeInsets.only(bottom: 34)),
              child: const Align(
                alignment: Alignment.bottomCenter,
                child: PersonalizationModalBar(
                  children: [SizedBox(height: 56)],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(bar).height, 88 + 34);
    });
  });

  group('alert bar', () {
    final bar = find.byType(PersonalizationAlertBar);
    const dark = PersonalizationColors.dark;

    for (final (brightness, _) in kitSchemes) {
      testWidgets('dark in the ${brightness.name} theme too', (tester) async {
        await _pump(
          tester,
          PersonalizationAlertBar(
            text: 'Leave at least one channel',
            onClose: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        _expectSurface(tester, bar, dark.backgroundModal);
        final text = kitTextStyle(tester, 'Leave at least one channel');
        expect(text.color, dark.textSecondary);
        expect(text.fontSize, 16);
        expect(kitLineHeight(text), 24);
        final icon = kitIconOf(tester, PersonalizationIcons.exclamationCircle);
        expect(icon.color, dark.semanticWarningHeavy);
        expect(icon.size, 48);
        final close = kitIconOf(tester, PersonalizationIcons.cross);
        expect(close.color, dark.textSecondary);
        expect(close.size, 32);
        expect(_opacity(tester, PersonalizationIcons.exclamationCircle), 0.65);
        expect(_opacity(tester, PersonalizationIcons.cross), 0.65);
      });
    }

    testWidgets('it takes the dark colours of the host', (tester) async {
      addTearDown(PersonalizationTheme.configure);
      const surface = Color(0xFF102030);
      PersonalizationTheme.configure(
        darkColors: dark.copyWith(backgroundModal: surface),
      );
      await _pump(tester, const PersonalizationAlertBar(text: 'Text'));
      _expectSurface(tester, bar, surface);
    });

    testWidgets('geometry: everything from the top, 8 between the parts', (
      tester,
    ) async {
      await _pump(
        tester,
        PersonalizationAlertBar(
          text: 'One\nTwo\nThree',
          onClose: () {},
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(bar);
      expect(drawn.size, const Size(381, 104));
      final icon = tester.getRect(
        kitIconFinder(PersonalizationIcons.exclamationCircle),
      );
      final text = tester.getRect(find.text('One\nTwo\nThree'));
      final close = tester.getRect(kitIconFinder(PersonalizationIcons.cross));
      expect(icon.topLeft, drawn.topLeft + const Offset(20, 16));
      expect(text.topLeft, icon.topRight + const Offset(8, 0));
      expect(close.topRight, drawn.topRight + const Offset(-20, 16));
      expect(close.left - text.right, 8);
    });

    testWidgets('closing and the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      var closed = 0;
      await _pump(
        tester,
        PersonalizationAlertBar(
          text: 'Text',
          onClose: () => closed++,
          iconBuilder: kitIcon,
        ),
      );
      await tester.tap(find.bySemanticsLabel('Close'));
      expect(closed, 1);
      expect(
        tester.getSemantics(find.text('Text')),
        matchesSemantics(label: 'Text', isLiveRegion: true),
      );

      await _pump(tester, const PersonalizationAlertBar(text: 'Text'));
      expect(find.bySemanticsLabel('Close'), findsNothing);
      semantics.dispose();
    });
  });
}
