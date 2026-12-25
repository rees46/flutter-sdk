import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_inbox.dart';
import 'shop_orders_store.dart';
import 'shop_otp.dart';

// The demo's "shop backend" for the reviews of the account. With the shop's secret of
// the local config (see shop_otp.dart) they are the server's `GET /reviews/client` and
// `POST /reviews/create`, the products to review come from the orders the demo keeps;
// without it, a stub with no network that keeps the reviews sent on the device.

/// Where a review is with the shop.
enum ShopReviewState {
  moderation('On moderation', PersonalizationStatusView.warning),
  published('Published', PersonalizationStatusView.success),
  rejected('Rejected', PersonalizationStatusView.danger);

  const ShopReviewState(this.text, this.view);

  final String text;
  final PersonalizationStatusView view;

  /// The server's `state`; `null` — one the demo does not know, shown without a status.
  static ShopReviewState? of(Object? value) =>
      values.where((state) => state.name == value).firstOrNull;
}

/// How a product of a review looks: from an order, else from the shop's catalogue.
@immutable
class ShopReviewCard {
  const ShopReviewCard({
    required this.name,
    this.brand,
    this.imageUrl,
    this.asset,
  });

  final String name;
  final String? brand;
  final String? imageUrl;

  /// The picture of a product of the stub, in the demo itself.
  final String? asset;

  ImageProvider? get image => asset == null ? null : AssetImage(asset!);
}

/// A product of an order: what one review is for.
@immutable
class ShopReviewProduct {
  const ShopReviewProduct({
    required this.product,
    required this.order,
    required this.card,
  });

  final String product;
  final String order;
  final ShopReviewCard card;

  String get pair => shopReviewPair(product, order);
}

/// The key of a product in an order: there is one review for it.
String shopReviewPair(String product, String order) =>
    jsonEncode([product, order]);

/// A review of the customer, as the demo holds it.
@immutable
class ShopReview {
  const ShopReview({
    required this.id,
    required this.product,
    required this.order,
    required this.rating,
    this.text,
    this.state,
    this.createdAt,
    this.card,
    this.photos = const <String>[],
  });

  final String id;
  final String product;
  final String order;
  final double rating;

  /// The one text of a review, see [shopReviewText].
  final String? text;
  final ShopReviewState? state;

  /// In the device's time zone; `null` — not known.
  final DateTime? createdAt;

  /// `null` — the orders or the catalogue know the product.
  final ShopReviewCard? card;

  /// Assets: only the stub has photos.
  final List<String> photos;

  String get pair => shopReviewPair(product, order);
}

/// Where the reviews of a customer are.
abstract interface class ShopReviewsBackend {
  /// The products are the shop's: they have a page in the demo.
  bool get productsInShop;

  /// The products of the customer's orders, newest first, one of a kind per order.
  Future<List<ShopReviewProduct>> purchases();

  /// Every review of the customer, newest first.
  Future<List<ShopReview>> reviews();

  /// Sends a review and gives it back; `null` — there is one for this product of this
  /// order already.
  Future<ShopReview?> send(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  });

  /// A product no order has; `null` — not known.
  Future<ShopReviewCard?> card(String product);
}

// --- The one text of a review ------------------------------------------------

/// The parts of the text, in their order: the server keeps one text for a review.
const List<String> _parts = [
  'Recommendation',
  PersonalizationNewReviewScreen.defaultAdvantagesLabel,
  PersonalizationNewReviewScreen.defaultDisadvantagesLabel,
  PersonalizationNewReviewScreen.defaultCommentLabel,
];

/// The text of a filled form: its parts with their labels by a blank line; a comment
/// alone without one, unless it begins as a part itself and would be read back as that
/// one; `null` — nothing but the rating.
String? shopReviewText(PersonalizationReviewForm form) {
  final values = [
    switch (form.recommended) {
      true => 'Yes',
      false => 'No',
      null => '',
    },
    form.advantages.trim(),
    form.disadvantages.trim(),
    form.comment.trim(),
  ];
  final comment = values.last;
  if (values.take(3).every((value) => value.isEmpty) &&
      !_parts.any((label) => comment.startsWith('$label:'))) {
    return comment.isEmpty ? null : comment;
  }
  return [
    for (final (i, value) in values.indexed)
      if (value.isNotEmpty) '${_parts[i]}: $value',
  ].join('\n\n');
}

