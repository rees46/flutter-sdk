import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double width = 402,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    kitHost(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: SizedBox(width: width, child: child),
        ),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

const List<PersonalizationReviewSection> _sections = [
  PersonalizationReviewSection(title: 'Pros', text: 'Light'),
  PersonalizationReviewSection(title: 'Cons', text: 'None'),
];

void _expectText(
  WidgetTester tester,
  String text, {
  required Color color,
  required double size,
  required double line,
  FontWeight weight = FontWeight.w400,
}) {
  final style = kitTextStyle(tester, text);
  expect(style.color, color, reason: text);
  expect(style.fontSize, size, reason: text);
  expect(kitLineHeight(style), closeTo(line, 0.001), reason: text);
  expect(style.fontWeight, weight, reason: text);
}

double _baseline(WidgetTester tester, String text) {
  final box = tester.renderObject<RenderBox>(find.text(text));
  return box.localToGlobal(Offset.zero).dy +
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
}

void main() {
  final stars = find.byType(PersonalizationReviewStars);

  group('reviewed product', () {
    final product = find.byType(PersonalizationReviewedProduct);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts and geometry, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationReviewedProduct(brand: 'Brand', name: 'Laptop'),
          brightness: brightness,
        );
        _expectText(
          tester,
          'Brand',
          color: colors.textHint,
          size: 12,
          line: 16,
        );
        _expectText(
          tester,
          'Laptop',
          color: colors.textPrimary,
          size: 14,
          line: 20,
        );
        final drawn = tester.getRect(product);
        expect(drawn.height, 120);
        final image = find.byType(PersonalizationProductImage);
        expect(tester.getRect(image), drawn.topLeft & const Size(120, 120));
        expect(
          tester
              .widget<ClipRRect>(
                find.descendant(of: image, matching: find.byType(ClipRRect)),
              )
              .borderRadius,
          BorderRadius.circular(PersonalizationRadius.buttonLg),
        );
        final brand = tester.getRect(find.text('Brand'));
        expect(brand.topLeft, drawn.topLeft + const Offset(132, 0));
        expect(tester.getRect(find.text('Laptop')).top, brand.bottom + 2);
      });
    }

    testWidgets('without a brand; a press; a button for the reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await _pump(
        tester,
        PersonalizationReviewedProduct(name: 'Laptop', onTap: () => taps++),
      );
      expect(
        tester.getRect(find.text('Laptop')).top,
        tester.getRect(product).top,
      );
      await tester.tap(find.byType(PersonalizationProductImage));
      expect(taps, 1);
      expect(
        tester.getSemantics(product),
        matchesSemantics(label: 'Laptop', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });

  group('my review', () {
    final review = find.byType(PersonalizationUserReview);

    testWidgets('a status between the stars and the recommendation, 12 from '
        'both; without a text the review is as before', (tester) async {
      final status = find.byType(PersonalizationStatus);
      double? plain;
      for (final text in [null, '', 'On moderation']) {
        await _pump(
          tester,
          PersonalizationUserReview(
            productName: 'Laptop',
            rating: 5,
            date: 'Date',
            statusText: text,
            status: PersonalizationStatusView.warning,
            recommendation: 'I recommend',
          ),
        );
        final height = tester.getRect(review).height;
        if (text != 'On moderation') {
          expect(status, findsNothing);
          expect(height, plain ??= height);
          continue;
        }
        final drawn = tester.widget<PersonalizationStatus>(status);
        expect(drawn.size, PersonalizationStatusSize.sm);
        expect(drawn.view, PersonalizationStatusView.warning);
        expect(height, plain! + 16 + 12);
        final rect = tester.getRect(status);
        expect(rect.left, tester.getRect(review).left);
        expect(rect.top - tester.getRect(stars).bottom, 12);
        expect(tester.getRect(find.text('I recommend')).top - rect.bottom, 12);
      }
    });

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          PersonalizationUserReview(
            productBrand: 'Brand',
            productName: 'Laptop',
            rating: 4.6,
            date: 'Date',
            time: 'Time',
            recommendation: 'I recommend',
            sections: _sections,
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        for (final text in ['Date', 'Time']) {
          _expectText(
            tester,
            text,
            color: colors.textSecondary,
            size: 14,
            line: 20,
          );
        }
        _expectText(tester, '|', color: colors.textHint, size: 14, line: 20);
        for (final text in ['I recommend', 'Pros', 'Cons']) {
          _expectText(
            tester,
            text,
            color: colors.textPrimary,
            size: 16,
            line: 24,
            weight: FontWeight.w600,
          );
        }
        for (final text in ['Light', 'None']) {
          _expectText(
            tester,
            text,
            color: colors.textSecondary,
            size: 16,
            line: 24,
          );
        }
        expect(
          tester.widget<PersonalizationReviewStars>(stars).size,
          PersonalizationReviewStarsSize.sm,
        );
        expect(tester.widget<PersonalizationReviewStars>(stars).value, 4.6);
      });
    }

    testWidgets('geometry: 452 high with three sections and photos, as drawn', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      await _pump(
        tester,
        PersonalizationUserReview(
          productName: 'Laptop',
          rating: 5,
          date: 'Date',
          time: 'Time',
          recommendation: 'I recommend',
          sections: const [
            ..._sections,
            PersonalizationReviewSection(title: 'Comment', text: 'Good'),
          ],
          photos: [picture, picture, picture],
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(review);
      expect(drawn.height, 452);
      final row = tester.getRect(stars);
      expect(row.topLeft, drawn.topLeft + const Offset(0, 132));
      expect(row.size, const Size(108, 20));
      final time = tester.getRect(find.text('Time'));
      expect(time.right, drawn.right);
      expect(tester.getRect(find.text('|')).right, time.left - 4);
      expect(
        tester.getRect(find.text('|')).left,
        tester.getRect(find.text('Date')).right + 4,
      );
      final pros = tester.getRect(find.text('Pros'));
      expect(pros.top, tester.getRect(find.text('I recommend')).bottom + 12);
      expect(tester.getRect(find.text('Light')).top, pros.bottom + 4);
      final photos = tester.widget<PersonalizationReviewPhotos>(
        find.byType(PersonalizationReviewPhotos),
      );
      expect(photos.onRemove, isNull);
      expect(photos.onAdd, isNull);
    });

    testWidgets('every part is optional', (tester) async {
      await _pump(tester, const PersonalizationUserReview());
      expect(find.byType(Text), findsNothing);
      expect(tester.getSize(review).height, 0);

      await _pump(tester, const PersonalizationUserReview(date: 'Date'));
      expect(find.text('|'), findsNothing);
      expect(
        tester.getRect(find.text('Date')).right,
        tester.getRect(review).right,
      );
      await _pump(tester, const PersonalizationUserReview(time: 'Time'));
      expect(find.text('|'), findsNothing);
      await _pump(tester, const PersonalizationUserReview(rating: 3));
      expect(stars, findsOneWidget);
      expect(tester.getSize(review).height, 20);
      await _pump(tester, const PersonalizationUserReview(sections: _sections));
      expect(tester.getSize(review).height, 52 + 12 + 52);
    });

    testWidgets('presses on the product and the photos', (tester) async {
      final picture = await kitPicture(tester);
      final log = <String>[];
      await _pump(
        tester,
        PersonalizationUserReview(
          productName: 'Laptop',
          onProductTap: () => log.add('product'),
          photos: [picture, picture],
          onPhotoTap: (index) => log.add('photo $index'),
        ),
      );
      await tester.tap(find.text('Laptop'));
      await tester.tap(find.bySemanticsLabel('Photo 2 of 2'));
      expect(log, ['product', 'photo 1']);
    });

    testWidgets('narrow and large: the date goes under the stars', (
      tester,
    ) async {
      await _pump(
        tester,
        const PersonalizationUserReview(
          rating: 4,
          date: '19 September',
          time: '10:35',
          recommendation: 'I recommend this product',
          sections: _sections,
        ),
        width: 288,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('19 September')).top,
        greaterThanOrEqualTo(tester.getRect(stars).bottom),
      );
    });
  });

  group('review of a product', () {
    final review = find.byType(PersonalizationProductReview);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationProductReview(
            author: 'Anna',
            date: '25.09.2026',
            initials: 'A',
            rating: 4,
            recommendation: 'I recommend',
            sections: _sections,
          ),
          brightness: brightness,
        );
        _expectText(
          tester,
          'Anna',
          color: colors.textPrimary,
          size: 18,
          line: 28,
          weight: FontWeight.w600,
        );
        _expectText(
          tester,
          '25.09.2026',
          color: colors.textHint,
          size: 14,
          line: 20,
        );
        _expectText(
          tester,
          'I recommend',
          color: colors.textPrimary,
          size: 16,
          line: 24,
          weight: FontWeight.w600,
        );
        expect(
          tester
              .widget<PersonalizationAvatar>(find.byType(PersonalizationAvatar))
              .size,
          PersonalizationAvatarSize.sm,
        );
      });
    }

    testWidgets('geometry: 16 around and between, the date on the baseline', (
      tester,
    ) async {
      await _pump(
        tester,
        const PersonalizationProductReview(
          author: 'Anna',
          date: '25.09',
          initials: 'A',
          rating: 4,
          recommendation: 'I recommend',
          sections: _sections,
        ),
      );
      final drawn = tester.getRect(review);
      final avatar = tester.getRect(find.byType(PersonalizationAvatar));
      expect(avatar, drawn.topLeft + const Offset(16, 16) & const Size(40, 40));
      final name = tester.getRect(find.text('Anna'));
      expect(name.left, avatar.right + 8);
      expect(tester.getRect(find.text('25.09')).left, name.right + 8);
      expect(
        _baseline(tester, '25.09'),
        closeTo(_baseline(tester, 'Anna'), 0.01),
      );
      final row = tester.getRect(stars);
      expect(row.topLeft, avatar.bottomLeft + const Offset(0, 16));
      expect(row.size, const Size(108, 20));
      expect(tester.getRect(find.text('I recommend')).top, row.bottom + 16);
      // 16 + 40 + 16 + 20 + 16 + 24 + 16 + 52 + 16 + 52 + 16.
      expect(drawn.height, 284);
    });

    testWidgets('a date that does not fit goes to the next line', (
      tester,
    ) async {
      await _pump(
        tester,
        const PersonalizationProductReview(
          author: 'Anna Vetrova',
          date: '25.09.2026 | 10:35',
          initials: 'AV',
        ),
      );
      final name = tester.getRect(find.text('Anna Vetrova'));
      final date = tester.getRect(find.text('25.09.2026 | 10:35'));
      expect(date.top, greaterThanOrEqualTo(name.bottom));
      expect(date.left, name.left);
      expect(stars, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('photos, the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final picture = await kitPicture(tester);
      final taps = <int>[];
      await _pump(
        tester,
        PersonalizationProductReview(
          author: 'Anna',
          initials: 'A',
          rating: 4,
          photos: [picture],
          onPhotoTap: taps.add,
          photoLabel: (number, count) => 'Picture $number/$count',
        ),
      );
      await tester.tap(find.bySemanticsLabel('Picture 1/1'));
      expect(taps, [0]);
      expect(tester.getSemantics(stars).value, '4 / 5');
      expect(find.bySemanticsLabel('A'), findsNothing);
      semantics.dispose();
    });
  });

  group('summary', () {
    final summary = find.byType(PersonalizationRatingSummary);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts and geometry, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const Align(
            alignment: Alignment.centerLeft,
            child: PersonalizationRatingSummary(
              value: '4.9',
              rating: 4.4,
              countText: '12 reviews',
              iconBuilder: kitIcon,
            ),
          ),
          brightness: brightness,
        );
        _expectText(
          tester,
          '4.9',
          color: colors.textPrimary,
          size: 60,
          line: 64,
          weight: FontWeight.w600,
        );
        _expectText(
          tester,
          '12 reviews',
          color: colors.textSecondary,
          size: 16,
          line: 24,
        );
        expect(
          [for (final icon in kitIcons(tester)) icon.color],
          [
            for (int star = 1; star <= 5; star++)
              star <= 4 ? colors.semanticWarningSubtle : colors.neutralSubtle,
          ],
        );
        final value = tester.getRect(find.text('4.9'));
        final row = tester.getRect(stars);
        expect(row.size, const Size(128, 24));
        expect(row.top, value.bottom + 4);
        expect(tester.getRect(find.text('12 reviews')).top, row.bottom + 16);
        expect(tester.getSize(summary).height, 64 + 4 + 24 + 16 + 24);
      });
    }

    testWidgets('without the count', (tester) async {
      await _pump(
        tester,
        const PersonalizationRatingSummary(value: '0', rating: 0),
      );
      expect(tester.getSize(summary).height, 92);
    });
  });

  group('bars', () {
    final bars = find.byType(PersonalizationRatingBars);
    final progress = find.byType(PersonalizationProgressBar);

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('texts and stars, ${brightness.name}', (tester) async {
        await _pump(
          tester,
          const PersonalizationRatingBars(
            counts: [11, 0, 1, 0, 0],
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
          width: 370,
        );
        _expectText(tester, '5', color: colors.textHint, size: 18, line: 28);
        _expectText(
          tester,
          '11',
          color: colors.textPrimary,
          size: 18,
          line: 28,
          weight: FontWeight.w600,
        );
        final icons = kitIcons(tester);
        expect(icons, hasLength(5));
        for (final icon in icons) {
          expect(icon.asset, PersonalizationIcons.starFill);
          expect(icon.size, 16);
          expect(icon.color, colors.semanticWarningSubtle);
        }
      });
    }

    testWidgets('geometry: rows of 28, equal sides, bars between them', (
      tester,
    ) async {
      await _pump(
        tester,
        const PersonalizationRatingBars(
          counts: [1100, 0, 1, 0, 0],
          iconBuilder: kitIcon,
        ),
        width: 370,
      );
      final drawn = tester.getRect(bars);
      expect(drawn.size, const Size(370, 140));
      final icons = find.byType(KitIcon);
      for (int row = 0; row < 5; row++) {
        final bar = tester.getRect(progress.at(row));
        expect(bar.left, tester.getRect(icons.at(row)).right + 8);
        expect(bar.left, tester.getRect(progress.first).left);
        expect(bar.right, tester.getRect(progress.first).right);
        expect(bar.height, 8);
        expect(bar.center.dy, drawn.top + 28 * row + 14);
        expect(tester.getRect(icons.at(row)).center.dy, bar.center.dy);
      }
      // The counts end at the right edge, the widest decides the width.
      expect(tester.getRect(find.text('1100')).right, drawn.right);
      expect(tester.getRect(find.text('0').first).right, drawn.right);
      expect(
        tester.getRect(progress.first).right,
        tester.getRect(find.text('1100')).left - 8,
      );
      expect(
        tester.getRect(icons.first).left,
        tester.getRect(find.text('5')).right + 2,
      );
    });

    testWidgets('shares of the sum; none of it, missing counts', (
      tester,
    ) async {
      for (final (counts, shares) in <(List<int>, List<double>)>[
        ([6, 3, 1, 0, 0], [0.6, 0.3, 0.1, 0, 0]),
        ([0, 0, 0, 0, 0], [0, 0, 0, 0, 0]),
        ([1, 1], [0.5, 0.5, 0, 0, 0]),
        ([], [0, 0, 0, 0, 0]),
      ]) {
        await _pump(tester, PersonalizationRatingBars(counts: counts));
        expect(
          [
            for (final bar in tester.widgetList<PersonalizationProgressBar>(
              progress,
            ))
              bar.value,
          ],
          shares,
          reason: '$counts',
        );
      }
    });

    testWidgets('a press on a row, the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final taps = <int>[];
      await _pump(
        tester,
        PersonalizationRatingBars(
          counts: const [11, 0, 1, 0, 0],
          onRowTap: taps.add,
          iconBuilder: kitIcon,
        ),
      );
      final drawn = tester.getRect(bars);
      await tester.tapAt(drawn.topLeft + const Offset(5, 5));
      await tester.tapAt(drawn.topLeft + const Offset(200, 28 * 2 + 14));
      await tester.tapAt(drawn.bottomRight - const Offset(5, 5));
      expect(taps, [5, 3, 1]);
      for (final label in [
        '5 stars, 11 reviews',
        '4 stars, 0 reviews',
        '3 stars, 1 review',
        '1 star, 0 reviews',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          matchesSemantics(label: label, isButton: true, hasTapAction: true),
        );
      }
      await _pump(
        tester,
        PersonalizationRatingBars(
          counts: const [11, 0, 1, 0, 0],
          rowLabel: (stars, reviews) => '$stars: $reviews',
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('5: 11')),
        matchesSemantics(label: '5: 11'),
      );
      semantics.dispose();
    });

    testWidgets('large fonts', (tester) async {
      await _pump(
        tester,
        const PersonalizationRatingBars(
          counts: [1100, 20, 1, 0, 0],
          iconBuilder: kitIcon,
        ),
        width: 288,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(bars).height, 5 * 56);
      expect(tester.getSize(progress.first).width, greaterThan(40));
    });
  });
}
