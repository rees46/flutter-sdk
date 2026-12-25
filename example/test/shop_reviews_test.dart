import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_account.dart';
import 'package:rees46_sdk_example/shop/shop_auth.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_inbox.dart';
import 'package:rees46_sdk_example/shop/shop_product.dart';
import 'package:rees46_sdk_example/shop/shop_reviews.dart';
import 'package:rees46_sdk_example/shop/shop_reviews_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'reviews-test';
const String _waitingText = 'Waiting for your reviews';
const String _anna = '{"phone":"+79991234567","firstName":"Anna"}';

/// The stub's answers, each kept back while [held] is on.
class _Backend implements ShopReviewsBackend {
  _Backend(this.kept);

  final ShopSentReviews kept;
  late final ShopReviewsStub _stub = ShopReviewsStub(
    kept: kept,
    delay: Duration.zero,
  );
  Completer<void>? held;
  bool fails = false;
  int asked = 0;

  Future<T> _answer<T>(Future<T> Function() answer) async {
    asked++;
    await held?.future;
    if (fails) throw const ShopReviewsException('HTTP 500');
    return answer();
  }

  @override
  bool productsInShop = false;

  @override
  Future<List<ShopReviewProduct>> purchases() => _stub.purchases();

  @override
  Future<List<ShopReview>> reviews() =>
      _answer(() async => [...await _stub.reviews(), ...more]);

  /// The server's reviews of products only [find] may know.
  List<ShopReview> more = const [];
  Future<ShopReviewCard?> Function(String product)? find;

  @override
  Future<ShopReview?> send(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  }) => _answer(() => _stub.send(product, rating: rating, text: text));

  @override
  Future<ShopReviewCard?> card(String product) =>
      find?.call(product) ?? _stub.card(product);
}