/// The text of a review back in parts. Paragraphs without a label go on with the part
/// before them; a text that is not of [shopReviewText] is one comment.
({bool? recommended, List<PersonalizationReviewSection> sections})
shopReviewParts(String? text) {
  final whole = (text ?? '').replaceAll('\r\n', '\n').trim();
  if (whole.isEmpty) return (recommended: null, sections: const []);
  bool? recommended;
  final found = <(int, StringBuffer)>[];
  for (final paragraph in whole.split('\n\n')) {
    final last = found.lastOrNull?.$1 ?? (recommended == null ? -1 : 0);
    final part = _parts.indexWhere((label) => paragraph.startsWith('$label: '));
    final value = part < 0 ? '' : paragraph.substring(_parts[part].length + 2);
    if (part == 0 && last < 0 && (value == 'Yes' || value == 'No')) {
      recommended = value == 'Yes';
    } else if (part > 0 && part > last && value.trim().isNotEmpty) {
      found.add((part, StringBuffer(value)));
    } else if (found.isNotEmpty) {
      found.last.$2.write('\n\n$paragraph');
    } else {
      return (
        recommended: null,
        sections: [
          PersonalizationReviewSection(title: _parts.last, text: whole),
        ],
      );
    }
  }
  return (
    recommended: recommended,
    sections: [
      for (final (part, value) in found)
        PersonalizationReviewSection(title: _parts[part], text: '$value'),
    ],
  );
}

// --- The stub ----------------------------------------------------------------

String _asset(String name) => 'assets/uikit/$name.jpg';

/// The demo's reviews without the shop's secret, no network: 3 products to review and
/// 12 reviews, with those sent from this device ([kept]) before them.
class ShopReviewsStub implements ShopReviewsBackend {
  ShopReviewsStub({
    required this.kept,
    this.delay = const Duration(milliseconds: 400),
    this.now = DateTime.now,
  });

  final ShopSentReviews kept;

  /// How long every answer takes.
  final Duration delay;
  final DateTime Function() now;

  @override
  bool get productsInShop => false;

  /// The products to review.
  static final List<ShopReviewProduct> products = [
    for (final (i, (name, brand, picture)) in const [
      ('Wireless noise-cancelling headphones', 'Sony', 'headphones'),
      ('Light down jacket with a hood', 'The North Face', 'jacket'),
      ('Steel water bottle, 750 ml', 'Hydro Flask', 'bottle'),
    ].indexed)
      ShopReviewProduct(
        product: 'demo-product-${i + 1}',
        order: 'demo-order-${i < 2 ? 1 : 2}',
        card: ShopReviewCard(name: name, brand: brand, asset: _asset(picture)),
      ),
  ];

  static const List<(String, String, String)> _reviewed = [
    ('Running shoes Pegasus 41', 'Nike', 'pegasus'),
    ('City backpack, 20 l', 'Fjällräven', 'backpack'),
    ('Classic wrist watch', 'Casio', 'watch'),
    ('Polarized sunglasses', 'Ray-Ban', 'sunglasses'),
    ('Leather sneakers', 'New Balance', 'sneakers'),
  ];

  /// Rating, state, days ago, recommended, advantages, disadvantages, comment, photos.
  static const List<
    (int, ShopReviewState, int, bool?, String, String, String, List<String>)
  >
  _written = [
    (
      5,
      ShopReviewState.moderation,
      1,
      true,
      'Light and soft, they hold the foot well.',
      'The laces are a little long.',
      'I have run about 50 km in them, no blisters. The size is as usual.',
      ['pegasus', 'sneakers'],
    ),
    (
      4,
      ShopReviewState.published,
      6,
      true,
      'A lot of pockets, a laptop fits in.',
      '',
      'I take it to work every day.',
      [],
    ),
    (
      2,
      ShopReviewState.rejected,
      12,
      false,
      '',
      'The strap broke in a week.',
      '',
      ['watch'],
    ),
    (5, ShopReviewState.published, 20, null, '', '', 'Just what I wanted!', []),
    (3, ShopReviewState.published, 33, null, '', '', '', []),
    (
      5,
      ShopReviewState.published,
      41,
      true,
      'The cushioning.',
      '',
      '',
      ['pegasus', 'sneakers', 'backpack'],
    ),
    (
      4,
      ShopReviewState.published,
      58,
      true,
      '',
      '',
      'The colour is a bit darker than in the photo, but I like it.',
      [],
    ),
    (
      1,
      ShopReviewState.rejected,
      70,
      false,
      '',
      '',
      'It came with a scratch.',
      [],
    ),
    (5, ShopReviewState.published, 92, true, '', '', '', ['sunglasses']),
    (
      4,
      ShopReviewState.published,
      120,
      null,
      'Real leather.',
      'They take a week to break in.',
      '',
      [],
    ),
    (5, ShopReviewState.published, 150, true, '', '', 'My third pair.', []),
    (3, ShopReviewState.published, 200, null, '', '', 'It is fine.', []),
  ];

