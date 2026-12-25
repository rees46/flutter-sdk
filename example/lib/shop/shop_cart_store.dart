import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show NetworkImage;
import 'package:rees46_sdk/models.dart' as catalog;
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_auth.dart';
import 'shop_inbox.dart';
import 'shop_orders_store.dart';
import 'shop_otp.dart';
import 'shop_reviews_store.dart';
import 'shop_products.dart';

export 'shop_products.dart' show formatShopPrice;

/// Key of the stored cart.
const String shopCartKey = 'demo_shop_cart';

/// Key of the demo's own favorites from before the kit kept them: ids only. They are
/// not carried over — the key is removed (see [ShopStores.favorites]).
const String shopLegacyFavoritesKey = 'demo_shop_favorites';

/// A line of the cart: a snapshot of the product the action came from, so the cart
/// never asks the server for its products, plus the quantity and the checkbox.
@immutable
class ShopCartLine {
  const ShopCartLine({
    required this.id,
    required this.name,
    this.image,
    required this.price,
    required this.priceText,
    this.oldPrice,
    this.oldPriceText,
    this.currency = '',
    this.quantity = 1,
    this.selected = true,
  });

  /// From a product of the catalog: the product page and `products.getInfo`.
  factory ShopCartLine.fromCatalog(catalog.Product product) => _snapshot(
    id: product.id,
    name: product.name,
    picture: product.picture,
    imageUrl: product.imageUrl,
    price: product.price,
    priceFormatted: product.priceFormatted,
    oldPrice: product.oldPrice,
    oldPriceFormatted: product.oldPriceFormatted,
    currency: product.currency,
  );

  /// From a product of a category (the kit's category screen).
  factory ShopCartLine.fromListed(Product product) => _snapshot(
    id: product.id,
    name: product.name,
    picture: product.picture,
    imageUrl: product.imageUrl,
    price: product.price,
    priceFormatted: product.priceFormatted,
    oldPrice: product.oldPrice,
    oldPriceFormatted: product.oldPriceFormatted,
    currency: product.currency,
  );

  /// From a product of search results (the kit's results screen).
  factory ShopCartLine.fromSearch(SearchProduct product) => _snapshot(
    id: product.id,
    name: product.name,
    picture: product.picture,
    imageUrl: product.imageUrl,
    price: product.price,
    priceFormatted: product.priceFormatted,
    oldPrice: product.oldPrice,
    oldPriceFormatted: product.oldPriceFormatted,
    currency: product.currency,
  );

  /// From a kit card as it was shown, when the product's info does not come: its
  /// texts, the numbers and the currency read from them (see [parseShopPriceText]).
  /// `null` — the price text holds no number, so there is nothing to add.
  static ShopCartLine? fromCard(PersonalizationProduct card) {
    final price = parseShopPriceText(card.price);
    if (price == null) return null;
    final image = card.image;
    final oldText = card.oldPrice;
    final oldPrice = oldText == null
        ? null
        : parseShopPriceText(oldText)?.value;
    final hasOld = oldPrice != null && oldPrice > price.value;
    return ShopCartLine(
      id: card.id,
      name: card.name,
      image: image is NetworkImage ? image.url : null,
      price: price.value,
      priceText: card.price,
      oldPrice: hasOld ? oldPrice : null,
      oldPriceText: hasOld ? oldText : null,
      currency: price.currency,
    );
  }

  /// The shop's card rules: the formatted price, else the number and the currency; an
  /// old price only above the price; the resized picture, else the full image.
  static ShopCartLine _snapshot({
    required String id,
    required String name,
    required String? picture,
    required String? imageUrl,
    required double price,
    required String? priceFormatted,
    required double? oldPrice,
    required String? oldPriceFormatted,
    required String currency,
  }) {
    final image = (picture ?? '').isNotEmpty ? picture! : (imageUrl ?? '');
    final hasOld = (oldPrice ?? 0) > price;
    String text(double value, String? formatted) => (formatted ?? '').isNotEmpty
        ? formatted!
        : formatShopPrice(value, currency);
    return ShopCartLine(
      id: id,
      name: name,
      image: image.isEmpty ? null : image,
      price: price,
      priceText: text(price, priceFormatted),
      oldPrice: hasOld ? oldPrice : null,
      oldPriceText: hasOld ? text(oldPrice!, oldPriceFormatted) : null,
      currency: currency,
    );
  }