void main() {
  /// The backends made, by the phone.
  late Map<String, _Backend> backends;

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

  _Backend backend() => backends['+79991234567']!;

  /// [stored] on the device, the account open in a tall window.
  Future<void> openAccount(
    WidgetTester tester, {
    String? stored = _anna,
    Completer<void>? held,
    bool fails = false,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      shopCustomerKey: ?stored,
    });
    SharedPreferences.resetStatic();
    ShopStores.reset();
    backends = {};
    ShopStores.inboxBackend = () => ShopInboxStub(delay: Duration.zero);
    ShopStores.reviewsBackend = (shopId, phone) {
      expect(shopId, _shop);
      return backends[phone] = _Backend(ShopSentReviews.memory())
        ..held = held
        ..fails = fails;
    };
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
      .reviewsBadge;

  PersonalizationNewReviewScreen form(WidgetTester tester) =>
      tester.widget(find.byType(PersonalizationNewReviewScreen));

  Future<void> openReviews(WidgetTester tester) async {
    await tester.tap(find.text('Reviews'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopReviewsScreen), findsOneWidget);
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(find.text(_waitingText));
    await tester.pumpAndSettle();
    expect(find.byType(ShopNewReviewScreen), findsOneWidget);
  }

  /// The number in the row of the products to review; `null` — there is no row.
  int? waiting(WidgetTester tester) =>
      tester
          .widgetList<PersonalizationReviewsScreen>(
            find.byType(PersonalizationReviewsScreen),
          )
          .isEmpty
      ? null
      : int.tryParse(
          tester
                  .widgetList<Text>(
                    find.descendant(
                      of: find.byType(PersonalizationReviewsScreen),
                      matching: find.descendant(
                        of: find.byType(PersonalizationMenuItem),
                        matching: find.byType(Text),
                      ),
                    ),
                  )
                  .map((text) => text.data)
                  .lastOrNull ??
              '',
        );

  /// Taps Send with 5 stars.
  Future<void> send(WidgetTester tester) async {
    await tester.tapAt(
      tester.getCenter(find.byType(PersonalizationReviewStars)) +
          const Offset(52, 0),
    );
    await tester.pump();
    await tester.tap(find.text('Send review'));
    await tester.pump();
  }

  /// Everything is reviewed elsewhere, as an answer for the badge says.
  Future<void> reviewAll(WidgetTester tester) async {
    for (final product in ShopReviewsStub.products) {
      await backend().kept.add(
        ShopReview(
          id: 'elsewhere-${product.pair}',
          product: product.product,
          order: product.order,
          rating: 5,
          card: product.card,
        ),
      );
    }
    unawaited(ShopStores.reviews(_shop)!.refresh());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Back').last);
    await tester.pumpAndSettle();
  }

  testWidgets('signed out there are no Reviews', (tester) async {
    await openAccount(tester, stored: null);
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Reviews'), findsNothing);
    expect(backends, isEmpty);
  });

  testWidgets('the badge is the number of the products to review; a review '
      'sent changes it and is the first in the list; the last one closes the '
      'form', (tester) async {
    await openAccount(tester);
    expect(badge(tester), 3);
    await openReviews(tester);
    final engine = REES46.getInstance(_shop).popups.engine;
    expect(engine.screen, 'reviews');
    expect(waiting(tester), 3);
    PersonalizationUserReview first() => tester
        .widgetList<PersonalizationUserReview>(
          find.byType(PersonalizationUserReview),
        )
        .first;
    expect(first().statusText, 'On moderation');

    await openForm(tester);
    expect(engine.screen, 'new_review');
    // The server's reviews have no photos.
    expect(form(tester).onAddPhotos, isNull);
    expect(find.byType(PersonalizationReviewPhotos), findsNothing);
    for (final type in [ShopReviewsScreen, ShopNewReviewScreen]) {
      expect(
        ModalRoute.of(
          tester.element(find.byType(type, skipOffstage: false)),
        )!.settings.name,
        isNull,
      );
    }
    final names = [for (final item in form(tester).items) item.name];
    await send(tester);
    await tester.pumpAndSettle();
    expect(form(tester).items, hasLength(2));
    expect(find.text(names[1]), findsOneWidget);
    await back(tester);
    expect(waiting(tester), 2);
    expect(find.text(names[0]), findsOneWidget);
    expect(first().rating, 5);
    await back(tester);
    expect(badge(tester), 2);

    await openReviews(tester);
    await tester.tap(find.text(_waitingText));
    await tester.pumpAndSettle();
    await send(tester);
    await tester.pumpAndSettle();
    await send(tester);
    await tester.pumpAndSettle();
    expect(find.byType(ShopNewReviewScreen), findsNothing);
    expect(find.byType(ShopReviewsScreen), findsOneWidget);
    expect(find.text(_waitingText), findsNothing);
    await back(tester);
    expect(badge(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the badge is asked for on every showing of the account; what '
      'does not load leaves it, the screen has its error, or what is known', (
    tester,
  ) async {
    await openAccount(tester, fails: true);
    expect(backend().asked, 1);
    expect(badge(tester), 0);
    await openReviews(tester);
    expect(find.text('Could not load the reviews.'), findsOneWidget);
    expect(backend().asked, 2);
    backend().fails = false;
    await back(tester);
    expect(backend().asked, 3);
    expect(badge(tester), 3);
    backend().fails = true;
    await openReviews(tester);
    expect(find.byType(PersonalizationUserReview), findsWidgets);
    expect(waiting(tester), 3);
    await back(tester);
    expect(badge(tester), 3);
  });

  testWidgets('back from the form after a send the list has the review and '
      'the products left without waiting for the server', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await openForm(tester);
    final names = [for (final item in form(tester).items) item.name];
    await send(tester);
    await tester.pumpAndSettle();
    final held = backend().held = Completer<void>();
    await back(tester);
    expect(waiting(tester), 2);
    expect(find.text(names[0]), findsOneWidget);
    held.complete();
    await tester.pumpAndSettle();
  });

  for (final toAccount in [false, true]) {
    testWidgets('a review sent after the form is left changes '
        '${toAccount ? 'the badge of the account' : 'the list'} at once', (
      tester,
    ) async {
      await openAccount(tester);
      await openReviews(tester);
      await openForm(tester);
      final names = [for (final item in form(tester).items) item.name];
      final held = backend().held = Completer<void>();
      await send(tester);
      // The showings that follow get no answer.
      backend().held = Completer<void>();
      await back(tester);
      expect(waiting(tester), 3);
      if (toAccount) {
        await back(tester);
        // The one on its way does not wait.
        expect(badge(tester), 2);
      }
      held.complete();
      await tester.pumpAndSettle();
      if (toAccount) {
        expect(badge(tester), 2);
      } else {
        expect(waiting(tester), 2);
        expect(find.text(names[0]), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a review sent while the list waits for the names of products '
      'is there at once', (tester) async {
    await openAccount(tester);
    final names = Completer<ShopReviewCard?>();
    backend()
      ..find = ((_) => names.future)
      ..more = const [ShopReview(id: 'x', product: 'x', order: 'x', rating: 3)]
      ..kept.add(
        // On the first page with it.
        const ShopReview(id: 'y', product: 'y', order: 'y', rating: 3),
      );
    await tester.tap(find.text('Reviews'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await openForm(tester);
    final sent = form(tester).items.first.name;
    final held = backend().held = Completer<void>();
    await send(tester);
    backend().held = null;
    // Asked for again and not found in time.
    backend().find = (_) => Completer<ShopReviewCard?>().future;
    await back(tester);
    expect(find.text(sent), findsNothing);
    held.complete();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(sent), findsOneWidget);
    expect(waiting(tester), 2);
    names.complete(null);
    await tester.pump(const Duration(seconds: 11));
  });

  for (final fails in [false, true]) {
    testWidgets('a review on its way with the form left: its product is '
        'neither in the row, the badge nor a new form'
        '${fails ? '; an error gives it back to the three' : ''}', (
      tester,
    ) async {
      await openAccount(tester);
      await openReviews(tester);
      await openForm(tester);
      final names = [for (final item in form(tester).items) item.name];
      final held = backend().held = Completer<void>();
      await send(tester);
      backend().held = null;
      // The form it is sent from has it still.
      expect(form(tester).items, hasLength(3));
      expect(find.text(names[0]), findsOneWidget);
      await back(tester);
      expect(waiting(tester), 2);
      await openForm(tester);
      expect([for (final item in form(tester).items) item.name], names.skip(1));
      if (!fails) await back(tester);
      backend().fails = fails;
      held.complete();
      await tester.pumpAndSettle();
      backend().fails = false;
      if (fails) {
        expect([for (final item in form(tester).items) item.name], names);
        await back(tester);
      }
      expect(waiting(tester), fails ? 3 : 2);
      await back(tester);
      expect(badge(tester), fails ? 3 : 2);
    });
  }

  testWidgets('an error of a review sent with the form left gives its product '
      'back to the list at once', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await openForm(tester);
    final held = backend().held = Completer<void>();
    await send(tester);
    backend().held = null;
    await back(tester);
    expect(waiting(tester), 2);
    backend()
      ..fails = true
      ..held = Completer<void>();
    held.complete();
    await tester.pumpAndSettle();
    expect(waiting(tester), 3);
  });

  testWidgets('a review that is not sent keeps its product and what is typed '
      'on the screen', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await openForm(tester);
    final name = form(tester).items.first.name;
    await tester.enterText(find.byType(EditableText).last, 'Typed');
    final held = backend().held = Completer<void>();
    await send(tester);
    await tester.pump();
    backend().fails = true;
    held.complete();
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(find.text('Typed'), findsOneWidget);
    expect(form(tester).items, hasLength(3));
    // The server may have it after all: the list is asked for.
    backend().fails = false;
    final asked = backend().asked;
    await back(tester);
    expect(backend().asked, asked + 1);
    expect(waiting(tester), 3);
  });

  testWidgets('the row of the waiting with none left does not open the form, '
      'the list loads anew', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await reviewAll(tester);
    // The list is still the one before.
    expect(find.text(_waitingText), findsOneWidget);
    final asked = backend().asked;
    await tester.tap(find.text(_waitingText));
    await tester.pumpAndSettle();
    expect(find.byType(ShopNewReviewScreen), findsNothing);
    expect(backend().asked, asked + 1);
    expect(find.text(_waitingText), findsNothing);
    expect(find.byType(PersonalizationUserReview), findsWidgets);
  });

  testWidgets('the form with no product left closes itself', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await openForm(tester);
    await reviewAll(tester);
    await tester.pumpAndSettle();
    expect(find.byType(ShopNewReviewScreen), findsNothing);
    expect(find.byType(ShopReviewsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Opened when there is none already.
    ShopNewReviewScreen.open(
      tester.element(find.byType(ShopReviewsScreen)),
      _shop,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShopNewReviewScreen), findsNothing);
    expect(find.byType(ShopReviewsScreen), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('reviewed elsewhere while a review is on its way: the form '
        'stays for its ${fails ? 'error' : 'end'}, then closes', (
      tester,
    ) async {
      await openAccount(tester);
      await openReviews(tester);
      await openForm(tester);
      final held = backend().held = Completer<void>();
      await send(tester);
      backend().held = null;
      await reviewAll(tester);
      expect(find.byType(ShopNewReviewScreen), findsOneWidget);
      backend().fails = fails;
      held.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(
        find.text(
          fails
              ? 'Could not send the review. Try again.'
              : 'Thank you! Your review has been sent.',
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ShopNewReviewScreen), findsNothing);
      expect(find.byType(ShopReviewsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a badge that comes after the messages is shown too', (
    tester,
  ) async {
    final held = Completer<void>();
    await openAccount(tester, held: held);
    expect(badge(tester), 0);
    held.complete();
    await tester.pumpAndSettle();
    expect(badge(tester), 3);
  });

  testWidgets('a review that is not sent stays in the form', (tester) async {
    await openAccount(tester);
    await openReviews(tester);
    await openForm(tester);
    backend().fails = true;
    await send(tester);
    await tester.pump();
    expect(find.text('Could not send the review. Try again.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(form(tester).items, hasLength(3));
  });

  testWidgets('the product of a review opens only when it is the shop\'s', (
    tester,
  ) async {
    await openAccount(tester);
    await openReviews(tester);
    PersonalizationReviewsScreen screen() =>
        tester.widget(find.byType(PersonalizationReviewsScreen));
    expect(screen().onProductClick, isNull);
    await back(tester);
    backend().productsInShop = true;
    await openReviews(tester);
    await tester.tap(find.byType(PersonalizationReviewedProduct).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<ShopProductScreen>(find.byType(ShopProductScreen))
          .productId,
      'demo-reviewed-1',
    );
  });

  testWidgets('the reviews are of the phone confirmed by a code', (
    tester,
  ) async {
    await openAccount(
      tester,
      stored: '{"phone":"+79990000000","verifiedPhone":"+79991234567"}',
    );
    expect(backends.keys, ['+79991234567']);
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
    testWidgets('$what: the open reviews and the form leave the stack, a late '
        'answer of the first customer shows nothing', (tester) async {
      await openAccount(tester);
      await openReviews(tester);
      await openForm(tester);
      final held = backend().held = Completer<void>();
      await send(tester);

      await tester.runAsync(change);
      await tester.pumpAndSettle();
      expect(find.byType(ShopNewReviewScreen), findsNothing);
      expect(find.byType(ShopReviewsScreen, skipOffstage: false), findsNothing);
      expect(find.byType(ShopAccountScreen), findsOneWidget);
      held.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(PersonalizationToast), findsNothing);
      if (ShopStores.reviews(_shop) == null) {
        expect(find.text('Reviews'), findsNothing);
        expect(backends, hasLength(1));
      } else {
        expect(backends, hasLength(2));
        expect(badge(tester), 3);
      }
    });
  }
}
