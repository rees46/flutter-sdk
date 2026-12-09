// The appearance of a slide (DEV-4948, `appearance.md`, the web's `stories-appearance`):
// the overlay of the background, the appearance animations of text blocks, buttons and
// polls on the clock of the slide, the corner radius and the border of a button.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/stories/stories_response.dart'
    show parseStoriesBlockV3;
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

StoryElement _elementOf(Map<String, dynamic> element) =>
    _slideOf(<String, dynamic>{
      'id': 1,
      'type': 'image',
      'elements': <Map<String, dynamic>>[element],
    }).elements.single;

Map<String, dynamic> _text(
  String text, [
  Map<String, dynamic> extra = const {},
]) => <String, dynamic>{
  'type': 'text_block',
  'text_input': text,
  'font_size': 20,
  'y_offset': 30,
  ...extra,
};

Map<String, dynamic> _button(
  String title, [
  Map<String, dynamic> extra = const {},
]) => <String, dynamic>{
  'type': 'button',
  'title': title,
  'link': 'https://shop.example/$title',
  ...extra,
};

/// A slide without media: it runs at once.
Map<String, dynamic> _slide(
  String id,
  List<Map<String, dynamic>> elements, {
  Map<String, dynamic>? overlay,
  int duration = 30,
}) => <String, dynamic>{
  'id': id,
  'type': 'image',
  'background': '',
  'duration': duration,
  'overlay': ?overlay,
  'elements': elements,
};