  final String id;
  final String name;

  /// URL of the picture.
  final String? image;
  final double price;
  final String priceText;
  final double? oldPrice;
  final String? oldPriceText;
  final String currency;
  final int quantity;
  final bool selected;

  ShopCartLine copyWith({int? quantity, bool? selected}) => ShopCartLine(
    id: id,
    name: name,
    image: image,
    price: price,
    priceText: priceText,
    oldPrice: oldPrice,
    oldPriceText: oldPriceText,
    currency: currency,
    quantity: quantity ?? this.quantity,
    selected: selected ?? this.selected,
  );

  /// The line as a kit card: what the favorites keep when its heart is pressed.
  PersonalizationProduct get card => PersonalizationProduct(
    id: id,
    name: name,
    price: priceText,
    image: image == null ? null : NetworkImage(image!),
    oldPrice: oldPriceText,
  );

  /// What the cart events carry for this line.
  TrackingItem get trackingItem =>
      TrackingItem(id: id, quantity: quantity, price: price);

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'image': image,
    'price': price,
    'price_text': priceText,
    'old_price': oldPrice,
    'old_price_text': oldPriceText,
    'currency': currency,
    'quantity': quantity,
    'selected': selected,
  };

  /// Throws on anything that is not a line.
  factory ShopCartLine.fromJson(Map<String, Object?> json) => ShopCartLine(
    id: json['id']! as String,
    name: json['name']! as String,
    image: json['image'] as String?,
    price: (json['price']! as num).toDouble(),
    priceText: json['price_text']! as String,
    oldPrice: (json['old_price'] as num?)?.toDouble(),
    oldPriceText: json['old_price_text'] as String?,
    currency: json['currency'] as String? ?? '',
    quantity: shopQuantity(json['quantity']! as int),
    selected: json['selected']! as bool,
  );
}

/// The most of one product the cart takes: sums stay far from any overflow.
const int shopMaxQuantity = 999;

/// A quantity of a line: 1…[shopMaxQuantity].
int shopQuantity(int value) => value.clamp(1, shopMaxQuantity);

/// [lines] with one line per id: a repeated id adds its quantity to the first line of
/// that id; a line without an id is dropped.
List<ShopCartLine> _oneLinePerId(Iterable<ShopCartLine> lines) {
  final merged = <String, ShopCartLine>{};
  for (final line in lines) {
    if (line.id.isEmpty) continue;
    final first = merged[line.id];
    merged[line.id] = first == null
        ? line.copyWith(quantity: shopQuantity(line.quantity))
        : first.copyWith(
            quantity: shopQuantity(first.quantity + line.quantity),
          );
  }
  return merged.values.toList();
}

/// A price read from its text.
@immutable
class ShopPriceText {
  const ShopPriceText(this.value, this.currency);

  final double value;

  /// Empty when the text names none.
  final String currency;
}

/// The first run of digits in a price text, joined by the separators that may stand
/// between digits: spaces of every width (U+0020, U+00A0, U+202F, U+2009, U+2007),
/// `,` and `.`.
final RegExp _priceRun = RegExp(
  '[0-9](?:[0-9]|[ \u00A0\u202F\u2009\u2007.,](?=[0-9]))*',
);

/// A currency token: a symbol, or letters with their own trailing dot ("руб.").
/// Plain words ("от", "from") are not one.
bool _isCurrency(String token) =>
    token.isNotEmpty &&
    (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(token) ||
        RegExp(r'^\p{L}+\.$', unicode: true).hasMatch(token));