  late final List<ShopReview> _reviews = [
    for (final (
          i,
          (rating, state, days, recommended, pros, cons, comment, photos),
        )
        in _written.indexed)
      ShopReview(
        id: 'demo-review-${_written.length - i}',
        product: 'demo-reviewed-${i % _reviewed.length + 1}',
        order: 'demo-past-order-${_written.length - i}',
        rating: rating.toDouble(),
        text: shopReviewText(
          PersonalizationReviewForm(
            rating: rating,
            recommended: recommended,
            advantages: pros,
            disadvantages: cons,
            comment: comment,
          ),
        ),
        state: state,
        createdAt: now().subtract(Duration(days: days, minutes: 47 * i)),
        card: switch (_reviewed[i % _reviewed.length]) {
          (final name, final brand, final picture) => ShopReviewCard(
            name: name,
            brand: brand,
            asset: _asset(picture),
          ),
        },
        photos: [for (final photo in photos) _asset(photo)],
      ),
  ];

  @override
  Future<List<ShopReviewProduct>> purchases() async => products;

  @override
  Future<List<ShopReview>> reviews() async {
    await Future<void>.delayed(delay);
    await kept.ready;
    return [...kept.reviews, ..._reviews];
  }

  @override
  Future<ShopReview?> send(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  }) async {
    await Future<void>.delayed(delay);
    await kept.ready;
    if (kept.reviews.any((review) => review.pair == product.pair)) return null;
    final at = now();
    final review = ShopReview(
      id: 'demo-sent-${at.microsecondsSinceEpoch}',
      product: product.product,
      order: product.order,
      rating: rating.toDouble(),
      text: text,
      state: ShopReviewState.moderation,
      createdAt: at,
      card: product.card,
    );
    await kept.add(review);
    return review;
  }

  @override
  Future<ShopReviewCard?> card(String product) async => null;
}

/// The reviews a customer sent to the stub, kept on the device, newest first: the last
/// [limit] of them.
class ShopSentReviews {
  /// For the customer of [phone] in the shop [shopId]. The key has a hash of the two,
  /// not the phone.
  ShopSentReviews({
    required String shopId,
    required String phone,
    required Future<SharedPreferences> preferences,
  }) : _key = keyOf(shopId, phone) {
    ready = _load(preferences);
  }

  /// For the launch only.
  ShopSentReviews.memory() : _key = '', ready = Future<void>.value();

  static const int limit = 100;

  final String _key;
  SharedPreferences? _preferences;
  List<ShopReview> _reviews = const <ShopReview>[];

  /// Done once the stored reviews are read; never fails: when they cannot be read, the
  /// reviews sent live for this launch and what is stored stays as it is.
  late final Future<void> ready;

  List<ShopReview> get reviews => _reviews;

  static String keyOf(String shopId, String phone) =>
      'demo_shop_reviews_sent_${shopCustomerHash(shopId, phone)}';

  Future<void> _load(Future<SharedPreferences> preferences) async {
    try {
      final prefs = await preferences;
      final stored = <ShopReview>[];
      for (final text in prefs.getStringList(_key) ?? const <String>[]) {
        try {
          stored.add(_fromJson(jsonDecode(text) as Map<String, Object?>));
        } catch (error) {
          debugPrint('Shop: a kept review dropped — ${error.runtimeType}');
        }
      }
      _reviews = List.unmodifiable(stored);
      // Only now: what could not be read is not to be written over.
      _preferences = prefs;
    } catch (error) {
      debugPrint('Shop: sent reviews not known — ${error.runtimeType}');
    }
  }

