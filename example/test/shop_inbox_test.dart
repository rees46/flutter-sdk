import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/shop/shop_inbox.dart';
import 'package:rees46_sdk_example/shop/shop_otp.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The demo's messages with a transport of the test's own: nothing goes to a server.

const String _id = 'inbox-test-shop';
const String _secret = 'inbox-test-secret-0123';
const String _phone = '+7 (999) 123-45-67';
const String _digits = '79991234567';

final ShopSecret _pair = ShopSecret.of(shopId: _id, secret: _secret)!;

/// Noon, in the device's time zone.
final DateTime _now = DateTime(2026, 12, 23, 12);

/// A transport that keeps the calls and answers each with [answer].
class _Server {
  _Server(this.answer);

  final FutureOr<ShopOtpResponse> Function(ShopOtpRequest request) answer;
  final List<ShopOtpRequest> calls = <ShopOtpRequest>[];

  Future<ShopOtpResponse> call(ShopOtpRequest request) async {
    calls.add(request);
    return answer(request);
  }
}

ShopInboxServer _server(_Server server, {Duration? timeout}) => ShopInboxServer(
  _pair,
  transport: server.call,
  timeout: timeout ?? shopOtpTimeout,
  now: () => _now,
);

ShopOtpResponse _ok(List<Object?> messages) => ShopOtpResponse(
  200,
  jsonEncode({
    'status': 'success',
    'payload': {'messages': messages},
  }),
);

Map<String, Object?> _message(
  String code, {
  String? channel = 'sms',
  Object? subject,
  Object? body = 'Text',
  Duration age = Duration.zero,
  bool opened = false,
  String? url,
}) => {
  'type': 'bulk',
  'campaign_id': 7,
  'code': code,
  'channel': ?channel,
  'sent_at': _now.subtract(age).toUtc().toIso8601String(),
  'subject': subject,
  'body': body,
  'url': url,
  'statistics': {'opened': opened},
};

ShopInbox _inbox(ShopInboxBackend backend, [ShopInboxReads? reads]) =>
    ShopInbox(
      backend: backend,
      phone: _phone,
      reads: reads ?? ShopInboxReads.memory(),
      now: () => _now,
    );