/// A price text of a card: the first run of digits, where a `,` or `.` followed by
/// exactly one or two digits at the end of the run is the decimal mark and every other
/// separator groups thousands; the currency is the token right after the number, else
/// the one right before it. `null` — no digits, or no finite number.
ShopPriceText? parseShopPriceText(String text) {
  final run = _priceRun.firstMatch(text);
  if (run == null) return null;
  final digits = run[0]!;
  final decimal = RegExp(r'[.,]([0-9]{1,2})$').firstMatch(digits);
  final whole = (decimal == null ? digits : digits.substring(0, decimal.start))
      .replaceAll(RegExp(r'[^0-9]'), '');
  final value = double.tryParse(
    decimal == null ? whole : '$whole.${decimal[1]}',
  );
  if (value == null || !value.isFinite) return null;
  final after = text.substring(run.end).trimLeft().split(RegExp(r'\s'));
  final before = text.substring(0, run.start).trimRight().split(RegExp(r'\s'));
  final currency = _isCurrency(after.first)
      ? after.first
      : (_isCurrency(before.last) ? before.last : '');
  return ShopPriceText(value, currency);
}

/// The number of a price text, see [parseShopPriceText].
double? parseShopPrice(String text) => parseShopPriceText(text)?.value;

/// The line for a kit card's "Add to cart": the product's info when it comes, else
/// the card as it was shown. `null` — neither gives a price.
Future<ShopCartLine?> shopLineForCard(
  PersonalizationProduct card,
  Future<catalog.Product?> Function(String id) productInfo,
) async {
  try {
    final product = await productInfo(card.id);
    if (product != null) return ShopCartLine.fromCatalog(product);
  } catch (error) {
    debugPrint('Shop: no info of ${card.id}, the card is used — $error');
  }
  return ShopCartLine.fromCard(card);
}

/// How a kit card's "Add to cart" ended.
enum ShopCardAdd {
  /// The line is in the cart.
  added,

  /// Neither the product's info nor the card gave a price: nothing was added.
  noPrice,

  /// The same product is still on its way in: the repeat tap was ignored.
  pending,
}

/// What "Select all" shows.
enum ShopCartSelection { none, some, all }

/// The SDK as the cart uses it: the tracking events, the server's cart and the product
/// info. Tests give a fake one. The favorites are the kit's, which send their own events.
abstract class ShopCartBackend {
  Future<void> addToCart(TrackingItem item, {TrackingSource? source});
  Future<void> syncCart(List<TrackingItem> items);
  Future<void> removeFromCart(String itemId);
  Future<void> purchase(PurchaseTrackingRequest request);
  Future<List<CartItem>> serverCart();
  Future<catalog.Product?> productInfo(String itemId);
}

/// The public SDK of the shop [shopId].
class SdkShopCartBackend implements ShopCartBackend {
  const SdkShopCartBackend(this.shopId);

  final String shopId;

  PersonalizationSdk get _sdk => REES46.getInstance(shopId);

  @override
  Future<void> addToCart(TrackingItem item, {TrackingSource? source}) {
    _logEvent(shopCartEventLog(item, source: source));
    return _sdk.tracking.addToCart(item, source: source);
  }

  @override
  Future<void> syncCart(List<TrackingItem> items) {
    _logEvent(shopFullCartEventLog(items));
    return _sdk.tracking.syncCart(items);
  }

  @override
  Future<void> removeFromCart(String itemId) {
    _logEvent('remove_from_cart $itemId');
    return _sdk.tracking.removeFromCart(itemId);
  }

  @override
  Future<void> purchase(PurchaseTrackingRequest request) {
    _logEvent(shopPurchaseEventLog(request));
    return _sdk.tracking.purchase(request);
  }

  @override
  Future<List<CartItem>> serverCart() {
    _logEvent('cart.get');
    return _sdk.cart.get();
  }