  /// Once [ready].
  Future<void> add(ShopReview review) async {
    _reviews = List.unmodifiable([review, ..._reviews].take(limit));
    try {
      await _preferences?.setStringList(_key, [
        for (final review in _reviews) jsonEncode(_toJson(review)),
      ]);
    } catch (error) {
      debugPrint('Shop: sent reviews not kept — ${error.runtimeType}');
    }
  }

  static Map<String, Object?> _toJson(ShopReview review) => <String, Object?>{
    'id': review.id,
    'product': review.product,
    'order': review.order,
    'rating': review.rating,
    'text': review.text,
    'created_at': review.createdAt?.millisecondsSinceEpoch,
    'name': review.card?.name,
    'brand': review.card?.brand,
    'asset': review.card?.asset,
  };

  static ShopReview _fromJson(Map<String, Object?> json) => ShopReview(
    id: json['id']! as String,
    product: json['product']! as String,
    order: json['order']! as String,
    rating: (json['rating']! as num).toDouble(),
    text: json['text'] as String?,
    state: ShopReviewState.moderation,
    createdAt: switch (json['created_at']) {
      final int at => DateTime.fromMillisecondsSinceEpoch(at),
      _ => null,
    },
    card: switch (json['name']) {
      final String name => ShopReviewCard(
        name: name,
        brand: json['brand'] as String?,
        asset: json['asset'] as String?,
      ),
      _ => null,
    },
  );
}

// --- The server --------------------------------------------------------------

/// A call for the reviews that did not work out. Its text has neither the secret, nor
/// the phone, nor the answer.
class ShopReviewsException implements Exception {
  const ShopReviewsException(this.reason);

  /// The HTTP status or the kind of the error.
  final String reason;

  @override
  String toString() => 'ShopReviewsException($reason)';
}

/// The reviews the server keeps, with the shop's [secret]. As the codes of the sign-in:
/// a real app asks its own backend. The log has the HTTP status or the kind of the
/// error only.
class ShopReviewsServer implements ShopReviewsBackend {
  ShopReviewsServer(
    this.secret, {
    required this.phone,
    required this.orders,
    required this.productInfo,
    this.transport = shopOtpHttp,
    this.timeout = shopOtpTimeout,
  });

  final ShopSecret secret;
  final String phone;

  /// The orders of the demo's "Orders": none of them can be cancelled.
  final ShopOrderHistory orders;

  /// The SDK's `products.getInfo`.
  final Future<catalog.Product?> Function(String product) productInfo;
  final ShopOtpTransport transport;
  final Duration timeout;

  @override
  bool get productsInShop => true;

  /// Every review of the customer: the server has no pages.
  ShopOtpRequest get listRequest => ShopOtpRequest(
    'GET',
    Uri.https(shopOtpHost, '/reviews/client', <String, String>{
      'shop_id': secret.shopId,
      'shop_secret': secret.secret,
      'phone': shopOtpIdentifier(phone),
    }),
  );

