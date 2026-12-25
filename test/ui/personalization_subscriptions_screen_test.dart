import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/core/native_events.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/wire.dart';
import 'showings_support.dart';

/// Every channel flag of the subscriptions API, as the request and the status name them.
const List<String> _bulk = <String>[
  'emailBulk',
  'smsBulk',
  'webPushBulk',
  'mobilePushBulk',
  'telegramBulk',
  'whatsappBulk',
  'maxBulk',
  'walletBulk',
];
const List<String> _chain = <String>[
  'emailChain',
  'smsChain',
  'webPushChain',
  'mobilePushChain',
  'telegramChain',
  'whatsappChain',
  'maxChain',
  'walletChain',
];
const List<String> _transactional = <String>[
  'emailTransactional',
  'smsTransactional',
  'webPushTransactional',
  'mobilePushTransactional',
  'telegramTransactional',
  'whatsappTransactional',
  'maxTransactional',
  'walletTransactional',
];

/// The status the server answers: the flags in [on] are true, the rest false.
pigeon.SubscriptionStatusWire _status(Set<String> on) {
  bool f(String name) => on.contains(name);
  return pigeon.SubscriptionStatusWire(
    exists: true,
    emailBulk: f('emailBulk'),
    emailChain: f('emailChain'),
    emailTransactional: f('emailTransactional'),
    smsBulk: f('smsBulk'),
    smsChain: f('smsChain'),
    smsTransactional: f('smsTransactional'),
    webPushBulk: f('webPushBulk'),
    webPushChain: f('webPushChain'),
    webPushTransactional: f('webPushTransactional'),
    mobilePushBulk: f('mobilePushBulk'),
    mobilePushChain: f('mobilePushChain'),
    mobilePushTransactional: f('mobilePushTransactional'),
    telegramBulk: f('telegramBulk'),
    telegramChain: f('telegramChain'),
    telegramTransactional: f('telegramTransactional'),
    whatsappBulk: f('whatsappBulk'),
    whatsappChain: f('whatsappChain'),
    whatsappTransactional: f('whatsappTransactional'),
    maxBulk: f('maxBulk'),
    maxChain: f('maxChain'),
    maxTransactional: f('maxTransactional'),
    walletBulk: f('walletBulk'),
    walletChain: f('walletChain'),
    walletTransactional: f('walletTransactional'),
    hasWebPush: false,
    hasMobilePush: true,
    emailInvalid: false,
    emailBlacklisted: false,
    emailBounced: false,
    emailSuppressed: false,
    emailConfirmed: true,
  );
}

/// The flags a request sets; the ones it leaves `null` are not there.
Map<String, bool> _flags(pigeon.SubscriptionsUpdateRequestWire request) {
  final all = <String, bool?>{
    'emailBulk': request.emailBulk,
    'emailChain': request.emailChain,
    'emailTransactional': request.emailTransactional,
    'smsBulk': request.smsBulk,
    'smsChain': request.smsChain,
    'smsTransactional': request.smsTransactional,
    'webPushBulk': request.webPushBulk,
    'webPushChain': request.webPushChain,
    'webPushTransactional': request.webPushTransactional,
    'mobilePushBulk': request.mobilePushBulk,
    'mobilePushChain': request.mobilePushChain,
    'mobilePushTransactional': request.mobilePushTransactional,
    'telegramBulk': request.telegramBulk,
    'telegramChain': request.telegramChain,
    'telegramTransactional': request.telegramTransactional,
    'whatsappBulk': request.whatsappBulk,
    'whatsappChain': request.whatsappChain,
    'whatsappTransactional': request.whatsappTransactional,
    'maxBulk': request.maxBulk,
    'maxChain': request.maxChain,
    'maxTransactional': request.maxTransactional,
    'walletBulk': request.walletBulk,
    'walletChain': request.walletChain,
    'walletTransactional': request.walletTransactional,
  };
  return <String, bool>{
    for (final MapEntry(:key, :value) in all.entries) key: ?value,
  };
}

/// Host API that answers `check` from memory and records `manage`; nothing goes to a
/// server.
class _FakeHostApi extends pigeon.PersonalizationHostApi {
  pigeon.SubscriptionStatusWire status = _status(const <String>{});
  int checks = 0;
  Object? checkFailure;
  Completer<void>? holdCheck;

  final List<pigeon.SubscriptionsUpdateRequestWire> requests =
      <pigeon.SubscriptionsUpdateRequestWire>[];
  Object? manageFailure;
  Completer<void>? holdManage;

  final List<String> opened = <String>[];

  @override
  Future<pigeon.SubscriptionStatusWire> subscriptionsCheck(
    String? shopId,
  ) async {
    checks++;
    await holdCheck?.future;
    if (checkFailure != null) throw checkFailure!;
    return status;
  }

  @override
  Future<void> subscriptionsManage(
    pigeon.SubscriptionsUpdateRequestWire request,
    String? shopId,
  ) async {
    requests.add(request);
    await holdManage?.future;
    if (manageFailure != null) throw manageFailure!;
  }

  @override
  Future<bool> openUrl(String url) async {
    opened.add(url);
    return true;
  }

  /// `deleteUserCredentials`: the customer is forgotten, the new device id is not
  /// there yet.
  @override
  Future<pigeon.SdkSnapshotWire> deleteUserCredentials(String? shopId) async =>
      _snapshot(shopId ?? '', null);
}

pigeon.SdkSnapshotWire _snapshot(String shopId, String? deviceId) =>
    pigeon.SdkSnapshotWire(
      shopId: shopId,
      state: 'ready',
      deviceId: deviceId,
      agentEnabled: false,
      pushTokens: <pigeon.PushTokenWire>[],
    );