  @override
  Future<catalog.Product?> productInfo(String itemId) =>
      _sdk.products.getInfo(itemId);
}

/// The demo's event log: what goes out to the shop, so a run can check it in the
/// device log.
void _logEvent(String event) => debugPrint('Shop event: $event');

/// `cart` of one new line: `cart [284730 x1 @ 69990] from dynamic:popular`.
String shopCartEventLog(TrackingItem item, {TrackingSource? source}) {
  final from = source == null
      ? ''
      : ' from ${source.type.wireValue}:${source.code}';
  return 'cart ${_itemsLog([item])}$from';
}

/// `cart` with `full_cart`: every line with its quantity and price.
String shopFullCartEventLog(List<TrackingItem> items) =>
    'cart full_cart ${_itemsLog(items)}';

/// `purchase`: the order, its sum and every bought line with its amount and price.
String shopPurchaseEventLog(PurchaseTrackingRequest request) {
  final items = [
    for (final item in request.items)
      '${item.id} x${item.amount} @ ${_logNumber(item.price)}',
  ];
  return 'purchase ${request.orderId} ${_logNumber(request.orderPrice)} '
      '[${items.join(', ')}]';
}

String _itemsLog(List<TrackingItem> items) {
  final lines = [
    for (final item in items)
      '${item.id} x${item.quantity}'
          '${item.price == null ? '' : ' @ ${_logNumber(item.price!)}'}',
  ];
  return '[${lines.join(', ')}]';
}

String _logNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

/// Writes [value] under [key] without waiting; a failed write only reaches the log.
void _keep(SharedPreferences? prefs, String key, String value) {
  if (prefs == null) return;
  unawaited(
    Future<void>.sync(() => prefs.setString(key, value)).catchError((
      Object error,
    ) {
      debugPrint('Shop: $key not kept — $error');
    }),
  );
}

/// Removes [key]; a storage that fails is left as it is.
Future<void> _forget(SharedPreferences prefs, String key) async {
  try {
    await prefs.remove(key);
  } catch (error) {
    debugPrint('Shop: $key not removed — $error');
  }
}

/// An event goes out without waiting for the answer; a failure only reaches the log.
void _send(String what, Future<void> Function() call) {
  unawaited(
    Future<void>.sync(call).catchError((Object error) {
      debugPrint('Shop: $what not tracked — $error');
    }),
  );
}

/// What a purchase bought, for the "Order placed" screen, the demo's order history and
/// the tests.
@immutable
class ShopPurchase {
  const ShopPurchase({
    required this.orderId,
    required this.total,
    required this.lines,
    this.placedAt = 0,
  });

  final String orderId;
  final double total;
  final List<ShopCartLine> lines;

  /// When it was bought, ms since the epoch.
  final int placedAt;
}