void main() {
  group('parsing', () {
    test('animation: the types, the bounds of the delay and the duration', () {
      StoryElementAnimation? of(Map<String, dynamic> keys) =>
          (_elementOf(_text('t', keys)) as StoryTextBlockElement).animation;

      for (final type in StoryAnimationType.values) {
        expect(of(<String, dynamic>{'animation': type.wire})!.type, type);
      }
      expect(of(const <String, dynamic>{}), isNull);
      expect(of(<String, dynamic>{'animation': 'none'}), isNull);
      expect(of(<String, dynamic>{'animation': 'spin'}), isNull);

      final plain = of(<String, dynamic>{'animation': 'fade'})!;
      expect(plain.delay, Duration.zero);
      expect(plain.duration, const Duration(milliseconds: 500));

      final set = of(<String, dynamic>{
        'animation': 'slide_up',
        'animation_delay': 300,
        'animation_duration': '700',
      })!;
      expect(set.delay, const Duration(milliseconds: 300));
      expect(set.duration, const Duration(milliseconds: 700));

      final low = of(<String, dynamic>{
        'animation': 'zoom',
        'animation_delay': -5,
        'animation_duration': 20,
      })!;
      expect(low.delay, Duration.zero);
      expect(low.duration, const Duration(milliseconds: 100));

      final high = of(<String, dynamic>{
        'animation': 'zoom',
        'animation_delay': 20000,
        'animation_duration': 9000,
      })!;
      expect(high.delay, const Duration(milliseconds: 10000));
      expect(high.duration, const Duration(milliseconds: 3000));

      final bad = of(<String, dynamic>{
        'animation': 'fade',
        'animation_delay': 'soon',
        'animation_duration': null,
      })!;
      expect(bad.delay, Duration.zero);
      expect(bad.duration, const Duration(milliseconds: 500));
    });

    test('animation of buttons and polls too', () {
      final button =
          _elementOf(_button('Go', <String, dynamic>{'animation': 'fade'}))
              as StoryButtonElement;
      expect(button.animation!.type, StoryAnimationType.fade);
      final poll =
          _elementOf(<String, dynamic>{
                'type': 'poll',
                'poll_type': 'nps',
                'animation': 'slide_left',
                'animation_delay': 100,
                'poll': <String, dynamic>{'code': 'c', 'question': 'Q'},
              })
              as StoryPollElement;
      expect(poll.animation!.type, StoryAnimationType.slideLeft);
      expect(poll.animation!.delay, const Duration(milliseconds: 100));
    });

    test('overlay: only with an opacity above 0, a hex colour else black', () {
      StorySlide slide(Object? overlay) => _slideOf(<String, dynamic>{
        'id': 1,
        'type': 'image',
        'overlay': overlay,
        'elements': <Object>[],
      });
      expect(slide(null).overlay, isNull);
      expect(
        slide(<String, dynamic>{'color': '#000000', 'opacity': 0}).overlay,
        isNull,
      );
      expect(slide('dark').overlay, isNull);

      final dark = slide(<String, dynamic>{'color': '#000000', 'opacity': 40});
      expect(dark.overlay!.opacity, 40);
      expect(storySlideOverlayColor(dark), const Color(0x66000000));

      final short = slide(<String, dynamic>{'color': '#f00', 'opacity': '50'});
      expect(
        storySlideOverlayColor(short),
        const Color(0xFFFF0000).withValues(alpha: 0.5),
      );

      final over = slide(<String, dynamic>{'color': '#ffffff', 'opacity': 250});
      expect(over.overlay!.opacity, 100);
      expect(storySlideOverlayColor(over), const Color(0xFFFFFFFF));

      final noColor = slide(<String, dynamic>{'color': 'red', 'opacity': 20});
      expect(
        storySlideOverlayColor(noColor),
        const Color(0xFF000000).withValues(alpha: 0.2),
      );
      expect(storySlideOverlayColor(slide(null)), isNull);
    });

    test('button: radius 0–28, a border only with a width and a colour', () {
      StoryButtonElement button(Map<String, dynamic> keys) =>
          _elementOf(_button('Go', keys)) as StoryButtonElement;

      final plain = button(const <String, dynamic>{});
      expect(plain.borderRadius, isNull);
      expect(plain.borderWidth, 0);
      expect(plain.hasBorder, isFalse);

      final set = button(<String, dynamic>{
        'border_radius': 12,
        'border_width': 2,
        'border_color': '#ffffff',
      });
      expect(set.borderRadius, 12);
      expect(set.borderWidth, 2);
      expect(set.borderColor, '#ffffff');
      expect(set.hasBorder, isTrue);

      expect(button(<String, dynamic>{'border_radius': 40}).borderRadius, 28);
      expect(button(<String, dynamic>{'border_radius': -3}).borderRadius, 0);
      expect(button(<String, dynamic>{'border_radius': 0}).borderRadius, 0);
      expect(
        button(<String, dynamic>{
          'border_width': 9,
          'border_color': '#000',
        }).borderWidth,
        4,
      );
      expect(
        button(<String, dynamic>{
          'border_width': 2,
          'border_color': 'white',
        }).hasBorder,
        isFalse,
      );
      expect(
        button(<String, dynamic>{
          'border_width': 0,
          'border_color': '#fff',
        }).hasBorder,
        isFalse,
      );
    });

    test('the progress: nothing before the delay, ease-out, then all', () {
      const animation = StoryElementAnimation(
        type: StoryAnimationType.fade,
        delay: Duration(milliseconds: 300),
        duration: Duration(milliseconds: 500),
      );
      expect(storyAppearProgress(animation, Duration.zero), 0);
      expect(
        storyAppearProgress(animation, const Duration(milliseconds: 300)),
        0,
      );
      expect(
        storyAppearProgress(animation, const Duration(milliseconds: 550)),
        closeTo(Curves.easeOut.transform(0.5), 1e-9),
      );
      expect(
        storyAppearProgress(animation, const Duration(milliseconds: 800)),
        1,
      );
      expect(storyAppearProgress(animation, const Duration(seconds: 5)), 1);
    });
  });

  group('the player', () {
    final h = StoriesV3Harness();
    setUp(h.setUp);
    tearDown(() {
      h.tearDown();
    });

    // StoryAppear > IgnorePointer > Opacity > Transform.translate > Transform.scale.
    Finder appearOf(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(StoryAppear));

    Opacity opacityOf(WidgetTester tester, String text) =>
        tester.widget<Opacity>(
          find
              .descendant(of: appearOf(text), matching: find.byType(Opacity))
              .first,
        );

    Offset shiftOf(WidgetTester tester, String text) {
      final shift = tester
          .widget<Transform>(
            find
                .descendant(
                  of: appearOf(text),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform
          .getTranslation();
      return Offset(shift.x, shift.y);
    }

    testWidgets('the overlay covers the frame under the elements and lets taps '
        'through', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide(
            '101',
            <Map<String, dynamic>>[_text('First')],
            overlay: <String, dynamic>{'color': '#102030', 'opacity': 40},
          ),
          _slide('102', <Map<String, dynamic>>[_text('Second')]),
        ]),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');

      final overlay = find.byKey(const ValueKey<String>('story-slide-overlay'));
      expect(overlay, findsOneWidget);
      expect(
        tester
            .widget<ColoredBox>(
              find.descendant(of: overlay, matching: find.byType(ColoredBox)),
            )
            .color,
        const Color(0xFF102030).withValues(alpha: 0.4),
      );
      expect(tester.widget<IgnorePointer>(overlay).ignoring, isTrue);
      // The whole frame.
      expect(
        tester.getSize(overlay),
        tester.getSize(find.byType(PersonalizationStoryViewer)),
      );
      // Under the text block: drawn before it in the stack of the slide.
      final stack = find
          .ancestor(of: overlay, matching: find.byType(Stack))
          .first;
      final children = tester.widget<Stack>(stack).children;
      final overlayIndex = children.indexWhere(
        (child) => child.key == const ValueKey<String>('story-slide-overlay'),
      );
      expect(
        overlayIndex,
        greaterThan(0),
        reason: 'over the background colour',
      );
      final textIndex = children.indexWhere(
        (child) => find
            .descendant(of: find.byWidget(child), matching: find.text('First'))
            .evaluate()
            .isNotEmpty,
      );
      expect(textIndex, greaterThan(overlayIndex));

      // A tap on the right third goes through: the next slide.
      await tester.tapAt(
        tester.getTopRight(find.byType(PersonalizationStoryViewer)) +
            const Offset(-40, 300),
      );
      await h.settle(tester);
      expect(find.text('Second'), findsOneWidget);
      expect(overlay, findsNothing, reason: 'the next slide has none');
      await h.tapCross(tester);
    });

    testWidgets('a text block appears on the clock of the slide: the delay, '
        'ease-out, shown at the end', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _text('Moving', <String, dynamic>{
              'animation': 'slide_up',
              'animation_delay': 300,
              'animation_duration': 500,
            }),
            _text('Still'),
          ]),
        ]),
      );
      await h.bar(tester);
      await tester.tap(find.text('Story 5'));
      await tester.pump();
      await tester.pump();

      expect(
        opacityOf(tester, 'Moving').opacity,
        0,
        reason: 'before the delay',
      );
      expect(shiftOf(tester, 'Moving'), const Offset(0, 32));
      expect(
        find.ancestor(
          of: find.text('Still'),
          matching: find.byType(StoryAppear),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: find.text('Still'), matching: find.byType(Opacity)),
        findsNothing,
        reason: 'no animation — as before',
      );

      // The clock of the slide runs from its start: the tap frame and the settle.
      final start = h.now;
      await h.wait(tester, const Duration(milliseconds: 300) - (h.now - start));
      await h.wait(tester, const Duration(milliseconds: 250));
      final t = opacityOf(tester, 'Moving').opacity;
      expect(t, greaterThan(0.5), reason: 'ease-out is ahead of linear');
      expect(t, lessThan(1));
      expect(shiftOf(tester, 'Moving').dy, closeTo(32 * (1 - t), 1e-6));

      await h.wait(tester, const Duration(milliseconds: 400));
      expect(opacityOf(tester, 'Moving').opacity, 1);
      expect(shiftOf(tester, 'Moving'), Offset.zero);
      await h.tapCross(tester);
    });

    testWidgets('the animation stands while the slide is held and starts again '
        'on every showing', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _text('Fading', <String, dynamic>{
              'animation': 'fade',
              'animation_duration': 1000,
            }),
          ]),
          _slide('102', <Map<String, dynamic>>[_text('Second')]),
        ]),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      final shown = opacityOf(tester, 'Fading').opacity;
      expect(shown, greaterThan(0));
      expect(shown, lessThan(1));

      // Held: the slide and its animation stand.
      final viewer = find.byType(PersonalizationStoryViewer);
      final gesture = await tester.startGesture(tester.getCenter(viewer));
      await h.wait(tester, const Duration(milliseconds: 300));
      final held = opacityOf(tester, 'Fading').opacity;
      await h.wait(tester, const Duration(milliseconds: 600));
      expect(opacityOf(tester, 'Fading').opacity, held);
      await gesture.up();
      await h.wait(tester, const Duration(milliseconds: 300));
      expect(opacityOf(tester, 'Fading').opacity, greaterThan(held));

      // To the next slide and back: from the start again.
      await h.wait(tester, const Duration(seconds: 1));
      expect(opacityOf(tester, 'Fading').opacity, 1);
      final right = tester.getTopRight(viewer) + const Offset(-40, 300);
      final left = tester.getTopLeft(viewer) + const Offset(40, 300);
      await tester.tapAt(right);
      await h.settle(tester);
      expect(find.text('Second'), findsOneWidget);
      await tester.tapAt(left);
      await tester.pump();
      expect(opacityOf(tester, 'Fading').opacity, 0);
      await h.tapCross(tester);
    });

    testWidgets('a poll card appears too, from the left', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'poll',
              'poll_type': 'nps',
              'y_offset': 40,
              'animation': 'slide_right',
              'animation_delay': 2000,
              'poll': <String, dynamic>{'code': 'c', 'question': 'Rate us'},
            },
          ]),
        ]),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      expect(opacityOf(tester, 'Rate us').opacity, 0);
      expect(shiftOf(tester, 'Rate us'), const Offset(-32, 0));
      await h.wait(tester, const Duration(milliseconds: 2600));
      expect(opacityOf(tester, 'Rate us').opacity, 1);
      expect(shiftOf(tester, 'Rate us'), Offset.zero);
      await h.tapCross(tester);
    });

    testWidgets('reduced motion: the elements are shown at once', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _text('Moving', <String, dynamic>{
              'animation': 'zoom',
              'animation_delay': 2000,
            }),
            _button('Buy', <String, dynamic>{'animation': 'slide_right'}),
          ]),
        ]),
      );
      await h.bar(tester);
      await tester.tap(find.text('Story 5'));
      await tester.pump();
      await tester.pump();
      expect(
        find.ancestor(of: find.text('Moving'), matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(
        find.ancestor(of: find.text('Buy'), matching: find.byType(Opacity)),
        findsNothing,
      );
      await h.settle(tester);
      await h.tapCross(tester);
    });

    testWidgets('a button: zoom, not tappable before it starts; its radius and '
        'border', (tester) async {
      h.stories.add(
        harnessStory(5, <Map<String, dynamic>>[
          _slide('101', <Map<String, dynamic>>[
            _button('Buy', <String, dynamic>{
              'animation': 'zoom',
              'animation_delay': 1000,
              'animation_duration': 200,
              'border_radius': 12,
              'border_width': 2,
              'border_color': '#ffffff',
            }),
            _button('Plain'),
          ]),
        ]),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');

      expect(opacityOf(tester, 'Buy').opacity, 0);
      final ignoring = tester.widget<IgnorePointer>(
        find
            .ancestor(
              of: find.text('Buy'),
              matching: find.byType(IgnorePointer),
            )
            .first,
      );
      expect(ignoring.ignoring, isTrue);
      final scale = tester
          .widget<Transform>(
            find
                .ancestor(
                  of: find.text('Buy'),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform
          .storage[0];
      expect(scale, closeTo(0.8, 1e-6));

      await h.wait(tester, const Duration(milliseconds: 1300));
      expect(opacityOf(tester, 'Buy').opacity, 1);

      final buy = tester.widget<PersonalizationButton>(
        find.ancestor(
          of: find.text('Buy'),
          matching: find.byType(PersonalizationButton),
        ),
      );
      expect(buy.borderRadius, 12);
      expect(buy.border, const BorderSide(color: Color(0xFFFFFFFF), width: 2));
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byWidget(buy),
          matching: find.byType(Container),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(12));
      final frame = box.foregroundDecoration! as BoxDecoration;
      expect(
        frame.border,
        Border.all(color: const Color(0xFFFFFFFF), width: 2),
      );

      final plain = tester.widget<PersonalizationButton>(
        find.ancestor(
          of: find.text('Plain'),
          matching: find.byType(PersonalizationButton),
        ),
      );
      expect(plain.borderRadius, isNull);
      expect(plain.border, isNull);
      // The border is inside: the buttons are of the same height.
      expect(
        tester.getSize(find.byWidget(buy)).height,
        tester.getSize(find.byWidget(plain)).height,
      );
      await h.tapCross(tester);
    });
  });
}