  /// A new review.
  ShopOtpRequest createRequest(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  }) => ShopOtpRequest(
    'POST',
    Uri.https(shopOtpHost, '/reviews/create'),
    jsonEncode(<String, Object>{
      'shop_id': secret.shopId,
      'shop_secret': secret.secret,
      'phone': shopOtpIdentifier(phone),
      'product': product.product,
      'order': product.order,
      'rating': rating,
      'comment': ?text,
    }),
  );

  @override
  Future<List<ShopReviewProduct>> purchases() async {
    final pairs = <String>{};
    return [
      for (final order in await orders.load())
        for (final line in order.lines)
          if (pairs.add(shopReviewPair(line.id, order.id)))
            ShopReviewProduct(
              product: line.id,
              order: order.id,
              card: ShopReviewCard(name: line.name, imageUrl: line.image),
            ),
    ];
  }

  @override
  Future<List<ShopReview>> reviews() async {
    // A customer with no phone has nothing the server could find.
    if (shopOtpIdentifier(phone).isEmpty) return const <ShopReview>[];
    final (:status, :json) = await _ask('reviews', listRequest);
    // Nothing was ever known of this phone.
    if (status == HttpStatus.notFound && _says(json, 'user', 'not found')) {
      return const <ShopReview>[];
    }
    if (status == HttpStatus.ok) {
      if (json case {
        'status': 'success',
        'payload': {'reviews': final List<Object?> reviews},
      }) {
        return [for (final review in reviews) ?shopReviewOf(review)];
      }
    }
    throw _failed('reviews', status);
  }

  @override
  Future<ShopReview?> send(
    ShopReviewProduct product, {
    required int rating,
    required String? text,
  }) async {
    if (shopOtpIdentifier(phone).isEmpty) {
      debugPrint('Shop: review not sent — no phone');
      throw const ShopReviewsException('no phone');
    }
    final (:status, :json) = await _ask(
      'review create',
      createRequest(product, rating: rating, text: text),
    );
    if (status ~/ 100 == 2 && json?['status'] == 'success') {
      final payload = json!['payload'];
      final sent = payload is Map ? shopReviewOf(payload['review']) : null;
      return ShopReview(
        id: sent?.id ?? 'sent-${product.pair}',
        product: product.product,
        order: product.order,
        rating: rating.toDouble(),
        text: text,
        state: sent?.state ?? ShopReviewState.moderation,
        createdAt: sent?.createdAt ?? DateTime.now(),
        card: product.card,
      );
    }
    if (status == HttpStatus.badRequest && _says(json, 'already exists')) {
      return null;
    }
    throw _failed('review create', status);
  }

  @override
  Future<ShopReviewCard?> card(String product) async {
    final info = await productInfo(product);
    if (info == null || info.name.isEmpty) return null;
    final picture = info.picture ?? '';
    return ShopReviewCard(
      name: info.name,
      brand: info.brand,
      imageUrl: picture.isNotEmpty ? picture : info.imageUrl,
    );
  }

  /// The HTTP status and the JSON object of the answer, `null` — it is not one.
  Future<({int status, Map<String, Object?>? json})> _ask(
    String what,
    ShopOtpRequest request,
  ) async {
    final ShopOtpResponse response;
    try {
      response = await transport(request).timeout(timeout);
    } catch (error) {
      // The kind only: the text of an HttpException holds the link, the secret in it.
      debugPrint('Shop: $what failed — ${error.runtimeType}');
      throw ShopReviewsException('${error.runtimeType}');
    }
    Object? json;
    try {
      json = jsonDecode(response.body);
    } on FormatException {
      json = null;
    }
    return (
      status: response.status,
      json: json is Map<String, Object?> ? json : null,
    );
  }

  static ShopReviewsException _failed(String what, int status) {
    debugPrint('Shop: $what — HTTP $status');
    return ShopReviewsException('HTTP $status');
  }

  /// The server's message, of the answer or of its payload, has the [words].
  static bool _says(
    Map<String, Object?>? json,
    String word, [
    String more = '',
  ]) {
    final payload = json?['payload'];
    final text = [
      json?['message'],
      if (payload is Map) payload['message'],
    ].join(' ').toLowerCase();
    return text.contains(word) && text.contains(more);
  }
}

/// A review of the server; `null` — no product or no rating to show.
ShopReview? shopReviewOf(Object? json) {
  if (json is! Map<String, Object?>) return null;
  String text(String key) {
    final value = json[key];
    return value is String || value is num ? '$value'.trim() : '';
  }

  final product = text('product');
  final order = text('order');
  final rating = num.tryParse(text('rating'));
  if (product.isEmpty || rating == null) return null;
  final id = text('id');
  final comment = json['comment'];
  return ShopReview(
    id: id.isEmpty ? 'of-${shopReviewPair(product, order)}' : id,
    product: product,
    order: order,
    rating: rating.toDouble().clamp(0, 5),
    text: comment is String ? comment : null,
    state: ShopReviewState.of(json['state']),
    createdAt: DateTime.tryParse(text('created_at'))?.toLocal(),
  );
}

// --- For the kit's screens ---------------------------------------------------

/// The reviews of one customer for the kit's screens: the pages, the products waiting
/// for a review, the send. Another customer has another one (`ShopStores.reviews`), so a
/// late answer never gets to them.
class ShopReviews extends ChangeNotifier {
  ShopReviews(this.backend);

  final ShopReviewsBackend backend;

  /// Reviews on a page of the list.
  static const int pageSize = 10;

  /// Products asked of the catalogue at a time.
  static const int cardsAtOnce = 4;