/// The demo shop's cart: lines kept between launches under [shopCartKey], the cart
/// events of every change, and the server's cart taken back once per launch when the
/// stored one is empty. Listeners hear every change: the Header's counter and the cart
/// screen follow it on every screen.
class ShopCartStore extends ChangeNotifier {
  ShopCartStore({
    required this.backend,
    required Future<SharedPreferences> preferences,
    int Function()? now,
    this.onPurchase,
  }) : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch) {
    ready = _load(preferences);
  }

  final ShopCartBackend backend;

  /// Every purchase, once its event is on its way: the demo keeps it in its order
  /// history ([ShopStores.orders]).
  final void Function(ShopPurchase purchase)? onPurchase;
  final int Function() _now;
  SharedPreferences? _preferences;
  List<ShopCartLine> _lines = const <ShopCartLine>[];
  bool _restored = false;

  /// Ids of kit cards whose product info is still on its way.
  final Set<String> _pendingCards = <String>{};

  /// Done once the stored cart is read; never fails: a cart that cannot be read or
  /// kept still works for the session.
  late final Future<void> ready;

  List<ShopCartLine> get lines => _lines;

  /// Units of every line, selected or not: the Header's counter.
  int get units => _lines.fold(0, (sum, line) => sum + line.quantity);

  List<ShopCartLine> get selectedLines =>
      _lines.where((line) => line.selected).toList(growable: false);

  /// Units of the selected lines.
  int get selectedUnits =>
      selectedLines.fold(0, (sum, line) => sum + line.quantity);

  /// Σ price × quantity of the selected lines.
  double get selectedTotal => _total(selectedLines);

  /// Σ (old price or price) × quantity of the selected lines.
  double get selectedOldTotal => selectedLines.fold(
    0,
    (sum, line) => sum + (line.oldPrice ?? line.price) * line.quantity,
  );

  /// The shop's currency, as its products carry it.
  String get currency => _lines.isEmpty ? '' : _lines.first.currency;

  ShopCartSelection get selection {
    final selected = selectedLines.length;
    if (selected == 0) return ShopCartSelection.none;
    return selected == _lines.length
        ? ShopCartSelection.all
        : ShopCartSelection.some;
  }

  static double _total(Iterable<ShopCartLine> lines) =>
      lines.fold(0, (sum, line) => sum + line.price * line.quantity);

  Future<void> _load(Future<SharedPreferences> preferences) async {
    final SharedPreferences prefs;
    try {
      prefs = _preferences = await preferences;
    } catch (error) {
      debugPrint('Shop: no storage, the cart lives for this launch — $error');
      return;
    }
    final List<Object?> stored;
    try {
      // A value of another type throws here too.
      final text = prefs.getString(shopCartKey);
      if (text == null) return;
      stored = jsonDecode(text) as List<Object?>;
    } catch (error) {
      // A value the demo cannot read is dropped: an empty cart, not a crash.
      debugPrint('Shop: the stored cart is unreadable, dropped — $error');
      await _forget(prefs, shopCartKey);
      return;
    }
    final lines = <ShopCartLine>[];
    for (final line in stored) {
      try {
        lines.add(ShopCartLine.fromJson(line! as Map<String, Object?>));
      } catch (error) {
        debugPrint('Shop: a stored cart line is unreadable, dropped — $error');
      }
    }
    _lines = List<ShopCartLine>.unmodifiable(_oneLinePerId(lines));
    notifyListeners();
  }

  void _set(List<ShopCartLine> lines) {
    _lines = List<ShopCartLine>.unmodifiable(lines);
    notifyListeners();
    _keep(
      _preferences,
      shopCartKey,
      jsonEncode([for (final line in _lines) line.toJson()]),
    );
  }

  void _syncCart() {
    final items = [for (final line in _lines) line.trackingItem];
    _send('cart sync', () => backend.syncCart(items));
  }

  /// A kit card's "Add to cart": the line from the product's info, else from the card
  /// (see [shopLineForCard]), added with the [source] of the tap that started it. A
  /// repeat tap on the same product while its info is on the way is ignored.
  Future<ShopCardAdd> addCard(
    PersonalizationProduct card,
    Future<catalog.Product?> Function(String id) productInfo, {
    TrackingSource? source,
  }) async {
    if (!_pendingCards.add(card.id)) return ShopCardAdd.pending;
    try {
      final line = await shopLineForCard(card, productInfo);
      if (line == null) {
        debugPrint('Shop: ${card.id} has no price to add — "${card.price}"');
        return ShopCardAdd.noPrice;
      }
      await add(line, source: source);
      return ShopCardAdd.added;
    } finally {
      _pendingCards.remove(card.id);
    }
  }

  /// Adds [product]: a new line starts selected with 1 and sends `addToCart` (with the
  /// [source] when given, else the one the SDK remembers), a line already there takes
  /// 1 more (up to [shopMaxQuantity]) and sends the cart sync. A product without an id
  /// is not added.
  Future<void> add(ShopCartLine product, {TrackingSource? source}) async {
    await ready;
    if (product.id.isEmpty) {
      debugPrint('Shop: a product without an id is not added');
      return;
    }
    final index = _lines.indexWhere((line) => line.id == product.id);
    if (index < 0) {
      final line = product.copyWith(quantity: 1, selected: true);
      _set([..._lines, line]);
      _send(
        'add to cart',
        () => backend.addToCart(
          TrackingItem(id: line.id, quantity: 1, price: line.price),
          source: source,
        ),
      );
    } else {
      final lines = [..._lines];
      lines[index] = lines[index].copyWith(
        quantity: shopQuantity(lines[index].quantity + 1),
      );
      _set(lines);
      _syncCart();
    }
  }

  /// "Repeat" of an order: every line with its own quantity, selected; a product
  /// already in the cart takes the quantity on top (up to [shopMaxQuantity]). One cart
  /// sync goes out for all of them. Lines without an id are skipped.
  Future<void> addAll(Iterable<ShopCartLine> lines) async {
    await ready;
    final added = _oneLinePerId(lines);
    if (added.isEmpty) return;
    final merged = [..._lines];
    for (final line in added) {
      final index = merged.indexWhere((old) => old.id == line.id);
      if (index < 0) {
        merged.add(line.copyWith(selected: true));
      } else {
        merged[index] = merged[index].copyWith(
          quantity: shopQuantity(merged[index].quantity + line.quantity),
          selected: true,
        );
      }
    }
    _set(merged);
    _syncCart();
  }

  /// The quantity field: 1…[shopMaxQuantity]; sends the cart sync.
  Future<void> setQuantity(String id, int quantity) async {
    await ready;
    final index = _lines.indexWhere((line) => line.id == id);
    if (index < 0) return;
    final value = shopQuantity(quantity);
    if (_lines[index].quantity == value) return;
    final lines = [..._lines];
    lines[index] = lines[index].copyWith(quantity: value);
    _set(lines);
    _syncCart();
  }

  /// A line's checkbox; no event.
  Future<void> setSelected(String id, bool selected) async {
    await ready;
    _set([
      for (final line in _lines)
        line.id == id ? line.copyWith(selected: selected) : line,
    ]);
  }

  /// "Select all": everything selected → nothing; otherwise everything.
  Future<void> toggleAll() async {
    await ready;
    final select = selection != ShopCartSelection.all;
    _set([for (final line in _lines) line.copyWith(selected: select)]);
  }

  /// The trash of a row: the line goes and `removeFromCart` goes out.
  Future<void> remove(String id) async {
    await ready;
    if (!_lines.any((line) => line.id == id)) return;
    _set([
      for (final line in _lines)
        if (line.id != id) line,
    ]);
    _send('remove from cart', () => backend.removeFromCart(id));
  }

  /// The trash of the title: the selected lines go, the rest goes out as the cart.
  Future<void> removeSelected() async {
    await ready;
    if (selectedLines.isEmpty) return;
    _set([
      for (final line in _lines)
        if (!line.selected) line,
    ]);
    _syncCart();
  }

  /// Buys the lines of [ids]: `purchase` with an order id of the demo, then those
  /// lines leave the cart and the rest goes out as the cart. `null` — nothing to buy.
  Future<ShopPurchase?> buy(Iterable<String> ids) async {
    await ready;
    final wanted = ids.toSet();
    final bought = [
      for (final line in _lines)
        if (wanted.contains(line.id)) line,
    ];
    if (bought.isEmpty) return null;
    final now = _now();
    final purchase = ShopPurchase(
      orderId: 'demo-$now',
      total: (_total(bought) * 100).round() / 100,
      lines: bought,
      placedAt: now,
    );
    _send(
      'purchase',
      () => backend.purchase(
        PurchaseTrackingRequest(
          orderId: purchase.orderId,
          orderPrice: purchase.total,
          items: [
            for (final line in bought)
              PurchaseItem(
                id: line.id,
                amount: line.quantity,
                price: line.price,
              ),
          ],
        ),
      ),
    );
    _set([
      for (final line in _lines)
        if (!wanted.contains(line.id)) line,
    ]);
    _syncCart();
    onPurchase?.call(purchase);
    return purchase;
  }

  /// Buys the selected lines.
  Future<ShopPurchase?> buySelected() =>
      buy([for (final line in selectedLines) line.id]);

  /// Once per launch, when the stored cart is empty: the server's cart, one line per
  /// id with the quantities summed, each product asked for in parallel; a product that
  /// is gone or fails is skipped. The lines land after what was added meanwhile, and a
  /// product already in the cart keeps its own line. No events go out. Any failure is
  /// logged and the cart stays as it is.
  Future<void> restoreFromServer() async {
    await ready;
    if (_restored) return;
    _restored = true;
    if (_lines.isNotEmpty) return;
    try {
      final quantities = <String, int>{};
      for (final item in await backend.serverCart()) {
        if (item.id.isEmpty) continue;
        quantities[item.id] = (quantities[item.id] ?? 0) + item.quantity;
      }
      final restored = await Future.wait(
        quantities.entries.map((item) async {
          try {
            final product = await backend.productInfo(item.key);
            if (product == null) {
              debugPrint('Shop: cart item ${item.key} is gone, not restored');
              return null;
            }
            return ShopCartLine.fromCatalog(
              product,
            ).copyWith(quantity: shopQuantity(item.value), selected: true);
          } catch (error) {
            debugPrint('Shop: cart item ${item.key} not restored — $error');
            return null;
          }
        }),
      );
      final local = {for (final line in _lines) line.id};
      final added = [
        for (final line in restored.whereType<ShopCartLine>())
          if (!local.contains(line.id)) line,
      ];
      if (added.isEmpty) return;
      _set([..._lines, ...added]);
    } catch (error) {
      debugPrint('Shop: the server cart is not restored — $error');
    }
  }
}

