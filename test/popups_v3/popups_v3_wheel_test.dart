import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3_wheel.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_api.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_host.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_texts.dart';

import 'harness.dart';

const PopupsV3Identity _id = (shopId: 'shop', did: 'DID', sid: 'SID');

List<Map<String, Object?>> _sectors(int count) => <Map<String, Object?>>[
  for (var index = 0; index < count; index++)
    <String, Object?>{
      'id': 'sector-$index',
      'label': 'Приз $index',
      'color': '#f97316',
      'prizeType': index.isEven ? 'text' : 'none',
    },
];

PopupV3WheelConfig _config([Map<String, Object?> style = const {}]) =>
    PopupV3WheelConfig.parse(
      <String, Object?>{'wheelSectors': _sectors(4), ...style},
      spin: 'Крутить',
      error: 'ошибка',
      noPrizes: 'призов нет',
      formFirst: 'сначала форма',
    );

/// Попап с колесом [style], промокодом personal и текстом с `{{wheel_prize}}`.
Map<String, Object?> _popup({
  int id = 9501,
  Map<String, Object?> style = const <String, Object?>{},
}) => <String, Object?>{
  'id': id,
  'layout': 'modal',
  'trigger_type': 'manual',
  'frequency': 'every_page',
  'target_screens': <String>[],
  'design': <String, Object?>{
    'frameStyle': <String, Object?>{},
    'variables': <String, Object?>{},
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
        'id': 'wheel-1',
        'type': 'wheel',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{
          'wheelSectors': _sectors(4),
          'wheelSpinDurationMs': 2000,
          'wheelResultTemplate': 'Вы выиграли: {{wheel_prize}}',
          'wheelLoseTemplate': 'Не повезло',
          ...style,
        },
      },
      <String, Object?>{
        'id': 'note',
        'type': 'text',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{'message': 'Код: {{promo_code}}'},
      },
    ],
  },
};

/// Колесо на фейковых часах с ответами из [answers] по порядку нажатий.
({PopupV3Wheel wheel, List<PopupV3WheelPrize> prizes, List<String> logs})
_wheel(
  FakeClock clock,
  List<Future<PopupV3WheelReply> Function()> answers, {
  PopupV3WheelConfig? config,
  bool Function()? formSubmitted,
}) {
  final prizes = <PopupV3WheelPrize>[];
  final logs = <String>[];
  var call = 0;
  final wheel = PopupV3Wheel(
    config: config ?? _config(),
    spin: () => answers[call++](),
    formSubmitted: formSubmitted,
    onPrize: prizes.add,
    log: logs.add,
    timer: clock.timer,
  );
  return (wheel: wheel, prizes: prizes, logs: logs);
}

PopupV3WheelReply _success({
  Object? index = 2,
  String prize = 'Скидка 10%',
  String type = 'text',
  bool repeat = false,
}) => PopupV3WheelReply.success(
  PopupV3WheelSpin.parse(<String, Object?>{
    'sector_id': 'sector-2',
    'sector_index': index,
    'prize_type': type,
    'prize': prize,
    'repeat': repeat,
  }),
);

