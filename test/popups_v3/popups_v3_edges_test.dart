import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_design.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_edge.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_elements.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_host.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_texts.dart';

import 'harness.dart';
import 'popups_v3_render_test.dart' show RecordingActions;

/// Попап [layout] с одним текстом [text] и кнопкой-крестиком «Закрыть».
Map<String, Object?> _popup(
  int id,
  String layout, {
  String? placement,
  Map<String, Object?> frameStyle = const <String, Object?>{},
  String text = 'Привет',
  String trigger = 'manual',
}) => <String, Object?>{
  'id': id,
  'layout': layout,
  'placement': placement,
  'trigger_type': trigger,
  'frequency': 'every_page',
  'target_screens': <String>[],
  'design': <String, Object?>{
    'frameStyle': frameStyle,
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
        'id': 'text',
        'type': 'text',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{'message': text},
      },
      <String, Object?>{
        'id': 'close',
        'type': 'button',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{
          'buttonText': 'Закрыть $id',
          'buttonAction': 'close',
        },
      },
    ],
  },
};

PopupV3Frame _frame(String layout, [Map<String, Object?>? frameStyle]) =>
    PopupV3Design.parse(
      _popup(
            1,
            layout,
            frameStyle: frameStyle ?? const <String, Object?>{},
          )['design']
          as Map<String, Object?>,
      layout: PopupV3Layout.parse(layout)!,
      types: popupV3ElementBuilders.keys.toSet(),
    ).frame;

/// Часы виджет-тестов: время идёт по `pump`.
class _BindingClock implements PopupsV3Clock {
  _BindingClock(this.tester);

  final WidgetTester tester;

  @override
  DateTime now() => tester.binding.clock.now();

  @override
  Timer timer(Duration delay, void Function() callback) =>
      Timer(delay, callback);
}