/// The cart, the favorites and the order history of each shop instance, made on first
/// use; the cart takes the server's cart back once per launch, and every purchase of it
/// goes into the order history.
abstract final class ShopStores {
  static final Map<String, ShopCartStore> _carts = <String, ShopCartStore>{};
  static final Map<String, PersonalizationFavorites> _favorites =
      <String, PersonalizationFavorites>{};
  static final Map<String, ShopOrderHistory> _orders =
      <String, ShopOrderHistory>{};
  static final Map<String, ShopCustomerStore> _customers =
      <String, ShopCustomerStore>{};
  static final Map<String, (int, ShopInbox)> _inboxes =
      <String, (int, ShopInbox)>{};
  static final Map<String, (int, ShopReviews)> _reviews =
      <String, (int, ShopReviews)>{};
  static bool _legacyFavoritesDropped = false;

  static ShopCartStore cart(String shopId) => _carts.putIfAbsent(shopId, () {
    final store = ShopCartStore(
      backend: SdkShopCartBackend(shopId),
      preferences: SharedPreferences.getInstance(),
      onPurchase: (purchase) => unawaited(orders(shopId).add(purchase)),
    );
    unawaited(store.restoreFromServer());
    return store;
  });

  /// The orders placed in the demo's cart, kept on the device: the demo's order
  /// history (see [ShopOrderHistory]).
  static ShopOrderHistory orders(String shopId) => _orders.putIfAbsent(
    shopId,
    () => ShopOrderHistory(preferences: SharedPreferences.getInstance()),
  );

