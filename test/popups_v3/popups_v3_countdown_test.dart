import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3_countdown.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_design.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_elements.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_texts.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_view.dart';

import 'harness.dart';
import 'popups_v3_render_test.dart' show RecordingActions;

/// 2 дн 5 ч 9 мин 3 с.
const Duration _left = Duration(days: 2, hours: 5, minutes: 9, seconds: 3);

final DateTime _now = DateTime.utc(2026, 12, 9, 12);

PopupV3CountdownConfig _config(Map<String, Object?> style) =>
    PopupV3CountdownConfig.parse(style);

/// Попап с отсчётом [style].
Map<String, Object?> _popup(
  int id,
  Map<String, Object?> style, {
  String layout = 'modal',
  String trigger = 'app_start',
}) => <String, Object?>{
  'id': id,
  'layout': layout,
  'trigger_type': trigger,
  'frequency': 'every_page',
  'target_screens': <String>[],
  if (layout == 'inline') 'banner_group': <String, Object?>{'code': 'home'},
  'design': <String, Object?>{
    'frameStyle': <String, Object?>{},
    'variables': <String, Object?>{'shop': 'Магазин'},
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
        'id': 'cd',
        'type': 'countdown',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': style,
      },
    ],
  },
};

String _iso(DateTime time) => time.toUtc().toIso8601String();