void main() {
  group('model', () {
    test(
      'defaults of the compiler; sectors: objects, at most 12, at least 2',
      () {
        final config = PopupV3WheelConfig.parse(<String, Object?>{
          'wheelSectors': <Object?>[
            'junk',
            for (var index = 0; index < 14; index++)
              <String, Object?>{'label': 'S$index', 'prizeType': 'weird'},
          ],
        }, spin: 'Крутить');
        expect(config.sectors, hasLength(12));
        expect(config.sectors.first.id, 'sector-0');
        expect(config.sectors.first.prizeType, 'text');
        expect(config.sectors.first.color, '#f97316');
        expect(config.size, 280);
        expect(config.durationMs, 4000);
        expect(config.resultTemplate, '{{wheel_prize}}');
        expect(config.loseTemplate, '');
        expect(config.requireForm, isFalse);
        expect(config.buttonText, 'Крутить');

        final one = PopupV3WheelConfig.parse(<String, Object?>{
          'wheelSectors': <Object?>[
            <String, Object?>{'id': 'a', 'label': 'A', 'prizeType': 'promo'},
          ],
          'wheelSize': 50,
          'wheelSpinDurationMs': 300,
          'wheelRequireForm': 'true',
          'wheelButtonText': 'Вперёд',
        });
        expect(one.sectors.map((sector) => sector.id), <String>[
          'a',
          'empty-0',
        ]);
        expect(one.sectors.last.prizeType, 'none');
        expect(one.sectors.first.prizeType, 'promo');
        expect(one.size, 120);
        expect(one.durationMs, 1000);
        expect(one.requireForm, isTrue);
        expect(one.buttonText, 'Вперёд');
        expect(
          PopupV3WheelConfig.parse(const <String, Object?>{
            'wheelSize': 900,
          }).size,
          560,
        );
      },
    );

    test(
      'angles: the center of the sector under the pointer, 6 turns more',
      () {
        expect(popupV3WheelAngle(0, 4), 315);
        expect(popupV3WheelAngle(2, 4), 135);
        expect(popupV3WheelTarget(400, 2, 4), 360 + 2160 + 135);
        expect(popupV3WheelTarget(0, 0, 4), 2160 + 315);
      },
    );

    test('a promo code is sanitized like sanitizeVar', () {
      expect(popupV3SanitizeVar('<SALE&"\'-7>'), 'SALE-7');
      expect(popupV3SanitizeVar(null), '');
    });

    test('the answer: sector_index as a number, a string or null', () {
      PopupV3WheelSpin parse(Object? index) =>
          PopupV3WheelSpin.parse(<String, Object?>{'sector_index': index});
      expect(parse(3).sectorIndex, 3);
      expect(parse(2.0).sectorIndex, 2);
      expect(parse(' 1 ').sectorIndex, 1);
      expect(parse(2.5).sectorIndex, isNull);
      expect(parse(null).sectorIndex, isNull);
      final spin = PopupV3WheelSpin.parse(<String, Object?>{
        'prize': 7,
        'prize_type': 'promo',
        'repeat': true,
      });
      expect(spin.prize, '7');
      expect(spin.promo, isTrue);
      expect(spin.repeat, isTrue);
    });
  });

  group('api', () {
    test(
      'POST wheel_spins with element_id, testmode only in the test mode',
      () async {
        final requests = <({String method, Uri uri, String? body})>[];
        final api = PopupsV3Api(
          send: (method, uri, body) async {
            requests.add((method: method, uri: uri, body: body));
            return (
              status: 200,
              body: jsonEncode(<String, Object?>{
                'status': 'success',
                'payload': <String, Object?>{
                  'sector_id': 'sector-1',
                  'sector_index': 1,
                  'prize_type': 'promo',
                  'prize': 'SALE',
                  'repeat': false,
                },
              }),
            );
          },
        );
        final reply = await api.wheelSpin('app.rees46.ru', 77, _id, 'wheel-1');
        expect(reply.spin!.sectorIndex, 1);
        expect(reply.spin!.prize, 'SALE');
        expect(requests.single.method, 'POST');
        expect(
          requests.single.uri.toString(),
          'https://app.rees46.ru/api/v3/storefront/popups/77/wheel_spins',
        );
        expect(jsonDecode(requests.single.body!), <String, Object?>{
          'shop_id': 'shop',
          'did': 'DID',
          'sid': 'SID',
          'element_id': 'wheel-1',
        });
        await api.wheelSpin(
          'app.rees46.ru',
          77,
          _id,
          'wheel-1',
          testMode: true,
        );
        expect(jsonDecode(requests.last.body!)['testmode'], isTrue);
      },
    );

    test(
      '409 no_prizes; 429, 404, 409 of other kinds and the network — an error',
      () async {
        Future<PopupV3WheelReply> reply(int status, String body) => PopupsV3Api(
          send: (_, _, _) async => (status: status, body: body),
        ).wheelSpin('app.rees46.ru', 1, _id, 'w');
        expect(
          (await reply(409, '{"status":"fail","message":"no_prizes"}')).failure,
          PopupV3WheelFailure.noPrizes,
        );
        expect(
          (await reply(
            409,
            '{"status":"fail","message":"form_required"}',
          )).failure,
          PopupV3WheelFailure.formRequired,
        );
        expect(
          (await reply(409, '{"status":"fail","message":"other"}')).failure,
          PopupV3WheelFailure.error,
        );
        final limited = await reply(429, '{"status":"fail"}');
        expect(limited.failure, PopupV3WheelFailure.error);
        expect(limited.status, 429);
        expect(
          (await reply(404, '{"status":"fail"}')).failure,
          PopupV3WheelFailure.error,
        );
        expect((await reply(200, 'oops')).failure, PopupV3WheelFailure.error);
        final offline = await PopupsV3Api(
          send: (_, _, _) async => throw const SocketLikeError(),
        ).wheelSpin('app.rees46.ru', 1, _id, 'w');
        expect(offline.failure, PopupV3WheelFailure.error);
        expect(offline.status, isNull);
      },
    );
  });

  group('controller', () {
    test(
      'waiting → spinning to the sector for durationMs → the result and the prize',
      () async {
        final clock = FakeClock();
        final answer = Completer<PopupV3WheelReply>();
        final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
          () => answer.future,
        ]);
        final wheel = made.wheel;
        expect(wheel.press(), PopupV3WheelPress.spinning);
        expect(wheel.phase, PopupV3WheelPhase.waiting);
        expect(wheel.enabled, isFalse);
        expect(wheel.press(), PopupV3WheelPress.busy);
        answer.complete(_success());
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.spinning);
        expect(wheel.landing, (index: 2, animate: true));
        clock.advance(const Duration(milliseconds: 4049));
        expect(wheel.phase, PopupV3WheelPhase.spinning);
        expect(made.prizes, isEmpty);
        clock.advance(const Duration(milliseconds: 1));
        expect(wheel.phase, PopupV3WheelPhase.done);
        expect(wheel.message, (
          kind: PopupV3WheelMessageKind.result,
          text: '{{wheel_prize}}',
        ));
        expect(wheel.prize, 'Скидка 10%');
        expect(wheel.enabled, isFalse);
        expect(made.prizes.single.prize, 'Скидка 10%');
        expect(made.prizes.single.promo, isFalse);
        // Тайм-аут прошлого нажатия ничего не меняет.
        clock.advance(const Duration(seconds: 10));
        expect(wheel.phase, PopupV3WheelPhase.done);
      },
    );

    for (final (name, reply, animate, index)
        in <(String, PopupV3WheelReply, bool, int?)>[
          ('repeat — at once on the sector', _success(repeat: true), true, 2),
          (
            'sector_index null — only the result',
            _success(index: null),
            true,
            null,
          ),
          (
            'an index outside the wheel — only the result',
            _success(index: 9),
            true,
            null,
          ),
          ('reduce motion — at once on the sector', _success(), false, 2),
        ]) {
      test(name, () async {
        final clock = FakeClock();
        final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
          () async => reply,
        ]);
        made.wheel.press(animate: animate);
        await pumpEventQueue();
        expect(made.wheel.phase, PopupV3WheelPhase.done);
        expect(made.wheel.landing, (index: index, animate: false));
        expect(made.prizes, hasLength(1));
      });
    }

    test('no prize — the lose template; a promo prize is sanitized', () async {
      final clock = FakeClock();
      final lose = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
        () async => _success(prize: '', type: 'none', repeat: true),
      ], config: _config(const <String, Object?>{'wheelLoseTemplate': 'Увы'}));
      lose.wheel.press();
      await pumpEventQueue();
      expect(lose.wheel.message!.text, 'Увы');
      final promo = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
        () async => _success(prize: '<SALE-7F3K>', type: 'promo', repeat: true),
      ]);
      promo.wheel.press();
      await pumpEventQueue();
      expect(promo.prizes.single.prize, 'SALE-7F3K');
      expect(promo.prizes.single.promo, isTrue);
      // Текстовый приз — как есть.
      final text = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
        () async => _success(prize: 'Kid\'s gift & "bonus" <b>', repeat: true),
      ]);
      text.wheel.press();
      await pumpEventQueue();
      expect(text.wheel.prize, 'Kid\'s gift & "bonus" <b>');
    });

    test(
      'errors: no_prizes, others and an exception — a text, the button is active',
      () async {
        final clock = FakeClock();
        final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
          () async =>
              const PopupV3WheelReply.failed(PopupV3WheelFailure.noPrizes),
          () async => const PopupV3WheelReply.failed(
            PopupV3WheelFailure.error,
            status: 429,
          ),
          () async => throw StateError('boom'),
          () async => _success(repeat: true),
        ]);
        final wheel = made.wheel;
        wheel.press();
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.idle);
        expect(wheel.message, (
          kind: PopupV3WheelMessageKind.error,
          text: 'призов нет',
        ));
        expect(wheel.enabled, isTrue);
        wheel.press();
        await pumpEventQueue();
        expect(wheel.message!.text, 'ошибка');
        wheel.press();
        await pumpEventQueue();
        expect(wheel.message!.text, 'ошибка');
        expect(wheel.enabled, isTrue);
        wheel.press();
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.done);
        expect(made.prizes, hasLength(1));
      },
    );

    test(
      '10 s without an answer — an error, the button is active; the late answer '
      'before a new press is taken without animation',
      () async {
        final clock = FakeClock();
        final answer = Completer<PopupV3WheelReply>();
        final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
          () => answer.future,
        ]);
        made.wheel.press();
        clock.advance(const Duration(seconds: 10));
        expect(made.wheel.phase, PopupV3WheelPhase.late);
        expect(made.wheel.message, (
          kind: PopupV3WheelMessageKind.error,
          text: 'ошибка',
        ));
        expect(made.wheel.enabled, isTrue);
        answer.complete(_success());
        await pumpEventQueue();
        expect(made.wheel.phase, PopupV3WheelPhase.done);
        expect(made.wheel.landing, (index: 2, animate: false));
        expect(made.prizes, hasLength(1));
      },
    );

    test(
      'a late error changes nothing; the answer to an old press after a new one '
      'is dropped',
      () async {
        final clock = FakeClock();
        final first = Completer<PopupV3WheelReply>();
        final second = Completer<PopupV3WheelReply>();
        final third = Completer<PopupV3WheelReply>();
        final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
          () => first.future,
          () => second.future,
          () => third.future,
        ]);
        final wheel = made.wheel;
        wheel.press();
        clock.advance(const Duration(seconds: 10));
        first.complete(
          const PopupV3WheelReply.failed(PopupV3WheelFailure.noPrizes),
        );
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.late);
        expect(wheel.message!.text, 'ошибка');
        wheel.press();
        clock.advance(const Duration(seconds: 10));
        wheel.press();
        expect(wheel.request, 3);
        second.complete(_success(prize: 'старый'));
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.waiting);
        expect(made.prizes, isEmpty);
        third.complete(_success(prize: 'новый'));
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.spinning);
        clock.advance(const Duration(seconds: 5));
        expect(made.prizes.single.prize, 'новый');
      },
    );

    test('wheelRequireForm: without the form — the hint, no spin', () async {
      final clock = FakeClock();
      var sent = false;
      var calls = 0;
      final wheel = PopupV3Wheel(
        config: _config(const <String, Object?>{'wheelRequireForm': true}),
        spin: () async {
          calls++;
          return _success(repeat: true);
        },
        formSubmitted: () => sent,
        timer: clock.timer,
      );
      expect(wheel.press(), PopupV3WheelPress.locked);
      expect(wheel.message, (
        kind: PopupV3WheelMessageKind.locked,
        text: 'сначала форма',
      ));
      expect(wheel.phase, PopupV3WheelPhase.idle);
      expect(calls, 0);
      sent = true;
      expect(wheel.press(), PopupV3WheelPress.spinning);
      await pumpEventQueue();
      expect(calls, 1);
      expect(wheel.phase, PopupV3WheelPhase.done);
    });

    test(
      'settleWithin: the answer, an error or the timeout — never fails',
      () async {
        final clock = FakeClock();
        final answer = Completer<void>();
        var settled = 0;
        unawaited(
          popupV3SettleWithin(
            answer.future,
            popupV3WheelFormWait,
            timer: clock.timer,
          ).then((_) => settled++),
        );
        await pumpEventQueue();
        expect(settled, 0);
        answer.complete();
        await pumpEventQueue();
        expect(settled, 1);
        final failed = Completer<void>();
        unawaited(
          popupV3SettleWithin(
            failed.future,
            popupV3WheelFormWait,
            timer: clock.timer,
          ).then((_) => settled++),
        );
        failed.completeError(StateError('offline'));
        await pumpEventQueue();
        expect(settled, 2);
        unawaited(
          popupV3SettleWithin(
            Completer<void>().future,
            popupV3WheelFormWait,
            timer: clock.timer,
          ).then((_) => settled++),
        );
        clock.advance(const Duration(milliseconds: 2999));
        await pumpEventQueue();
        expect(settled, 2);
        clock.advance(const Duration(milliseconds: 1));
        await pumpEventQueue();
        expect(settled, 3);
      },
    );

    test(
      '409 form_required: the error text, the button is active, the form mark '
      'stays — the next press spins',
      () async {
        final clock = FakeClock();
        final made = _wheel(
          clock,
          <Future<PopupV3WheelReply> Function()>[
            () async => const PopupV3WheelReply.failed(
              PopupV3WheelFailure.formRequired,
              status: 409,
            ),
            () async => _success(repeat: true),
          ],
          config: _config(const <String, Object?>{'wheelRequireForm': true}),
          formSubmitted: () => true,
        );
        final wheel = made.wheel;
        expect(wheel.press(), PopupV3WheelPress.spinning);
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.idle);
        expect(wheel.message, (
          kind: PopupV3WheelMessageKind.error,
          text: 'ошибка',
        ));
        expect(wheel.enabled, isTrue);
        expect(wheel.press(), PopupV3WheelPress.spinning);
        await pumpEventQueue();
        expect(wheel.phase, PopupV3WheelPhase.done);
        expect(made.prizes, hasLength(1));
      },
    );

    test('dispose: a late answer shows nothing and gives no prize', () async {
      final clock = FakeClock();
      final answer = Completer<PopupV3WheelReply>();
      final made = _wheel(clock, <Future<PopupV3WheelReply> Function()>[
        () => answer.future,
      ]);
      made.wheel.press();
      made.wheel.dispose();
      answer.complete(_success(repeat: true));
      await pumpEventQueue();
      clock.advance(const Duration(seconds: 20));
      expect(made.prizes, isEmpty);
      expect(made.wheel.phase, PopupV3WheelPhase.waiting);
      expect(made.wheel.press(), PopupV3WheelPress.busy);
    });
  });

  group('engine', () {
    setUp(PopupsV3Slots.reset);
    tearDown(PopupsV3Slots.reset);

    Future<({EngineHarness harness, PopupV3Actions actions})> shown({
      Map<String, Object?> style = const <String, Object?>{},
      bool testMode = false,
    }) async {
      final harness = EngineHarness(
        server: FakeServer(
          popups: <Map<String, Object?>>[_popup(style: style)],
        ),
      );
      harness.engine.testMode = testMode;
      await harness.engine.show(9501);
      await pumpEventQueue();
      return (harness: harness, actions: harness.presenter.actions[9501]!);
    }

    test('one wheel per element of a show; the request; the prize in the whole '
        'popup and the prize event', () async {
      final result = await shown(testMode: true);
      final harness = result.harness;
      harness.server.wheelPayload = <String, Object?>{
        'sector_id': 'sector-0',
        'sector_index': 0,
        'prize_type': 'promo',
        'prize': 'SALE-7F3K',
        'repeat': false,
      };
      final wheel = result.actions.wheel('wheel-1', _config());
      expect(result.actions.wheel('wheel-1', _config()), same(wheel));
      expect(result.actions.wheel('wheel-2', _config()), isNot(same(wheel)));
      wheel.press();
      await pumpEventQueue();
      final body = harness.server.wheelSpins.single.body!;
      expect(body['element_id'], 'wheel-1');
      expect(body['shop_id'], 'c1140c8254976de297c3caf971701a');
      expect(body['did'], 'DID123');
      expect(body['sid'], 'SID123');
      expect(body['testmode'], isTrue);
      expect(wheel.phase, PopupV3WheelPhase.spinning);
      expect(result.actions.runtime.value, isEmpty);
      harness.clock.advance(const Duration(seconds: 5));
      await pumpEventQueue();
      expect(result.actions.runtime.value, <String, String>{
        'wheel_prize': 'SALE-7F3K',
        'promo_code': 'SALE-7F3K',
      });
      expect(harness.server.events, <String>['9501:show', '9501:prize']);
    });

    test(
      'a text prize sets only wheel_prize; no testmode outside the test mode',
      () async {
        final result = await shown();
        result.harness.server.wheelPayload = <String, Object?>{
          'sector_index': 1,
          'prize_type': 'text',
          'prize': 'Подарок',
          'repeat': true,
        };
        result.actions.wheel('wheel-1', _config()).press();
        await pumpEventQueue();
        expect(
          result.harness.server.wheelSpins.single.body!.containsKey('testmode'),
          isFalse,
        );
        expect(result.actions.runtime.value, <String, String>{
          'wheel_prize': 'Подарок',
        });
      },
    );

    test(
      'the popup closed — its wheels are disposed, a late answer sends no prize',
      () async {
        final result = await shown();
        final harness = result.harness;
        final gate = harness.server.wheelGate = Completer<void>();
        final wheel = result.actions.wheel('wheel-1', _config());
        wheel.press();
        await pumpEventQueue();
        harness.presenter.close(9501);
        await pumpEventQueue();
        expect(wheel.disposed, isTrue);
        gate.complete();
        await pumpEventQueue();
        harness.clock.advance(const Duration(seconds: 10));
        expect(harness.server.events, <String>['9501:show', '9501:close']);
      },
    );

    test(
      'the spin goes after the answer to the form event (DEV-4972)',
      () async {
        final result = await shown(
          style: const <String, Object?>{'wheelRequireForm': true},
        );
        final server = result.harness.server;
        final gate = server.eventsGate = Completer<void>();
        result.actions.event(PopupV3Event.submit);
        final wheel = result.actions.wheel(
          'wheel-1',
          _config(const <String, Object?>{'wheelRequireForm': true}),
        );
        expect(wheel.press(), PopupV3WheelPress.spinning);
        await pumpEventQueue();
        expect(server.wheelSpins, isEmpty);
        result.harness.clock.advance(const Duration(milliseconds: 2900));
        await pumpEventQueue();
        expect(server.wheelSpins, isEmpty);
        gate.complete();
        await pumpEventQueue();
        expect(server.wheelSpins, hasLength(1));
        final order = <String>[
          for (final request in server.requests)
            request.body?['event'] as String? ?? request.uri.pathSegments.last,
        ];
        expect(order.indexOf('submit'), lessThan(order.indexOf('wheel_spins')));
      },
    );

    test('no answer to the form event in 3 s — the spin goes anyway', () async {
      final result = await shown();
      final server = result.harness.server;
      final gate = server.eventsGate = Completer<void>();
      result.actions.event(PopupV3Event.subscribe, channel: 'email');
      result.actions.wheel('wheel-1', _config()).press();
      await pumpEventQueue();
      expect(server.wheelSpins, isEmpty);
      result.harness.clock.advance(const Duration(seconds: 3));
      await pumpEventQueue();
      expect(server.wheelSpins, hasLength(1));
      gate.complete();
      await pumpEventQueue();
    });

    test('a failed form event does not hold the spin; 409 form_required keeps '
        'the button active', () async {
      final result = await shown();
      final server = result.harness.server..eventsStatus = 500;
      result.actions.event(PopupV3Event.submit);
      server.wheelReply = (
        status: 409,
        body: '{"status":"fail","message":"form_required"}',
      );
      final wheel = result.actions.wheel('wheel-1', _config());
      wheel.press();
      await pumpEventQueue();
      expect(server.wheelSpins, hasLength(1));
      expect(wheel.phase, PopupV3WheelPhase.idle);
      expect(wheel.enabled, isTrue);
    });

    test(
      'wheelRequireForm: any submit/subscribe of the show unlocks the wheel',
      () async {
        final result = await shown();
        final config = _config(const <String, Object?>{
          'wheelRequireForm': true,
        });
        final wheel = result.actions.wheel('wheel-1', config);
        expect(wheel.press(), PopupV3WheelPress.locked);
        await pumpEventQueue();
        expect(result.harness.server.wheelSpins, isEmpty);
        await result.actions.review(kind: 'nps', code: 'c', rate: 9);
        expect(wheel.press(), PopupV3WheelPress.spinning);
        await pumpEventQueue();
        expect(result.harness.server.wheelSpins, hasLength(1));
      },
    );
  });

  group('widget', () {
    setUp(PopupsV3Slots.reset);
    tearDown(PopupsV3Slots.reset);

    Future<EngineHarness> present(
      WidgetTester tester, {
      Map<String, Object?> style = const <String, Object?>{},
      bool reduceMotion = false,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          home: const Scaffold(body: Text('App')),
        ),
      );
      final popup = _popup(style: style);
      final harness = EngineHarness(
        server: FakeServer(popups: <Map<String, Object?>>[popup]),
      );
      await harness.engine.show(9501);
      await tester.pump();
      await PopupV3Host(texts: PopupV3Texts.ru).present(
        PopupV3.tryParse(popup)!,
        const <String, String>{},
        harness.presenter.actions[9501]!,
      );
      await tester.pumpAndSettle();
      return harness;
    }

    Future<void> advance(
      WidgetTester tester,
      EngineHarness harness,
      Duration by,
    ) async {
      harness.clock.advance(by);
      await tester.pump(by);
    }

    testWidgets(
      'the wheel, «Крутить», the spin and the promo prize in the whole popup',
      (tester) async {
        final harness = await present(tester);
        harness.server.wheelPayload = <String, Object?>{
          'sector_index': 0,
          'prize_type': 'promo',
          'prize': 'SALE-7F3K',
          'repeat': false,
        };
        expect(
          find.byKey(const ValueKey<String>('popup-v3-wheel-disc')),
          findsOneWidget,
        );
        expect(find.text('Код: {{promo_code}}'), findsOneWidget);
        await tester.tap(find.text('Крутить'));
        await tester.pump();
        // Кнопка заблокирована: второе нажатие запроса не шлёт.
        await tester.tap(find.text('Крутить'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(harness.server.wheelSpins, hasLength(1));
        expect(find.text('Вы выиграли: SALE-7F3K'), findsNothing);
        await advance(tester, harness, const Duration(milliseconds: 2100));
        await tester.pump();
        expect(find.text('Вы выиграли: SALE-7F3K'), findsOneWidget);
        expect(find.text('Код: SALE-7F3K'), findsOneWidget);
        expect(harness.server.events, <String>['9501:show', '9501:prize']);
        // Диск встал центром сектора 0 под указателем.
        final rotation = tester.widget<Transform>(
          find
              .ancestor(
                of: find.byKey(const ValueKey<String>('popup-v3-wheel-disc')),
                matching: find.byType(Transform),
              )
              .first,
        );
        final angle = rotation.transform.getRotation();
        expect(angle.entry(0, 0), closeTo(0.7071, 0.001));
        await tester.tap(find.text('Крутить'));
        await tester.pump();
        expect(harness.server.wheelSpins, hasLength(1));
      },
    );

    testWidgets('wheelRequireForm: «Сначала заполните форму» before the form', (
      tester,
    ) async {
      final harness = await present(
        tester,
        style: const <String, Object?>{'wheelRequireForm': true},
      );
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      expect(find.text('Сначала заполните форму'), findsOneWidget);
      expect(harness.server.wheelSpins, isEmpty);
    });

    testWidgets('an error: the text, the button is active again', (
      tester,
    ) async {
      final harness = await present(tester);
      harness.server.wheelReply = (status: 429, body: '{"status":"fail"}');
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text(
          'Не получилось крутить колесо — попробуйте ещё раз чуть позже',
        ),
        findsOneWidget,
      );
      harness.server.wheelReply = (
        status: 409,
        body: '{"status":"fail","message":"no_prizes"}',
      );
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Призы закончились'), findsOneWidget);
      harness.server.wheelReply = (
        status: 409,
        body: '{"status":"fail","message":"form_required"}',
      );
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text(
          'Не получилось крутить колесо — попробуйте ещё раз чуть позже',
        ),
        findsOneWidget,
      );
      harness.server.wheelReply = null;
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      expect(harness.server.wheelSpins, hasLength(4));
      await advance(tester, harness, const Duration(milliseconds: 2100));
      await tester.pump();
      expect(find.text('Вы выиграли: Скидка 10%'), findsOneWidget);
    });

    testWidgets('10 s timeout, then the late answer is shown', (tester) async {
      final harness = await present(tester);
      final gate = harness.server.wheelGate = Completer<void>();
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      await advance(tester, harness, const Duration(seconds: 10));
      expect(
        find.text(
          'Не получилось крутить колесо — попробуйте ещё раз чуть позже',
        ),
        findsOneWidget,
      );
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Вы выиграли: Скидка 10%'), findsOneWidget);
    });

    testWidgets('reduce motion: the result at once', (tester) async {
      final harness = await present(tester, reduceMotion: true);
      await tester.tap(find.text('Крутить'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Вы выиграли: Скидка 10%'), findsOneWidget);
      expect(harness.server.events, <String>['9501:show', '9501:prize']);
    });
  });
}

/// Ошибка сети для транспорта.
class SocketLikeError implements Exception {
  const SocketLikeError();
}
