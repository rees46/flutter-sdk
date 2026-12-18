import 'package:flutter/widgets.dart';

import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../../popups_v3/popups_v3.dart';
import '../components/personalization_order_card.dart';
import '../components/personalization_order_product.dart';
import '../components/personalization_order_totals.dart';

/// Товар заказа для экранов заказов кабинета: картинка с количеством и цена в ленте
/// товаров ([PersonalizationOrderProduct]).
@immutable
class PersonalizationOrderItem {
  const PersonalizationOrderItem({
    required this.id,
    this.name,
    required this.price,
    this.imageUrl,
    this.image,
    this.quantity = 1,
  });

  /// Id товара — для [PersonalizationOrdersScreen.onProductClick] и
  /// [PersonalizationOrderScreen.onProductClick].
  final String id;

  /// Название; на экране не рисуется — для хоста и скринридера.
  final String? name;

  /// Цена, уже отформатированная: «1 500 ₽».
  final String price;

  /// Картинка по адресу; `null` или пустая строка — заглушка кита.
  final String? imageUrl;

  /// Своя картинка вместо [imageUrl]: ассет, файл, картинка из кэша хоста.
  final ImageProvider? image;

  /// Сколько штук: бейдж на картинке, текст — функцией экрана `quantityText` («1 pc»,
  /// «2 pcs»); 0 и меньше — без бейджа.
  final int quantity;
}

/// Заказ покупателя для экранов заказов кабинета: [PersonalizationOrdersScreen] (список)
/// и [PersonalizationOrderScreen] (детали). Все строки — от хоста, уже отформатированные:
/// даты, статусы словами, способ получения кит не переводит и не выводит из кодов.
@immutable
class PersonalizationOrder {
  const PersonalizationOrder({
    required this.id,
    this.number,
    required this.statusText,
    this.delivery,
    this.status = PersonalizationOrderStatus.neutral,
    this.finished = false,
    this.items = const <PersonalizationOrderItem>[],
    this.totals,
    this.actionText,
  });

  /// Id заказа — для колбэков хоста.
  final String id;

  /// Номер в заголовке деталей («Order #345»); `null` или пустая строка — [id].
  final String? number;

  /// Статус словами: «Being assembled», «Expected on October 7», «Received on
  /// September 30», «Cancelled on September 3».
  final String statusText;

  /// Способ получения: «Courier», «Pickup point»; `null` — без строки.
  final String? delivery;

  /// Цвет полосы статуса.
  final PersonalizationOrderStatus status;

  /// Вкладка списка: `true` — «Finished», `false` — «Current».
  final bool finished;

  /// Товары в порядке ленты.
  final List<PersonalizationOrderItem> items;

  /// Итоги для экрана деталей; `null` — без блока итогов.
  final PersonalizationOrderTotals? totals;

  /// Кнопка на карточке списка («Rate products»); рисуется, только если задан и
  /// [PersonalizationOrdersScreen.onOrderAction].
  final String? actionText;
}

/// Бейдж количества: текст хоста [quantityText]; 0 и меньше или пустой текст — без
/// бейджа.
String? orderQuantityText(
  String Function(int quantity) quantityText,
  int quantity,
) {
  if (quantity <= 0) return null;
  final text = quantityText(quantity);
  return text.isEmpty ? null : text;
}

/// Бейдж количества по умолчанию: «1 pc», «2 pcs».
String defaultOrderQuantityText(int quantity) =>
    quantity == 1 ? '1 pc' : '$quantity pcs';

/// Картинка товара: своя, иначе по адресу; нет ни той, ни другой — `null`.
ImageProvider? orderItemImage(PersonalizationOrderItem item) {
  final image = item.image;
  if (image != null) return image;
  final url = item.imageUrl ?? '';
  return url.isEmpty ? null : NetworkImage(url);
}

/// Товары заказа для ленты [PersonalizationOrderProduct].
List<PersonalizationOrderCardProduct> orderCardProducts(
  PersonalizationOrder order,
  String Function(int quantity) quantityText,
) => <PersonalizationOrderCardProduct>[
  for (final item in order.items)
    PersonalizationOrderCardProduct(
      image: orderItemImage(item),
      price: item.price,
      quantityText: orderQuantityText(quantityText, item.quantity),
    ),
];

/// Показы экрана заказов — попапам v3: `sdk.popups.screenOpened(screenName)`. Инстанс —
/// явный, иначе по shopId (`REES46.getInstance`), и ищется только при непустом коде
/// экрана; не нашёлся — одна строка в лог на экран, экран работает и ничего не сообщает.
class OrderScreenReporter {
  OrderScreenReporter(this.name);

  /// Имя экрана для лога.
  final String name;

  bool _unresolvedLogged = false;

  /// Сменились sdk или shopId: про новый инстанс снова можно сказать в лог.
  void reset() => _unresolvedLogged = false;

  void report({
    required PersonalizationSdk? sdk,
    required String? shopId,
    required String? screenName,
  }) {
    final screen = screenName?.trim() ?? '';
    if (screen.isEmpty) return;
    var resolved = sdk;
    if (resolved == null) {
      try {
        resolved = REES46.getInstance(shopId);
      } catch (error) {
        if (!_unresolvedLogged) {
          _unresolvedLogged = true;
          debugPrint(
            '$name: no SDK for shopId=$shopId, the screen is not reported — '
            '$error',
          );
        }
        return;
      }
    }
    try {
      resolved.popups.screenOpened(screen);
    } catch (error) {
      debugPrint('$name: screen $screen not reported — $error');
    }
  }
}
