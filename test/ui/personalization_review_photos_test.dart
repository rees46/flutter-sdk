import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

Finder _icon(String asset) => kitIconFinder(asset);

void main() {
  group('photos', () {
    final row = find.byType(PersonalizationReviewPhotos);
    final tiles = find.descendant(of: row, matching: find.byType(ClipRRect));

    Future<void> pump(
      WidgetTester tester,
      Widget photos, {
      double width = 374,
      Brightness brightness = Brightness.light,
      TextDirection direction = TextDirection.ltr,
    }) async {
      await tester.pumpWidget(
        kitHost(
          Directionality(
            textDirection: direction,
            child: SizedBox(width: width, child: photos),
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('tiles, the plate and the empty tile, ${brightness.name}', (
        tester,
      ) async {
        final picture = await kitPicture(tester);
        await pump(
          tester,
          PersonalizationReviewPhotos(
            photos: [picture],
            onRemove: (_) {},
            onAdd: () {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        await kitLoad(tester, picture);
        final borders = tester
            .widgetList<DecoratedBox>(
              find.descendant(of: row, matching: find.byType(DecoratedBox)),
            )
            .where((box) => box.position == DecorationPosition.foreground)
            .map((box) => box.decoration as BoxDecoration);
        expect(borders, hasLength(2));
        for (final border in borders) {
          expect(border.border, Border.all(color: colors.lineGenericSubtle));
          expect(border.color, isNull);
          expect(
            border.borderRadius,
            BorderRadius.circular(PersonalizationRadius.buttonSm),
          );
        }
        expect(
          tester.widget<RawImage>(find.byType(RawImage)).fit,
          BoxFit.cover,
        );
        final plate = tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: _icon(PersonalizationIcons.trashCanAltFill),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration;
        expect((plate as BoxDecoration).color, colors.brandBackground);
        expect(
          plate.borderRadius,
          const BorderRadiusDirectional.only(bottomStart: Radius.circular(6)),
        );
        expect(
          kitIconOf(tester, PersonalizationIcons.trashCanAltFill).color,
          colors.semanticDanger,
        );
        final plus = kitIconOf(tester, PersonalizationIcons.plusLarge);
        expect(plus.color, colors.textHint);
        expect(plus.size, 24);
      });
    }

    testWidgets('geometry: tiles of 60 with a gap of 8, a plate of 18', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      await pump(
        tester,
        PersonalizationReviewPhotos(
          photos: [picture, picture],
          onRemove: (_) {},
          onAdd: () {},
          iconBuilder: kitIcon,
        ),
      );
      expect(tiles, findsNWidgets(3));
      final first = tester.getRect(tiles.first);
      expect(first.size, const Size(60, 60));
      expect(tester.getRect(tiles.at(1)).left, first.right + 8);
      expect(tester.getSize(row).height, 60);
      final icon = tester.getRect(
        _icon(PersonalizationIcons.trashCanAltFill).first,
      );
      expect(icon.size, const Size(16, 16));
      // To the right of the plate, as it is drawn.
      expect(icon.topRight, first.topRight);
      final plate = tester.getRect(
        find
            .ancestor(
              of: _icon(PersonalizationIcons.trashCanAltFill).first,
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(plate, first.topLeft + const Offset(42, 0) & const Size(18, 18));
      expect(
        tester.getCenter(_icon(PersonalizationIcons.plusLarge)),
        tester.getCenter(tiles.last),
      );
    });

    testWidgets('read only: no plates, no empty tile; the empty tile goes at '
        'the maximum', (tester) async {
      final picture = await kitPicture(tester);
      await pump(
        tester,
        PersonalizationReviewPhotos(
          photos: [picture, picture, picture],
          iconBuilder: kitIcon,
        ),
      );
      expect(kitIcons(tester), isEmpty);
      for (final (count, max, shown) in [
        (0, 5, true),
        (4, 5, true),
        (5, 5, false),
        (6, 5, false),
        (2, 2, false),
      ]) {
        await pump(
          tester,
          PersonalizationReviewPhotos(
            photos: [for (int i = 0; i < count; i++) picture],
            maxPhotos: max,
            onAdd: () {},
            iconBuilder: kitIcon,
          ),
          width: 500,
        );
        expect(
          _icon(PersonalizationIcons.plusLarge),
          shown ? findsOneWidget : findsNothing,
          reason: '$count of $max',
        );
      }
    });

    testWidgets(
      'the tile opens, its corner of 28 removes, the empty one adds',
      (tester) async {
        final picture = await kitPicture(tester);
        final log = <String>[];
        await pump(
          tester,
          PersonalizationReviewPhotos(
            photos: [picture, picture],
            onPhotoTap: (index) => log.add('open $index'),
            onRemove: (index) => log.add('remove $index'),
            onAdd: () => log.add('add'),
            iconBuilder: kitIcon,
          ),
        );
        final second = tester.getRect(tiles.at(1));
        await tester.tapAt(second.bottomLeft + const Offset(2, -2));
        await tester.tapAt(second.topRight + const Offset(-27, 27));
        await tester.tapAt(second.topRight + const Offset(-29, 10));
        await tester.tapAt(second.topRight + const Offset(-10, 29));
        // The middle of the tile opens the photo.
        await tester.tapAt(second.topLeft + const Offset(30, 30));
        await tester.tapAt(second.topRight + const Offset(-1, 1));
        await tester.tap(tiles.last);
        expect(log, [
          'open 1',
          'remove 1',
          'open 1',
          'open 1',
          'open 1',
          'remove 1',
          'add',
        ]);
      },
    );

    testWidgets('right to left: the corner that removes is at the left', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      final log = <String>[];
      await pump(
        tester,
        PersonalizationReviewPhotos(
          photos: [picture],
          onPhotoTap: (_) => log.add('open'),
          onRemove: (_) => log.add('remove'),
          iconBuilder: kitIcon,
        ),
        direction: TextDirection.rtl,
      );
      final tile = tester.getRect(tiles.first);
      await tester.tapAt(tile.topLeft + const Offset(27, 27));
      await tester.tapAt(tile.topLeft + const Offset(30, 30));
      await tester.tapAt(tile.topRight + const Offset(-5, 5));
      expect(log, ['remove', 'open', 'open']);
    });

    testWidgets('more tiles than fit scroll', (tester) async {
      final picture = await kitPicture(tester);
      await pump(
        tester,
        PersonalizationReviewPhotos(
          photos: [for (int i = 0; i < 5; i++) picture],
        ),
        width: 200,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(row, const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(tiles.last).right, tester.getRect(row).right);
    });

    testWidgets('right to left; a photo that fails; the reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        PersonalizationReviewPhotos(
          photos: [kitBrokenPicture],
          onPhotoTap: (_) {},
          onRemove: (_) {},
          onAdd: () {},
          iconBuilder: kitIcon,
        ),
        direction: TextDirection.rtl,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tile = tester.getRect(tiles.first);
      expect(
        tester.getRect(_icon(PersonalizationIcons.trashCanAltFill)).topLeft,
        tile.topLeft,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Photo 1 of 1')),
        matchesSemantics(
          label: 'Photo 1 of 1',
          isImage: true,
          isButton: true,
          hasTapAction: true,
        ),
      );
      for (final label in ['Remove photo 1 of 1', 'Add photo']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          matchesSemantics(label: label, isButton: true, hasTapAction: true),
        );
      }
      semantics.dispose();
    });
  });

  group('viewer', () {
    final viewer = find.byType(PersonalizationReviewPhotoViewer);
    final pages = find.byType(PageView);
    final dots = find.byType(PersonalizationDots);
    const colors = PersonalizationColors.light;

    /// The viewer filling a phone of 402 x 874 with the safe areas of the design file.
    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      Brightness brightness = Brightness.light,
      EdgeInsets safe = const EdgeInsets.only(top: 62, bottom: 34),
    }) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(top: safe.top, bottom: safe.bottom);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: child,
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (brightness, scheme) in kitSchemes) {
      testWidgets('black with light status bar icons, ${brightness.name}', (
        tester,
      ) async {
        final picture = await kitPicture(tester);
        await pump(
          tester,
          PersonalizationReviewPhotoViewer(
            photos: [picture, picture],
            onRemove: (_) {},
            iconBuilder: kitIcon,
          ),
          brightness: brightness,
        );
        expect(
          tester
              .widgetList<ColoredBox>(
                find.descendant(of: viewer, matching: find.byType(ColoredBox)),
              )
              .first
              .color,
          const Color(0xFF000000),
        );
        expect(
          tester
              .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
                find.descendant(
                  of: viewer,
                  matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                ),
              )
              .value,
          SystemUiOverlayStyle.light,
        );
        expect(tester.widget<PersonalizationDots>(dots).onDark, isTrue);
        expect(
          tester.widget<PersonalizationDots>(dots).view,
          PersonalizationDotsView.bar,
        );
        final back = kitIconOf(tester, PersonalizationIcons.angleLargeLeft);
        expect(back.color, scheme.textLightPrimary);
        final button = tester.widget<PersonalizationButton>(
          find.byType(PersonalizationButton),
        );
        expect(button.onDark, isTrue);
        expect(button.view, PersonalizationButtonView.secondary);
        final trash = kitIconOf(tester, PersonalizationIcons.trashCanAlt);
        expect(trash.color, scheme.textLightPrimary);
        expect(trash.size, 24);
        final remove = tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: _icon(PersonalizationIcons.trashCanAlt),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration;
        expect((remove as BoxDecoration).color, scheme.semanticDanger);
        expect(
          remove.borderRadius,
          BorderRadius.circular(PersonalizationRadius.buttonMd),
        );
      });
    }

    testWidgets('geometry of the design file', (tester) async {
      final picture = await kitPicture(tester, width: 40, height: 30);
      await pump(
        tester,
        PersonalizationReviewPhotoViewer(
          photos: [picture, picture],
          onRemove: (_) {},
          iconBuilder: kitIcon,
        ),
      );
      await tester.runAsync(
        () => precacheImage(picture, tester.element(viewer)),
      );
      await tester.pumpAndSettle();
      // Between the safe area of 62 and the block of 144 over 64.
      expect(tester.getRect(pages), const Rect.fromLTRB(0, 62, 402, 666));
      final image = tester.widget<RawImage>(find.byType(RawImage).first);
      expect(image.fit, BoxFit.contain);
      expect(
        tester.getRect(find.byType(PersonalizationButton)),
        const Offset(16, 78) & const Size(40, 40),
      );
      final row = tester.getRect(dots);
      final remove = tester.getRect(
        find
            .ancestor(
              of: _icon(PersonalizationIcons.trashCanAlt),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(remove.size, const Size(40, 40));
      expect(remove.center.dx, 201);
      expect(row.center.dx, 201);
      expect(row.height, 20);
      expect(remove.top - row.bottom, 32);
      expect((row.top + remove.bottom) / 2, 666 + 72);
      // 26 from the top of the block: the bars, 20 high, and the button after 32.
      expect(remove.top, 666 + 26 + 20 + 32);

      // A safe area taller than 64 pushes the block up.
      await pump(
        tester,
        PersonalizationReviewPhotoViewer(photos: [picture, picture]),
        safe: const EdgeInsets.only(bottom: 100),
      );
      expect(tester.getRect(pages), const Rect.fromLTRB(0, 0, 402, 630));
    });

    testWidgets('one photo: no dots; without onRemove no button', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      await pump(tester, PersonalizationReviewPhotoViewer(photos: [picture]));
      expect(dots, findsNothing);
      expect(_icon(PersonalizationIcons.trashCanAlt), findsNothing);
      await tester.fling(pages, const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Photo 1 of 1'), findsOneWidget);
    });

    testWidgets('opened on a photo, turned, closed by the back button', (
      tester,
    ) async {
      final picture = await kitPicture(tester);
      final indexes = <int>[];
      var closed = 0;
      await pump(
        tester,
        PersonalizationReviewPhotoViewer(
          photos: [picture, picture, picture],
          initialIndex: 1,
          onIndexChanged: indexes.add,
          onClose: () => closed++,
          iconBuilder: kitIcon,
        ),
      );
      expect(find.bySemanticsLabel('Photo 2 of 3'), findsOneWidget);
      await tester.fling(pages, const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(indexes, [2]);
      expect(tester.widget<PersonalizationDots>(dots).selectedIndex, 2);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(closed, 1);
    });

    testWidgets('shown as a route: removing goes to the next photo, the last '
        'one closes it, the system back too', (tester) async {
      final pictures = [
        for (int index = 0; index < 3; index++)
          await kitPicture(tester, width: 8 + index),
      ];
      final photos = ValueNotifier<List<ImageProvider>>(pictures);
      addTearDown(photos.dispose);
      final removed = <int>[];
      late BuildContext host;
      await pump(
        tester,
        Builder(
          builder: (context) {
            host = context;
            return const Text('Review');
          },
        ),
      );
      Future<void> open(int index) async {
        PersonalizationReviewPhotoViewer.show(
          host,
          photos: photos,
          initialIndex: index,
          onRemove: (index) {
            removed.add(index);
            photos.value = [...photos.value]..removeAt(index);
          },
          iconBuilder: kitIcon,
        );
        await tester.pumpAndSettle();
      }

      await open(1);
      expect(find.bySemanticsLabel('Photo 2 of 3'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Photo 2 of 2'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      // The one past the end is gone: the last one is shown.
      expect(find.bySemanticsLabel('Photo 1 of 1'), findsOneWidget);
      expect(dots, findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.text('Review'), findsOneWidget);

      await open(0);
      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.text('Review'), findsOneWidget);
      expect(removed, [1, 1, 0]);
    });

    testWidgets('for the reader; a photo that fails', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        PersonalizationReviewPhotoViewer(
          photos: [kitBrokenPicture],
          onRemove: (_) {},
          iconBuilder: kitIcon,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widgetList<ColoredBox>(
              find.descendant(of: pages, matching: find.byType(ColoredBox)),
            )
            .last
            .color,
        colors.neutral50,
      );
      for (final label in ['Back', 'Remove photo']) {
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
      semantics.dispose();
    });
  });
}
