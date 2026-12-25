import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_cart_store.dart';

/// Key of the stored order history.
const String shopOrdersKey = 'demo_shop_orders';

/// How the demo delivers every order.
const String shopOrderDelivery = 'Courier';

/// An order placed in the demo's cart, as the demo keeps it: the bought lines with
/// their prices, pictures and quantities, the sum and when it was placed.
@immutable
class ShopOrder {
  const ShopOrder({
    required this.id,
    required this.placedAt,
    required this.lines,
    required this.total,
    this.delivery = shopOrderDelivery,
  });

  factory ShopOrder.fromPurchase(ShopPurchase purchase) => ShopOrder(
    id: purchase.orderId,
    placedAt: purchase.placedAt,
    lines: purchase.lines,
    total: purchase.total,
  );

  /// The order id the purchase event carried.
  final String id;

  /// Ms since the epoch.
  final int placedAt;
  final List<ShopCartLine> lines;
  final double total;
  final String delivery;

  String get currency => lines.isEmpty ? '' : lines.first.currency;

  /// Units of every line.
  int get units => lines.fold(0, (sum, line) => sum + line.quantity);

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'placed_at': placedAt,
    'lines': [for (final line in lines) line.toJson()],
    'total': total,
    'delivery': delivery,
  };

  /// Throws on anything that is not an order.
  factory ShopOrder.fromJson(Map<String, Object?> json) => ShopOrder(
    id: json['id']! as String,
    placedAt: json['placed_at']! as int,
    lines: [
      for (final line in json['lines']! as List<Object?>)
        ShopCartLine.fromJson(line! as Map<String, Object?>),
    ],
    total: (json['total']! as num).toDouble(),
    delivery: json['delivery'] as String? ?? shopOrderDelivery,
  );

  /// The order for the kit's order screens. The demo's shop takes no order further
  /// than placed: every one is current, "Placed on `date`", info, delivered by courier
  /// for free; its totals are the units, the subtotal, the delivery (free, success) and
  /// the sum to pay. Its number is short: the last 6 characters of the id, as in every
  /// demo.
  PersonalizationOrder get kitOrder => PersonalizationOrder(
    id: id,
    number: shopOrderNumber(id),
    statusText: 'Placed on ${shopOrderDate(placedAt)}',
    delivery: delivery,
    status: PersonalizationOrderStatus.info,
    items: [
      for (final line in lines)
        PersonalizationOrderItem(
          id: line.id,
          name: line.name,
          price: line.priceText,
          imageUrl: line.image,
          quantity: line.quantity,
        ),
    ],
    totals: PersonalizationOrderTotals(
      title: shopItemsText(units),
      rows: [
        PersonalizationOrderTotalsRow(
          label: 'Subtotal',
          value: formatShopPrice(total, currency),
        ),
        PersonalizationOrderTotalsRow(
          label: 'Delivery',
          note: '$delivery:',
          value: 'Free',
          tone: PersonalizationOrderTotalsTone.success,
        ),
      ],
      total: PersonalizationOrderTotalsRow(
        label: 'To pay',
        value: formatShopPrice(total, currency),
      ),
    ),
  );
}

/// The number of a demo order on its screen: the last 6 characters of its id
/// ("demo-1797521430826" → "430826"); a shorter id as it is.
String shopOrderNumber(String id) =>
    id.length <= 6 ? id : id.substring(id.length - 6);

/// "1 item", "5 items".
String shopItemsText(int units) => '$units ${units == 1 ? 'item' : 'items'}';

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "December 17", in the device's time zone.
String shopOrderDate(int millis) {
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  return '${_months[date.month - 1]} ${date.day}';
}

