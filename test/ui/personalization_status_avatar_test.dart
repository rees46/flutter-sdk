import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

import 'kit_host.dart';

/// A picture of one colour.
Future<MemoryImage> _picture(WidgetTester tester) async {
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint()..color = Colors.green);
    final image = await recorder.endRecording().toImage(4, 8);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  return MemoryImage(bytes!);
}

void main() {
  group('status', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the dot and the label, ${brightness.name}', (tester) async {
        final dots = {
          PersonalizationStatusView.success: colors.semanticSuccess,
          PersonalizationStatusView.danger: colors.semanticDanger,
          PersonalizationStatusView.warning: colors.semanticWarning,
          PersonalizationStatusView.info: colors.semanticInfo,
          PersonalizationStatusView.disabled: colors.neutralSubtle,
        };
        expect(dots.keys, unorderedEquals(PersonalizationStatusView.values));
        for (final MapEntry(key: view, value: dot) in dots.entries) {
          await tester.pumpWidget(
            kitHost(
              PersonalizationStatus(label: 'Label', view: view),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          final decoration = kitDecoration(
            tester,
            find.byType(PersonalizationStatus),
          );
          expect(decoration.color, dot, reason: view.name);
          expect(decoration.shape, BoxShape.circle);
          expect(kitTextStyle(tester, 'Label').color, colors.textSecondary);
        }
      });
    }

    testWidgets('sizes, 4 between the dot and the label', (tester) async {
      for (final (size, dot, fontSize, lineHeight) in [
        (PersonalizationStatusSize.lg, 12.0, 16.0, 24.0),
        (PersonalizationStatusSize.md, 10.0, 14.0, 20.0),
        (PersonalizationStatusSize.sm, 8.0, 12.0, 16.0),
      ]) {
        await tester.pumpWidget(
          kitHost(PersonalizationStatus(label: 'Label', size: size)),
        );
        final style = kitTextStyle(tester, 'Label');
        expect(style.fontSize, fontSize);
        expect(kitLineHeight(style), closeTo(lineHeight, 0.001));
        final drawn = find.byType(PersonalizationStatus);
        expect(tester.getSize(drawn).height, closeTo(lineHeight, 0.5));
        final mark = tester.getRect(
          find.descendant(of: drawn, matching: find.byType(DecoratedBox)),
        );
        expect(mark.size, Size.square(dot));
        expect(tester.getRect(find.text('Label')).left - mark.right, 4);
      }
    });

    testWidgets('a hidden label stays for the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        kitHost(const PersonalizationStatus(label: 'Paid', showLabel: false)),
      );
      expect(find.text('Paid'), findsNothing);
      expect(find.bySemanticsLabel('Paid'), findsOneWidget);
      expect(
        tester.getSize(find.byType(PersonalizationStatus)),
        const Size(10, 10),
      );
      semantics.dispose();
    });
  });

  group('avatar', () {
    for (final (brightness, colors) in kitSchemes) {
      testWidgets('initials on a subtle ground, ${brightness.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          kitHost(
            const PersonalizationAvatar(initials: 'AV'),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ColoredBox>(
                find.descendant(
                  of: find.byType(PersonalizationAvatar),
                  matching: find.byType(ColoredBox),
                ),
              )
              .color,
          colors.neutralSubtle,
        );
        expect(kitTextStyle(tester, 'AV').color, colors.textSecondary);
      });
    }

    for (final (brightness, colors) in kitSchemes) {
      testWidgets('the grounds of the views, ${brightness.name}', (
        tester,
      ) async {
        final grounds = {
          PersonalizationAvatarView.neutral: colors.neutralSubtle,
          PersonalizationAvatarView.info: colors.semanticInfoSubtle,
          PersonalizationAvatarView.success: colors.semanticSuccessSubtle,
          PersonalizationAvatarView.warning: colors.semanticWarningSubtle,
          PersonalizationAvatarView.danger: colors.semanticDangerSubtle,
        };
        expect(grounds.keys, unorderedEquals(PersonalizationAvatarView.values));
        for (final MapEntry(key: view, value: ground) in grounds.entries) {
          await tester.pumpWidget(
            kitHost(
              PersonalizationAvatar(initials: 'AV', view: view),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ColoredBox>(
                  find.descendant(
                    of: find.byType(PersonalizationAvatar),
                    matching: find.byType(ColoredBox),
                  ),
                )
                .color,
            ground,
            reason: view.name,
          );
          expect(kitTextStyle(tester, 'AV').color, colors.textSecondary);
        }
      });
    }

    testWidgets('sizes', (tester) async {
      for (final (size, side, radius, fontSize, lineHeight) in [
        (
          PersonalizationAvatarSize.lg,
          80.0,
          PersonalizationRadius.buttonLg,
          30.0,
          40.0,
        ),
        (
          PersonalizationAvatarSize.md,
          60.0,
          PersonalizationRadius.buttonMd,
          24.0,
          36.0,
        ),
        (
          PersonalizationAvatarSize.sm,
          40.0,
          PersonalizationRadius.buttonSm,
          18.0,
          28.0,
        ),
      ]) {
        await tester.pumpWidget(
          kitHost(PersonalizationAvatar(initials: 'AV', size: size)),
        );
        final avatar = find.byType(PersonalizationAvatar);
        expect(tester.getSize(avatar), Size.square(side));
        expect(
          tester
              .widget<ClipRRect>(
                find.descendant(of: avatar, matching: find.byType(ClipRRect)),
              )
              .borderRadius,
          BorderRadius.circular(radius),
        );
        final style = kitTextStyle(tester, 'AV');
        expect(style.fontSize, fontSize);
        expect(kitLineHeight(style), closeTo(lineHeight, 0.001));
        expect(style.fontWeight, FontWeight.w600);
        expect(tester.getCenter(find.text('AV')), tester.getCenter(avatar));
      }
    });

    testWidgets('a picture covers the avatar, initials stand until it loads', (
      tester,
    ) async {
      final picture = await _picture(tester);
      await tester.pumpWidget(
        kitHost(PersonalizationAvatar(initials: 'AV', image: picture)),
      );
      expect(find.text('AV'), findsOneWidget);
      await tester.runAsync(
        () => precacheImage(
          picture,
          tester.element(find.byType(PersonalizationAvatar)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AV'), findsNothing);
      final image = tester.widget<RawImage>(find.byType(RawImage));
      expect(image.fit, BoxFit.cover);
      expect(tester.getSize(find.byType(RawImage)), const Size(60, 60));
    });

    testWidgets('a picture that does not load leaves the initials', (
      tester,
    ) async {
      await tester.pumpWidget(
        kitHost(
          PersonalizationAvatar(
            initials: 'AV',
            image: MemoryImage(Uint8List.fromList([1, 2, 3])),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('AV'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the reader gets the name, or the initials', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        kitHost(const PersonalizationAvatar(initials: 'AV')),
      );
      expect(
        tester.getSemantics(find.byType(PersonalizationAvatar)),
        matchesSemantics(label: 'AV', isImage: true),
      );
      await tester.pumpWidget(
        kitHost(
          const PersonalizationAvatar(
            initials: 'AV',
            semanticLabel: 'Anna Vetrova',
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(PersonalizationAvatar)),
        matchesSemantics(label: 'Anna Vetrova', isImage: true),
      );
      semantics.dispose();
    });
  });
}
