import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_carousel.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_design.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_elements.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_host.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_texts.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_view.dart';

import 'popups_v3_render_test.dart' show RecordingActions;

const List<Map<String, Object?>> _three = <Map<String, Object?>>[
  <String, Object?>{
    'message': 'Один',
    'buttonText': 'Далее',
    'buttonAction': 'next',
  },
  <String, Object?>{
    'message': 'Два',
    'linkHref': 'https://example.com/two',
    'buttonText': 'Купить',
  },
  <String, Object?>{
    'message': 'Три',
    'buttonText': 'Готово',
    'buttonAction': 'close',
  },
];

/// Попап с каруселью [style] (макет [layout]).
Map<String, Object?> _popup(
  Map<String, Object?> style, {
  String layout = 'modal',
  Map<String, Object?> variables = const <String, Object?>{},
}) => <String, Object?>{
  'id': 71,
  'layout': layout,
  'trigger_type': 'manual',
  'design': <String, Object?>{
    'frameStyle': <String, Object?>{'padding': 0},
    'variables': variables,
    'rows': <Object?>[
      <String, Object?>{
        'id': 'row-1',
        'columns': <int>[100],
        'cells': <Object?>[<String, Object?>{}],
        'gap': 8,
        'minHeight': 0,
      },
    ],
    'elements': <Object?>[
      <String, Object?>{
        'id': 'e1',
        'type': 'slide',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': style,
      },
    ],
  },
};

PopupV3Design _design(Map<String, Object?> popup) => PopupV3Design.parse(
  popup['design'] as Map<String, Object?>,
  layout: PopupV3Layout.parse(popup['layout'])!,
  types: popupV3ElementBuilders.keys.toSet(),
  platform: TargetPlatform.android,
);

PopupV3Element _element(Map<String, Object?> style) =>
    _design(_popup(style)).element('e1')!;

