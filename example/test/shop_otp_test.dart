import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/shop/shop_auth.dart';
import 'package:rees46_sdk_example/shop/shop_otp.dart';

// The demo's "shop backend" of the codes with a transport of the test's own: nothing
// goes to a server.

const String _id = 'otp-test-shop';
const String _secret = 'otp-test-secret-0123';
const String _phone = '+7 (999) 123-45-67';
const String _digits = '79991234567';
const String _code = '4321';

final ShopSecret _pair = ShopSecret.of(shopId: _id, secret: _secret)!;

const String _wrongCode = 'Value of `code` is not correct';
const String _noIdentifier = 'Parameter `identifier` is missing or empty';
const String _noCampaign =
    'Transactional campaign for SMS notifications is not configured';

String _error(String message) =>
    jsonEncode(<String, String>{'status': 'error', 'message': message});

const String _success = '{"status":"success"}';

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

PersonalizationAuthSource _source(_Server server) =>
    shopOtpSource(_pair, transport: server.call);

Future<PersonalizationAuthResult> _send(
  ShopOtpResponse response, {
  PersonalizationAuthPurpose purpose = PersonalizationAuthPurpose.login,
}) => _source(_Server((_) => response)).sendCode(_phone, purpose);

Future<PersonalizationAuthResult> _check(ShopOtpResponse response) => _source(
  _Server((_) => response),
).checkCode(_phone, _code, PersonalizationAuthPurpose.login, null);