void main() {
  group('model', () {
    test('defaults; the end only from countdownEndsAt', () {
      final config = _config(<String, Object?>{
        'countdownEndAt': '2026-12-31T23:59',
      });
      expect(config.endsAt, isNull);
      expect(config.format, 'dhms');
      expect(config.closeOnEnd, isTrue);
      expect(config.showLabels, isFalse);
      final ends = _config(<String, Object?>{
        'countdownEndsAt': '2026-12-31T20:59:00.000Z',
        'countdownEndAt': '2027-01-01T00:00',
        'countdownFormat': 'weird',
        'countdownCloseOnEnd': false,
      });
      expect(ends.endsAt, DateTime.utc(2026, 12, 31, 20, 59));
      expect(ends.format, 'dhms');
      expect(ends.closeOnEnd, isFalse);
      expect(
        _config(<String, Object?>{'countdownEndsAt': 'junk'}).endsAt,
        isNull,
      );
      expect(
        _config(<String, Object?>{'countdownEndsAt': null}).endsAt,
        isNull,
      );
    });

    test('formats without labels: padded with :, remainders like the site', () {
      String format(String name) => formatPopupV3Countdown(
        _left,
        _config(<String, Object?>{'countdownFormat': name}),
      );
      expect(format('dhms'), '02:05:09:03');
      expect(format('dhm'), '02:05:09');
      expect(format('hms'), '05:09:03');
      expect(format('ms'), '09:03');
      expect(
        formatPopupV3Countdown(
          Duration.zero,
          _config(const <String, Object?>{}),
        ),
        '00:00:00:00',
      );
    });

    test('labels: no zeros, each with its label, an empty label — the number '
        'only', () {
      final labels = <String, Object?>{
        'countdownShowLabels': true,
        'countdownLabelDay': 'дн',
        'countdownLabelHour': 'ч',
        'countdownLabelMinute': 'мин',
        'countdownLabelSecond': 'с',
      };
      expect(
        formatPopupV3Countdown(_left, _config(labels)),
        '2 дн 5 ч 9 мин 3 с',
      );
      expect(
        formatPopupV3Countdown(
          _left,
          _config(<String, Object?>{...labels, 'countdownFormat': 'ms'}),
        ),
        '9 мин 3 с',
      );
      expect(
        formatPopupV3Countdown(
          _left,
          _config(<String, Object?>{
            ...labels,
            'countdownLabelHour': '',
            'countdownFormat': 'hms',
          }),
        ),
        '5 9 мин 3 с',
      );
    });

    test('the template: {{campaign_end}}, appended without it, only the time '
        'when empty, --:--:-- without an end', () {
      final ends = _iso(_now.add(_left));
      String text(Map<String, Object?> style) => popupV3CountdownText(
        _config(<String, Object?>{'countdownEndsAt': ends, ...style}),
        _now,
        (text) => text.replaceAll('{{shop}}', 'Магазин'),
      );
      expect(
        text(<String, Object?>{
          'message': 'До конца {{ campaign_end }} в {{shop}}',
        }),
        'До конца 02:05:09:03 в Магазин',
      );
      expect(
        text(<String, Object?>{'message': 'Успейте'}),
        'Успейте 02:05:09:03',
      );
      expect(text(<String, Object?>{'message': ' '}), '02:05:09:03');
      expect(text(const <String, Object?>{}), '02:05:09:03');
      expect(
        popupV3CountdownText(
          _config(const <String, Object?>{'message': 'Скоро'}),
          _now,
          (text) => text,
        ),
        'Скоро',
      );
      expect(
        popupV3CountdownText(
          _config(const <String, Object?>{}),
          _now,
          (text) => text,
        ),
        popupV3CountdownNone,
      );
      // Шаблон — текст: разметка и HTML не разбираются.
      expect(
        text(<String, Object?>{
          'message': '<b>{{campaign_end}}</b>',
          'countdownLiquidHtml': true,
        }),
        '<b>02:05:09:03</b>',
      );
    });

    test('closes at the end only with countdownCloseOnEnd', () {
      final ends = _iso(_now);
      expect(
        _config(<String, Object?>{'countdownEndsAt': ends}).closes(_now),
        isTrue,
      );
      expect(
        _config(<String, Object?>{
          'countdownEndsAt': ends,
        }).closes(_now.subtract(const Duration(milliseconds: 1))),
        isFalse,
      );
      expect(
        _config(<String, Object?>{
          'countdownEndsAt': ends,
          'countdownCloseOnEnd': false,
        }).closes(_now),
        isFalse,
      );
      expect(_config(const <String, Object?>{}).closes(_now), isFalse);
    });

    test('expired before the show: only with countdownCloseOnEnd', () {
      Map<String, Object?> design(Map<String, Object?> style) =>
          _popup(1, style)['design'] as Map<String, Object?>;
      final past = _iso(_now.subtract(const Duration(seconds: 1)));
      expect(
        popupV3CountdownExpired(
          design(<String, Object?>{'countdownEndsAt': past}),
          _now,
        ),
        isTrue,
      );
      expect(
        popupV3CountdownExpired(
          design(<String, Object?>{
            'countdownEndsAt': past,
            'countdownCloseOnEnd': false,
          }),
          _now,
        ),
        isFalse,
      );
      expect(
        popupV3CountdownExpired(
          design(<String, Object?>{'countdownEndsAt': _iso(_now.add(_left))}),
          _now,
        ),
        isFalse,
      );
      expect(
        popupV3CountdownExpired(design(const <String, Object?>{}), _now),
        isFalse,
      );
    });

    test('the element: defaults like text, a link on the whole element', () {
      final element = PopupV3Design.parse(
        _popup(1, const <String, Object?>{'linkHref': 'https://a.ru'})['design']
            as Map<String, Object?>,
        layout: PopupV3Layout.modal,
        types: popupV3ElementBuilders.keys.toSet(),
      ).element('cd')!;
      expect(element.box.fontSize, 24);
      expect(element.messageAlign, TextAlign.center);
      expect(element.box.background, const Color(0x00000000));
      expect(element.link(PopupV3Variables()), 'https://a.ru');
    });
  });

  group('engine', () {
    setUp(PopupsV3Slots.reset);
    tearDown(PopupsV3Slots.reset);

    test('a popup whose countdown has ended is not shown and sends no show; '
        'without countdownCloseOnEnd it is shown', () async {
      final clock = FakeClock(_now);
      final past = _iso(_now.subtract(const Duration(minutes: 1)));
      final harness = EngineHarness(
        clock: clock,
        server: FakeServer(
          popups: <Map<String, Object?>>[
            _popup(1, <String, Object?>{'countdownEndsAt': past}),
            _popup(2, <String, Object?>{
              'countdownEndsAt': past,
              'countdownCloseOnEnd': false,
            }, layout: 'toast'),
            _popup(3, <String, Object?>{
              'countdownEndsAt': past,
            }, trigger: 'manual'),
          ],
        ),
      );
      await harness.engine.start();
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[2]);
      await harness.engine.show(3);
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[2]);
      expect(harness.server.events, <String>['2:show']);
    });

    test('a running countdown is shown; an ended banner of a group is '
        'skipped', () async {
      final clock = FakeClock(_now);
      final harness = EngineHarness(
        clock: clock,
        server: FakeServer(
          popups: <Map<String, Object?>>[
            _popup(1, <String, Object?>{
              'countdownEndsAt': _iso(_now.add(_left)),
            }),
            _popup(4, <String, Object?>{
              'countdownEndsAt': _iso(_now.add(const Duration(seconds: 5))),
            }, layout: 'inline'),
            _popup(5, <String, Object?>{
              'countdownEndsAt': _iso(
                _now.subtract(const Duration(seconds: 5)),
              ),
            }, layout: 'inline'),
          ],
        ),
      );
      await harness.engine.start();
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1]);
      expect(
        (await harness.engine.bannerGroup('home')).map((popup) => popup.id),
        <int>[4],
      );
      clock.advance(const Duration(seconds: 5));
      expect(await harness.engine.bannerGroup('home'), isEmpty);
    });
  });

  group('widget', () {
    Future<({RecordingActions actions, List<String> closes, FakeClock clock})>
    pump(WidgetTester tester, Map<String, Object?> style) async {
      final clock = FakeClock(_now);
      final actions = RecordingActions();
      final closes = <String>[];
      final popup = _popup(1, style);
      final design = PopupV3Design.parse(
        popup['design'] as Map<String, Object?>,
        layout: PopupV3Layout.modal,
        types: popupV3ElementBuilders.keys.toSet(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PopupV3Scope(
            design: design,
            actions: actions,
            texts: PopupV3Texts.ru,
            onClose: () => closes.add('close'),
            onDismiss: () => closes.add('dismiss'),
            clock: clock,
            child: PopupV3FrameView(
              design: design,
              layout: PopupV3Layout.modal,
              screen: const Size(390, 844),
              maxWidth: 390,
              maxHeight: 700,
            ),
          ),
        ),
      );
      return (actions: actions, closes: closes, clock: clock);
    }

    Future<void> advance(
      WidgetTester tester,
      FakeClock clock,
      Duration by,
    ) async {
      clock.advance(by);
      await tester.pump();
    }

    testWidgets('ticks once a second and closes once at the end', (
      tester,
    ) async {
      final result = await pump(tester, <String, Object?>{
        'countdownEndsAt': _iso(
          _now.add(const Duration(seconds: 2, milliseconds: 500)),
        ),
        'countdownFormat': 'ms',
        'message': 'Осталось {{campaign_end}}',
      });
      expect(find.text('Осталось 00:02'), findsOneWidget);
      // Целые секунды вниз: 2,0 с — ещё «00:02».
      await advance(tester, result.clock, const Duration(milliseconds: 500));
      expect(find.text('Осталось 00:02'), findsOneWidget);
      await advance(tester, result.clock, const Duration(milliseconds: 1));
      expect(find.text('Осталось 00:01'), findsOneWidget);
      await advance(tester, result.clock, const Duration(seconds: 1));
      expect(find.text('Осталось 00:00'), findsOneWidget);
      expect(result.closes, isEmpty);
      await advance(tester, result.clock, const Duration(seconds: 1));
      expect(result.closes, <String>['close']);
      await advance(tester, result.clock, const Duration(seconds: 5));
      expect(result.closes, <String>['close']);
    });

    testWidgets('without countdownCloseOnEnd the zeros stay', (tester) async {
      final result = await pump(tester, <String, Object?>{
        'countdownEndsAt': _iso(_now.add(const Duration(seconds: 1))),
        'countdownCloseOnEnd': false,
        'countdownShowLabels': true,
        'countdownLabelMinute': 'мин',
        'countdownLabelSecond': 'с',
        'countdownFormat': 'ms',
      });
      expect(find.text('0 мин 1 с'), findsOneWidget);
      await advance(tester, result.clock, const Duration(seconds: 3));
      expect(find.text('0 мин 0 с'), findsOneWidget);
      expect(result.closes, isEmpty);
    });

    testWidgets('no end — --:--:--', (tester) async {
      final result = await pump(tester, const <String, Object?>{
        'countdownEndsAt': null,
      });
      expect(find.text('--:--:--'), findsOneWidget);
      await advance(tester, result.clock, const Duration(minutes: 1));
      expect(result.closes, isEmpty);
    });

    testWidgets(
      'in the background the timer stops; back — recounted and closed '
      'if it ended',
      (tester) async {
        final result = await pump(tester, <String, Object?>{
          'countdownEndsAt': _iso(_now.add(const Duration(seconds: 10))),
          'countdownFormat': 'ms',
        });
        expect(find.text('00:10'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await advance(tester, result.clock, const Duration(seconds: 4));
        expect(find.text('00:10'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('00:06'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await advance(tester, result.clock, const Duration(seconds: 20));
        expect(result.closes, isEmpty);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(result.closes, <String>['close']);
      },
    );
  });
}