Future<({RecordingActions actions, List<String> closes})> _pump(
  WidgetTester tester,
  Map<String, Object?> style, {
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final actions = RecordingActions();
  final closes = <String>[];
  final popup = _popup(style);
  final design = _design(popup);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: PopupV3Scope(
            design: design,
            actions: actions,
            texts: PopupV3Texts.ru,
            onClose: () => closes.add('close'),
            onDismiss: () => closes.add('dismiss'),
            child: Material(
              type: MaterialType.transparency,
              child: Center(
                child: PopupV3FrameView(
                  design: design,
                  layout: PopupV3Layout.modal,
                  screen: const Size(390, 844),
                  maxWidth: 360,
                  maxHeight: 700,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return (actions: actions, closes: closes);
}

/// Текущий слайд — подпись, которая стоит в окне ленты.
String _current(WidgetTester tester) {
  final left = tester.getTopLeft(find.byType(PopupV3Carousel)).dx;
  final right = tester.getTopRight(find.byType(PopupV3Carousel)).dx;
  for (final text in <String>['Один', 'Два', 'Три']) {
    final x = tester.getCenter(find.text(text)).dx;
    if (x > left && x < right) return text;
  }
  return '';
}

double _dotWidth(WidgetTester tester, int index) => tester
    .getSize(
      find.descendant(
        of: find.byKey(ValueKey<String>('popup-v3-carousel-dot-$index')),
        matching: find.byType(AnimatedContainer),
      ),
    )
    .width;

void main() {
  group('model', () {
    test('safe links: no javascript, data, vbscript, file', () {
      expect(popupV3CarouselLink('https://a.ru'), 'https://a.ru');
      expect(popupV3CarouselLink('mailto:a@b.ru'), 'mailto:a@b.ru');
      expect(popupV3CarouselLink('tel:+7900'), 'tel:+7900');
      expect(popupV3CarouselLink('myapp://sale'), 'myapp://sale');
      expect(popupV3CarouselLink('/sale'), '/sale');
      expect(popupV3CarouselLink('javascript:alert(1)'), isNull);
      expect(popupV3CarouselLink(' Java\tScript:alert(1)'), isNull);
      expect(popupV3CarouselLink('data:text/html,x'), isNull);
      expect(popupV3CarouselLink('VBScript:x'), isNull);
      expect(popupV3CarouselLink('file:///etc/passwd'), isNull);
      expect(popupV3CarouselLink('  '), isNull);
    });

    test('slides: objects only, at most 12, in order; buttons and links', () {
      final element = _element(<String, Object?>{
        'slides': <Object?>[
          'junk',
          <String, Object?>{
            'imageUrl': 'https://cdn/1.png',
            'imageAlt': 'Первый',
            'message': ' Подпись ',
            'linkHref': '{{sale}}',
            'buttonText': 'Купить',
            'buttonHref': 'javascript:alert(1)',
          },
          <String, Object?>{'buttonText': 'Купить'},
          <String, Object?>{
            'imageUrl': 'ftp://x',
            'buttonText': 'Далее',
            'buttonAction': 'next',
            'buttonHref': 'https://ignored',
          },
          <String, Object?>{'buttonText': ' ', 'buttonAction': 'close'},
          <String, Object?>{'buttonText': 'Ок', 'buttonAction': 'jump'},
          for (var i = 0; i < 20; i++) <String, Object?>{'message': '$i'},
        ],
      });
      final slides = popupV3CarouselSlides(
        element,
        PopupV3Variables(
          statics: const <String, String>{
            'sale': 'https://shop/sale',
            'sale_android': 'shop://sale',
          },
          platform: TargetPlatform.android,
        ),
      );
      expect(slides, hasLength(12));
      final first = slides.first;
      expect(first.imageUrl, 'https://cdn/1.png');
      expect(first.imageAlt, 'Первый');
      expect(first.message, 'Подпись');
      // Платформенная ссылка из переменных; небезопасный buttonHref → ссылка слайда.
      expect(first.linkHref, 'shop://sale');
      expect(first.button?.action, PopupV3SlideAction.link);
      expect(first.button?.href, 'shop://sale');
      // Кнопка-ссылка без адреса не выводится.
      expect(slides[1].button, isNull);
      expect(slides[2].imageUrl, isNull);
      expect(slides[2].button?.action, PopupV3SlideAction.next);
      expect(slides[2].button?.href, isNull);
      // Пустой текст — без кнопки.
      expect(slides[3].button, isNull);
      // Неизвестное действие — ссылка; адреса нет — без кнопки.
      expect(slides[4].button, isNull);
    });

    test(
      'defaults of the compiler; the box is transparent without padding',
      () {
        final element = _element(const <String, Object?>{
          'slides': <Object?>[],
        });
        expect(element.number('slideHeight', 0), 220);
        expect(element.number('slideIntervalMs', 0), 4000);
        expect(element.value('slideAutoplay'), isTrue);
        expect(element.color('bgColor', '#000000'), const Color(0xff0f172a));
        expect(
          element.color('slideButtonTextColor', '#000000'),
          const Color(0xff0f172a),
        );
        expect(element.stretch, isTrue);
        expect(element.box.background, const Color(0x00000000));
        expect(element.box.paddingX, 0);
        expect(element.link(PopupV3Variables()), isNull);
      },
    );

    test('moves: arrows and auto wrap, swipe and next stop at the edges, any '
        'manual move stops autoplay', () {
      var state = popupV3CarouselInitial(true, 3);
      expect(state, (index: 0, autoplay: true));
      expect(popupV3CarouselInitial(true, 1).autoplay, isFalse);
      state = popupV3CarouselReduce(state, const PopupV3CarouselAuto(), 3);
      state = popupV3CarouselReduce(state, const PopupV3CarouselAuto(), 3);
      expect(state, (index: 2, autoplay: true));
      state = popupV3CarouselReduce(state, const PopupV3CarouselAuto(), 3);
      expect(state, (index: 0, autoplay: true));
      expect(popupV3CarouselReduce(state, const PopupV3CarouselArrow(-1), 3), (
        index: 2,
        autoplay: false,
      ));
      expect(
        popupV3CarouselReduce(state, const PopupV3CarouselSwipeMove(-1), 3),
        state,
      );
      expect(
        popupV3CarouselReduce(state, const PopupV3CarouselSwipeMove(1), 3),
        (index: 1, autoplay: false),
      );
      expect(popupV3CarouselReduce(state, const PopupV3CarouselDot(9), 3), (
        index: 2,
        autoplay: false,
      ));
      const last = (index: 2, autoplay: true);
      expect(popupV3CarouselReduce(last, const PopupV3CarouselNext(), 3), last);
      expect(
        popupV3CarouselReduce(last, const PopupV3CarouselSwipeMove(1), 3),
        last,
      );
      const stopped = (index: 1, autoplay: false);
      expect(
        popupV3CarouselReduce(stopped, const PopupV3CarouselAuto(), 3),
        stopped,
      );
    });

    test('swipe: more than 40 and more than vertical', () {
      expect(popupV3CarouselSwipeStep(-41, 10), 1);
      expect(popupV3CarouselSwipeStep(41, 10), -1);
      expect(popupV3CarouselSwipeStep(-40, 0), 0);
      expect(popupV3CarouselSwipeStep(-50, 60), 0);
    });
  });

  group('widget', () {
    testWidgets('arrows, dots and swipe switch slides without click; the '
        'active dot is wider', (tester) async {
      final result = await _pump(tester, <String, Object?>{
        'slides': _three,
        'slideAutoplay': false,
      });
      expect(_current(tester), 'Один');
      expect(_dotWidth(tester, 0), 16);
      expect(_dotWidth(tester, 1), 8);
      await tester.tap(find.bySemanticsLabel('Предыдущий слайд'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Три');
      await tester.tap(find.bySemanticsLabel('Следующий слайд'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Один');
      await tester.tap(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-1')),
      );
      await tester.pumpAndSettle();
      expect(_current(tester), 'Два');
      expect(_dotWidth(tester, 1), 16);
      await tester.drag(find.byType(PopupV3Carousel), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Три');
      // На последнем свайп дальше не листает.
      await tester.drag(find.byType(PopupV3Carousel), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Три');
      await tester.drag(find.byType(PopupV3Carousel), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Два');
      expect(result.actions.events, isEmpty);
      expect(result.actions.links, isEmpty);
    });

    testWidgets('right to left: the first slide is on screen, the next one '
        'comes from the left by a swipe to the right, "previous" is on the '
        'right', (tester) async {
      await _pump(tester, <String, Object?>{
        'slides': _three,
        'slideAutoplay': false,
      }, direction: TextDirection.rtl);
      final carousel = tester.getRect(find.byType(PopupV3Carousel));
      expect(_current(tester), 'Один');
      expect(
        tester.getCenter(find.bySemanticsLabel('Предыдущий слайд')).dx,
        greaterThan(carousel.center.dx),
      );
      expect(
        tester.getCenter(find.bySemanticsLabel('Следующий слайд')).dx,
        lessThan(carousel.center.dx),
      );
      await tester.drag(find.byType(PopupV3Carousel), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Два');
      // The first slide is to the right of the second one now.
      expect(
        tester.getCenter(find.text('Один')).dx,
        greaterThan(carousel.right),
      );
      await tester.tap(find.bySemanticsLabel('Следующий слайд'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Три');
      await tester.drag(find.byType(PopupV3Carousel), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Два');
      await tester.tap(find.bySemanticsLabel('Предыдущий слайд'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Один');
    });

    testWidgets('autoplay goes around by the interval and stops after a '
        'manual move; the timer goes with the popup', (tester) async {
      await _pump(tester, <String, Object?>{
        'slides': _three,
        'slideIntervalMs': 500,
      });
      // Не меньше 1000.
      await tester.pump(const Duration(milliseconds: 999));
      expect(_current(tester), 'Один');
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_current(tester), 'Два');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_current(tester), 'Три');
      // По кругу.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_current(tester), 'Один');
      await tester.tap(find.text('Далее'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_current(tester), 'Два');
      await tester.pump(const Duration(seconds: 5));
      expect(_current(tester), 'Два');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('closing the popup stops autoplay', (tester) async {
      await _pump(tester, <String, Object?>{'slides': _three});
      await tester.pumpWidget(const SizedBox());
      // Таймер снят: тест не оставляет висящих таймеров.
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('link slide and link button: click and the link; next on the '
        'last does nothing; close closes', (tester) async {
      final result = await _pump(tester, <String, Object?>{
        'slides': _three,
        'slideAutoplay': false,
      });
      await tester.tap(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Два'));
      await tester.tap(find.text('Купить'));
      expect(result.actions.events, <String>['click', 'click']);
      expect(result.actions.links, <String>[
        'https://example.com/two',
        'https://example.com/two',
      ]);
      await tester.tap(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-2')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Готово'));
      expect(result.closes, <String>['close']);
      expect(result.actions.events, <String>['click', 'click']);
    });

    testWidgets('«Next» on the last slide does nothing', (tester) async {
      final result = await _pump(tester, <String, Object?>{
        'slideAutoplay': false,
        'slides': <Object?>[
          <String, Object?>{'message': 'Один'},
          <String, Object?>{
            'message': 'Два',
            'buttonText': 'Далее',
            'buttonAction': 'next',
          },
        ],
      });
      await tester.tap(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Далее'));
      await tester.pumpAndSettle();
      expect(_current(tester), 'Два');
      expect(result.actions.events, isEmpty);
    });

    testWidgets('one slide: no arrows, no dots, no autoplay', (tester) async {
      await _pump(tester, <String, Object?>{
        'slides': <Object?>[
          <String, Object?>{'message': 'Один'},
        ],
      });
      expect(find.bySemanticsLabel('Следующий слайд'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-0')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('slideShowArrows / slideShowDots false hide them', (
      tester,
    ) async {
      await _pump(tester, <String, Object?>{
        'slides': _three,
        'slideShowArrows': false,
        'slideShowDots': 'false',
        'slideAutoplay': false,
      });
      expect(find.bySemanticsLabel('Следующий слайд'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('popup-v3-carousel-dot-0')),
        findsNothing,
      );
    });

    test('no slides — the element is not drawn, the popup stays', () {
      final design = _design(_popup(const <String, Object?>{}));
      expect(design.dropped, isEmpty);
      expect(design.element('e1')?.type, 'slide');
    });

    testWidgets('a horizontal swipe on the carousel inside a bottom sheet '
        'does not close the sheet', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('App'))),
      );
      final actions = RecordingActions();
      final shown = await PopupV3Host(texts: PopupV3Texts.ru).present(
        PopupV3.tryParse(
          _popup(<String, Object?>{
            'slides': _three,
            'slideAutoplay': false,
          }, layout: 'bottom_sheet'),
        )!,
        const <String, String>{},
        actions,
      );
      await tester.pumpAndSettle();
      // Влево и чуть вниз: ось — горизонтальная.
      await tester.timedDrag(
        find.byType(PopupV3Carousel),
        const Offset(-150, 40),
        const Duration(milliseconds: 100),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PopupV3Carousel), findsOneWidget);
      expect(_current(tester), 'Два');
      expect(actions.events, isEmpty);
      shown!.dismiss();
      await tester.pumpAndSettle();
    });
  });
}