void main() {
  group('the local config', () {
    test('a pair of the shop\'s id and secret, trimmed; either empty — none; '
        'never printed', () {
      expect(ShopSecret.of(shopId: '', secret: ''), isNull);
      expect(ShopSecret.of(shopId: _id, secret: '  '), isNull);
      expect(ShopSecret.of(shopId: ' ', secret: _secret), isNull);
      final pair = ShopSecret.of(shopId: ' $_id ', secret: ' $_secret ')!;
      expect(pair.shopId, _id);
      expect(pair.secret, _secret);
      expect(pair.toString(), isNot(contains(_secret)));
      expect(pair.toString(), isNot(contains(_id)));
    });

    test('without the secret the stub: 6 digits, the note on it', () {
      final auth = ShopAuth.of(null);
      expect(auth, same(ShopAuth.stub));
      expect(auth.codeLength, 6);
      expect(auth.note, shopAuthNote);
    });

    test('with the secret the server: 4 digits, no note, the calls go to the '
        'transport', () async {
      final server = _Server((_) => const ShopOtpResponse(200, _success));
      final auth = ShopAuth.server(_pair, transport: server.call);
      expect(auth.codeLength, shopOtpCodeLength);
      expect(shopOtpCodeLength, 4);
      expect(auth.note, isNull);
      expect(
        await auth.source.sendCode(_phone, PersonalizationAuthPurpose.login),
        PersonalizationAuthResult.ok,
      );
      expect(server.calls, hasLength(1));
      expect(ShopAuth.of(_pair).codeLength, 4);
    });
  });

  group('the requests', () {
    test(
      'send: POST https://api.rees46.ru/loyalty/otp/send, JSON of the shop, '
      'the secret, the phone\'s digits and the event of the purpose',
      () async {
        final server = _Server((_) => const ShopOtpResponse(200, _success));
        final source = _source(server);
        await source.sendCode(_phone, PersonalizationAuthPurpose.login);
        await source.sendCode(
          ' 8 999 123-45-67 ',
          PersonalizationAuthPurpose.registration,
        );

        final login = server.calls.first;
        expect(login.method, 'POST');
        expect(login.uri.toString(), 'https://api.rees46.ru/loyalty/otp/send');
        expect(jsonDecode(login.body!), <String, String>{
          'shop_id': _id,
          'shop_secret': _secret,
          'identifier': _digits,
          'event': 'login',
        });
        // The digits as typed: no 8 turned to 7.
        expect(jsonDecode(server.calls.last.body!), <String, String>{
          'shop_id': _id,
          'shop_secret': _secret,
          'identifier': '89991234567',
          'event': 'registration',
        });
      },
    );

    test(
      'check: GET https://api.rees46.ru/loyalty/otp/check with the shop, the '
      'secret, the phone\'s digits, the event and the code',
      () async {
        final server = _Server((_) => const ShopOtpResponse(200, _success));
        final source = _source(server);
        await source.checkCode(
          _phone,
          _code,
          PersonalizationAuthPurpose.login,
          null,
        );
        await source.checkCode(
          _phone,
          _code,
          PersonalizationAuthPurpose.registration,
          const PersonalizationRegistrationForm(name: 'Anna', phone: _phone),
        );
        final check = server.calls.first;
        expect(check.method, 'GET');
        expect(check.body, isNull);
        expect(check.uri.scheme, 'https');
        expect(check.uri.host, 'api.rees46.ru');
        expect(check.uri.path, '/loyalty/otp/check');
        expect(check.uri.queryParameters, <String, String>{
          'shop_id': _id,
          'shop_secret': _secret,
          'identifier': _digits,
          'event': 'login',
          'code': _code,
        });
        expect(server.calls.last.uri.queryParameters['event'], 'registration');
      },
    );

    test('the identifier is the phone\'s digits only', () {
      expect(shopOtpIdentifier('+7 (999) 123-45-67'), _digits);
      expect(shopOtpIdentifier('0000000000'), '0000000000');
      expect(shopOtpIdentifier('+'), isEmpty);
    });
  });

  group('the answers', () {
    test('HTTP 200 success: ok for the send and the check', () async {
      const ok = ShopOtpResponse(200, _success);
      expect(await _send(ok), PersonalizationAuthResult.ok);
      expect(await _check(ok), PersonalizationAuthResult.ok);
    });

    test('a wrong code (HTTP 400, "code" and "not correct"): wrongCode of the '
        'check; of a send it is the server\'s message', () async {
      final wrong = ShopOtpResponse(400, _error(_wrongCode));
      expect(await _check(wrong), PersonalizationAuthResult.wrongCode);
      expect(
        await _send(wrong),
        const PersonalizationAuthResult.error(_wrongCode),
      );
    });

    test('HTTP 400 with a message: the server\'s message as it is — no '
        'identifier, no SMS campaign', () async {
      for (final message in [_noIdentifier, _noCampaign]) {
        final response = ShopOtpResponse(400, _error(message));
        expect(await _send(response), PersonalizationAuthResult.error(message));
        expect(
          await _check(response),
          PersonalizationAuthResult.error(message),
        );
      }
    });

    test(
      'HTTP 403 with no body: the shop\'s secret was not accepted',
      () async {
        const rejected = ShopOtpResponse(403, '');
        const text = PersonalizationAuthResult.error(
          "The shop's secret was not accepted",
        );
        expect(await _send(rejected), text);
        expect(await _check(rejected), text);
      },
    );

    test('anything else: an error with the screen\'s default text', () async {
      for (final response in [
        const ShopOtpResponse(500, '<html>oops</html>'),
        const ShopOtpResponse(200, '{"status":"error"}'),
        const ShopOtpResponse(200, 'not json'),
        const ShopOtpResponse(400, 'not json'),
        const ShopOtpResponse(400, '{"status":"error"}'),
        const ShopOtpResponse(400, '{"status":"error","message":" "}'),
        const ShopOtpResponse(404, '{"status":"error","message":"Not found"}'),
      ]) {
        expect(
          await _send(response),
          const PersonalizationAuthResult.error(),
          reason: '${response.status} ${response.body}',
        );
        expect(
          await _check(response),
          const PersonalizationAuthResult.error(),
          reason: '${response.status} ${response.body}',
        );
      }
    });

    test('a network that fails is an error with the default text, never '
        'thrown', () async {
      final failures = <Object>[
        const SocketException('Failed host lookup'),
        HttpException(
          'Connection closed',
          uri: Uri.https('api.rees46.ru', '/loyalty/otp/check', {
            'shop_secret': _secret,
            'identifier': _digits,
            'code': _code,
          }),
        ),
        StateError('anything'),
      ];
      for (final failure in failures) {
        final source = _source(_Server((_) => throw failure));
        expect(
          await source.sendCode(_phone, PersonalizationAuthPurpose.login),
          const PersonalizationAuthResult.error(),
        );
        expect(
          await source.checkCode(
            _phone,
            _code,
            PersonalizationAuthPurpose.login,
            null,
          ),
          const PersonalizationAuthResult.error(),
        );
      }
    });

    testWidgets('a server that keeps silent 10 s: an error with the default '
        'text', (tester) async {
      final silent = Completer<ShopOtpResponse>();
      final source = _source(_Server((_) => silent.future));
      PersonalizationAuthResult? sent;
      PersonalizationAuthResult? checked;
      unawaited(
        source
            .sendCode(_phone, PersonalizationAuthPurpose.login)
            .then((result) => sent = result),
      );
      unawaited(
        source
            .checkCode(_phone, _code, PersonalizationAuthPurpose.login, null)
            .then((result) => checked = result),
      );
      await tester.pump(const Duration(milliseconds: 9999));
      expect(sent, isNull);
      expect(checked, isNull);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent, const PersonalizationAuthResult.error());
      expect(checked, const PersonalizationAuthResult.error());
      expect(shopOtpTimeout, const Duration(seconds: 10));
    });
  });

  test('the log has the kind of the error or the HTTP status only: never the '
      'secret, the shop, the phone, the code or a body', () async {
    final answers = <FutureOr<ShopOtpResponse> Function()>[
      () => const ShopOtpResponse(200, _success),
      () => ShopOtpResponse(400, _error(_wrongCode)),
      () => ShopOtpResponse(400, _error(_noIdentifier)),
      () => ShopOtpResponse(400, _error(_noCampaign)),
      () => const ShopOtpResponse(403, ''),
      () => ShopOtpResponse(500, 'body $_secret $_digits $_code'),
      () => throw HttpException(
        'Connection closed',
        uri: Uri.https('api.rees46.ru', '/loyalty/otp/check', {
          'shop_id': _id,
          'shop_secret': _secret,
          'identifier': _digits,
          'code': _code,
        }),
      ),
      () => throw const SocketException('Failed host lookup'),
    ];
    final logs = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    try {
      for (final answer in answers) {
        final source = _source(_Server((_) => answer()));
        await source.sendCode(_phone, PersonalizationAuthPurpose.login);
        await source.checkCode(
          _phone,
          _code,
          PersonalizationAuthPurpose.registration,
          null,
        );
      }
    } finally {
      debugPrint = print;
    }
    expect(logs, isNotEmpty);
    for (final log in logs) {
      expect(log, isNot(contains(_secret)));
      expect(log, isNot(contains(_id)));
      expect(log, isNot(contains(_digits)));
      expect(log, isNot(contains('999')));
      expect(log, isNot(contains(_code)));
      expect(log, isNot(contains('body')));
      expect(
        log,
        matches(RegExp(r'^Shop: OTP (send|check)( failed)? — (HTTP \d+|\w+)$')),
      );
    }
    expect(logs, contains('Shop: OTP check — HTTP 400'));
    expect(logs, contains('Shop: OTP send — HTTP 403'));
    expect(logs, contains('Shop: OTP check failed — HttpException'));
  });
}
