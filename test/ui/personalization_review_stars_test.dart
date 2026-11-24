import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// Stars whose value the host keeps.
class _Editable extends StatefulWidget {
  const _Editable({required this.onChanged, this.value = 0});

  final ValueChanged<int> onChanged;
  final double value;

  @override
  State<_Editable> createState() => _EditableState();
}

class _EditableState extends State<_Editable> {
  late double _value = widget.value;

  @override
  Widget build(BuildContext context) => PersonalizationReviewStars(
    value: _value,
    size: PersonalizationReviewStarsSize.sm,
    semanticLabel: 'Rating',
    iconBuilder: kitIcon,
    onChanged: (star) {
      widget.onChanged(star);
      setState(() => _value = star.toDouble());
    },
  );
}

void main() {
  for (final (brightness, colors) in kitSchemes) {
    testWidgets('filled and empty stars, ${brightness.name}', (tester) async {
      for (final (value, filled) in [
        (0.0, 0),
        (0.49, 0),
        (2.5, 3),
        (3.0, 3),
        (4.4, 4),
        (4.7, 5),
        (5.0, 5),
        (9.0, 5),
        (-1.0, 0),
        (double.nan, 0),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationReviewStars(value: value, iconBuilder: kitIcon),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(kitIcons(tester).map((icon) => (icon.asset, icon.color)), [
          for (int star = 1; star <= 5; star++)
            (
              PersonalizationIcons.starFill,
              star <= filled
                  ? colors.semanticWarningSubtle
                  : colors.neutralSubtle,
            ),
        ], reason: '$value');
      }
    });

    testWidgets('the full rating, ${brightness.name}', (tester) async {
      for (final (reviews, star) in [
        (257, colors.semanticWarningSubtle),
        (0, colors.neutralSubtle),
      ]) {
        await tester.pumpWidget(
          kitHost(
            PersonalizationRatingFull(
              value: '4,7',
              stars: 4.7,
              reviews: reviews,
              iconBuilder: kitIcon,
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final icons = kitIcons(tester);
        expect(icons, hasLength(5));
        for (final icon in icons) {
          expect(icon.size, 24);
          expect(icon.color, star);
        }
        final value = kitTextStyle(tester, '4,7');
        expect(value.color, colors.textSecondary);
        expect(value.fontSize, 20);
        expect(kitLineHeight(value), 24);
        expect(value.fontWeight, FontWeight.w600);
        final count = kitTextStyle(tester, '($reviews)');
        expect(count.color, colors.textHint);
        expect(count.fontSize, 18);
        expect(kitLineHeight(count), 20);
        expect(count.fontWeight, FontWeight.w400);
      }
    });
  }

  testWidgets('sizes, 2 between the stars', (tester) async {
    for (final (size, drawn) in [
      (PersonalizationReviewStarsSize.lg, const Size(168, 32)),
      (PersonalizationReviewStarsSize.md, const Size(128, 24)),
      (PersonalizationReviewStarsSize.sm, const Size(108, 20)),
    ]) {
      await tester.pumpWidget(
        kitHost(
          PersonalizationReviewStars(
            value: 3,
            size: size,
            iconBuilder: kitIcon,
          ),
        ),
      );
      expect(tester.getSize(find.byType(PersonalizationReviewStars)), drawn);
      expect(kitIcons(tester).first.size, drawn.height);
    }
  });

  testWidgets('the full rating: 8 from the stars to the text, 2 inside it', (
    tester,
  ) async {
    await tester.pumpWidget(
      kitHost(
        const PersonalizationRatingFull(value: '4,7', stars: 4.7, reviews: 257),
      ),
    );
    final stars = tester.getRect(find.byType(PersonalizationReviewStars));
    final value = tester.getRect(find.text('4,7'));
    final count = tester.getRect(find.text('(257)'));
    expect(stars.size, const Size(128, 24));
    expect(value.left - stars.right, 8);
    expect(count.left - value.right, 2);
  });

  testWidgets('a tap and a drag choose a star', (tester) async {
    final chosen = <int>[];
    await tester.pumpWidget(kitHost(_Editable(onChanged: chosen.add)));
    final stars = kitIconFinder(PersonalizationIcons.starFill);
    await tester.tapAt(tester.getCenter(stars.at(3)));
    await tester.pump();
    expect(chosen, [4]);
    // The same star again changes nothing.
    await tester.tapAt(tester.getCenter(stars.at(3)));
    await tester.pump();
    expect(chosen, [4]);

    chosen.clear();
    final gesture = await tester.startGesture(tester.getCenter(stars.at(4)));
    for (int star = 3; star >= 0; star--) {
      await gesture.moveTo(tester.getCenter(stars.at(star)));
      await tester.pump();
    }
    // Past the first star there is nothing to choose.
    await gesture.moveBy(const Offset(-200, 0));
    await gesture.up();
    await tester.pump();
    expect(chosen.toSet(), containsAll(<int>[3, 2, 1]));
    expect(chosen.last, 1);
  });

  testWidgets('right to left the first star is on the right', (tester) async {
    final chosen = <int>[];
    await tester.pumpWidget(
      kitHost(
        Directionality(
          textDirection: TextDirection.rtl,
          child: _Editable(onChanged: chosen.add),
        ),
      ),
    );
    final drawn = tester.getRect(find.byType(PersonalizationReviewStars));
    await tester.tapAt(drawn.centerRight - const Offset(30, 0));
    expect(chosen, [2]);
  });

  testWidgets('the touch target is 44 high, the reader steps by a star', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final chosen = <int>[];
    await tester.pumpWidget(
      kitHost(_Editable(onChanged: chosen.add, value: 3)),
    );
    final stars = find.byType(PersonalizationReviewStars);
    await tester.tapAt(
      tester.getCenter(kitIconFinder(PersonalizationIcons.starFill).at(4)) +
          const Offset(0, 21),
    );
    await tester.pump();
    expect(chosen, [5]);

    final node = tester.getSemantics(stars);
    expect(node.rect.height, 44);
    expect(
      node,
      matchesSemantics(
        label: 'Rating',
        value: '5 / 5',
        decreasedValue: '4 / 5',
        isSlider: true,
        hasDecreaseAction: true,
      ),
    );
    tester.semantics.decrease(find.semantics.byLabel('Rating'));
    await tester.pump();
    expect(chosen, [5, 4]);
    expect(tester.getSemantics(stars).increasedValue, '5 / 5');

    await tester.pumpWidget(
      kitHost(
        const PersonalizationReviewStars(value: 4, semanticLabel: 'Rating'),
      ),
    );
    expect(
      tester.getSemantics(stars),
      matchesSemantics(label: 'Rating', value: '4 / 5'),
    );
    semantics.dispose();
  });
}