  /// Who is signed in to the demo shop, kept on the device (see
  /// [ShopCustomerStore]).
  static ShopCustomerStore customer(String shopId) => _customers.putIfAbsent(
    shopId,
    () => ShopCustomerStore(preferences: SharedPreferences.getInstance()),
  );

  /// The messages of the customer signed in to the demo shop, a new one for every
  /// sign-in; `null` — no one is.
  static ShopInbox? inbox(String shopId) {
    final store = customer(shopId);
    final current = store.customer;
    if (current == null) return null;
    final kept = _inboxes[shopId];
    if (kept != null && kept.$1 == store.session) return kept.$2;
    final phone = current.confirmedPhone;
    final inbox = ShopInbox(
      backend: inboxBackend(),
      phone: phone,
      reads: ShopInboxReads(
        shopId: shopId,
        phone: phone,
        preferences: SharedPreferences.getInstance(),
      ),
    );
    _inboxes[shopId] = (store.session, inbox);
    return inbox;
  }

  /// Where the messages come from: the server with the shop's secret in the local
  /// config, without it the stub. Tests put their own.
  static ShopInboxBackend Function() inboxBackend = _inboxBackend;

  static final ShopInboxStub _inboxStub = ShopInboxStub();

  static ShopInboxBackend _inboxBackend() => switch (ShopSecret.local) {
    final secret? => ShopInboxServer(secret),
    null => _inboxStub,
  };

