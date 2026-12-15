import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder get _gallery => find.byType(PersonalizationProductGallery);
Finder get _pages => find.byType(PageView);
Finder get _dots => find.byType(PersonalizationDots);
Finder get _badge => find.byType(PersonalizationBadge);
Finder get _heart => find.byType(PersonalizationHeartBadge);

Future<void> _pump(
  WidgetTester tester,
  Widget gallery, {
  double width = 370,
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    kitHost(
      SingleChildScrollView(
        child: SizedBox(width: width, child: gallery),
      ),
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

int _selected(WidgetTester tester) =>
    tester.widget<PersonalizationDots>(_dots).selectedIndex;

Future<void> _swipe(WidgetTester tester, double dx) async {
  await tester.fling(_pages, Offset(dx, 0), 1000);
  await tester.pumpAndSettle();
}

void main() {
  late List<ImageProvider> images;

  Future<void> load(WidgetTester tester, [int count = 5]) async {
    images = [
      for (int index = 0; index < count; index++) await kitPicture(tester),
    ];
  }

  testWidgets('geometry: a square with a radius, bars 4 under it', (
    tester,
  ) async {
    await load(tester);
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        badgeText: 'Sale',
        onFavoriteChanged: (_) {},
      ),
    );
    final drawn = tester.getRect(_gallery);
    final pager = tester.getRect(_pages);
    expect(pager.size, const Size(370, 370));
    expect(
      tester
          .widget<ClipRRect>(
            find.ancestor(of: _pages, matching: find.byType(ClipRRect)),
          )
          .borderRadius,
      BorderRadius.circular(PersonalizationRadius.buttonLg),
    );
    final dots = tester.getRect(_dots);
    expect(dots.top, pager.bottom + 4);
    expect(dots.center.dx, drawn.center.dx);
    expect(dots.size, const Size(5 * 24 + 4 * 4, 20));
    expect(drawn.height, 394);
    expect(tester.widget<PersonalizationDots>(_dots).count, 5);
    expect(tester.widget<PersonalizationDots>(_dots).onDark, isFalse);
    expect(
      tester.widget<PersonalizationDots>(_dots).view,
      PersonalizationDotsView.bar,
    );

    expect(
      tester.getRect(_badge).bottomLeft,
      pager.bottomLeft + const Offset(12, -12),
    );
    final badge = tester.widget<PersonalizationBadge>(_badge);
    expect(badge.size, PersonalizationBadgeSize.sm);
    expect(badge.view, PersonalizationBadgeView.warning);
    final heart = tester.getRect(_heart);
    expect(heart.size, const Size(32, 32));
    expect(heart.topRight, pager.topRight + const Offset(-12, 12));
  });

  testWidgets('optional parts and the view of the badge', (tester) async {
    await load(tester, 2);
    await _pump(tester, PersonalizationProductGallery(images: images));
    expect(_badge, findsNothing);
    expect(_heart, findsNothing);
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        badgeText: 'Hit',
        badgeView: PersonalizationBadgeView.success,
      ),
    );
    expect(
      tester.widget<PersonalizationBadge>(_badge).view,
      PersonalizationBadgeView.success,
    );
  });

  testWidgets('swiping turns the pictures; the badge and the heart stay', (
    tester,
  ) async {
    await load(tester);
    final indexes = <int>[];
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        badgeText: 'Sale',
        onFavoriteChanged: (_) {},
        onIndexChanged: indexes.add,
      ),
    );
    final badge = tester.getRect(_badge);
    final heart = tester.getRect(_heart);
    await _swipe(tester, -300);
    expect(_selected(tester), 1);
    await _swipe(tester, -300);
    await _swipe(tester, 300);
    expect(indexes, [1, 2, 1]);
    expect(tester.getRect(_badge), badge);
    expect(tester.getRect(_heart), heart);
    // A swipe begun on the badge is the pictures'.
    await tester.flingFrom(badge.center, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(_selected(tester), 2);
  });

  testWidgets('the index of the host turns the pictures without a callback', (
    tester,
  ) async {
    await load(tester);
    final indexes = <int>[];
    Widget gallery(int? index, {int? count}) => PersonalizationProductGallery(
      images: images.sublist(0, count ?? images.length),
      selectedIndex: index,
      onIndexChanged: indexes.add,
    );
    await _pump(tester, gallery(2));
    expect(_selected(tester), 2);
    await _pump(tester, gallery(4));
    expect(_selected(tester), 4);
    expect(find.bySemanticsLabel('Photo 5 of 5'), findsOneWidget);
    await _pump(tester, gallery(99));
    expect(_selected(tester), 4);
    expect(indexes, isEmpty);

    // The user is free to turn on from it.
    await _swipe(tester, 300);
    expect(indexes, [3]);
    expect(_selected(tester), 3);

    // Fewer pictures: the last of them.
    await _pump(tester, gallery(99, count: 2));
    expect(_selected(tester), 1);
    expect(find.bySemanticsLabel('Photo 2 of 2'), findsOneWidget);
  });

  testWidgets('one picture: no dots, no scrolling; none: the placeholder', (
    tester,
  ) async {
    await load(tester, 1);
    final indexes = <int>[];
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        onIndexChanged: indexes.add,
      ),
    );
    expect(_dots, findsNothing);
    expect(tester.getSize(_gallery), const Size(370, 370));
    await _swipe(tester, -300);
    expect(indexes, isEmpty);
    expect(find.bySemanticsLabel('Photo 1 of 1'), findsOneWidget);

    for (final (brightness, colors) in kitSchemes) {
      await _pump(
        tester,
        PersonalizationProductGallery(onFavoriteChanged: (_) {}),
        brightness: brightness,
      );
      expect(_pages, findsNothing);
      expect(_dots, findsNothing);
      expect(
        tester
            .widget<ColoredBox>(
              find.descendant(
                of: find.byType(PersonalizationProductImage),
                matching: find.byType(ColoredBox),
              ),
            )
            .color,
        colors.neutral50,
      );
      expect(_heart, findsOneWidget);
    }
  });

  testWidgets('a picture that fails leaves the placeholder', (tester) async {
    await _pump(
      tester,
      PersonalizationProductGallery(images: [kitBrokenPicture]),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(PersonalizationProductImage), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
  });

  testWidgets('presses on the picture and on the heart', (tester) async {
    await load(tester, 2);
    final taps = <int>[];
    final favorites = <bool>[];
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        onImageTap: taps.add,
        isFavorite: true,
        onFavoriteChanged: favorites.add,
      ),
    );
    await tester.tap(_pages);
    await _swipe(tester, -300);
    await tester.tap(_pages);
    expect(taps, [0, 1]);
    final pager = tester.getRect(_pages);
    await tester.tap(_heart);
    await tester.tapAt(pager.topRight + const Offset(-1, 1));
    await tester.tapAt(pager.topRight + const Offset(-43, 43));
    expect(favorites, [false, false, false]);
    await tester.tapAt(pager.topRight + const Offset(-46, 20));
    expect(taps, [0, 1, 1]);
  });

  testWidgets('right to left the order is turned', (tester) async {
    await load(tester);
    final indexes = <int>[];
    await _pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: PersonalizationProductGallery(
          images: images,
          badgeText: 'Sale',
          onFavoriteChanged: (_) {},
          onIndexChanged: indexes.add,
        ),
      ),
    );
    final pager = tester.getRect(_pages);
    expect(
      tester.getRect(_badge).bottomRight,
      pager.bottomRight - const Offset(12, 12),
    );
    expect(
      tester.getRect(_heart).topLeft,
      pager.topLeft + const Offset(12, 12),
    );
    await _swipe(tester, 300);
    expect(indexes, [1]);
  });

  testWidgets('more dots than fit shrink together', (tester) async {
    await load(tester, 20);
    await _pump(
      tester,
      PersonalizationProductGallery(images: images),
      width: 320,
    );
    expect(tester.takeException(), isNull);
    final dots = tester.getRect(_dots);
    expect(dots.width, lessThanOrEqualTo(320.01));
  });

  testWidgets('for the reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await load(tester, 3);
    await _pump(
      tester,
      PersonalizationProductGallery(
        images: images,
        onImageTap: (_) {},
        isFavorite: true,
        onFavoriteChanged: (_) {},
        photoLabel: (number, count) => 'Picture $number/$count',
        favoriteLabel: 'Wish list',
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Picture 1/3')),
      matchesSemantics(
        label: 'Picture 1/3',
        isImage: true,
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Wish list')),
      matchesSemantics(
        label: 'Wish list',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
