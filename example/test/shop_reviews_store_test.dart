import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:rees46_sdk_example/shop/shop_orders_store.dart';
import 'package:rees46_sdk_example/shop/shop_otp.dart';
import 'package:rees46_sdk_example/shop/shop_reviews_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The demo's reviews with a transport of the test's own: nothing goes to a server.

const String _id = 'reviews-test-shop';
const String _secret = 'reviews-test-secret-0123';
const String _phone = '+7 (999) 123-45-67';
const String _digits = '79991234567';

final ShopSecret _pair = ShopSecret.of(shopId: _id, secret: _secret)!;

/// A transport that keeps the calls and answers each with [answer].
class _Transport {
  _Transport(this.answer);

  FutureOr<ShopOtpResponse> Function(ShopOtpRequest request) answer;
  final List<ShopOtpRequest> calls = <ShopOtpRequest>[];

  Future<ShopOtpResponse> call(ShopOtpRequest request) async {
    calls.add(request);
    return answer(request);
  }
}

ShopOtpResponse _json(int status, Object? json) =>
    ShopOtpResponse(status, jsonEncode(json));

ShopOtpResponse _list(List<Object?> reviews) => _json(200, {
  'status': 'success',
  'payload': {'reviews': reviews},
});

/// An error as the server gives it, in the payload.
ShopOtpResponse _error(int status, String message) => _json(status, {
  'status': 'error',
  'payload': {'message': message},
});

Map<String, Object?> _review(
  int id, {
  String product = 'p1',
  String order = 'o1',
  Object? rating = 5,
  Object? comment,
  Object? state = 'published',
  Object? createdAt = '2026-10-07T02:35:06.374Z',
}) => {
  'id': id,
  'product': product,
  'order': order,
  'rating': rating,
  'comment': comment,
  'state': state,
  'created_at': createdAt,
};

ShopCartLine _line(String id) => ShopCartLine(
  id: id,
  name: 'Name $id',
  image: 'https://pic/$id',
  price: 10,
  priceText: r'$10',
  currency: r'$',
);

/// [orders], newest first: the order id and its products.
Future<ShopOrderHistory> _history(List<(String, List<String>)> orders) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    shopOrdersKey: jsonEncode([
      for (final (id, products) in orders)
        ShopOrder(
          id: id,
          placedAt: 1,
          lines: [for (final product in products) _line(product)],
          total: 10,
        ).toJson(),
    ]),
  });
  SharedPreferences.resetStatic();
  final history = ShopOrderHistory(
    preferences: SharedPreferences.getInstance(),
  );
  await history.ready;
  return history;
}