  /// How long a page of the list waits for the catalogue: a product not known by then
  /// goes by its id.
  static const Duration cardsTimeout = Duration(seconds: 5);

  List<ShopReviewProduct> _purchases = const <ShopReviewProduct>[];
  List<ShopReview> _reviews = const <ShopReview>[];
  int _loads = 0;

  /// The server has answered since the sign-in: there is a list to show without it.
  bool _loaded = false;

  /// The last page 1 is behind what is known: a review is sent since, or one that was on
  /// its way then is not. The next page 1 does not wait for the server.
  bool get outdated => _outdated;
  bool _outdated = false;

  /// The reviews on their way, by the pair, and those of them the last page 1 did not
  /// count as waiting.
  final Map<String, Future<PersonalizationReviewSubmitResult>> _onWay =
      <String, Future<PersonalizationReviewSubmitResult>>{};
  Set<String> _onWayListed = const <String>{};

  /// What the pages after the first are cut from: the list page 1 was cut from.
  List<ShopReview> _listed = const <ShopReview>[];
  int _lists = 0;

  /// Sent since the sign-in, newest first: the server may list them later.
  final List<ShopReview> _sent = <ShopReview>[];

  /// The pairs that have a review since, one sent from elsewhere too.
  final Set<String> _done = <String>{};

  /// Every product offered for a review and every review shown, by the id the kit has.
  final Map<String, ShopReviewProduct> _products =
      <String, ShopReviewProduct>{};
  final Map<String, String> _reviewed = <String, String>{};

  /// The products the catalogue gave, and those it was asked for: `null` — not found.
  final Map<String, ShopReviewCard> _cards = <String, ShopReviewCard>{};
  final Map<String, Future<ShopReviewCard?>> _askedCards =
      <String, Future<ShopReviewCard?>>{};
  final List<Completer<void>> _cardsQueue = <Completer<void>>[];
  int _cardsRunning = 0;

  /// The products waiting for a review, as the last answer and what was sent since say;
  /// one with a review on its way does not wait.
  List<PersonalizationReviewItem> get waiting {
    final reviewed = {
      for (final review in _reviews) review.pair,
      ..._done,
      ..._onWay.keys,
    };
    return [
      for (final product in _purchases)
        if (!reviewed.contains(product.pair))
          PersonalizationReviewItem(
            id: product.pair,
            name: product.card.name,
            brand: product.card.brand,
            imageUrl: product.card.imageUrl,
            image: product.card.image,
          ),
    ];
  }

  /// Asks for the reviews and the products anew; [waiting] follows.
  Future<void> refresh() => _load();

  Future<List<ShopReview>> _load() async {
    final load = ++_loads;
    final purchases = await backend.purchases();
    final reviews = await backend.reviews();
    if (load == _loads) {
      _purchases = purchases;
      _reviews = reviews;
      _loaded = true;
      for (final product in purchases) {
        _products[product.pair] = product;
      }
      notifyListeners();
    }
    return _withSent(reviews);
  }

  /// [reviews] of the server with those sent that it does not list yet before them.
  List<ShopReview> _withSent(List<ShopReview> reviews) {
    final pairs = {for (final review in reviews) review.pair};
    return [
      for (final review in _sent)
        if (!pairs.contains(review.pair)) review,
      ...reviews,
    ];
  }

  /// A page of the list for the kit; the first asks for all of them. Right after a
  /// review is sent it is what is known already, with the review: at once, neither the
  /// server nor the catalogue is waited for. What is known is shown also when the server
  /// fails.
  Future<PersonalizationReviewsPage> page(int page) async {
    var all = _listed;
    var atOnce = false;
    if (page == 1) {
      final list = ++_lists;
      atOnce = _outdated;
      _outdated = false;
      if (atOnce) {
        all = _withSent(_reviews);
      } else {
        try {
          all = await _load();
        } catch (_) {
          // The backend has logged why.
          if (!_loaded) rethrow;
          all = _withSent(_reviews);
        }
      }
      if (list == _lists) _listed = all;
    }
    final shown = all.skip((page - 1) * pageSize).take(pageSize).toList();
    if (!atOnce) await _findCards(shown);
    if (page == 1) _onWayListed = _onWay.keys.toSet();
    return PersonalizationReviewsPage(
      reviews: [for (final review in shown) _record(review, _cardOf(review))],
      hasMore: all.length > page * pageSize,
      total: all.length,
      waitingCount: waiting.length,
    );
  }