/// The native side tells the shop of [sdk] its device id [deviceId].
void _device(PersonalizationSdk sdk, String? deviceId) =>
    NativeEvents.instance.onSnapshot(_snapshot(sdk.shopId!, deviceId));

Widget _host(Widget screen) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: 800, child: screen),
  ),
);

const String _email = PersonalizationSubscriptionsScreen.defaultEmailText;
const String _sms = PersonalizationSubscriptionsScreen.defaultSmsText;
const String _push = PersonalizationSubscriptionsScreen.defaultPushText;
const String _mailings = PersonalizationSubscriptionsScreen.defaultMailingsText;
const String _messengers =
    PersonalizationSubscriptionsScreen.defaultMessengersText;
const String _triggered =
    PersonalizationSubscriptionsScreen.defaultTriggeredText;
const String _save = PersonalizationSubscriptionsScreen.defaultSaveText;
const String _alert = PersonalizationSubscriptionsScreen.defaultAlertText;

/// The toggle of the row titled [title].
Finder _toggleOf(String title) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first,
  matching: find.byType(PersonalizationToggle),
);

bool _checked(WidgetTester tester, String title) =>
    tester.widget<PersonalizationToggle>(_toggleOf(title)).checked;

Map<String, bool> _toggles(WidgetTester tester) => <String, bool>{
  for (final title in <String>[
    _email,
    _sms,
    _push,
    _mailings,
    _messengers,
    _triggered,
  ])
    title: _checked(tester, title),
};

PersonalizationButton _saveButton(WidgetTester tester) =>
    tester.widget<PersonalizationButton>(
      find.ancestor(
        of: find.text(_save),
        matching: find.byType(PersonalizationButton),
      ),
    );

bool _saveEnabled(WidgetTester tester) => _saveButton(tester).onPressed != null;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

/// Turns the row titled [title] over with a tap on its toggle.
Future<void> _flip(WidgetTester tester, String title) =>
    _tap(tester, _toggleOf(title));

/// The toast and its timers are done.
Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(PersonalizationToast.fadeDuration);
}

/// The toast titled [text] stands at the top of the screen, 16 under its edge (the
/// test's screen has no safe area), not over Save and the alert at the bottom.
void _expectToastOnTop(WidgetTester tester, String text) {
  final toast = find.ancestor(
    of: find.text(text),
    matching: find.byType(PersonalizationToast),
  );
  expect(toast, findsOneWidget);
  expect(tester.getTopLeft(toast).dy, PersonalizationSpacing.xl);
}

/// A failure of the native SDK as the bridge hands it to Dart: an `http` error with
/// its status and the server's machine code (the answer's body never comes).
PlatformException _http(int code, {String? serverCode}) => PlatformException(
  code: 'http',
  message: 'The server answered $code',
  details: <String, Object?>{'httpCode': code, 'serverCode': serverCode},
);