/// "20 December 2026", in the time zone of [date].
String shopDateText(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// The order history of the demo shop — the "shop backend" of its order screens: every
/// order placed in the demo's cart, newest first, kept between launches under
/// [shopOrdersKey].
///
/// Only the device's history. The shop's own history (`orders/by_user`, the SDK's
/// `profile.getOrders`) takes the shop's secret; the demo's local config holds one only
/// for the codes of the sign-in (`ShopSecret`), and the history is not asked. The history is the customer's data: [clear]
/// wipes it, and an app that forgets its customer (`deleteUserCredentials`, a sign-out)
/// should call it then — the demo does neither yet.
class ShopOrderHistory extends ChangeNotifier {
  ShopOrderHistory({required Future<SharedPreferences> preferences}) {
    ready = _load(preferences);
  }

  SharedPreferences? _preferences;
  List<ShopOrder> _orders = const <ShopOrder>[];

  /// Done once the stored history is read; never fails: a history that cannot be read
  /// or kept still works for the session.
  late final Future<void> ready;

  /// Newest first.
  List<ShopOrder> get orders => _orders;

  /// The order of [id]; `null` — not in the history.
  ShopOrder? byId(String id) {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  Future<void> _load(Future<SharedPreferences> preferences) async {
    final SharedPreferences prefs;
    try {
      prefs = _preferences = await preferences;
    } catch (error) {
      debugPrint('Shop: no storage, the orders live for this launch — $error');
      return;
    }
    final List<Object?> stored;
    try {
      final text = prefs.getString(shopOrdersKey);
      if (text == null) return;
      stored = jsonDecode(text) as List<Object?>;
    } catch (error) {
      debugPrint('Shop: the stored orders are unreadable, dropped — $error');
      await _remove(prefs);
      return;
    }
    final orders = <ShopOrder>[];
    for (final order in stored) {
      try {
        orders.add(ShopOrder.fromJson(order! as Map<String, Object?>));
      } catch (error) {
        debugPrint('Shop: a stored order is unreadable, dropped — $error');
      }
    }
    // What was added while the storage was read comes first.
    _orders = List<ShopOrder>.unmodifiable([
      ..._orders,
      for (final order in orders)
        if (!_orders.any((added) => added.id == order.id)) order,
    ]);
    notifyListeners();
  }

  /// The orders for the kit's screen, once the stored ones are read.
  Future<List<ShopOrder>> load() async {
    await ready;
    return _orders;
  }

  /// Keeps the order of [purchase] first; one of the same id is replaced.
  Future<void> add(ShopPurchase purchase) async {
    final order = ShopOrder.fromPurchase(purchase);
    _set([
      order,
      for (final old in _orders)
        if (old.id != order.id) old,
    ]);
    await ready;
    _keep();
  }

  /// Forgets every order, on the device too.
  Future<void> clear() async {
    await ready;
    _set(const <ShopOrder>[]);
    final prefs = _preferences;
    if (prefs != null) await _remove(prefs);
  }

  void _set(List<ShopOrder> orders) {
    _orders = List<ShopOrder>.unmodifiable(orders);
    notifyListeners();
  }

  void _keep() {
    final prefs = _preferences;
    if (prefs == null) return;
    final text = jsonEncode([for (final order in _orders) order.toJson()]);
    unawaited(
      Future<void>.sync(() => prefs.setString(shopOrdersKey, text)).catchError((
        Object error,
      ) {
        debugPrint('Shop: $shopOrdersKey not kept — $error');
      }),
    );
  }

  static Future<void> _remove(SharedPreferences prefs) async {
    try {
      await prefs.remove(shopOrdersKey);
    } catch (error) {
      debugPrint('Shop: $shopOrdersKey not removed — $error');
    }
  }
}

/// The cart lines to buy [order] again: the lines the history kept, else the kit's
/// items with their price read from the text (see [parseShopPriceText]); an item
/// whose price holds no number is skipped.
List<ShopCartLine> shopRepeatLines(
  PersonalizationOrder order,
  ShopOrderHistory history,
) {
  final kept = history.byId(order.id);
  if (kept != null) return kept.lines;
  return [
    for (final item in order.items)
      if (parseShopPriceText(item.price) case final price?)
        ShopCartLine(
          id: item.id,
          name: item.name ?? '',
          image: item.imageUrl,
          price: price.value,
          priceText: item.price,
          currency: price.currency,
          quantity: shopQuantity(item.quantity),
        ),
  ];
}