  PersonalizationReviewRecord _record(ShopReview review, ShopReviewCard? card) {
    _reviewed[review.id] = review.product;
    final (:recommended, :sections) = shopReviewParts(review.text);
    final at = review.createdAt;
    return PersonalizationReviewRecord(
      id: review.id,
      name: card?.name ?? review.product,
      brand: card?.brand,
      imageUrl: card?.imageUrl,
      image: card?.image,
      rating: review.rating,
      date: at == null ? null : shopDateText(at),
      time: at == null
          ? null
          : '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}',
      recommendation: switch (recommended) {
        true => PersonalizationNewReviewScreen.defaultRecommendText,
        false => PersonalizationNewReviewScreen.defaultNotRecommendText,
        null => null,
      },
      sections: sections,
      photos: [for (final photo in review.photos) AssetImage(photo)],
      statusText: review.state?.text,
      status: review.state?.view ?? PersonalizationStatusView.info,
    );
  }

  /// The product of [review]: its own, of an order, else what the catalogue gave.
  ShopReviewCard? _cardOf(ShopReview review) =>
      review.card ??
      _purchases
          .where((product) => product.product == review.product)
          .firstOrNull
          ?.card ??
      _cards[review.product];

  /// Asks the catalogue for the products of [reviews] not known, [cardsTimeout] for all
  /// of them; what comes later is there for the next showing.
  Future<void> _findCards(List<ShopReview> reviews) async {
    final asked = [
      for (final review in reviews)
        if (_cardOf(review) == null)
          _askedCards[review.product] ??= _askCard(review.product),
    ];
    if (asked.isEmpty) return;
    await Future.wait(asked).timeout(cardsTimeout, onTimeout: () => const []);
  }

  /// Never fails; what did not come is asked for again the next time.
  Future<ShopReviewCard?> _askCard(String product) async {
    if (_cardsRunning < cardsAtOnce) {
      _cardsRunning++;
    } else {
      final turn = Completer<void>();
      _cardsQueue.add(turn);
      await turn.future;
    }
    try {
      final answer = Future.sync(() => backend.card(product)).then((card) {
        // Kept however late it comes.
        if (card != null) _cards[product] = card;
        return card;
      });
      return await answer.timeout(shopOtpTimeout);
    } catch (error) {
      debugPrint('Shop: a reviewed product not known — ${error.runtimeType}');
      unawaited(_askedCards.remove(product));
      return null;
    } finally {
      // The place goes to the next one.
      if (_cardsQueue.isEmpty) {
        _cardsRunning--;
      } else {
        _cardsQueue.removeAt(0).complete();
      }
    }
  }

  /// Sends the review of [item]; what is waiting changes at once, and back after an
  /// error. One of the same product on its way already is not sent again: the answer is
  /// of the first.
  Future<PersonalizationReviewSubmitResult> submit(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  ) async {
    final product = _products[item.id];
    if (product == null) return const PersonalizationReviewSubmitResult.error();
    final onWay = _onWay[product.pair];
    if (onWay != null) return onWay;
    final answer = _onWay[product.pair] = _send(product, form);
    notifyListeners();
    return answer;
  }

  Future<PersonalizationReviewSubmitResult> _send(
    ShopReviewProduct product,
    PersonalizationReviewForm form,
  ) async {
    final pair = product.pair;
    PersonalizationReviewSubmitResult result;
    try {
      final sent = await Future.sync(
        () => backend.send(
          product,
          rating: form.rating,
          text: shopReviewText(form),
        ),
      );
      _done.add(pair);
      if (sent != null) _sent.insert(0, sent);
      _outdated = true;
      result = PersonalizationReviewSubmitResult.ok;
    } catch (error) {
      // The backend has logged why.
      if (_onWayListed.contains(pair)) _outdated = true;
      result = const PersonalizationReviewSubmitResult.error();
    }
    unawaited(_onWay.remove(pair));
    notifyListeners();
    return result;
  }

  /// The product of the review [id] shown; `null` — not a product of the shop.
  String? productOf(String id) => backend.productsInShop ? _reviewed[id] : null;
}
