import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

// The demo's "shop backend" for the codes of the sign-in and the registration: the SMS
// codes of the loyalty program (`POST /loyalty/otp/send`, `GET /loyalty/otp/check`).
// Both take the shop's secret, which a real app keeps on its own backend and never in
// the app; the demo holds it only when the local config gives it ([ShopSecret.local]).
//
// The local config, not in git: a JSON file `example/shop.local.json` (ignored by
// example/.gitignore) with the shop's id and secret —
//
//   {"SHOP_ID": "<the shop's id>", "SHOP_SECRET": "<the shop's secret>"}
//
// — given to the build from example/:
//
//   flutter run --dart-define-from-file=shop.local.json
//   flutter build apk --dart-define-from-file=shop.local.json
//
// Without the file, or with an empty key, the demo has no secret and keeps the stub of
// codes with no network (`shopAuthSource`); a clean clone builds and runs so. With it,
// a real SMS goes to the phone typed, and every SMS is paid for.

/// The shop's id and secret for the server's calls of the demo's "shop backend". Never
/// printed: [toString] has no values.
@immutable
class ShopSecret {
  const ShopSecret._(this.shopId, this.secret);

  final String shopId;
  final String secret;

  /// The pair without the spaces at the ends; `null` when either is empty.
  static ShopSecret? of({required String shopId, required String secret}) {
    final id = shopId.trim();
    final value = secret.trim();
    return id.isEmpty || value.isEmpty ? null : ShopSecret._(id, value);
  }

  /// The local config's pair (`SHOP_ID`, `SHOP_SECRET` of `--dart-define-from-file`);
  /// `null` without it.
  static final ShopSecret? local = of(
    shopId: const String.fromEnvironment('SHOP_ID'),
    secret: const String.fromEnvironment('SHOP_SECRET'),
  );

  @override
  bool operator ==(Object other) =>
      other is ShopSecret && other.shopId == shopId && other.secret == secret;

  @override
  int get hashCode => Object.hash(shopId, secret);

  @override
  String toString() => 'ShopSecret(…)';
}

/// Digits in a code of the loyalty program's SMS: the loyalty app waits for 4. The one
/// place to change it.
const int shopOtpCodeLength = 4;

/// The server of the loyalty program's codes.
const String shopOtpHost = 'api.rees46.ru';

/// How long a call to the server may take.
const Duration shopOtpTimeout = Duration(seconds: 10);

/// What the demo says when the server did not take the shop's secret (HTTP 403).
const String shopSecretRejectedText = "The shop's secret was not accepted";

/// A call to the server.
@immutable
class ShopOtpRequest {
  const ShopOtpRequest(this.method, this.uri, [this.body]);

  final String method;
  final Uri uri;

  /// JSON; `null` — no body.
  final String? body;

  @override
  String toString() => 'ShopOtpRequest($method ${uri.path})';
}

/// The server's answer: the HTTP status and the body.
@immutable
class ShopOtpResponse {
  const ShopOtpResponse(this.status, this.body);

  final int status;
  final String body;
}

/// How a call goes to the server; tests put their own.
typedef ShopOtpTransport =
    Future<ShopOtpResponse> Function(ShopOtpRequest request);

/// The demo's transport: `dart:io`, no package of its own. A call that outlives
/// [shopOtpTimeout] is cut.
Future<ShopOtpResponse> shopOtpHttp(ShopOtpRequest request) async {
  final client = HttpClient()..connectionTimeout = shopOtpTimeout;
  final cut = Timer(shopOtpTimeout, () => client.close(force: true));
  try {
    final call = await client.openUrl(request.method, request.uri);
    call.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final body = request.body;
    if (body != null) {
      call.headers.contentType = ContentType.json;
      call.write(body);
    }
    final response = await call.close();
    final text = await response.transform(utf8.decoder).join();
    return ShopOtpResponse(response.statusCode, text);
  } finally {
    cut.cancel();
    client.close(force: true);
  }
}

/// The phone as the server takes it (`identifier`): only its digits, as typed — no
/// plus, spaces or brackets.
String shopOtpIdentifier(String phone) => phone.replaceAll(RegExp(r'\D'), '');