void main() {
  late _FakeHostApi api;
  late PersonalizationSdk sdk;
  var shops = 0;

  setUp(() {
    api = _FakeHostApi();
    // A shop of its own per test: popups v3 live per shop for the whole process.
    sdk = PersonalizationSdk(api: api, shopId: 'subscriptions-shop-${shops++}');
  });

  /// The check answered.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    List<PersonalizationSubscriptionRow> customRows =
        const <PersonalizationSubscriptionRow>[],
    FutureOr<void> Function(Map<String, bool>)? onSaveCustom,
    ValueChanged<Object>? onError,
  }) async {
    await tester.pumpWidget(
      _host(
        PersonalizationSubscriptionsScreen(
          sdk: sdk,
          customRows: customRows,
          onSaveCustom: onSaveCustom,
          onError: onError,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('the default texts of the layout, the loader while the check is '
      'on its way', (tester) async {
    api.holdCheck = Completer<void>();
    await tester.pumpWidget(
      _host(PersonalizationSubscriptionsScreen(sdk: sdk)),
    );
    await tester.pump();
    expect(find.text('Subscriptions'), findsOneWidget);
    expect(find.byType(PersonalizationLoader), findsOneWidget);
    expect(find.byType(PersonalizationToggle), findsNothing);
    expect(api.checks, 1);

    api.holdCheck!.complete();
    await settle(tester);
    expect(find.byType(PersonalizationLoader), findsNothing);
    for (final text in <String>[
      'Subscriptions',
      'Choose which messages to receive:',
      'Service notifications',
      'About orders, delivery, payment and returns.',
      'Email',
      'SMS',
      'Push notifications',
      'Promotional mailings',
      'Sales, discounts, new arrivals. Turning them off does not affect '
          'orders and bonuses',
      'Receive mailings',
      'Messengers (WhatsApp/Telegram)',
      'Other messages',
      'Triggered messages',
      'Abandoned cart, bonus reminders',
      'Unsubscribe',
      'Unsubscribe from all mailings',
      'Save changes',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Six toggles of the kit; «Unsubscribe from all» is an action, not a toggle.
    expect(find.byType(PersonalizationToggle), findsNWidgets(6));
    expect(
      find.ancestor(
        of: find.text('Unsubscribe from all mailings'),
        matching: find.byType(PersonalizationLink),
      ),
      findsOneWidget,
    );
    // No links, no contacts, no alert without them.
    expect(find.text('Contacts:'), findsNothing);
    expect(find.byType(PersonalizationAlertBar), findsNothing);
    expect(api.checks, 1);
  });

  group('reads the status by the table', () {
    testWidgets('a toggle of several flags is on when any of them is', (
      tester,
    ) async {
      api.status = _status(<String>{
        'emailTransactional',
        'smsBulk',
        'maxBulk',
        'whatsappChain',
      });
      await pumpScreen(tester);
      expect(_toggles(tester), <String, bool>{
        _email: true,
        _sms: false,
        _push: false,
        _mailings: true,
        _messengers: true,
        _triggered: true,
      });
    });

    testWidgets('flags outside the toggles turn none on', (tester) async {
      api.status = _status(<String>{
        'webPushBulk',
        'webPushChain',
        'webPushTransactional',
        'walletBulk',
        'walletChain',
        'walletTransactional',
        'telegramTransactional',
        'whatsappTransactional',
        'maxTransactional',
      });
      await pumpScreen(tester);
      expect(_toggles(tester).values, everyElement(isFalse));
    });

    testWidgets('each toggle by its own flags', (tester) async {
      for (final (flag, title) in <(String, String)>[
        ('emailTransactional', _email),
        ('smsTransactional', _sms),
        ('mobilePushTransactional', _push),
        ('emailBulk', _mailings),
        ('mobilePushBulk', _mailings),
        ('telegramBulk', _messengers),
        ('whatsappBulk', _messengers),
        ('emailChain', _triggered),
        ('smsChain', _triggered),
        ('mobilePushChain', _triggered),
        ('telegramChain', _triggered),
        ('maxChain', _triggered),
      ]) {
        api.status = _status(<String>{flag});
        await tester.pumpWidget(const SizedBox());
        await pumpScreen(tester);
        final on = _toggles(tester)..removeWhere((_, checked) => !checked);
        expect(on.keys, <String>[title], reason: flag);
      }
    });
  });

  group('saves only what changed', () {
    testWidgets('Save is off with nothing changed and again once a toggle is '
        'back', (tester) async {
      api.status = _status(<String>{'emailTransactional'});
      await pumpScreen(tester);
      expect(_saveEnabled(tester), isFalse);

      await _flip(tester, _email);
      expect(_checked(tester, _email), isFalse);
      expect(_saveEnabled(tester), isTrue);

      await _flip(tester, _email);
      expect(_saveEnabled(tester), isFalse);
      await _tap(tester, find.text(_save));
      expect(api.requests, isEmpty);
    });

    testWidgets('a single flag goes alone', (tester) async {
      api.status = _status(<String>{
        'emailTransactional',
        'smsTransactional',
        'emailBulk',
      });
      await pumpScreen(tester);
      await _flip(tester, _sms);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(api.requests, hasLength(1));
      expect(_flags(api.requests.single), <String, bool>{
        'smsTransactional': false,
      });
      // The device's contacts are not the screen's to send.
      expect(api.requests.single.email, isNull);
      expect(api.requests.single.phone, isNull);
      await _toastGone(tester);
    });

    testWidgets('a toggle turned off sends false for the flags that were on', (
      tester,
    ) async {
      api.status = _status(<String>{'emailBulk', 'telegramBulk', 'smsChain'});
      await pumpScreen(tester);
      await _flip(tester, _mailings);
      await _flip(tester, _messengers);
      await _flip(tester, _triggered);
      expect(_checked(tester, _mailings), isFalse);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.single), <String, bool>{
        'emailBulk': false,
        'telegramBulk': false,
        'smsChain': false,
      });
      await _toastGone(tester);
    });

    testWidgets('a toggle turned on sends true for all of its flags', (
      tester,
    ) async {
      await pumpScreen(tester);
      await _flip(tester, _push);
      await _flip(tester, _mailings);
      await _flip(tester, _messengers);
      await _flip(tester, _triggered);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.single), <String, bool>{
        'mobilePushTransactional': true,
        'emailBulk': true,
        'smsBulk': true,
        'mobilePushBulk': true,
        'telegramBulk': true,
        'whatsappBulk': true,
        'maxBulk': true,
        'emailChain': true,
        'smsChain': true,
        'mobilePushChain': true,
        'telegramChain': true,
        'whatsappChain': true,
        'maxChain': true,
      });
      await _toastGone(tester);
    });

    testWidgets('off and on again: the flags that were off go on', (
      tester,
    ) async {
      api.status = _status(<String>{'emailBulk'});
      await pumpScreen(tester);
      await _flip(tester, _mailings);
      await _flip(tester, _mailings);
      expect(_checked(tester, _mailings), isTrue);
      expect(_saveEnabled(tester), isTrue);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.single), <String, bool>{
        'smsBulk': true,
        'mobilePushBulk': true,
      });
      await _toastGone(tester);
    });

    testWidgets('a tap anywhere on the row turns it over', (tester) async {
      await pumpScreen(tester);
      await _tap(tester, find.text(_triggered));
      expect(_checked(tester, _triggered), isTrue);
      await _tap(tester, find.text('Abandoned cart, bonus reminders'));
      expect(_checked(tester, _triggered), isFalse);
    });

    testWidgets('success: the new state is the loaded one, Saved shows, Save '
        'goes off', (tester) async {
      api.status = _status(<String>{'emailTransactional'});
      await pumpScreen(tester);
      await _flip(tester, _email);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(find.text('Saved'), findsOneWidget);
      _expectToastOnTop(tester, 'Saved');
      expect(_saveEnabled(tester), isFalse);
      expect(_checked(tester, _email), isFalse);
      await _toastGone(tester);

      // Back to what the server had before is a change again.
      await _flip(tester, _email);
      expect(_saveEnabled(tester), isTrue);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.last), <String, bool>{
        'emailTransactional': true,
      });
      expect(api.checks, 1);
      await _toastGone(tester);
    });

    testWidgets('a failure keeps the changes: onError, the error toast, Save '
        'stays on and tries again', (tester) async {
      final errors = <Object>[];
      api.status = _status(<String>{'emailBulk'});
      api.manageFailure = StateError('offline');
      await pumpScreen(tester, onError: errors.add);
      await _flip(tester, _mailings);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(errors, hasLength(1));
      expect(
        PersonalizationSubscriptionsScreen.defaultSaveErrorText,
        'Could not save the changes. Try again.',
      );
      _expectToastOnTop(
        tester,
        PersonalizationSubscriptionsScreen.defaultSaveErrorText,
      );
      expect(find.text('Saved'), findsNothing);
      expect(_checked(tester, _mailings), isFalse);
      expect(_saveEnabled(tester), isTrue);
      await _toastGone(tester);

      api.manageFailure = null;
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(api.requests, hasLength(2));
      expect(_flags(api.requests.last), <String, bool>{'emailBulk': false});
      expect(_saveEnabled(tester), isFalse);
      await _toastGone(tester);
    });

    testWidgets('a second press while saving sends nothing; the button waits '
        'with the kit\'s loader', (tester) async {
      api.status = _status(<String>{'emailTransactional'});
      await pumpScreen(tester);
      await _flip(tester, _email);
      api.holdManage = Completer<void>();
      await _tap(tester, find.text(_save));
      expect(api.requests, hasLength(1));
      expect(_saveEnabled(tester), isFalse);
      expect(
        find.descendant(
          of: find.byType(PersonalizationButton),
          matching: find.byType(PersonalizationLoader),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(_save));
      await tester.pump();
      expect(api.requests, hasLength(1));

      // A change made meanwhile stays a change after the answer.
      await _flip(tester, _sms);
      api.holdManage!.complete();
      await settle(tester);
      expect(api.requests, hasLength(1));
      expect(find.byType(PersonalizationLoader), findsNothing);
      expect(_saveEnabled(tester), isTrue);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.last), <String, bool>{
        'smsTransactional': true,
      });
      await _toastGone(tester);
    });
  });

  group('Unsubscribe from all mailings', () {
    testWidgets(
      'turns Promo and Other off, leaves the service ones; Save sends '
      'false for every bulk and chain flag that was on, web push and wallet '
      'too',
      (tester) async {
        api.status = _status(<String>{..._bulk, ..._chain, ..._transactional});
        await pumpScreen(tester);
        await _tap(tester, find.text('Unsubscribe from all mailings'));
        expect(_toggles(tester), <String, bool>{
          _email: true,
          _sms: true,
          _push: true,
          _mailings: false,
          _messengers: false,
          _triggered: false,
        });
        // Local until Save.
        expect(api.requests, isEmpty);
        expect(find.byType(PersonalizationAlertBar), findsNothing);

        await _tap(tester, find.text(_save));
        await settle(tester);
        expect(_flags(api.requests.single), <String, bool>{
          for (final flag in <String>[..._bulk, ..._chain]) flag: false,
        });
        await _toastGone(tester);
      },
    );

    testWidgets('with everything already off there is nothing to save', (
      tester,
    ) async {
      api.status = _status(<String>{'emailTransactional'});
      await pumpScreen(tester);
      await _tap(tester, find.text('Unsubscribe from all mailings'));
      expect(_saveEnabled(tester), isFalse);
    });

    testWidgets('turns the host\'s rows in Promo and Other off too, not the '
        'service one; Save hands only those that were on to onSaveCustom', (
      tester,
    ) async {
      final saved = <Map<String, bool>>[];
      api.status = _status(<String>{'emailTransactional', 'emailBulk'});
      await pumpScreen(
        tester,
        customRows: const <PersonalizationSubscriptionRow>[
          PersonalizationSubscriptionRow(
            id: 'courier',
            section: PersonalizationSubscriptionSection.service,
            title: 'Courier call',
            value: true,
          ),
          PersonalizationSubscriptionRow(
            id: 'offers',
            section: PersonalizationSubscriptionSection.promo,
            title: 'Calls with offers',
            value: true,
          ),
          PersonalizationSubscriptionRow(
            id: 'survey',
            section: PersonalizationSubscriptionSection.other,
            title: 'Surveys',
            value: true,
          ),
          PersonalizationSubscriptionRow(
            id: 'quiz',
            section: PersonalizationSubscriptionSection.other,
            title: 'Quizzes',
            value: false,
          ),
        ],
        onSaveCustom: saved.add,
      );
      await _tap(tester, find.text('Unsubscribe from all mailings'));
      expect(_checked(tester, 'Courier call'), isTrue);
      expect(_checked(tester, 'Calls with offers'), isFalse);
      expect(_checked(tester, 'Surveys'), isFalse);
      expect(_checked(tester, 'Quizzes'), isFalse);
      expect(_checked(tester, _email), isTrue);
      expect(find.byType(PersonalizationAlertBar), findsNothing);
      // Local until Save.
      expect(saved, isEmpty);

      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(saved, <Map<String, bool>>[
        <String, bool>{'offers': false, 'survey': false},
      ]);
      expect(_flags(api.requests.single), <String, bool>{'emailBulk': false});
      expect(_saveEnabled(tester), isFalse);
      await _toastGone(tester);
    });
  });

  group('the alert on the last service channel', () {
    testWidgets('shows when the last one goes off; the cross hides it; nothing '
        'is blocked or turned back', (tester) async {
      api.status = _status(<String>{'emailTransactional', 'smsTransactional'});
      await pumpScreen(tester);
      await _flip(tester, _email);
      expect(find.byType(PersonalizationAlertBar), findsNothing);
      await _flip(tester, _sms);
      expect(find.byType(PersonalizationAlertBar), findsOneWidget);
      expect(find.text(_alert), findsOneWidget);
      expect(_checked(tester, _sms), isFalse);
      expect(_saveEnabled(tester), isTrue);

      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pump();
      expect(find.byType(PersonalizationAlertBar), findsNothing);
      expect(_checked(tester, _sms), isFalse);

      // Save goes through with every service channel off.
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.single), <String, bool>{
        'emailTransactional': false,
        'smsTransactional': false,
      });
      await _toastGone(tester);
    });

    testWidgets('a service channel on again hides it', (tester) async {
      api.status = _status(<String>{'mobilePushTransactional'});
      await pumpScreen(tester);
      await _flip(tester, _push);
      expect(find.text(_alert), findsOneWidget);
      await _flip(tester, _email);
      expect(find.text(_alert), findsNothing);
    });

    testWidgets('not on loading with every service channel off, nor for '
        'promo and other', (tester) async {
      api.status = _status(<String>{'emailBulk', 'emailChain'});
      await pumpScreen(tester);
      expect(find.byType(PersonalizationAlertBar), findsNothing);
      await _flip(tester, _mailings);
      await _flip(tester, _triggered);
      await _tap(tester, find.text('Unsubscribe from all mailings'));
      expect(find.byType(PersonalizationAlertBar), findsNothing);
    });

    testWidgets('a service row of the host counts as a channel', (
      tester,
    ) async {
      api.status = _status(<String>{'emailTransactional'});
      await pumpScreen(
        tester,
        customRows: const <PersonalizationSubscriptionRow>[
          PersonalizationSubscriptionRow(
            id: 'courier-call',
            section: PersonalizationSubscriptionSection.service,
            title: 'Courier call',
            value: true,
          ),
        ],
      );
      await _flip(tester, _email);
      expect(find.text(_alert), findsNothing);
      await _flip(tester, 'Courier call');
      expect(find.text(_alert), findsOneWidget);
      await _flip(tester, 'Courier call');
      expect(find.text(_alert), findsNothing);
    });
  });

  group('rows of the host', () {
    const rows = <PersonalizationSubscriptionRow>[
      PersonalizationSubscriptionRow(
        id: 'courier',
        section: PersonalizationSubscriptionSection.service,
        title: 'Courier call',
        description: 'Before the delivery',
        value: true,
      ),
      PersonalizationSubscriptionRow(
        id: 'offers',
        section: PersonalizationSubscriptionSection.promo,
        title: 'Calls with offers',
        value: false,
      ),
      PersonalizationSubscriptionRow(
        id: 'survey',
        section: PersonalizationSubscriptionSection.other,
        title: 'Surveys',
        value: false,
      ),
    ];

    testWidgets('none without the list', (tester) async {
      await pumpScreen(tester);
      expect(find.byType(PersonalizationToggle), findsNWidgets(6));
    });

    testWidgets('each in its section after the kit\'s rows', (tester) async {
      await pumpScreen(tester, customRows: rows);
      expect(find.byType(PersonalizationToggle), findsNWidgets(9));
      expect(find.text('Before the delivery'), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Courier call'), greaterThan(top(_push)));
      expect(top('Courier call'), lessThan(top('Promotional mailings')));
      expect(top('Calls with offers'), greaterThan(top(_messengers)));
      expect(top('Calls with offers'), lessThan(top('Other messages')));
      expect(top('Surveys'), greaterThan(top(_triggered)));
      expect(top('Surveys'), lessThan(top('Unsubscribe')));
      expect(_checked(tester, 'Courier call'), isTrue);
      expect(_checked(tester, 'Calls with offers'), isFalse);
    });

    testWidgets('changed ones go to onSaveCustom with Save; manage only when '
        'a flag changed', (tester) async {
      final saved = <Map<String, bool>>[];
      await pumpScreen(tester, customRows: rows, onSaveCustom: saved.add);
      await _flip(tester, 'Calls with offers');
      await _flip(tester, 'Surveys');
      await _flip(tester, 'Surveys');
      expect(_saveEnabled(tester), isTrue);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(saved, <Map<String, bool>>[
        <String, bool>{'offers': true},
      ]);
      expect(api.requests, isEmpty);
      expect(find.text('Saved'), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);
      expect(_checked(tester, 'Calls with offers'), isTrue);
      await _toastGone(tester);

      // Together with manage.
      await _flip(tester, 'Courier call');
      await _flip(tester, _mailings);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(saved.last, <String, bool>{'courier': false});
      expect(_flags(api.requests.single), <String, bool>{
        'emailBulk': true,
        'smsBulk': true,
        'mobilePushBulk': true,
      });
      await _toastGone(tester);
    });

    testWidgets('a failure of the host keeps its rows changed', (tester) async {
      final errors = <Object>[];
      await pumpScreen(
        tester,
        customRows: rows,
        onSaveCustom: (_) async => throw StateError('host'),
        onError: errors.add,
      );
      await _flip(tester, 'Surveys');
      await _flip(tester, _email);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(errors, hasLength(1));
      expect(
        find.text(PersonalizationSubscriptionsScreen.defaultSaveErrorText),
        findsOneWidget,
      );
      // The flags went through; the host's row is still to save.
      expect(api.requests, hasLength(1));
      expect(_checked(tester, 'Surveys'), isTrue);
      expect(_saveEnabled(tester), isTrue);
      await _toastGone(tester);
    });

    Widget screenWith(
      List<PersonalizationSubscriptionRow> rows,
      FutureOr<void> Function(Map<String, bool>) onSaveCustom,
    ) => _host(
      PersonalizationSubscriptionsScreen(
        sdk: sdk,
        customRows: rows,
        onSaveCustom: onSaveCustom,
      ),
    );

    PersonalizationSubscriptionRow calls(bool value) =>
        PersonalizationSubscriptionRow(
          id: 'calls',
          section: PersonalizationSubscriptionSection.promo,
          title: 'Calls',
          value: value,
        );

    testWidgets('a value the host passes after a save is the row\'s each '
        'time, back to the old one too', (tester) async {
      final saved = <Map<String, bool>>[];
      await tester.pumpWidget(screenWith([calls(false)], saved.add));
      await settle(tester);
      await _flip(tester, 'Calls');
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(saved, [
        <String, bool>{'calls': true},
      ]);
      await _toastGone(tester);

      // The host takes the save in.
      await tester.pumpWidget(screenWith([calls(true)], saved.add));
      expect(_checked(tester, 'Calls'), isTrue);
      expect(_saveEnabled(tester), isFalse);

      // It is turned off elsewhere: the host's value wins over the screen's save.
      await tester.pumpWidget(screenWith([calls(false)], saved.add));
      expect(_checked(tester, 'Calls'), isFalse);
      expect(_saveEnabled(tester), isFalse);
      expect(saved, hasLength(1));
    });

    testWidgets('a row the host takes away comes back with the host\'s value, '
        'not the one saved before', (tester) async {
      final saved = <Map<String, bool>>[];
      await tester.pumpWidget(screenWith([calls(false)], saved.add));
      await settle(tester);
      await _flip(tester, 'Calls');
      await _tap(tester, find.text(_save));
      await settle(tester);
      await _toastGone(tester);
      // The host has not passed the saved value: the screen keeps its save.
      expect(_checked(tester, 'Calls'), isTrue);

      await tester.pumpWidget(screenWith(const [], saved.add));
      expect(find.text('Calls'), findsNothing);
      await tester.pumpWidget(screenWith([calls(false)], saved.add));
      expect(_checked(tester, 'Calls'), isFalse);
      expect(_saveEnabled(tester), isFalse);
    });
  });

  group('the check', () {
    testWidgets('a failure shows the error with Retry and calls onError; '
        'Retry asks again', (tester) async {
      final errors = <Object>[];
      api.checkFailure = StateError('offline');
      await pumpScreen(tester, onError: errors.add);
      expect(errors, hasLength(1));
      expect(
        find.text(PersonalizationSubscriptionsScreen.defaultErrorText),
        findsOneWidget,
      );
      expect(find.text('Subscriptions'), findsOneWidget);
      expect(find.byType(PersonalizationToggle), findsNothing);
      expect(find.text(_save), findsNothing);

      api.checkFailure = null;
      api.status = _status(<String>{'emailTransactional'});
      api.holdCheck = Completer<void>();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(api.checks, 2);
      expect(find.byType(PersonalizationLoader), findsOneWidget);
      api.holdCheck!.complete();
      await settle(tester);
      expect(_checked(tester, _email), isTrue);
      expect(errors, hasLength(1));
    });

    testWidgets('a customer the server does not know yet (400 "Client not '
        'found": a 400 without a server code) is every toggle off, no error; '
        'Save works as usual', (tester) async {
      final errors = <Object>[];
      api.checkFailure = _http(400);
      await pumpScreen(tester, onError: errors.add);
      expect(errors, isEmpty);
      expect(
        find.text(PersonalizationSubscriptionsScreen.defaultErrorText),
        findsNothing,
      );
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(PersonalizationToggle), findsNWidgets(6));
      expect(_toggles(tester).values, everyElement(isFalse));
      expect(_saveEnabled(tester), isFalse);
      // Nothing on to lose: no alert on loading.
      expect(find.byType(PersonalizationAlertBar), findsNothing);

      await _flip(tester, _email);
      await _flip(tester, _messengers);
      await _tap(tester, find.text(_save));
      await settle(tester);
      expect(_flags(api.requests.single), <String, bool>{
        'emailTransactional': true,
        'telegramBulk': true,
        'whatsappBulk': true,
        'maxBulk': true,
      });
      expect(find.text('Saved'), findsOneWidget);
      expect(errors, isEmpty);
      expect(api.checks, 1);
      await _toastGone(tester);
    });

    testWidgets('a 400 that names "Client not found" in its server code is the '
        'same customer', (tester) async {
      final errors = <Object>[];
      api.checkFailure = _http(400, serverCode: 'Client not found');
      await pumpScreen(tester, onError: errors.add);
      expect(errors, isEmpty);
      expect(_toggles(tester).values, everyElement(isFalse));
    });

    testWidgets('another 400 and any other failure are the error with Retry', (
      tester,
    ) async {
      for (final failure in <Object>[
        _http(400, serverCode: 'invalid_did'),
        _http(404),
        _http(500),
        PlatformException(code: 'network'),
        StateError('offline'),
      ]) {
        final errors = <Object>[];
        api
          ..checkFailure = failure
          ..checks = 0;
        await tester.pumpWidget(const SizedBox());
        await pumpScreen(tester, onError: errors.add);
        final reason = '$failure';
        expect(errors, hasLength(1), reason: reason);
        expect(
          find.text(PersonalizationSubscriptionsScreen.defaultErrorText),
          findsOneWidget,
          reason: reason,
        );
        expect(find.text('Retry'), findsOneWidget, reason: reason);
        expect(
          find.byType(PersonalizationToggle),
          findsNothing,
          reason: reason,
        );
        expect(api.checks, 1, reason: reason);
      }
      // The SDK's error is what onError gets.
      api.checkFailure = _http(400, serverCode: 'invalid_did');
      final errors = <Object>[];
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(tester, onError: errors.add);
      expect(
        errors.single,
        isA<SdkException>().having(
          (e) => e.error,
          'error',
          const SdkErrorHttp(400, serverCode: 'invalid_did'),
        ),
      );
    });

    testWidgets('no SDK instance: the error state and onError', (tester) async {
      final errors = <Object>[];
      await tester.pumpWidget(
        _host(
          PersonalizationSubscriptionsScreen(
            shopId: 'no-such-shop',
            onError: errors.add,
          ),
        ),
      );
      await settle(tester);
      expect(errors, hasLength(1));
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('an SDK not ready yet is a failed load, not a crash: the '
        'error with Retry and onError with notInitialized; the next showing '
        'asks again', (tester) async {
      // The bridge knows no started shop of the handle — through the fake host and
      // through the channel itself; and a channel no native code answers.
      api.checkFailure = PlatformException(code: 'notInitialized');
      final bridge = PersonalizationSdk(shopId: 'not-started-${shops++}');
      final calls = stubHost(
        'subscriptionsCheck',
        (_) => errorReply('notInitialized'),
      );
      addTearDown(() => unstub('subscriptionsCheck'));
      for (final handle in <PersonalizationSdk>[sdk, bridge]) {
        final errors = <Object>[];
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: key,
            home: PersonalizationSubscriptionsScreen(
              sdk: handle,
              onError: errors.add,
            ),
          ),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(
          errors.single,
          isA<SdkException>().having(
            (e) => e.error,
            'error',
            const SdkErrorNotInitialized(),
          ),
        );
        expect(find.text('Retry'), findsOneWidget);
        expect(find.byType(PersonalizationToggle), findsNothing);

        await openAndClose(tester, key.currentState!, pagesOver.values.first());
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(errors, hasLength(2));
        expect(find.text('Retry'), findsOneWidget);
      }
      expect(api.checks, 2);
      expect(calls, hasLength(2));

      // No native code answers the channel at all (`channel-error`).
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            hostChannel('subscriptionsCheck'),
            (_) async => null,
          );
      final errors = <Object>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _host(
          PersonalizationSubscriptionsScreen(
            sdk: PersonalizationSdk(shopId: 'not-started-${shops++}'),
            onError: errors.add,
          ),
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        errors.single,
        isA<SdkException>().having(
          (e) => e.error,
          'error',
          const SdkErrorNotInitialized(),
        ),
      );
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('links and contacts', () {
    testWidgets('a link goes to onLinkClick; without it the system opens the '
        'url', (tester) async {
      final clicked = <String>[];
      const links = <PersonalizationSubscriptionLink>[
        PersonalizationSubscriptionLink(
          title: 'Mailing rules',
          url: 'https://example.com/rules',
        ),
        PersonalizationSubscriptionLink(
          title: 'Privacy policy',
          url: 'https://example.com/privacy',
        ),
      ];
      await tester.pumpWidget(
        _host(
          PersonalizationSubscriptionsScreen(
            sdk: sdk,
            links: links,
            onLinkClick: clicked.add,
          ),
        ),
      );
      await settle(tester);
      await _tap(tester, find.text('Privacy policy'));
      expect(clicked, <String>['https://example.com/privacy']);
      expect(api.opened, isEmpty);

      await tester.pumpWidget(
        _host(PersonalizationSubscriptionsScreen(sdk: sdk, links: links)),
      );
      await settle(tester);
      await _tap(tester, find.text('Mailing rules'));
      expect(api.opened, <String>['https://example.com/rules']);
    });

    testWidgets('contacts: the block with its title; a tap goes to '
        'onContactClick', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          PersonalizationSubscriptionsScreen(
            sdk: sdk,
            contacts: 'support@example.com',
            onContactClick: () => taps++,
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Contacts:'), findsOneWidget);
      await _tap(tester, find.text('support@example.com'));
      expect(taps, 1);
    });

    testWidgets('the texts are the host\'s', (tester) async {
      await tester.pumpWidget(
        _host(
          PersonalizationSubscriptionsScreen(
            sdk: sdk,
            titleText: 'Подписки',
            emailText: 'Почта',
            saveText: 'Сохранить изменения',
            contactsTitleText: 'Контакты:',
            contacts: 'support@example.com',
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Подписки'), findsOneWidget);
      expect(find.text('Почта'), findsOneWidget);
      expect(find.text('Сохранить изменения'), findsOneWidget);
      expect(find.text('Контакты:'), findsOneWidget);
      expect(find.text('Subscriptions'), findsNothing);
    });
  });

  group('popups v3', () {
    testWidgets('the screen reports "subscriptions" when shown and again when '
        'a page over it is closed', (tester) async {
      final engine = PopupsV3.of(sdk).engine;
      final key = GlobalKey<NavigatorState>();
      api.status = _status(<String>{'emailBulk'});
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationSubscriptionsScreen(sdk: sdk),
        ),
      );
      expect(engine.screen, 'subscriptions');
      await settle(tester);
      await _flip(tester, _mailings);
      expect(_saveEnabled(tester), isTrue);

      engine.screenOpened('rules');
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(engine.screen, 'subscriptions');
      // The status is not asked again: changes not saved yet stay.
      expect(api.checks, 1);
      expect(_checked(tester, _mailings), isFalse);
      expect(_saveEnabled(tester), isTrue);
    });

    testWidgets('a code of the host\'s', (tester) async {
      await tester.pumpWidget(
        _host(PersonalizationSubscriptionsScreen(sdk: sdk, screenName: 'mail')),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, 'mail');
    });

    testWidgets('null reports nothing', (tester) async {
      await tester.pumpWidget(
        _host(PersonalizationSubscriptionsScreen(sdk: sdk, screenName: null)),
      );
      await tester.pump();
      expect(PopupsV3.of(sdk).engine.screen, isNull);
    });
  });

  group('showings', () {
    Future<GlobalKey<NavigatorState>> pumpApp(
      WidgetTester tester, {
      List<PersonalizationSubscriptionRow> customRows =
          const <PersonalizationSubscriptionRow>[],
    }) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          home: PersonalizationSubscriptionsScreen(
            sdk: sdk,
            customRows: customRows,
          ),
        ),
      );
      await settle(tester);
      return key;
    }

    testWidgets('a failed check is asked again on the next showing too, not '
        'only by Retry; closing a dialog is not a showing', (tester) async {
      api.checkFailure = StateError('offline');
      final key = await pumpApp(tester);
      expect(find.text('Retry'), findsOneWidget);
      expect(api.checks, 1);

      api
        ..checkFailure = null
        ..status = _status(<String>{'emailTransactional'});
      await showAndClose(tester, key.currentState!, notPagesOver.values.first);
      expect(api.checks, 1);
      expect(find.text('Retry'), findsOneWidget);

      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      await settle(tester);
      expect(api.checks, 2);
      expect(find.text('Retry'), findsNothing);
      expect(_checked(tester, _email), isTrue);

      // Loaded: the next showing asks nothing.
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(api.checks, 2);
    });

    for (final MapEntry(key: kind, value: page) in pagesOver.entries) {
      testWidgets('closing a $kind page over it is a showing: the screen is '
          'reported; the status is not asked again and the changes not saved '
          'stay', (tester) async {
        final engine = PopupsV3.of(sdk).engine;
        api.status = _status(<String>{'emailBulk'});
        final key = await pumpApp(tester);
        expect(engine.screen, 'subscriptions');
        await _flip(tester, _mailings);
        engine.screenOpened('rules');
        await openAndClose(
          tester,
          key.currentState!,
          page(),
          whileOpen: () => expect(engine.screen, 'rules'),
        );
        expect(engine.screen, 'subscriptions');
        expect(api.checks, 1);
        expect(_checked(tester, _mailings), isFalse);
        expect(_saveEnabled(tester), isTrue);
      });
    }

    for (final MapEntry(key: kind, value: open) in notPagesOver.entries) {
      testWidgets('closing $kind over it is not a showing', (tester) async {
        final engine = PopupsV3.of(sdk).engine;
        final key = await pumpApp(tester);
        engine.screenOpened('elsewhere');
        await showAndClose(tester, key.currentState!, open);
        expect(engine.screen, 'elsewhere');
        expect(api.checks, 1);
      });
    }

    testWidgets('a showing for another customer (deleteUserCredentials) loads '
        'again and drops the changes not saved, of the host\'s rows too; the '
        'same customer keeps them', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      _device(sdk, 'did-1');
      api.status = _status(<String>{'emailBulk'});
      final key = await pumpApp(
        tester,
        customRows: const <PersonalizationSubscriptionRow>[
          PersonalizationSubscriptionRow(
            id: 'offers',
            section: PersonalizationSubscriptionSection.promo,
            title: 'Calls with offers',
            value: false,
          ),
        ],
      );
      await _flip(tester, _mailings);
      await _flip(tester, 'Calls with offers');
      expect(_saveEnabled(tester), isTrue);

      // The same customer: nothing is asked, the changes stay.
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(api.checks, 1);
      expect(_saveEnabled(tester), isTrue);

      // Log out while a page is over the screen: no device id until a new one
      // comes.
      api.status = _status(<String>{'smsBulk', 'emailTransactional'});
      key.currentState!.push(pagesOver.values.first());
      await tester.pumpAndSettle();
      await tester.runAsync(sdk.deleteUserCredentials);
      expect(sdk.deviceId, isNull);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(api.checks, 2);
      expect(_checked(tester, _mailings), isTrue);
      expect(_checked(tester, _email), isTrue);
      expect(_checked(tester, 'Calls with offers'), isFalse);
      expect(_saveEnabled(tester), isFalse);

      // The new device id: the check went without one, so it is asked once more.
      _device(sdk, 'did-2');
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      await settle(tester);
      expect(api.checks, 3);
      await openAndClose(tester, key.currentState!, pagesOver.values.first());
      expect(api.checks, 3);
    });

    testWidgets('a save that answers after the screen loaded again for another '
        'customer leaves the new status alone', (tester) async {
      _device(sdk, 'did-1');
      api.status = _status(<String>{'emailBulk'});
      final key = await pumpApp(tester);
      await _flip(tester, _mailings);
      api.holdManage = Completer<void>();
      await _tap(tester, find.text(_save));
      expect(api.requests, hasLength(1));

      api.status = _status(<String>{'emailBulk', 'smsBulk'});
      key.currentState!.push(pagesOver.values.first());
      await tester.pumpAndSettle();
      _device(sdk, 'did-2');
      key.currentState!.pop();
      // Save's loader spins: the page's way out, not a settle.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(api.checks, 2);
      expect(_checked(tester, _mailings), isTrue);

      api.holdManage!.complete();
      await settle(tester);
      expect(_checked(tester, _mailings), isTrue);
      expect(_saveEnabled(tester), isFalse);
      await _toastGone(tester);
    });
  });
}
