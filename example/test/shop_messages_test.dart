import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_auth.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_inbox.dart';
import 'package:rees46_sdk_example/shop/shop_messages.dart';
import 'package:rees46_sdk_example/shop/shop_reviews_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'messages-test';
const String _anna = '{"phone":"+79991234567","firstName":"Anna"}';

/// The stub's answers, each kept back while [held] is on; the phones asked for.
class _Backend implements ShopInboxBackend {
  final ShopInboxStub _stub = ShopInboxStub(delay: Duration.zero);
  final List<String> phones = [];
  Completer<void>? held;
  bool fails = false;

  Future<T> _answer<T>(String phone, Future<T> Function() answer) async {
    phones.add(phone);
    await held?.future;
    if (fails) throw const ShopInboxException('HTTP 500');
    return answer();
  }

  @override
  Future<List<ShopInboxBox>> boxes(String phone) =>
      _answer(phone, () => _stub.boxes(phone));

  @override
  Future<ShopInboxBatch> page(String phone, String boxId, int page) =>
      _answer(phone, () => _stub.page(phone, boxId, page));

  @override
  void opened(List<ShopInboxItem> items) {}
}

void main() {
  late _Backend backend;

  setUp(() {
    PersonalizationFavorites.resetForTesting();
    REES46.debugFactory = (config) => PersonalizationSdk(shopId: config.shopId);
    REES46.initialize(const REES46Config(shopId: _shop));
  });

  tearDown(() {
    REES46.reset();
    ShopStores.reset();
    PersonalizationFavorites.resetForTesting();
  });

  /// [stored] on the device, the account open in a tall window.
  Future<void> openAccount(
    WidgetTester tester, {
    String? stored = _anna,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      shopCustomerKey: ?stored,
    });
    SharedPreferences.resetStatic();
    ShopStores.reset();
    backend = _Backend();
    ShopStores.inboxBackend = () => backend;
    ShopStores.reviewsBackend = (_, _) =>
        ShopReviewsStub(kept: ShopSentReviews.memory(), delay: Duration.zero);
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: demoTheme(Brightness.light),
        home: const Scaffold(
          body: SafeArea(child: ShopHeader(shopId: _shop)),
        ),
      ),
    );
    await tester.runAsync(() => ShopStores.customer(_shop).ready);
    await tester.tap(find.bySemanticsLabel('Account'));
    await tester.pumpAndSettle();
  }

  int? badge(WidgetTester tester) => tester
      .widget<PersonalizationAccountScreen>(
        find.byType(PersonalizationAccountScreen),
      )
      .messagesBadge;

  Future<void> openMessages(WidgetTester tester) async {
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopMessagesScreen), findsOneWidget);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Back').last);
    await tester.pumpAndSettle();
  }

  testWidgets('signed out there are no Messages', (tester) async {
    await openAccount(tester, stored: null);
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Messages'), findsNothing);
    expect(backend.phones, isEmpty);
  });

  testWidgets('the badge is the sum of the unread; a group opened is read, '
      'and the badge follows; read stays read on the device', (tester) async {
    await openAccount(tester);
    expect(badge(tester), 8);
    await openMessages(tester);
    final screen = tester.widget<PersonalizationMessagesScreen>(
      find.byType(PersonalizationMessagesScreen),
    );
    expect(screen.shopId, _shop);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'messages');
    List<int> unread() => [
      for (final card in tester.widgetList<PersonalizationMessageGroup>(
        find.byType(PersonalizationMessageGroup),
      ))
        card.unreadCount,
    ];
    expect(unread(), [5, 2, 1]);

    await tester.tap(find.text('Promotions'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopMessageGroupScreen), findsOneWidget);
    expect(REES46.getInstance(_shop).popups.engine.screen, 'message_group');
    for (final type in [ShopMessagesScreen, ShopMessageGroupScreen]) {
      expect(
        ModalRoute.of(
          tester.element(find.byType(type, skipOffstage: false)),
        )!.settings.name,
        isNull,
      );
    }
    await back(tester);
    expect(unread(), [5, 0, 1]);
    await back(tester);
    expect(badge(tester), 6);

    // The next launch.
    ShopStores.reset();
    final again = ShopInbox(
      backend: backend,
      phone: '+79991234567',
      reads: ShopInboxReads(
        shopId: _shop,
        phone: '+79991234567',
        preferences: SharedPreferences.getInstance(),
      ),
    );
    await tester.runAsync(again.groups);
    expect(again.unread, 6);
  });

  testWidgets('a tap on a message with a link opens it; one without a link is '
      'not a button', (tester) async {
    await openAccount(tester);
    await openMessages(tester);
    final opened = <Object?>[];
    const channel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.personalization_flutter_sdk.PersonalizationHostApi.openUrl',
      StandardMessageCodec(),
    );
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockDecodedMessageHandler<Object?>(channel, (message) async {
        opened.addAll(message! as List<Object?>);
        return <Object?>[true];
      });
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(channel, null),
    );
    await tester.tap(find.text('Promotions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekend sale'));
    await tester.pumpAndSettle();
    expect(opened, ['https://rees46.ru']);
    await back(tester);
    await tester.tap(find.text('Bonuses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('120 bonuses added'));
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
  });

  testWidgets('Mark all as read: no unread in the list, no badge', (
    tester,
  ) async {
    await openAccount(tester);
    await openMessages(tester);
    await tester.tap(find.bySemanticsLabel('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Mark all as read'), findsNothing);
    expect(find.byType(PersonalizationBadge), findsNothing);
    await back(tester);
    expect(badge(tester), 0);
  });

  testWidgets('messages that do not load: the screen\'s error; the badge '
      'stays as it was', (tester) async {
    await openAccount(tester);
    backend.fails = true;
    await openMessages(tester);
    expect(find.text('Could not load the messages.'), findsOneWidget);
    await back(tester);
    expect(badge(tester), 8);
  });

  testWidgets('the messages are of the phone confirmed by a code, not of one '
      'typed in "Personal info"', (tester) async {
    await openAccount(
      tester,
      stored: '{"phone":"+79990000000","verifiedPhone":"+79991234567"}',
    );
    expect(backend.phones.toSet(), {'+79991234567'});
  });

  for (final (what, change) in <(String, Future<void> Function())>[
    ('signed out', () => ShopStores.customer(_shop).signOut()),
    (
      'another customer signed in',
      () => ShopStores.customer(
        _shop,
      ).signIn(const ShopCustomer(phone: '+79990000000')),
    ),
  ]) {
    testWidgets('$what: the open messages and the open group leave the stack, '
        'a late answer of the first customer shows nothing', (tester) async {
      await openAccount(tester);
      await openMessages(tester);
      final first = ShopStores.inbox(_shop)!;
      final held = backend.held = Completer<void>();
      await tester.tap(find.text('Orders'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ShopMessageGroupScreen), findsOneWidget);

      backend.held = null;
      backend.phones.clear();
      await tester.runAsync(change);
      await tester.pumpAndSettle();
      expect(find.byType(ShopMessageGroupScreen), findsNothing);
      expect(
        find.byType(ShopMessagesScreen, skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(ShopAccountScreen), findsOneWidget);
      held.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final now = ShopStores.inbox(_shop);
      expect(now, isNot(first));
      if (now == null) {
        expect(find.text('Messages'), findsNothing);
        expect(backend.phones, isEmpty);
      } else {
        expect(backend.phones.toSet(), {'+79990000000'});
        expect(badge(tester), 8);
      }
    });
  }
}