/// What [body] printed.
Future<String> _logs(Future<void> Function() body) async {
  final logs = <String?>[];
  final print = debugPrint;
  debugPrint = (message, {wrapWidth}) => logs.add(message);
  try {
    await body();
  } finally {
    debugPrint = print;
  }
  return logs.join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the server: requests', () {
    test('the groups: one call of every channel, 50, the digits of the phone, '
        'the last two weeks', () async {
      final server = _Server((_) => _ok(const []));
      expect(await _server(server).boxes(_phone), isEmpty);
      final call = server.calls.single;
      expect(call.method, 'GET');
      expect(call.body, isNull);
      expect(call.uri.scheme, 'https');
      expect(call.uri.host, 'api.rees46.ru');
      expect(call.uri.path, '/notifications');
      expect(call.uri.queryParameters, {
        'shop_id': _id,
        'shop_secret': _secret,
        'phone': _digits,
        'type': 'bulk,chain,transactional',
        'channel':
            'mobile_push,web_push,email,sms,telegram,whatsapp,max,wallet',
        'page': '1',
        'limit': '50',
        'date_from': '2026-12-09',
      });
    });

    test('a page of a group: its own channel, 20; hasMore by a full page of '
        'the server, also with something skipped', () async {
      final server = _Server(
        (request) => _ok([
          for (var i = 0; i < 20; i++)
            _message('$i', body: i == 0 ? null : 'Text'),
        ]),
      );
      final page = await _server(server).page(_phone, 'push', 3);
      expect(page.items, hasLength(19));
      expect(page.hasMore, isTrue);
      final query = server.calls.single.uri.queryParameters;
      expect(query['channel'], 'mobile_push,web_push');
      expect(query['page'], '3');
      expect(query['limit'], '20');

      final last = _Server((_) => _ok([_message('1')]));
      expect((await _server(last).page(_phone, 'sms', 1)).hasMore, isFalse);
      expect(last.calls.single.uri.queryParameters['channel'], 'sms');
      await _server(last).page(_phone, shopInboxAllId, 1);
      expect(last.calls.last.uri.queryParameters['channel'], shopInboxChannels);
    });

    test('a full page with nothing to show is skipped: it would end the '
        'feed', () async {
      final server = _Server(
        (request) => request.uri.queryParameters['page'] == '1'
            ? _ok([for (var i = 0; i < 20; i++) _message('$i', body: null)])
            : _ok([_message('20')]),
      );
      final page = await _server(server).page(_phone, 'sms', 1);
      expect(page.items.single.id, '20');
      expect(server.calls, hasLength(2));
    });

    test('the next page goes on after the skipped ones, not over them again; '
        'page 1 starts from the first, a late answer of the feed before it '
        'changes nothing', () async {
      Completer<void>? held;
      final server = _Server((request) async {
        final page = int.parse(request.uri.queryParameters['page']!);
        await held?.future;
        return _ok([
          for (var i = 0; i < 20; i++)
            _message('$page-$i', body: page >= 2 && page <= 4 ? null : 'Text'),
        ]);
      });
      final backend = _server(server);
      Future<String> first(int page) async =>
          (await backend.page(_phone, 'sms', page)).items.first.id;
      List<String?> pages() => [
        for (final call in server.calls) call.uri.queryParameters['page'],
      ];
      expect(await first(1), '1-0');
      expect(await first(2), '5-0');
      expect(await first(3), '6-0');
      expect(await first(4), '7-0');
      expect(pages(), ['1', '2', '3', '4', '5', '6', '7']);
      // Another group has its own.
      expect((await backend.page(_phone, 'email', 5)).items.first.id, '5-0');

      server.calls.clear();
      final late = held = Completer<void>();
      final old = first(5);
      held = null;
      expect(await first(1), '1-0');
      late.complete();
      expect(await old, '8-0');
      expect(await first(2), '5-0');
      expect(pages(), ['8', '1', '2', '3', '4', '5']);
    });

    test('a customer with no phone is not asked for', () async {
      final server = _Server((_) => _ok([_message('1')]));
      expect(await _server(server).boxes(''), isEmpty);
      expect(server.calls, isEmpty);
    });

    test(
      'the secret and the phone never get to the log or the error',
      () async {
        for (final (what, answer)
            in <(String, FutureOr<ShopOtpResponse> Function(ShopOtpRequest))>[
              (
                'HttpException',
                (request) =>
                    throw HttpException('$_secret $_digits', uri: request.uri),
              ),
              ('HTTP 500', (_) => ShopOtpResponse(500, '$_secret $_digits')),
              ('HTTP 400', (_) => ShopOtpResponse(400, '$_secret $_digits')),
              ('TimeoutException', (_) => Completer<ShopOtpResponse>().future),
            ]) {
          Object? error;
          final logs = await _logs(() async {
            try {
              await _server(
                _Server(answer),
                timeout: const Duration(milliseconds: 10),
              ).boxes(_phone);
            } catch (caught) {
              error = caught;
            }
          });
          expect(error, isA<ShopInboxException>(), reason: what);
          for (final text in [logs, '$error']) {
            expect(text, contains(what.split('<').first));
            expect(text, isNot(contains(_secret)));
            expect(text, isNot(contains(_digits)));
          }
        }
      },
    );
  });

  group('the server: answers', () {
    test('404 is no messages, not an error', () async {
      final server = _Server(
        (_) => const ShopOtpResponse(
          404,
          '{"status":"error","message":"User is not found"}',
        ),
      );
      expect(await _server(server).boxes(_phone), isEmpty);
      final page = await _server(server).page(_phone, 'sms', 1);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('not the answer expected is an error', () async {
      for (final body in [
        '',
        'not json',
        '[]',
        '{"status":"success"}',
        '{"status":"success","payload":{"messages":{}}}',
        '{"status":"error","payload":{"messages":[]}}',
      ]) {
        await _logs(() async {
          await expectLater(
            _server(_Server((_) => ShopOtpResponse(200, body))).boxes(_phone),
            throwsA(isA<ShopInboxException>()),
            reason: body,
          );
        });
      }
    });

    test('the groups by channel, both pushes together, by the newest message; '
        'the last subject or text is the description', () async {
      final boxes = await _server(
        _Server(
          (_) => _ok([
            _message('e1', channel: 'email', subject: 'Sale', body: '<p>x</p>'),
            _message('p1', channel: 'web_push', age: const Duration(hours: 1)),
            _message('s1', age: const Duration(hours: 2), body: 'Code\n 1234'),
            _message(
              'p2',
              channel: 'mobile_push',
              subject: 'Older',
              age: const Duration(hours: 3),
            ),
            _message('v1', channel: 'viber', age: const Duration(hours: 4)),
          ]),
        ),
      ).boxes(_phone);
      expect(
        [for (final box in boxes) box.title],
        ['Email', 'Push notifications', 'SMS', 'viber'],
      );
      expect(
        [for (final box in boxes) box.details],
        ['Sale', 'Text', 'Code 1234', 'Text'],
      );
      expect([for (final item in boxes[1].items) item.id], ['p1', 'p2']);
    });

    test('no channel in the answer: one group with everything', () async {
      final boxes = await _server(
        _Server(
          (_) =>
              _ok([_message('1', channel: null), _message('2', channel: null)]),
        ),
      ).boxes(_phone);
      expect(boxes.single.id, shopInboxAllId);
      expect(boxes.single.title, 'Messages');
      expect(boxes.single.items, hasLength(2));
    });

    test('no channel in one of the messages: one group too, with all of '
        'them', () async {
      final server = _Server(
        (_) => _ok([
          _message('1'),
          _message('2', channel: null),
          _message('3', channel: 'email'),
        ]),
      );
      final backend = _server(server);
      final boxes = await backend.boxes(_phone);
      expect(boxes.single.id, shopInboxAllId);
      expect([for (final item in boxes.single.items) item.id], ['1', '2', '3']);
      await backend.page(_phone, boxes.single.id, 1);
      expect(
        server.calls.last.uri.queryParameters['channel'],
        shopInboxChannels,
      );
    });

    test('a message: the subject and the text; no body or an HTML one — the '
        'subject is the text; neither — skipped', () {
      ShopInboxItem? item(Object? subject, Object? body) =>
          shopInboxItem(_message('1', subject: subject, body: body));
      expect(item('Hi', 'Text')!.title, 'Hi');
      expect(item('Hi', 'Text')!.text, 'Text');
      expect(item(null, 'Text')!.title, isNull);
      for (final body in [
        null,
        '',
        '  ',
        '<!DOCTYPE html><html>x</html>',
        'Hi <b>you</b>',
        '<a href="x">y</a>',
        'line<br/>line',
      ]) {
        expect(item('Hi', body)!.title, isNull, reason: '$body');
        expect(item('Hi', body)!.text, 'Hi', reason: '$body');
        expect(item(null, body), isNull, reason: '$body');
      }
      expect(item('Hi', 'I <3 you, 1 < 2 > 0')!.text, 'I <3 you, 1 < 2 > 0');
      expect(shopInboxItem('text'), isNull);
    });

    test('the id is the code, without it the type, the campaign and the time; '
        'a link is http(s) only', () {
      final message = _message('1')..remove('code');
      expect(
        shopInboxItem(message)!.id,
        'bulk-7-${_now.toUtc().toIso8601String()}',
      );
      for (final (url, link) in [
        ('https://shop.io/a?b=1', 'https://shop.io/a?b=1'),
        ('http://shop.io', 'http://shop.io'),
        ('app://home', null),
        ('javascript:alert(1)', null),
        ('https://', null),
        ('', null),
        (null, null),
      ]) {
        expect(shopInboxItem(_message('1', url: url))!.url, link);
      }
    });
  });

  group('the server: opened', () {
    test('track/opened with the code and the type, without the secret; 4 at a '
        'time; a failure does not stop the rest', () async {
      final answers = <Completer<ShopOtpResponse>>[];
      final server = _Server((_) {
        final answer = Completer<ShopOtpResponse>();
        answers.add(answer);
        return answer.future;
      });
      final backend = _server(server)
        ..opened([
          for (var i = 0; i < 7; i++) shopInboxItem(_message('c$i'))!,
          const ShopInboxItem(id: 'x', text: 'No code'),
        ]);
      await pumpEventQueue();
      expect(server.calls, hasLength(4));
      backend.opened([shopInboxItem(_message('c7'))!]);
      await pumpEventQueue();
      expect(server.calls, hasLength(4));
      final logs = await _logs(() async {
        answers[0].completeError(const SocketException('c0'));
        await pumpEventQueue();
        expect(server.calls, hasLength(5));
        for (var i = 1; i < 8; i++) {
          answers[i].complete(const ShopOtpResponse(204, ''));
          await pumpEventQueue();
        }
      });
      expect(server.calls, hasLength(8));
      expect(logs, contains('SocketException'));
      final call = server.calls.first;
      expect(call.method, 'POST');
      expect('${call.uri}', 'https://api.rees46.ru/track/opened');
      expect(jsonDecode(call.body!), {
        'shop_id': _id,
        'code': 'c0',
        'type': 'bulk',
      });
    });
  });

  test('the server: a trigger is reported as opened with the type "chain", '
      'the other types as they are', () async {
    final server = _Server((_) => const ShopOtpResponse(204, ''));
    _server(server).opened([
      for (final type in ['trigger', 'chain', 'transactional'])
        shopInboxItem({..._message(type), 'type': type})!,
    ]);
    await pumpEventQueue();
    expect(
      [
        for (final call in server.calls)
          (jsonDecode(call.body!) as Map)['type'],
      ],
      ['chain', 'chain', 'transactional'],
    );
  });

  group('for the screens', () {
    test('unread: neither opened for the server nor read on the device; '
        'readAll reads them all and tells the server once', () async {
      final server = _Server(
        (request) => request.method == 'POST'
            ? const ShopOtpResponse(500, '')
            : _ok([
                _message('1'),
                _message('2', opened: true),
                _message('3', channel: 'email', subject: 'Hi', body: null),
              ]),
      );
      final inbox = _inbox(_server(server));
      var changes = 0;
      inbox.addListener(() => changes++);
      expect(inbox.unread, 0);
      var groups = await inbox.groups();
      expect([for (final group in groups) group.unreadCount], [1, 1]);
      expect(inbox.unread, 2);
      expect(changes, 1);

      await _logs(() async {
        await inbox.readAll();
        await pumpEventQueue();
      });
      expect(inbox.unread, 0);
      expect(changes, 2);
      // The server's failure changes nothing: the device has them.
      groups = await inbox.groups();
      expect([for (final group in groups) group.unreadCount], [0, 0]);
      expect((await inbox.page('sms', 1)).messages.first.unread, isFalse);
      await inbox.readAll();
      expect(server.calls.where((call) => call.method == 'POST'), hasLength(2));
    });

    test('a message is a button only with a link', () async {
      final inbox = _inbox(
        _server(
          _Server(
            (_) => _ok([_message('1', url: 'https://a.io'), _message('2')]),
          ),
        ),
      );
      final page = await inbox.page('sms', 1);
      expect(
        [for (final message in page.messages) message.clickable],
        [true, false],
      );
      expect(inbox.urlOf('1'), 'https://a.io');
      expect(inbox.urlOf('2'), isNull);
    });

    test('the time and the day', () {
      for (final (sentAt, feed, list, day) in [
        (_now.add(const Duration(minutes: 5)), 'Now', 'Now', 'Today'),
        (_now.subtract(const Duration(seconds: 59)), 'Now', 'Now', 'Today'),
        (
          _now.subtract(const Duration(minutes: 2)),
          '2 min ago',
          '2 min ago',
          'Today',
        ),
        (
          _now.subtract(const Duration(minutes: 59)),
          '59 min ago',
          '59 min ago',
          'Today',
        ),
        (DateTime(2026, 12, 23, 9, 5), '09:05', '09:05', 'Today'),
        (DateTime(2026, 12, 22, 23, 59), '23:59', 'Yesterday', 'Yesterday'),
        (
          DateTime(2026, 12, 20, 7, 40),
          '07:40',
          '20 December 2026',
          '20 December 2026',
        ),
      ]) {
        final item = ShopInboxItem(id: '1', text: '', sentAt: sentAt);
        expect(shopInboxTime(item, _now), feed, reason: '$sentAt');
        expect(shopInboxTime(item, _now, orDay: true), list, reason: '$sentAt');
        expect(shopInboxDay(item, _now), day, reason: '$sentAt');
      }
      const none = ShopInboxItem(id: '1', text: '');
      expect(shopInboxTime(none, _now), isNull);
      expect(shopInboxDay(none, _now), '');
      // Only the day is known: no time of midnight.
      final dated = shopInboxItem(
        _message('1')
          ..remove('sent_at')
          ..['date'] = '2026-12-20',
      )!;
      expect(shopInboxTime(dated, _now), isNull);
      expect(shopInboxTime(dated, _now, orDay: true), '20 December 2026');
      expect(shopInboxDay(dated, _now), '20 December 2026');
    });
  });

  group('what is read', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      SharedPreferences.resetStatic();
    });

    ShopInboxReads reads({String shop = 'a', String phone = _phone}) =>
        ShopInboxReads(
          shopId: shop,
          phone: phone,
          preferences: SharedPreferences.getInstance(),
        );

    test('kept on the device by the shop and the customer; the phone is not '
        'in the key', () async {
      final first = reads();
      // Before the storage is read, too.
      unawaited(first.add(['0']));
      await first.ready;
      await first.add(['1', '2']);
      final again = reads(phone: '79991234567');
      await again.ready;
      expect(['0', '1', '2', '3'].map(again.contains), [
        true,
        true,
        true,
        false,
      ]);
      for (final other in [reads(shop: 'b'), reads(phone: '+79990000000')]) {
        await other.ready;
        expect(other.contains('1'), isFalse);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().single, startsWith('demo_shop_inbox_read_'));
      expect(prefs.getKeys().single, isNot(contains('9991234567')));
    });

    test('stored ids that cannot be read are not written over', () async {
      final key = ShopInboxReads.keyOf('a', _phone);
      // Another type: reading it throws.
      SharedPreferences.setMockInitialValues(<String, Object>{key: 'stored'});
      SharedPreferences.resetStatic();
      final record = reads();
      unawaited(record.add(['0']));
      await record.ready;
      await record.add(['1']);
      // For this launch they are read.
      expect(['0', '1'].every(record.contains), isTrue);
      expect((await SharedPreferences.getInstance()).get(key), 'stored');
    });

    test('the last 500', () async {
      final record = reads();
      await record.ready;
      await record.add([for (var i = 0; i < 499; i++) '$i']);
      await record.add(['0', 'a', 'b']);
      expect(record.contains('1'), isFalse);
      expect(['0', '2', 'a', 'b'].every(record.contains), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(prefs.getKeys().single), hasLength(500));
    });
  });

  test('the stub: the groups of the mock-up, 48 orders by pages of 20, '
      'something unread in each', () async {
    final inbox = _inbox(ShopInboxStub(now: _now, delay: Duration.zero));
    final groups = await inbox.groups();
    expect(
      [for (final group in groups) group.title],
      ['Orders', 'Promotions', 'Bonuses'],
    );
    expect(
      [for (final group in groups) group.avatarView],
      [
        PersonalizationAvatarView.info,
        PersonalizationAvatarView.danger,
        PersonalizationAvatarView.warning,
      ],
    );
    expect([for (final group in groups) group.unreadCount], [5, 2, 1]);
    expect(groups.first.time, '2 min ago');
    final ids = <String>{};
    final days = <String>{};
    for (final (page, count) in [(1, 20), (2, 20), (3, 8)]) {
      final answer = await inbox.page('orders', page);
      expect(answer.messages, hasLength(count));
      expect(answer.hasMore, page < 3);
      ids.addAll([for (final message in answer.messages) message.id]);
      days.addAll([for (final message in answer.messages) message.date]);
    }
    expect(ids, hasLength(48));
    expect(days.length, greaterThan(3));
    expect((await inbox.page('promotions', 1)).messages, hasLength(5));
    expect((await inbox.page('bonuses', 1)).messages, hasLength(3));
  });
}
