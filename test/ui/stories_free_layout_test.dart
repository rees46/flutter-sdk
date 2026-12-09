// The free layout of a slide (DEV-4949, `free_layout.md`, the web's `stories-layout`):
// the 9:16 canvas fitted into the player and scaled from the 400 design width, frames in
// % of the canvas, the order of layers, the `image` element, the products button on the
// canvas, the poll card by its frame; slides without `layout` are drawn as before.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3;
import 'package:rees46_sdk/src/ui/components/personalization_story_poll.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_appearance.dart';

import 'stories_v3_harness.dart';

StorySlide _slideOf(Map<String, dynamic> slide) =>
    parseStoriesBlockV3(<String, dynamic>{
      'id': 1,
      'stories': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'slides': <Map<String, dynamic>>[slide],
        },
      ],
    }).stories.single.slides.single;

Map<String, dynamic> _free(
  String id,
  List<Map<String, dynamic>> elements, {
  Object? layout = 2,
}) => <String, dynamic>{
  'id': id,
  'layout': ?layout,
  'type': 'image',
  'background': '',
  'duration': 30,
  'elements': elements,
};

Map<String, dynamic> _frame(double x, double y, double w, [double? h]) =>
    <String, dynamic>{'x': x, 'y': y, 'w': w, 'h': ?h};

Map<String, dynamic> _image({
  Map<String, dynamic>? frame,
  String src = 'https://cdn.example/sticker.png',
  Map<String, dynamic> extra = const <String, dynamic>{},
}) => <String, dynamic>{
  'type': 'image',
  'uniqid': 'a1',
  'src': src,
  'fit': 'cover',
  'border_radius': 24,
  'frame': frame ?? _frame(10, 20, 40, 22.5),
  ...extra,
};

Map<String, dynamic> _text(String text, {Map<String, dynamic>? frame}) =>
    <String, dynamic>{
      'type': 'text_block',
      'uniqid': 'b2',
      'text_input': text,
      'font_size': 20,
      'y_offset': 45,
      'frame': ?frame,
    };

Map<String, dynamic> _button(String title, {Map<String, dynamic>? frame}) =>
    <String, dynamic>{
      'type': 'button',
      'uniqid': 'button',
      'title': title,
      'link': 'https://shop.example/$title',
      'frame': ?frame,
    };

Map<String, dynamic> _poll({Map<String, dynamic>? frame}) => <String, dynamic>{
  'type': 'poll',
  'uniqid': 'poll',
  'poll_type': 'nps',
  'y_offset': 40,
  'frame': ?frame,
  'poll': <String, dynamic>{'code': 'c', 'question': 'Rate us'},
};

class _ReadyImage extends ImageProvider<_ReadyImage> {
  const _ReadyImage(this.image);

  final ui.Image image;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ReadyImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _ReadyImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture<ImageInfo>(ImageInfo(image: image.clone())),
  );
}