  /// The reviews of the customer signed in to the demo shop, a new one for every
  /// sign-in; `null` — no one is.
  static ShopReviews? reviews(String shopId) {
    final store = customer(shopId);
    final current = store.customer;
    if (current == null) return null;
    final kept = _reviews[shopId];
    if (kept != null && kept.$1 == store.session) return kept.$2;
    final reviews = ShopReviews(reviewsBackend(shopId, current.confirmedPhone));
    _reviews[shopId] = (store.session, reviews);
    return reviews;
  }

  /// Where the reviews of the customer of a phone are: the server with the shop's
  /// secret in the local config, without it the stub. Tests put their own.
  static ShopReviewsBackend Function(String shopId, String phone)
  reviewsBackend = _reviewsBackend;

  static ShopReviewsBackend _reviewsBackend(String shopId, String phone) =>
      switch (ShopSecret.local) {
        final secret? => ShopReviewsServer(
          secret,
          phone: phone,
          orders: orders(shopId),
          productInfo: SdkShopCartBackend(shopId).productInfo,
        ),
        null => ShopReviewsStub(
          kept: ShopSentReviews(
            shopId: shopId,
            phone: phone,
            preferences: SharedPreferences.getInstance(),
          ),
        ),
      };

  /// The kit's favorites of the shop: kept on the device with the products' cards, and
  /// they send `wish` / `remove_wish` themselves, so the demo sends nothing of its own.
  /// The demo's earlier favorites (ids only) are not carried over: their key goes once
  /// per launch.
  static PersonalizationFavorites favorites(String shopId) {
    if (!_legacyFavoritesDropped) {
      _legacyFavoritesDropped = true;
      unawaited(_dropLegacyFavorites());
    }
    return _favorites[shopId] ??
        PersonalizationFavorites.of(REES46.getInstance(shopId));
  }

  static Future<void> _dropLegacyFavorites() async {
    try {
      await _forget(
        await SharedPreferences.getInstance(),
        shopLegacyFavoritesKey,
      );
    } catch (error) {
      debugPrint('Shop: $shopLegacyFavoritesKey not removed — $error');
    }
  }

  /// Puts given stores in place: for tests.
  @visibleForTesting
  static void use(
    String shopId, {
    ShopCartStore? cart,
    PersonalizationFavorites? favorites,
    ShopOrderHistory? orders,
    ShopCustomerStore? customer,
  }) {
    if (cart != null) _carts[shopId] = cart;
    if (favorites != null) _favorites[shopId] = favorites;
    if (orders != null) _orders[shopId] = orders;
    if (customer != null) _customers[shopId] = customer;
  }

  @visibleForTesting
  static void reset() {
    _carts.clear();
    _favorites.clear();
    _orders.clear();
    _customers.clear();
    _inboxes.clear();
    _reviews.clear();
    inboxBackend = _inboxBackend;
    reviewsBackend = _reviewsBackend;
    _legacyFavoritesDropped = false;
  }
}