/// The server's `event` of [purpose]: the same in the send and in the check.
String shopOtpEvent(PersonalizationAuthPurpose purpose) => switch (purpose) {
  PersonalizationAuthPurpose.login => 'login',
  PersonalizationAuthPurpose.registration => 'registration',
};

/// The send of a code to [phone].
ShopOtpRequest shopOtpSendRequest(
  ShopSecret secret,
  String phone,
  PersonalizationAuthPurpose purpose,
) => ShopOtpRequest(
  'POST',
  Uri.https(shopOtpHost, '/loyalty/otp/send'),
  jsonEncode(<String, String>{
    'shop_id': secret.shopId,
    'shop_secret': secret.secret,
    'identifier': shopOtpIdentifier(phone),
    'event': shopOtpEvent(purpose),
  }),
);

/// The check of [code] sent to [phone].
ShopOtpRequest shopOtpCheckRequest(
  ShopSecret secret,
  String phone,
  String code,
  PersonalizationAuthPurpose purpose,
) => ShopOtpRequest(
  'GET',
  Uri.https(shopOtpHost, '/loyalty/otp/check', <String, String>{
    'shop_id': secret.shopId,
    'shop_secret': secret.secret,
    'identifier': shopOtpIdentifier(phone),
    'event': shopOtpEvent(purpose),
    'code': code,
  }),
);

/// The server's answer as the kit's: HTTP 200 `{"status":"success"}` — ok; a wrong code
/// of a check (HTTP 400, `message` of "code" and "not correct") — wrongCode; HTTP 403 —
/// the secret was not taken ([shopSecretRejectedText]); HTTP 400 with a `message` — that
/// message as the server gives it; anything else — an error with the screen's default
/// text.
PersonalizationAuthResult shopOtpResult(
  ShopOtpResponse response, {
  required bool check,
}) {
  final json = _jsonOf(response.body);
  if (response.status == HttpStatus.ok && json?['status'] == 'success') {
    return PersonalizationAuthResult.ok;
  }
  if (response.status == HttpStatus.forbidden) {
    return const PersonalizationAuthResult.error(shopSecretRejectedText);
  }
  final message = json?['message'];
  if (response.status == HttpStatus.badRequest &&
      message is String &&
      message.trim().isNotEmpty) {
    final text = message.toLowerCase();
    if (check && text.contains('code') && text.contains('not correct')) {
      return PersonalizationAuthResult.wrongCode;
    }
    return PersonalizationAuthResult.error(message.trim());
  }
  return const PersonalizationAuthResult.error();
}

Map<String, Object?>? _jsonOf(String body) {
  try {
    final json = jsonDecode(body);
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}

/// The loyalty program's codes with [secret], as the kit's source of codes. Nothing is
/// thrown: a call that fails or outlives [timeout] is an error with the screen's
/// default text. The log has the kind of the error or the HTTP status only — never the
/// secret, the phone, the code or a body.
PersonalizationAuthSource shopOtpSource(
  ShopSecret secret, {
  ShopOtpTransport transport = shopOtpHttp,
  Duration timeout = shopOtpTimeout,
}) => PersonalizationAuthSource(
  sendCode: (phone, purpose) => _ask(
    'send',
    () => transport(shopOtpSendRequest(secret, phone, purpose)),
    timeout,
    check: false,
  ),
  checkCode: (phone, code, purpose, form) => _ask(
    'check',
    () => transport(shopOtpCheckRequest(secret, phone, code, purpose)),
    timeout,
    check: true,
  ),
);

Future<PersonalizationAuthResult> _ask(
  String what,
  Future<ShopOtpResponse> Function() call,
  Duration timeout, {
  required bool check,
}) async {
  final ShopOtpResponse response;
  try {
    response = await call().timeout(timeout);
  } catch (error) {
    // The kind only: the text of an HttpException holds the link, the secret in it.
    debugPrint('Shop: OTP $what failed — ${error.runtimeType}');
    return const PersonalizationAuthResult.error();
  }
  final result = shopOtpResult(response, check: check);
  if (result is! PersonalizationAuthOk) {
    debugPrint('Shop: OTP $what — HTTP ${response.status}');
  }
  return result;
}