void main() {
  group('the feed', () {
    test('layout 2: frames in % of the canvas, clamped like the web', () {
      final slide = _slideOf(
        _free('1', <Map<String, dynamic>>[
          _text('Text', frame: _frame(5, 45, 90)),
          _button('Buy', frame: _frame(20, 80, 60, 8)),
          // Too wide and out of the canvas: w ≤ 100, x ≤ 100 - w.
          _button('Wide', frame: _frame(50, 99, 140, 1)),
          // No height of a button — no frame, drawn as before.
          _button('No height', frame: _frame(1, 2, 3)),
          _button('No frame'),
          _text('Bad', frame: <String, dynamic>{'x': '1', 'y': 2, 'w': 3}),
        ]),
      );
      expect(slide.isFreeLayout, isTrue);
      expect(slide.layout, 2);
      final frames = <StoryElementFrame?>[
        for (final element in slide.elements) element.frame,
      ];
      expect(frames, <StoryElementFrame?>[
        const StoryElementFrame(x: 5, y: 45, w: 90),
        const StoryElementFrame(x: 20, y: 80, w: 60, h: 8),
        const StoryElementFrame(x: 0, y: 98, w: 100, h: 2),
        null,
        null,
        null,
      ]);
      expect(
        frames[1]!.rectIn(const Size(400, 711)),
        rectMoreOrLessEquals(Rect.fromLTWH(80, 711 * 0.8, 240, 711 * 0.08)),
      );
    });

    test('image: src, fit, the radius 0–200, the animation; only on the '
        'canvas of layout 2', () {
      final slide = _slideOf(
        _free('1', <Map<String, dynamic>>[
          _image(
            extra: <String, dynamic>{
              'animation': 'fade',
              'animation_delay': 300,
            },
          ),
          _image(extra: <String, dynamic>{'fit': 'fill', 'border_radius': 250}),
          _image(src: 'javascript:alert(1)'),
          <String, dynamic>{
            'type': 'image',
            'src': 'https://cdn.example/no-frame.png',
          },
        ]),
      );
      final images = slide.elements.whereType<StoryImageElement>().toList();
      expect(images, hasLength(2));
      expect(images[0].src, 'https://cdn.example/sticker.png');
      expect(images[0].fit, StoryImageFit.cover);
      expect(images[0].borderRadius, 24);
      expect(images[0].animation!.type, StoryAnimationType.fade);
      expect(images[0].animation!.delay, const Duration(milliseconds: 300));
      expect(
        images[0].frame,
        const StoryElementFrame(x: 10, y: 20, w: 40, h: 22.5),
      );
      expect(images[1].fit, StoryImageFit.contain);
      expect(images[1].borderRadius, 200);
      expect(images[1].animation, isNull);
    });

    test('without layout 2 — no frames and no images, as before', () {
      for (final layout in <Object?>[null, 1, '3']) {
        final slide = _slideOf(
          _free('1', <Map<String, dynamic>>[
            _image(),
            _text('Text', frame: _frame(5, 45, 90)),
          ], layout: layout),
        );
        expect(slide.isFreeLayout, isFalse);
        expect(slide.elements, hasLength(1));
        expect(slide.elements.single.frame, isNull);
      }
      // The old feed knows nothing of it.
      final old = StorySlide.fromJson(
        _free('1', <Map<String, dynamic>>[
          _image(),
          _text('Text', frame: _frame(5, 45, 90)),
        ]),
      );
      expect(old.isFreeLayout, isFalse);
      expect(old.elements.single.frame, isNull);
    });

    test('the canvas is fitted in and centred, the scale of 400', () {
      final (tall, tallScale) = StoryCanvas.fit(const Size(390, 844));
      expect(tallScale, 390 / 400);
      expect(tall.width, 390);
      expect(tall.height, closeTo(711 * 0.975, 1e-9));
      expect(tall.top, closeTo((844 - 711 * 0.975) / 2, 1e-9));
      final (wide, wideScale) = StoryCanvas.fit(const Size(1000, 711));
      expect(wideScale, 1);
      expect(wide, const Rect.fromLTWH(300, 0, 400, 711));
      expect(StoryCanvas.fit(Size.zero).$2, 0);
    });
  });

  group('the player', () {
    final h = StoriesV3Harness();
    late ui.Image image;
    setUp(h.setUp);
    tearDown(h.tearDown);

    Future<void> phone(
      WidgetTester tester, {
      Size size = const Size(390, 844),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      image = (await tester.runAsync(createTestImage))!;
      await h.bar(tester, imageProvider: (url) => _ReadyImage(image));
    }

    Rect canvas(WidgetTester tester) =>
        tester.getRect(find.byKey(const ValueKey<String>('story-canvas')));

    // The frame on the screen: the canvas on the screen and the frame in it.
    Rect onScreen(Rect canvas, double x, double y, double w, [double h = 0]) =>
        Rect.fromLTWH(
          canvas.left + canvas.width * x / 100,
          canvas.top + canvas.height * y / 100,
          canvas.width * w / 100,
          canvas.height * h / 100,
        );

    void expectRect(Rect actual, Rect expected) {
      expect(actual.left, closeTo(expected.left, 0.01));
      expect(actual.top, closeTo(expected.top, 0.01));
      expect(actual.width, closeTo(expected.width, 0.01));
      if (expected.height > 0) {
        expect(actual.height, closeTo(expected.height, 0.01));
      }
    }

    testWidgets('background → image → text → poll → button: frames, layers, '
        'the scale, the background over the whole window', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _free('101', <Map<String, dynamic>>[
            _image(frame: _frame(55, 20, 40, 22.5)),
            _text('Hello', frame: _frame(5, 45, 90)),
            _poll(frame: _frame(10, 55, 80)),
            _button('Buy', frame: _frame(20, 85, 60, 8)),
          ]),
          _free('102', <Map<String, dynamic>>[_text('Second')]),
        ]),
      );
      await phone(tester);
      await h.open(tester, 'Story 5');

      final rect = canvas(tester);
      // Fitted in 390×844 and centred: the background shows above and below.
      expect(rect.width, 390);
      expect(rect.height, closeTo(711 * 0.975, 0.01));
      expect(rect.top, closeTo((844 - rect.height) / 2, 0.01));
      expect(rect.top, greaterThan(70));

      // Image: by its frame, cover, the radius in px of the 400 canvas.
      final picture = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is _ReadyImage,
      );
      expect(picture, findsOneWidget);
      expectRect(tester.getRect(picture), onScreen(rect, 55, 20, 40, 22.5));
      expect(tester.widget<Image>(picture).fit, BoxFit.cover);
      final clip = tester.widget<ClipRRect>(
        find.ancestor(of: picture, matching: find.byType(ClipRRect)).first,
      );
      expect(clip.borderRadius, BorderRadius.circular(24));
      expect(
        tester
            .getRect(
              find
                  .ancestor(of: picture, matching: find.byType(ClipRRect))
                  .first,
            )
            .width,
        closeTo(160 * 0.975, 0.01),
        reason: '40 % of the canvas, scaled',
      );

      // Text: the width of the frame, the top at y; the font scales with the canvas.
      final text = find
          .ancestor(of: find.text('Hello'), matching: find.byType(StoryAppear))
          .first;
      expectRect(tester.getRect(text), onScreen(rect, 5, 45, 90));
      final glyphs = tester.getSize(find.text('Hello')).height;
      expect(glyphs, lessThan(20 * 1.6), reason: '20 px of the canvas × 0.975');

      // Poll: a card as wide as the frame, its top at y.
      final card = find.byType(PersonalizationStoryPoll);
      expectRect(tester.getRect(card), onScreen(rect, 10, 55, 80));

      // Button: the size of the frame.
      final button = find.ancestor(
        of: find.text('Buy'),
        matching: find.byType(PersonalizationButton),
      );
      expectRect(tester.getRect(button), onScreen(rect, 20, 85, 60, 8));

      // Layers: the order of the elements, the first one at the bottom.
      final layers = tester
          .widget<Stack>(
            find.ancestor(of: picture, matching: find.byType(Stack)).first,
          )
          .children
          .map((child) => child.key)
          .toList();
      expect(layers, const <Key>[
        ValueKey<String>('story-layer-0'),
        ValueKey<String>('story-layer-1'),
        ValueKey<String>('story-layer-2'),
        ValueKey<String>('story-layer-3'),
      ]);

      // A tap on the image goes through to the slide: the right part — the next slide.
      final picked = tester.getRect(picture);
      await tester.tapAt(Offset(picked.right - 4, picked.center.dy));
      await h.settle(tester);
      expect(find.text('Second'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('story-canvas')),
        findsNothing,
        reason: 'an element without a frame is drawn as before',
      );
      await h.tapCross(tester);
    });

    testWidgets('the image appears on the clock of the slide', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _free('101', <Map<String, dynamic>>[
            _image(
              extra: <String, dynamic>{
                'animation': 'slide_up',
                'animation_delay': 1000,
              },
            ),
          ]),
        ]),
      );
      await phone(tester);
      await h.open(tester, 'Story 5');
      Opacity opacity() => tester.widget<Opacity>(
        find
            .descendant(
              of: find.byKey(const ValueKey<String>('story-layer-0')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity().opacity, 0);
      await h.wait(tester, const Duration(milliseconds: 1700));
      expect(opacity().opacity, 1);
      await h.tapCross(tester);
    });

    testWidgets('the products button lies on the canvas by its frame and opens '
        'the carousel', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _free('101', <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'products',
              'uniqid': 'products',
              'frame': _frame(5, 70, 90, 6),
              'products': <Map<String, dynamic>>[
                <String, dynamic>{'id': 'p1', 'name': 'Product', 'price': 1},
              ],
            },
          ]),
        ]),
      );
      await phone(tester);
      await h.open(tester, 'Story 5');
      final rect = canvas(tester);
      final toggle = find.ancestor(
        of: find.text('Used products'),
        matching: find.byType(PersonalizationButton),
      );
      expect(toggle, findsOneWidget, reason: 'no toggle at the bottom');
      expectRect(tester.getRect(toggle), onScreen(rect, 5, 70, 90, 6));
      expect(find.text('Product'), findsNothing);

      await tester.tap(toggle);
      await h.settle(tester);
      expect(find.text('Product'), findsOneWidget, reason: 'the carousel');
      expect(find.byType(PersonalizationStoryUsedProducts), findsOneWidget);
      // A tap beside the sheet closes it.
      await tester.tapAt(const Offset(200, 120));
      await h.settle(tester);
      expect(find.text('Product'), findsNothing);
      expect(find.text('Used products'), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('a poll card low on the canvas goes up inside it', (
      tester,
    ) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _free('101', <Map<String, dynamic>>[_poll(frame: _frame(4, 95, 92))]),
        ]),
      );
      await phone(tester);
      await h.open(tester, 'Story 5');
      final rect = canvas(tester);
      final card = tester.getRect(find.byType(PersonalizationStoryPoll));
      expect(card.width, closeTo(rect.width * 0.92, 0.01));
      expect(card.left, closeTo(rect.left + rect.width * 0.04, 0.01));
      expect(card.bottom, closeTo(rect.bottom - 16 * 0.975, 0.01));
      await h.tapCross(tester);
    });

    testWidgets('a wider window: the canvas is centred, the sides show the '
        'background', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _free('101', <Map<String, dynamic>>[
            _button('Buy', frame: _frame(0, 0, 100, 10)),
          ]),
        ]),
      );
      await phone(tester, size: const Size(800, 600));
      await h.open(tester, 'Story 5');
      final rect = canvas(tester);
      final scale = 600 / 711;
      expect(rect.height, closeTo(600, 0.01));
      expect(rect.width, closeTo(400 * scale, 0.01));
      expect(rect.left, closeTo((800 - 400 * scale) / 2, 0.01));
      final button = find.ancestor(
        of: find.text('Buy'),
        matching: find.byType(PersonalizationButton),
      );
      expectRect(tester.getRect(button), onScreen(rect, 0, 0, 100, 10));
      // The button opens its link.
      await tester.tap(button);
      await h.settle(tester);
      expect(h.sent(), contains('click 5/101'));
    });

    testWidgets('a slide without layout is not changed: frames are ignored', (
      tester,
    ) async {
      Future<(Rect, Rect)> place(Object? layout) async {
        h.stories
          ..clear()
          ..add(
            harnessStory(5, <Map<String, dynamic>>[
              _free('101', <Map<String, dynamic>>[
                _text(
                  'Hello',
                  frame: layout == null ? _frame(5, 10, 50) : null,
                ),
                _button(
                  'Buy',
                  frame: layout == null ? _frame(20, 10, 60, 8) : null,
                ),
              ], layout: layout),
            ]),
          );
        await h.bar(tester, imageProvider: (url) => _ReadyImage(image));
        await phone(tester);
        await h.open(tester, 'Story 5');
        expect(
          find.byKey(const ValueKey<String>('story-canvas')),
          findsNothing,
        );
        final text = tester.getRect(
          find
              .ancestor(
                of: find.text('Hello'),
                matching: find.byType(PersonalizationStoryTextBlock),
              )
              .first,
        );
        final button = tester.getRect(
          find.ancestor(
            of: find.text('Buy'),
            matching: find.byType(PersonalizationButton),
          ),
        );
        await h.tapCross(tester);
        return (text, button);
      }

      // With frames but without layout — exactly as a slide without frames.
      final framed = await place(null);
      final plain = await place(1);
      expect(framed, plain);
      // The button stays at the bottom, the text is as wide as the slide minus 32.
      expect(framed.$2.bottom, greaterThan(844 - 100));
      expect(framed.$1.width, 390 - 32);
    });
  });
}