void main() {
  group('model', () {
    test('placement: the sheet is always at the bottom, the toast — top or '
        'bottom (bottom by default)', () {
      PopupV3 parse(String layout, String? placement) =>
          PopupV3.tryParse(_popup(1, layout, placement: placement))!;
      expect(parse('bottom_sheet', 'top').placement, PopupV3Placement.bottom);
      expect(parse('bottom_sheet', null).layout, PopupV3Layout.bottomSheet);
      expect(parse('toast', 'top').placement, PopupV3Placement.top);
      expect(parse('toast', 'bottom').placement, PopupV3Placement.bottom);
      expect(parse('toast', 'center').placement, PopupV3Placement.bottom);
      expect(parse('toast', null).isEdge, isTrue);
      expect(parse('modal', null).isEdge, isFalse);
    });

    test('an unknown layout is still skipped', () {
      final skipped = <Object?, String>{};
      expect(
        PopupV3.tryParse(
          _popup(1, 'snackbar'),
          onSkip: (id, reason) => skipped[id] = reason,
        ),
        isNull,
      );
      expect(skipped[1], contains('unknown layout'));
    });

    test('slots: the sheet takes the modal slot, the toast — its own', () {
      expect(
        PopupsV3Slots.of(PopupV3.tryParse(_popup(1, 'bottom_sheet'))!),
        PopupsV3Slots.modal,
      );
      expect(
        PopupsV3Slots.of(PopupV3.tryParse(_popup(1, 'toast'))!),
        PopupsV3Slots.toast,
      );
    });
  });

  group('frame', () {
    test('bottom sheet defaults: 100 % not wider than 640, radius 16, no '
        'border, offsetY 0, overlay and lock on', () {
      final frame = _frame('bottom_sheet');
      final phone = frame.metrics(const Size(390, 844));
      expect(phone.resolveWidth(390), 390);
      expect(frame.metrics(const Size(1024, 768)).resolveWidth(1024), 640);
      expect(phone.radius, 16);
      expect(frame.borderWidth, 0);
      expect(frame.offsetY, 0);
      expect(frame.overlay.enabled, isTrue);
      expect(frame.blocksBackground, isTrue);
      expect(frame.autoHideSeconds, 0);
    });

    test('explicit overlayEnabled / lockBackgroundScroll win', () {
      final open = _frame('bottom_sheet', <String, Object?>{
        'overlayEnabled': false,
        'lockBackgroundScroll': false,
      });
      expect(open.overlay.enabled, isFalse);
      expect(open.blocksBackground, isFalse);
      final locked = _frame('toast', <String, Object?>{
        'lockBackgroundScroll': true,
      });
      expect(locked.overlay.enabled, isFalse);
      expect(locked.blocksBackground, isTrue);
    });

    test('toast defaults: 360 px, not wider than the screen − 32, radius 12, '
        'padding 16, offsetY 20, no overlay', () {
      final frame = _frame('toast');
      expect(frame.metrics(const Size(390, 844)).resolveWidth(390), 358);
      expect(frame.metrics(const Size(800, 600)).resolveWidth(800), 360);
      final metrics = frame.metrics(const Size(390, 844));
      expect(metrics.radius, 12);
      expect(metrics.padding, 16);
      expect(frame.offsetY, 20);
      expect(frame.overlay.enabled, isFalse);
      expect(frame.blocksBackground, isFalse);
    });

    test('the design frame wins over the defaults', () {
      final frame = _frame('toast', <String, Object?>{
        'width': 300,
        'widthMode': 'px',
        'borderRadius': 4,
        'padding': 8,
        'offsetY': 0,
      });
      final metrics = frame.metrics(const Size(390, 844));
      expect(metrics.resolveWidth(390), 300);
      expect(metrics.radius, 4);
      expect(metrics.padding, 8);
      expect(frame.offsetY, 0);
    });

    test('autoHideSeconds: missing or null — 5, 0 — never, 0–60', () {
      int seconds(Object? value, {bool present = true}) => _frame(
        'toast',
        present
            ? <String, Object?>{'autoHideSeconds': value}
            : <String, Object?>{},
      ).autoHideSeconds;
      expect(seconds(null, present: false), 5);
      expect(seconds(null), 5);
      expect(seconds(0), 0);
      expect(seconds(12), 12);
      expect(seconds('7'), 7);
      expect(seconds(2.9), 2);
      expect(seconds(90), 60);
      expect(seconds(-3), 0);
    });
  });

  group('swipe', () {
    test('closes past min(80, a quarter of the height) or when fast', () {
      expect(popupV3SwipeCloses(81, 400, 1000), isTrue);
      expect(popupV3SwipeCloses(79, 400, 1000), isFalse);
      // Рамка 200: порог 50.
      expect(popupV3SwipeCloses(51, 200, 1000), isTrue);
      expect(popupV3SwipeCloses(49, 200, 1000), isFalse);
      // Быстрый: больше 30 и быстрее 0,5 pt/мс.
      expect(popupV3SwipeCloses(31, 400, 50), isTrue);
      expect(popupV3SwipeCloses(31, 400, 100), isFalse);
      expect(popupV3SwipeCloses(29, 400, 1), isFalse);
      // Без высоты — 80.
      expect(popupV3SwipeCloses(79, 0, 1000), isFalse);
    });

    test('the axis is fixed by the first move past 8', () {
      expect(popupV3GestureAxis(const Offset(5, -7)), isNull);
      expect(popupV3GestureAxis(const Offset(12, 4)), Axis.horizontal);
      expect(popupV3GestureAxis(const Offset(-3, 9)), Axis.vertical);
    });

    test('scrolled content: down at the start, up at the end', () {
      ScrollMetrics metrics(double pixels, double max) => FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: max,
        pixels: pixels,
        viewportDimension: 300,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );
      expect(popupV3ScrollAtEdge(null, down: true), isTrue);
      expect(popupV3ScrollAtEdge(metrics(0, 0), down: false), isTrue);
      expect(popupV3ScrollAtEdge(metrics(0, 200), down: true), isTrue);
      expect(popupV3ScrollAtEdge(metrics(10, 200), down: true), isFalse);
      expect(popupV3ScrollAtEdge(metrics(10, 200), down: false), isFalse);
      expect(popupV3ScrollAtEdge(metrics(200, 200), down: false), isTrue);
    });
  });

  group('auto hide', () {
    test('hides after the seconds; touch and focus pause it, then the rest '
        'runs', () {
      final clock = FakeClock();
      var hidden = 0;
      final timer = PopupV3AutoHide(
        seconds: 5,
        clock: clock,
        onHide: () => hidden++,
      )..start();
      clock.advance(const Duration(seconds: 2));
      timer.pause(#touch);
      timer.pause(#focus);
      clock.advance(const Duration(seconds: 30));
      expect(hidden, 0);
      expect(timer.remaining, const Duration(seconds: 3));
      timer.resume(#touch);
      clock.advance(const Duration(seconds: 30));
      expect(hidden, 0, reason: 'the focus still holds it');
      timer.resume(#focus);
      clock.advance(const Duration(milliseconds: 2999));
      expect(hidden, 0);
      clock.advance(const Duration(milliseconds: 1));
      expect(hidden, 1);
      expect(timer.done, isTrue);
    });

    test('0 never hides; stop cancels', () {
      final clock = FakeClock();
      var hidden = 0;
      PopupV3AutoHide(seconds: 0, clock: clock, onHide: () => hidden++).start();
      final stopped = PopupV3AutoHide(
        seconds: 1,
        clock: clock,
        onHide: () => hidden++,
      )..start();
      stopped.stop();
      clock.advance(const Duration(minutes: 5));
      expect(hidden, 0);
    });

    test('the spoken text of the toast: texts and buttons without markup', () {
      final design = PopupV3Design.parse(
        _popup(1, 'toast', text: '**Скидка** 10%')['design']
            as Map<String, Object?>,
        layout: PopupV3Layout.toast,
        types: popupV3ElementBuilders.keys.toSet(),
      );
      expect(popupV3SpokenText(design), 'Скидка 10%\nЗакрыть 1');
    });
  });

  group('engine slots', () {
    setUp(PopupsV3Slots.reset);
    tearDown(PopupsV3Slots.reset);

    test('the sheet waits for the modal; the toast does not; the second toast '
        'waits for the first', () async {
      final harness = EngineHarness(
        server: FakeServer(
          popups: <Map<String, Object?>>[
            _popup(1, 'modal', trigger: 'app_start'),
            _popup(2, 'bottom_sheet', trigger: 'app_start'),
            _popup(3, 'toast', trigger: 'app_start'),
            _popup(4, 'toast', placement: 'top', trigger: 'app_start'),
          ],
        ),
      );
      await harness.engine.start();
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1, 3]);
      expect(harness.engine.queuedIds, unorderedEquals(<int>[2, 4]));
      harness.presenter.close(3);
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1, 3, 4]);
      harness.presenter.close(1);
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1, 3, 4, 2]);
      expect(
        harness.server.events,
        containsAll(<String>['3:close', '1:close']),
      );
    });

    test(
      'an old in-app popup on screen holds the sheet, not the toast',
      () async {
        var legacy = true;
        PopupsV3Slots.legacyModal = () => legacy;
        final harness = EngineHarness(
          server: FakeServer(
            popups: <Map<String, Object?>>[
              _popup(2, 'bottom_sheet', trigger: 'app_start'),
              _popup(3, 'toast', trigger: 'app_start'),
            ],
          ),
        );
        await harness.engine.start();
        await pumpEventQueue();
        expect(harness.presenter.shown, <int>[3]);
        legacy = false;
        PopupsV3Slots.notify();
        await pumpEventQueue();
        expect(harness.presenter.shown, <int>[3, 2]);
      },
    );
  });

  group('host', () {
    late List<String> taps;

    Future<void> app(WidgetTester tester) async {
      taps = <String>[];
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => taps.add('app'),
                child: const Text('App button'),
              ),
            ),
          ),
        ),
      );
    }

    Future<({PopupV3Shown shown, RecordingActions actions, List<bool> closed})>
    present(
      WidgetTester tester,
      Map<String, Object?> json, {
      PopupV3Host? host,
    }) async {
      final actions = RecordingActions();
      final shown =
          await (host ??
                      PopupV3Host(
                        texts: PopupV3Texts.ru,
                        clock: _BindingClock(tester),
                      ))
                  .present(
                    PopupV3.tryParse(json)!,
                    const <String, String>{},
                    actions,
                  )
              as PopupV3Shown;
      final closed = <bool>[];
      unawaited(shown.closed.then((_) => closed.add(true)));
      await tester.pumpAndSettle();
      return (shown: shown, actions: actions, closed: closed);
    }

    testWidgets('toast: the app stays tappable; hides itself after 5 s with '
        'close', (tester) async {
      await app(tester);
      final toast = await present(tester, _popup(3, 'toast', text: 'Тост'));
      expect(find.text('Тост'), findsOneWidget);
      await tester.tap(find.text('App button'));
      expect(taps, <String>['app']);
      await tester.pump(const Duration(milliseconds: 4900));
      expect(find.text('Тост'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsNothing);
      expect(toast.actions.events, <String>['close']);
      expect(toast.closed, <bool>[true]);
    });

    testWidgets('toast: a finger on it pauses the timer, then the rest runs', (
      tester,
    ) async {
      await app(tester);
      final toast = await present(tester, _popup(3, 'toast', text: 'Тост'));
      await tester.pump(const Duration(seconds: 2));
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Тост')),
      );
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Тост'), findsOneWidget);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('Тост'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsNothing);
      expect(toast.actions.events, <String>['close']);
    });

    testWidgets('toast: autoHideSeconds 0 never hides; a swipe to its edge '
        '(top — up) closes, the other way does not', (tester) async {
      await app(tester);
      final toast = await present(
        tester,
        _popup(
          4,
          'toast',
          placement: 'top',
          text: 'Тост',
          frameStyle: const <String, Object?>{'autoHideSeconds': 0},
        ),
      );
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('Тост'), findsOneWidget);
      await tester.timedDrag(
        find.text('Тост'),
        const Offset(0, 120),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsOneWidget);
      expect(toast.actions.events, isEmpty);
      await tester.timedDrag(
        find.text('Тост'),
        const Offset(0, -120),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsNothing);
      expect(toast.actions.events, <String>['close']);
    });

    testWidgets('toast over a modal shown before it; back closes the toast '
        'first, then the modal', (tester) async {
      await app(tester);
      final host = PopupV3Host(
        texts: PopupV3Texts.ru,
        clock: _BindingClock(tester),
      );
      final modal = await present(
        tester,
        _popup(1, 'modal', text: 'Окно'),
        host: host,
      );
      final toast = await present(
        tester,
        _popup(
          3,
          'toast',
          placement: 'top',
          text: 'Тост',
          frameStyle: const <String, Object?>{'autoHideSeconds': 0},
        ),
        host: host,
      );
      // Тост виден и нажимается поверх затемнения окна.
      await tester.tap(find.text('Закрыть 3'), warnIfMissed: true);
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsNothing);
      expect(toast.actions.events, <String>['close']);
      expect(find.text('Окно'), findsOneWidget);
      final second = await present(
        tester,
        _popup(
          5,
          'toast',
          text: 'Второй',
          frameStyle: const <String, Object?>{'autoHideSeconds': 0},
        ),
        host: host,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Второй'), findsNothing);
      expect(second.actions.events, <String>['close']);
      expect(find.text('Окно'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Окно'), findsNothing);
      expect(modal.actions.events, <String>['close']);
    });

    testWidgets('a modal shown after the toast lies under it', (tester) async {
      await app(tester);
      final host = PopupV3Host(
        texts: PopupV3Texts.ru,
        clock: _BindingClock(tester),
      );
      await present(
        tester,
        _popup(
          3,
          'toast',
          text: 'Тост',
          frameStyle: const <String, Object?>{'autoHideSeconds': 0},
        ),
        host: host,
      );
      final modal = await present(
        tester,
        _popup(1, 'modal', text: 'Окно'),
        host: host,
      );
      final hit = tester.hitTestOnBinding(tester.getCenter(find.text('Тост')));
      expect(
        hit.path.any(
          (entry) => entry.target == tester.renderObject(find.text('Тост')),
        ),
        isTrue,
      );
      modal.shown.dismiss();
      await tester.pumpAndSettle();
      expect(find.text('Тост'), findsOneWidget);
    });

    testWidgets('bottom sheet: the dim blocks the app, a tap on it closes with '
        'close', (tester) async {
      await app(tester);
      final sheet = await present(
        tester,
        _popup(2, 'bottom_sheet', text: 'Лист'),
      );
      expect(find.text('Лист'), findsOneWidget);
      // У низа экрана.
      expect(
        tester.getBottomLeft(find.byType(Container).first).dy,
        closeTo(844, 0.5),
      );
      await tester.tapAt(const Offset(195, 300));
      await tester.pumpAndSettle();
      expect(taps, isEmpty);
      expect(find.text('Лист'), findsNothing);
      expect(sheet.actions.events, <String>['close']);
    });

    testWidgets('bottom sheet: a slow short drag springs back, a long one and '
        'a fast one close; up does nothing', (tester) async {
      await app(tester);
      const frame = <String, Object?>{'height': 400, 'heightMode': 'px'};
      final sheet = await present(
        tester,
        _popup(2, 'bottom_sheet', text: 'Лист', frameStyle: frame),
      );
      final top = tester.getTopLeft(find.text('Лист')).dy;
      await tester.timedDrag(
        find.text('Лист'),
        const Offset(0, 60),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Лист')).dy, closeTo(top, 0.5));
      await tester.timedDrag(
        find.text('Лист'),
        const Offset(0, -150),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Лист'), findsOneWidget);
      expect(sheet.actions.events, isEmpty);
      await tester.timedDrag(
        find.text('Лист'),
        const Offset(0, 100),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(find.text('Лист'), findsNothing);
      expect(sheet.actions.events, <String>['close']);

      final fast = await present(
        tester,
        _popup(6, 'bottom_sheet', text: 'Быстрый', frameStyle: frame),
      );
      await tester.timedDrag(
        find.text('Быстрый'),
        const Offset(0, 50),
        const Duration(milliseconds: 50),
      );
      await tester.pumpAndSettle();
      expect(find.text('Быстрый'), findsNothing);
      expect(fast.actions.events, <String>['close']);
    });

    testWidgets('bottom sheet: a drag that starts in a text field does not '
        'close', (tester) async {
      await app(tester);
      final json = _popup(
        2,
        'bottom_sheet',
        frameStyle: const <String, Object?>{'height': 400, 'heightMode': 'px'},
      );
      ((json['design'] as Map<String, Object?>)['elements'] as List)
          .add(<String, Object?>{
            'id': 'email',
            'type': 'emailCollector',
            'rowId': 'row-1',
            'partIndex': 0,
            'style': <String, Object?>{},
          });
      final sheet = await present(tester, json);
      await tester.timedDrag(
        find.byType(EditableText),
        const Offset(0, 150),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('Привет'), findsOneWidget);
      expect(sheet.actions.events, isEmpty);
      sheet.shown.dismiss();
      await tester.pumpAndSettle();
    });

    testWidgets('bottom sheet without overlay and lock: the app stays '
        'tappable, back closes it', (tester) async {
      await app(tester);
      final sheet = await present(
        tester,
        _popup(
          2,
          'bottom_sheet',
          text: 'Лист',
          frameStyle: const <String, Object?>{
            'overlayEnabled': false,
            'lockBackgroundScroll': false,
          },
        ),
      );
      await tester.tap(find.text('App button'));
      expect(taps, <String>['app']);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Лист'), findsNothing);
      expect(sheet.actions.events, <String>['close']);
    });

    testWidgets('bottom sheet with overlay: back closes it', (tester) async {
      await app(tester);
      final sheet = await present(
        tester,
        _popup(2, 'bottom_sheet', text: 'Лист'),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Лист'), findsNothing);
      expect(sheet.actions.events, <String>['close']);
    });

    testWidgets('reduce motion: no slide-in', (tester) async {
      await app(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pump();
      final actions = RecordingActions();
      await PopupV3Host(texts: PopupV3Texts.ru).present(
        PopupV3.tryParse(_popup(2, 'bottom_sheet', text: 'Лист'))!,
        const <String, String>{},
        actions,
      );
      await tester.pump();
      final slide = tester.widget<SlideTransition>(
        find.ancestor(
          of: find.text('Лист'),
          matching: find.byType(SlideTransition),
        ),
      );
      expect(slide.position.value, Offset.zero);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Лист'), findsNothing);
      expect(actions.events, <String>['close']);
    });

    testWidgets('toast: a live region for screen readers; the sheet with '
        'overlay names a route', (tester) async {
      await app(tester);
      final semantics = tester.ensureSemantics();
      final toast = await present(
        tester,
        _popup(
          3,
          'toast',
          text: 'Тост',
          frameStyle: const <String, Object?>{'autoHideSeconds': 0},
        ),
      );
      expect(
        find.ancestor(
          of: find.text('Тост'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.liveRegion == true,
          ),
        ),
        findsOneWidget,
      );
      toast.shown.dismiss();
      await tester.pumpAndSettle();
      final sheet = await present(
        tester,
        _popup(2, 'bottom_sheet', text: 'Лист'),
      );
      expect(
        find.ancestor(
          of: find.text('Лист'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.scopesRoute == true,
          ),
        ),
        findsWidgets,
      );
      sheet.shown.dismiss();
      await tester.pumpAndSettle();
      semantics.dispose();
    });
  });
}