Future<ShopReviewsServer> _server(
  _Transport transport, {
  List<(String, List<String>)> orders = const [],
  Future<catalog.Product?> Function(String id)? productInfo,
  Duration timeout = shopOtpTimeout,
  String phone = _phone,
}) async => ShopReviewsServer(
  _pair,
  phone: phone,
  orders: await _history(orders),
  productInfo: productInfo ?? (_) async => null,
  transport: transport.call,
  timeout: timeout,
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

const ShopReviewProduct _product = ShopReviewProduct(
  product: 'p1',
  order: 'o1',
  card: ShopReviewCard(name: 'Name p1'),
);

/// 10 reviews of products only the catalogue may know, a product to review.
class _Catalogue implements ShopReviewsBackend {
  _Catalogue(this.find);

  final Future<ShopReviewCard?> Function(String product) find;

  @override
  bool get productsInShop => true;

  @override
  Future<List<ShopReviewProduct>> purchases() async => const [
    ShopReviewProduct(
      product: 'p9',
      order: 'o9',
      card: ShopReviewCard(name: 'Product p9'),
    ),
  ];

  @override
  Future<List<ShopReview>> reviews() async => [
    for (var i = 1; i < 11; i++)
      ShopReview(id: '$i', product: 'x$i', order: 'o1', rating: 5),
  ];

  @override
  Future<ShopReview?> send(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  }) async => null;

  @override
  Future<ShopReviewCard?> card(String product) => find(product);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the text of a review', () {
    test('its parts with labels by a blank line, the empty ones left out; a '
        'comment alone has no label; nothing — null', () {
      for (final (form, text) in [
        (
          const PersonalizationReviewForm(
            rating: 5,
            recommended: true,
            advantages: ' Light ',
            disadvantages: 'Small',
            comment: 'Good\nbuy',
          ),
          'Recommendation: Yes\n\nAdvantages: Light\n\nDisadvantages: Small'
              '\n\nComment: Good\nbuy',
        ),
        (
          const PersonalizationReviewForm(
            rating: 1,
            recommended: false,
            comment: 'Bad',
          ),
          'Recommendation: No\n\nComment: Bad',
        ),
        (
          const PersonalizationReviewForm(rating: 1, disadvantages: 'Small'),
          'Disadvantages: Small',
        ),
        (const PersonalizationReviewForm(rating: 5, comment: ' Good '), 'Good'),
        (const PersonalizationReviewForm(rating: 5, comment: '  '), null),
      ]) {
        expect(shopReviewText(form), text);
      }
    });

    test('a comment alone that begins as a part has its label, and is read '
        'back as the comment', () {
      for (final comment in [
        'Recommendation: Yes',
        'Advantages: none',
        'Disadvantages: none\n\nReally',
        'Comment: no',
        'Advantages:',
      ]) {
        final text = shopReviewText(
          PersonalizationReviewForm(rating: 1, comment: comment),
        );
        expect(text, 'Comment: $comment');
        final (:recommended, :sections) = shopReviewParts(text);
        expect(recommended, isNull);
        expect(sections.single.title, 'Comment');
        expect(sections.single.text, comment);
      }
      expect(
        shopReviewText(
          const PersonalizationReviewForm(
            rating: 1,
            comment: 'No advantages: none',
          ),
        ),
        'No advantages: none',
      );
    });

    test('is read back; a paragraph without a label goes on with its part; any '
        'other text is one comment', () {
      (bool?, List<(String, String)>) parts(String? text) {
        final (:recommended, :sections) = shopReviewParts(text);
        return (
          recommended,
          [for (final section in sections) (section.title, section.text)],
        );
      }

      expect(
        parts(
          shopReviewText(
            const PersonalizationReviewForm(
              rating: 5,
              recommended: true,
              advantages: 'One\n\nTwo',
              disadvantages: 'Three',
              comment: 'Four',
            ),
          ),
        ).toString(),
        (
          true,
          [
            ('Advantages', 'One\n\nTwo'),
            ('Disadvantages', 'Three'),
            ('Comment', 'Four'),
          ],
        ).toString(),
      );
      for (final (text, recommended, sections) in [
        ('Recommendation: No', false, <(String, String)>[]),
        (
          'Recommendation: Yes\r\n\r\nComment: Good',
          true,
          [('Comment', 'Good')],
        ),
        ('Good', null, [('Comment', 'Good')]),
        ('Good\n\nAdvantages: x', null, [('Comment', 'Good\n\nAdvantages: x')]),
        ('Recommendation: Maybe', null, [('Comment', 'Recommendation: Maybe')]),
        (
          'Recommendation: Yes\n\nof course',
          null,
          [('Comment', 'Recommendation: Yes\n\nof course')],
        ),
        // Not in the order the demo writes them: text of the part before.
        (
          'Comment: Good\n\nAdvantages: x',
          null,
          [('Comment', 'Good\n\nAdvantages: x')],
        ),
        ('  ', null, <(String, String)>[]),
        (null, null, <(String, String)>[]),
      ]) {
        final (gotRecommended, gotSections) = parts(text);
        expect(gotRecommended, recommended, reason: '$text');
        expect(gotSections, sections, reason: '$text');
      }
    });
  });

  group('the server', () {
    test(
      'the list: GET /reviews/client with the digits of the phone',
      () async {
        final transport = _Transport((_) => _list([_review(2), _review(1)]));
        final reviews = await (await _server(transport)).reviews();
        expect([for (final review in reviews) review.id], ['2', '1']);
        final call = transport.calls.single;
        expect(call.method, 'GET');
        expect(call.body, isNull);
        expect(
          call.uri.origin + call.uri.path,
          'https://$shopOtpHost/reviews/client',
        );
        expect(shopOtpHost, 'api.rees46.ru');
        expect(call.uri.queryParameters, {
          'shop_id': _id,
          'shop_secret': _secret,
          'phone': _digits,
        });
      },
    );

    test(
      'the send: POST /reviews/create, no comment when there is none',
      () async {
        final transport = _Transport(
          (_) => _json(200, {
            'status': 'success',
            'payload': {'review': _review(77, state: 'moderation')},
          }),
        );
        final server = await _server(transport);
        final sent = await server.send(_product, rating: 4, text: 'Good');
        expect(sent!.id, '77');
        expect(sent.state, ShopReviewState.moderation);
        expect((sent.product, sent.order, sent.rating), ('p1', 'o1', 4));
        await server.send(_product, rating: 1, text: null);
        final call = transport.calls.first;
        expect(call.method, 'POST');
        expect('${call.uri}', 'https://api.rees46.ru/reviews/create');
        expect(jsonDecode(call.body!), {
          'shop_id': _id,
          'shop_secret': _secret,
          'phone': _digits,
          'product': 'p1',
          'order': 'o1',
          'rating': 4,
          'comment': 'Good',
        });
        expect(
          jsonDecode(transport.calls.last.body!),
          isNot(contains('comment')),
        );
      },
    );

    test('no phone: nothing is asked or sent', () async {
      final transport = _Transport((_) => _list(const []));
      final server = await _server(transport, phone: '');
      expect(await server.reviews(), isEmpty);
      await expectLater(
        server.send(_product, rating: 5, text: null),
        throwsA(isA<ShopReviewsException>()),
      );
      expect(transport.calls, isEmpty);
    });

    test('404 "User not found" — no reviews; "Review already exists" — null: '
        'counted as sent', () async {
      for (final answer in [
        _error(404, 'User not found'),
        _json(404, {'status': 'error', 'message': 'User not found'}),
      ]) {
        final server = await _server(_Transport((_) => answer));
        expect(await server.reviews(), isEmpty);
      }
      final server = await _server(
        _Transport((_) => _error(400, 'Review already exists')),
      );
      expect(await server.send(_product, rating: 5, text: null), isNull);
    });

    test(
      'anything else is an error; the log has the status or the kind only',
      () async {
        for (final (answer, reason) in <(ShopOtpResponse Function(), String)>[
          (() => _error(403, 'Invalid $_secret $_digits'), 'HTTP 403'),
          (() => _error(400, 'Missing order'), 'HTTP 400'),
          (() => _error(404, 'Page not found'), 'HTTP 404'),
          (() => const ShopOtpResponse(200, 'not json $_secret'), 'HTTP 200'),
          (() => _json(200, {'status': 'error'}), 'HTTP 200'),
          (() => _json(200, [1]), 'HTTP 200'),
          (() => const ShopOtpResponse(500, ''), 'HTTP 500'),
          (
            () => throw HttpException(
              'closed',
              uri: Uri.parse('https://x/?shop_secret=$_secret&phone=$_digits'),
            ),
            'HttpException',
          ),
        ]) {
          final server = await _server(_Transport((_) => answer()));
          final logs = await _logs(() async {
            for (final call in <Future<Object?> Function()>[
              server.reviews,
              () => server.send(_product, rating: 5, text: 'Private'),
            ]) {
              await expectLater(
                call(),
                throwsA(
                  isA<ShopReviewsException>().having(
                    (error) => '$error',
                    'text',
                    'ShopReviewsException($reason)',
                  ),
                ),
              );
            }
          });
          expect(logs, contains(reason));
          for (final private in [_secret, _digits, _id, 'Private', 'Invalid']) {
            expect(logs, isNot(contains(private)));
          }
        }
      },
    );

    test('a call that hangs is given up', () async {
      final server = await _server(
        _Transport((_) => Completer<ShopOtpResponse>().future),
        timeout: const Duration(milliseconds: 20),
      );
      expect(shopOtpTimeout, const Duration(seconds: 10));
      await _logs(
        () => expectLater(
          server.reviews(),
          throwsA(
            isA<ShopReviewsException>().having(
              (error) => error.reason,
              'reason',
              'TimeoutException',
            ),
          ),
        ),
      );
    });

    test('a review: numbers as text, an unknown state without a status, no '
        'date; without a product or a rating it is not shown', () {
      final review = shopReviewOf(
        _review(
          1,
          rating: '4',
          comment: 'Text',
          state: 'archived',
          createdAt: 'soon',
        ),
      )!;
      expect(review.rating, 4);
      expect(review.text, 'Text');
      expect(review.state, isNull);
      expect(review.createdAt, isNull);
      expect(shopReviewOf(_review(1, rating: 9))!.rating, 5);
      expect(
        shopReviewOf(_review(1))!.createdAt,
        DateTime.utc(2026, 10, 7, 2, 35, 6, 374).toLocal(),
      );
      for (final broken in [
        null,
        'x',
        _review(1, product: ''),
        _review(1, rating: null),
      ]) {
        expect(shopReviewOf(broken), isNull);
      }
    });
  });

  group('for the kit', () {
    test('the statuses, the date, the parts, the product of the orders; pages '
        'of 10 with the total, one call for all of them', () async {
      final transport = _Transport(
        (_) => _list([
          _review(
            30,
            state: 'moderation',
            rating: 4,
            comment: 'Recommendation: Yes\n\nComment: Good',
          ),
          _review(29, order: 'o2', state: 'rejected'),
          _review(28, order: 'o3', state: 'other'),
          for (var id = 27; id > 9; id--) _review(id, order: 'old$id'),
        ]),
      );
      final reviews = ShopReviews(
        await _server(
          transport,
          orders: [
            ('o1', ['p1']),
          ],
        ),
      );
      final page = await reviews.page(1);
      expect(page.reviews, hasLength(10));
      expect((page.total, page.hasMore, page.waitingCount), (21, true, 0));
      final first = page.reviews.first;
      final at = DateTime.utc(2026, 10, 7, 2, 35).toLocal();
      expect(first.id, '30');
      expect(first.name, 'Name p1');
      expect(first.imageUrl, 'https://pic/p1');
      expect(first.rating, 4);
      expect(first.date, shopDateText(at));
      expect(
        first.time,
        '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}',
      );
      expect(first.recommendation, 'I recommend this product');
      expect(first.sections.single.text, 'Good');
      expect(
        [
          for (final review in page.reviews.take(4))
            (review.statusText, review.status),
        ],
        [
          ('On moderation', PersonalizationStatusView.warning),
          ('Rejected', PersonalizationStatusView.danger),
          (null, PersonalizationStatusView.info),
          ('Published', PersonalizationStatusView.success),
        ],
      );
      final second = await reviews.page(2);
      final third = await reviews.page(3);
      expect(second.reviews.first.id, '20');
      expect(second.hasMore, isTrue);
      expect([for (final review in third.reviews) review.id], ['10']);
      expect(third.hasMore, isFalse);
      expect(transport.calls, hasLength(1));
      expect(reviews.productOf('30'), 'p1');
    });

    test('waiting: the products of the orders without a review for this '
        'product of this order, one of a kind per order', () async {
      final reviews = ShopReviews(
        await _server(
          _Transport((_) => _list([_review(1), _review(2, product: 'p2')])),
          orders: [
            ('o2', ['p1', 'p3', 'p1']),
            ('o1', ['p1', 'p2', 'p4']),
          ],
        ),
      );
      expect(reviews.waiting, isEmpty);
      var told = 0;
      reviews.addListener(() => told++);
      await reviews.refresh();
      expect(told, 1);
      expect(
        [for (final item in reviews.waiting) (item.id, item.name)],
        [
          (shopReviewPair('p1', 'o2'), 'Name p1'),
          (shopReviewPair('p3', 'o2'), 'Name p3'),
          (shopReviewPair('p4', 'o1'), 'Name p4'),
        ],
      );
      expect((await reviews.page(1)).waitingCount, 3);
    });

    test('sent: out of the waiting at once and first in the list, also when '
        'the server does not list it yet; listed — once', () async {
      var listed = <Object?>[_review(1, order: 'old')];
      final transport = _Transport(
        (request) => request.method == 'GET'
            ? _list(listed)
            : _json(200, {
                'status': 'success',
                'payload': {'review': _review(9, state: 'moderation')},
              }),
      );
      final reviews = ShopReviews(
        await _server(
          transport,
          orders: [
            ('o1', ['p1', 'p2']),
          ],
        ),
      );
      await reviews.refresh();
      var told = 0;
      reviews.addListener(() => told++);
      final result = await reviews.submit(
        reviews.waiting.first,
        const PersonalizationReviewForm(rating: 3, comment: 'Fine'),
      );
      expect(result, isA<PersonalizationReviewSubmitOk>());
      // On its way, then sent.
      expect(told, 2);
      List<String> waiting() => [for (final item in reviews.waiting) item.name];
      expect(waiting(), ['Name p2']);
      // The first page after: at once, the server is not asked.
      final asked = transport.calls.length;
      for (final (server, status) in [
        (null, 'On moderation'),
        (listed, 'On moderation'),
        ([_review(9), ...listed], 'Published'),
      ]) {
        if (server != null) listed = server;
        final page = await reviews.page(1);
        expect([for (final review in page.reviews) review.id], ['9', '1']);
        expect(page.reviews.first.statusText, status);
        expect((page.total, page.waitingCount), (2, 1));
        expect(
          transport.calls.length > asked,
          server != null,
          reason: 'the server is asked from the second one on',
        );
      }
    });

    test(
      'sent: the pages after the first go on from the list with it',
      () async {
        final transport = _Transport(
          (request) => request.method == 'GET'
              ? _list([
                  for (var id = 20; id > 0; id--) _review(id, order: 'old$id'),
                ])
              : _json(200, {
                  'status': 'success',
                  'payload': {'review': _review(99, state: 'moderation')},
                }),
        );
        final reviews = ShopReviews(
          await _server(
            transport,
            orders: [
              ('o1', ['p1']),
            ],
          ),
        );
        await reviews.page(1);
        await reviews.submit(
          reviews.waiting.single,
          const PersonalizationReviewForm(rating: 3),
        );
        final pages = [for (var i = 1; i < 4; i++) await reviews.page(i)];
        expect(
          [
            for (final page in pages)
              for (final review in page.reviews) review.id,
          ],
          ['99', for (var id = 20; id > 0; id--) '$id'],
        );
        expect(transport.calls, hasLength(2));
      },
    );

    test('the server fails: what is known is listed; nothing is — the '
        'error', () async {
      var fails = false;
      final transport = _Transport(
        (_) => fails ? _error(500, 'x') : _list([_review(1, order: 'old')]),
      );
      final reviews = ShopReviews(
        await _server(
          transport,
          orders: [
            ('o1', ['p1', 'p2']),
          ],
        ),
      );
      await _logs(() async {
        fails = true;
        await expectLater(
          reviews.page(1),
          throwsA(isA<ShopReviewsException>()),
        );
        fails = false;
        await reviews.refresh();
        fails = true;
        final page = await reviews.page(1);
        expect([for (final review in page.reviews) review.id], ['1']);
        expect(page.waitingCount, 2);
        // The badge keeps its own error.
        await expectLater(
          reviews.refresh(),
          throwsA(isA<ShopReviewsException>()),
        );
      });
    });

    test(
      '"already exists" is sent: no longer waiting; an error leaves it',
      () async {
        final transport = _Transport((_) => _list(const []));
        final reviews = ShopReviews(
          await _server(
            transport,
            orders: [
              ('o1', ['p1']),
            ],
          ),
        );
        await reviews.refresh();
        final item = reviews.waiting.single;
        const form = PersonalizationReviewForm(rating: 3);
        await _logs(() async {
          transport.answer = (_) => _error(400, 'Product not found');
          expect(
            await reviews.submit(item, form),
            isA<PersonalizationReviewSubmitError>().having(
              (error) => error.message,
              'message',
              isNull,
            ),
          );
        });
        expect(reviews.waiting, hasLength(1));
        transport.answer = (_) => _error(400, 'Review already exists');
        expect(
          await reviews.submit(item, form),
          isA<PersonalizationReviewSubmitOk>(),
        );
        expect(reviews.waiting, isEmpty);
      },
    );

    test('an answer overtaken by a newer one changes nothing', () async {
      final answers = <Completer<ShopOtpResponse>>[];
      final reviews = ShopReviews(
        await _server(
          _Transport((_) {
            answers.add(Completer<ShopOtpResponse>());
            return answers.last.future;
          }),
          orders: [
            ('o1', ['p1', 'p2']),
          ],
        ),
      );
      final first = reviews.page(1);
      final second = reviews.page(1);
      await pumpEventQueue();
      answers[1].complete(_list([_review(2), _review(1, product: 'p2')]));
      await second;
      expect(reviews.waiting, isEmpty);
      answers[0].complete(_list(const []));
      await first;
      expect(reviews.waiting, isEmpty);
    });

    test('the products to review are of the orders on the device, whole: only '
        'the reviews are asked of the server, and their failure leaves the '
        'products as they were', () async {
      final transport = _Transport((_) => _list([_review(1)]));
      final reviews = ShopReviews(
        await _server(
          transport,
          orders: [
            ('o2', ['p3']),
            ('o1', ['p1', 'p2']),
          ],
        ),
      );
      await reviews.page(1);
      expect(reviews.waiting, hasLength(2));
      transport.answer = (_) => _error(500, 'Down');
      await _logs(() => reviews.page(1));
      expect(reviews.waiting, hasLength(2));
      expect(
        {for (final call in transport.calls) call.uri.path},
        {'/reviews/client'},
      );
    });

    test('a review on its way is not sent twice, its product does not wait '
        'meanwhile; an error gives it back', () async {
      final answers = <Completer<ShopOtpResponse>>[];
      final reviews = ShopReviews(
        await _server(
          _Transport((request) {
            if (request.method == 'GET') return _list(const []);
            answers.add(Completer<ShopOtpResponse>());
            return answers.last.future;
          }),
          orders: [
            ('o1', ['p1', 'p2']),
          ],
        ),
      );
      await reviews.refresh();
      final counts = <int>[];
      reviews.addListener(() => counts.add(reviews.waiting.length));
      final item = reviews.waiting.first;
      const form = PersonalizationReviewForm(rating: 5, comment: 'First');
      const again = PersonalizationReviewForm(rating: 1, comment: 'Second');
      final first = reviews.submit(item, form);
      final second = reviews.submit(item, again);
      await pumpEventQueue();
      expect(answers, hasLength(1));
      expect(reviews.waiting.single.id, isNot(item.id));
      expect((await reviews.page(1)).waitingCount, 1);
      await _logs(() async {
        answers.single.complete(_error(500, 'Down'));
        expect(await first, isA<PersonalizationReviewSubmitError>());
        expect(await second, isA<PersonalizationReviewSubmitError>());
      });
      expect(reviews.waiting.first.id, item.id);
      expect(counts, [1, 1, 2]);

      final other = reviews.submit(reviews.waiting.last, form);
      final third = reviews.submit(item, form);
      await pumpEventQueue();
      expect(answers, hasLength(3));
      expect(reviews.waiting, isEmpty);
      for (final answer in answers.skip(1)) {
        answer.complete(
          _json(200, {'status': 'success', 'payload': <String, Object?>{}}),
        );
      }
      await Future.wait([other, third]);
      expect(reviews.waiting, isEmpty);
      final page = await reviews.page(1);
      expect(page.total, 2);
      expect(page.reviews.first.sections.single.text, 'First');
    });

    testWidgets('the catalogue holds the page for 5 seconds at most, not at '
        'all after a send; what comes later is there for the next page', (
      tester,
    ) async {
      final answers = <String, Completer<ShopReviewCard?>>{};
      final reviews = ShopReviews(
        _Catalogue((id) => (answers[id] = Completer<ShopReviewCard?>()).future),
      );
      final pages = <PersonalizationReviewsPage>[];
      unawaited(reviews.page(1).then(pages.add));
      await tester.pump(const Duration(milliseconds: 4900));
      expect(pages, isEmpty);
      expect(answers, hasLength(4));
      await tester.pump(const Duration(milliseconds: 200));
      expect(pages.single.reviews, hasLength(10));
      expect(pages.single.reviews.first.name, 'x1');

      final logs = await _logs(() async {
        // The calls are given up, then one of them is answered.
        await tester.pump(const Duration(seconds: 30));
        answers['x1']!.complete(const ShopReviewCard(name: 'Late x1'));
        await tester.pump();
      });
      expect(logs, contains('TimeoutException'));
      await reviews.submit(
        reviews.waiting.single,
        const PersonalizationReviewForm(rating: 5),
      );
      unawaited(reviews.page(1).then(pages.add));
      await tester.pump();
      expect(pages, hasLength(2));
      expect(pages.last.reviews.first.name, 'Late x1');
      expect(pages.last.reviews.last.name, 'x10');
    });

    test('a product of no order comes from the catalogue, 4 at a time, once; '
        'not found — its id; a failure is asked for again', () async {
      final asked = <String>[];
      final answers = <Completer<catalog.Product?>>[];
      final reviews = ShopReviews(
        await _server(
          _Transport(
            (_) => _list([
              for (var i = 1; i < 7; i++) _review(i, product: 'x$i'),
              _review(7, product: 'x1', order: 'o7'),
            ]),
          ),
          productInfo: (id) {
            asked.add(id);
            answers.add(Completer<catalog.Product?>());
            return answers.last.future;
          },
        ),
      );
      final loading = reviews.page(1);
      await pumpEventQueue();
      expect(asked, ['x1', 'x2', 'x3', 'x4']);
      answers[0].complete(
        const catalog.Product(
          id: 'x1',
          name: 'Catalogue x1',
          brand: 'Brand',
          url: '',
          price: 1,
          currency: r'$',
          imageUrl: 'https://pic/full',
        ),
      );
      answers[1].completeError(StateError('no network'));
      await pumpEventQueue();
      expect(asked, hasLength(6));
      late PersonalizationReviewsPage page;
      final logs = await _logs(() async {
        for (final answer in answers.skip(2)) {
          answer.complete(null);
        }
        page = await loading;
      });
      expect(logs, isEmpty);
      final first = page.reviews.first;
      expect(
        (first.name, first.brand, first.imageUrl),
        ('Catalogue x1', 'Brand', 'https://pic/full'),
      );
      expect(page.reviews.last.name, 'Catalogue x1');
      expect(page.reviews[1].name, 'x2');
      expect(page.reviews[2].name, 'x3');
      asked.clear();
      final again = reviews.page(1);
      await pumpEventQueue();
      expect(asked, ['x2']);
      answers.last.complete(null);
      await again;
    });
  });

  group('the stub', () {
    ShopReviewsStub stub([ShopSentReviews? kept]) => ShopReviewsStub(
      kept: kept ?? ShopSentReviews.memory(),
      delay: Duration.zero,
    );

    test(
      '3 products to review and 12 reviews: every status, different '
      'ratings, with a recommendation and without, with photos and without',
      () async {
        final reviews = ShopReviews(stub());
        final page = await reviews.page(1);
        expect((page.reviews.length, page.total), (10, 12));
        expect((page.hasMore, page.waitingCount), (true, 3));
        final all = [...page.reviews, ...(await reviews.page(2)).reviews];
        expect({for (final review in all) review.id}, hasLength(12));
        expect(
          {for (final review in all) review.statusText},
          {'On moderation', 'Published', 'Rejected'},
        );
        expect({for (final review in all) review.rating}, {1, 2, 3, 4, 5});
        expect(
          {for (final review in all) review.recommendation},
          {'I recommend this product', 'I do not recommend this product', null},
        );
        expect(
          {for (final review in all) review.photos.isEmpty},
          {true, false},
        );
        expect([
          for (final review in all)
            for (final photo in [review.image!, ...review.photos])
              if (!File((photo as AssetImage).assetName).existsSync()) photo,
        ], isEmpty);
        // The stub's products have no page in the shop.
        expect(reviews.productOf(all.first.id), isNull);
      },
    );

    test(
      'a review sent is the first, on moderation, and stays on the device '
      'for this customer of this shop; the phone is not in the key',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        SharedPreferences.resetStatic();
        ShopSentReviews kept([String phone = _phone, String shop = _id]) =>
            ShopSentReviews(
              shopId: shop,
              phone: phone,
              preferences: SharedPreferences.getInstance(),
            );
        final reviews = ShopReviews(stub(kept()));
        await reviews.refresh();
        final item = reviews.waiting[1];
        await reviews.submit(
          item,
          const PersonalizationReviewForm(
            rating: 4,
            recommended: false,
            comment: 'Fine',
          ),
        );
        expect(reviews.waiting, hasLength(2));

        final again = ShopReviews(stub(kept('79991234567')));
        final page = await again.page(1);
        expect((page.total, page.waitingCount), (13, 2));
        final first = page.reviews.first;
        expect(first.name, item.name);
        expect(first.brand, item.brand);
        expect(first.image, item.image);
        expect(first.rating, 4);
        expect(first.statusText, 'On moderation');
        expect(first.recommendation, 'I do not recommend this product');
        expect(first.sections.single.text, 'Fine');
        expect(first.date, shopDateText(DateTime.now()));

        for (final other in [
          kept('+79990000000'),
          kept(_phone, 'other-shop'),
        ]) {
          expect((await ShopReviews(stub(other)).page(1)).waitingCount, 3);
        }
        final prefs = await SharedPreferences.getInstance();
        for (final key in prefs.getKeys()) {
          expect(key, isNot(contains('9991234567')));
          expect('${prefs.get(key)}', isNot(contains('9991234567')));
        }
      },
    );

    test('stored reviews that cannot be read are not written over', () async {
      final key = ShopSentReviews.keyOf(_id, _phone);
      // Another type: reading it throws.
      SharedPreferences.setMockInitialValues(<String, Object>{key: 'stored'});
      SharedPreferences.resetStatic();
      final kept = ShopSentReviews(
        shopId: _id,
        phone: _phone,
        preferences: SharedPreferences.getInstance(),
      );
      final logs = await _logs(() async {
        final reviews = ShopReviews(stub(kept));
        await reviews.refresh();
        await reviews.submit(
          reviews.waiting.first,
          const PersonalizationReviewForm(rating: 5),
        );
        // For this launch it is there.
        expect(reviews.waiting, hasLength(2));
        expect((await reviews.page(1)).total, 13);
      });
      expect(logs, contains('sent reviews not known'));
      expect((await SharedPreferences.getInstance()).get(key), 'stored');
    });

    test('the last 100 are kept; what cannot be read is left out', () async {
      final key = ShopSentReviews.keyOf(_id, _phone);
      SharedPreferences.setMockInitialValues(<String, Object>{
        key: ['{broken', '{"id":"x"}'],
      });
      SharedPreferences.resetStatic();
      ShopSentReviews kept() => ShopSentReviews(
        shopId: _id,
        phone: _phone,
        preferences: SharedPreferences.getInstance(),
      );
      await _logs(() async {
        final reviews = kept();
        await reviews.ready;
        expect(reviews.reviews, isEmpty);
        for (var i = 1; i < 103; i++) {
          await reviews.add(
            ShopReview(id: '$i', product: 'p$i', order: 'o', rating: 5),
          );
        }
      });
      final again = kept();
      await again.ready;
      expect(again.reviews, hasLength(100));
      expect(again.reviews.first.id, '102');
      expect(again.reviews.last.id, '3');
    });
  });
}
