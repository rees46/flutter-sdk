import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show ImageProvider, NetworkImage;
import 'package:shared_preferences/shared_preferences.dart';

import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../components/personalization_product.dart';
import '../components/personalization_product_card.dart'
    show PersonalizationProductRating;

/// Откуда товар попал в избранное.
enum PersonalizationFavoriteOrigin {
  /// Добавлен на этом устройстве ([PersonalizationFavorites.add]).
  local,

  /// Пришёл из блока рекомендаций «Избранное» ([PersonalizationFavorites.merge]).
  server,
}

/// Товар в избранном: снимок карточки товара, когда он добавлен (мс с эпохи) и откуда.
@immutable
class PersonalizationFavorite {
  const PersonalizationFavorite({
    required this.product,
    required this.addedAt,
    this.origin = PersonalizationFavoriteOrigin.local,
  });

  /// Снимок товара — всё, что нужно карточке; подписи кнопки в нём нет.
  final PersonalizationProduct product;

  /// Когда товар добавлен, мс с эпохи.
  final int addedAt;
  final PersonalizationFavoriteOrigin origin;

  String get id => product.id;
}

/// Избранное покупателя на устройстве — одно на магазин на весь процесс:
/// `PersonalizationFavorites.of(sdk)`.
///
/// Источник правды — устройство: прямого метода «список избранного» в API нет. Список
/// хранится в SharedPreferences / UserDefaults (как недавние запросы поиска) под ключом
/// магазина и читается оттуда при первом [of] в процессе ([ready]). Битые данные
/// выбрасываются со строкой в лог — хранилище никогда не падает.
///
/// В [items] — снимки товаров ([PersonalizationFavorite]): новые добавления сверху,
/// товары с сервера ([merge]) — после всех имеющихся, в порядке ответа. Картинка
/// переживает перезапуск, если это [NetworkImage].
///
/// События: [add] шлёт `tracking.addToFavorites` (`wish`), [remove] —
/// `tracking.removeFromFavorites` (`remove_wish`); повтор того же состояния ничего не
/// шлёт. Полную синхронизацию (`full_wish`) хранилище не шлёт никогда: она удалила бы на
/// сервере товары, которых это устройство не знает (добавленные на другом устройстве,
/// закончившиеся). [merge] событий не шлёт.
///
/// Удалённые помнятся метками ([removedLifetime], не больше [removedLimit], старые
/// вытесняются): [merge] их не возвращает, пока сервер мог ещё не обработать
/// `remove_wish`. Повторное добавление метку снимает.
///
/// Слушатели ([ChangeNotifier]) слышат каждое изменение — экран избранного, сердца
/// карточек и строк корзины видят одно состояние. До [ready] изменения ждут чтения с
/// устройства и применяются после него.
///
/// Избранное и метки удаления — данные покупателя: `deleteUserCredentials` магазина
/// стирает их с устройства, живое хранилище пустеет и оповещает слушателей.
class PersonalizationFavorites extends ChangeNotifier {
  PersonalizationFavorites._(this._shop, this._sdk) {
    ready = _load();
  }

  static final Map<String, PersonalizationFavorites> _byShop =
      <String, PersonalizationFavorites>{};

  /// Избранное магазина [sdk]. Переинициализированный магазин (новый инстанс с тем же
  /// `shopId`) получает то же избранное, события уходят через новый инстанс.
  static PersonalizationFavorites of(PersonalizationSdk sdk) {
    final shop = _shopOf(sdk);
    final favorites = _byShop[shop];
    if (favorites == null) {
      return _byShop[shop] = PersonalizationFavorites._(shop, sdk);
    }
    favorites._sdk = sdk;
    return favorites;
  }

  /// Ключ магазина: его shopId; у хэндла без него — единственный живой магазин.
  static String _shopOf(PersonalizationSdk sdk) {
    final own = sdk.shopId;
    if (own != null && own.isNotEmpty) return own;
    final live = REES46.liveShopIds;
    return live.length == 1 ? live.single : '';
  }

  /// Сколько живёт метка удаления.
  static const Duration removedLifetime = Duration(days: 30);

  /// Сколько меток удаления помнится; старые вытесняются.
  static const int removedLimit = 500;

  /// Часы хранилища, мс с эпохи. Тесты подменяют.
  @visibleForTesting
  static int Function() clock = _wallClock;

  static int _wallClock() => DateTime.now().millisecondsSinceEpoch;

  /// Забыть избранное процесса и вернуть часы: следующий [of] читает с устройства
  /// заново, как после перезапуска. Для тестов.
  @visibleForTesting
  static void resetForTesting() {
    _byShop.clear();
    clock = _wallClock;
  }

  final String _shop;
  PersonalizationSdk _sdk;
  SharedPreferences? _preferences;
  bool _loaded = false;
  List<PersonalizationFavorite> _items = const <PersonalizationFavorite>[];
  Set<String> _ids = const <String>{};

  /// Метки удаления: id → когда удалён, мс.
  final Map<String, int> _removed = <String, int>{};

  /// Сколько раз избранное стёрто вместе с покупателем: ответ блока, запрошенный до
  /// стирания, — избранное прежнего покупателя и в стёртое не сливается.
  int _wipes = 0;

  /// Завершается, когда сохранённое прочитано с устройства; не падает никогда.
  late final Future<void> ready;

  /// Сохранённое уже прочитано.
  bool get loaded => _loaded;

  /// Товары в избранном: новые добавления сверху, пришедшие с сервера — в конце.
  List<PersonalizationFavorite> get items => _items;

  /// Id товаров [items] в их порядке.
  Set<String> get ids => _ids;

  bool contains(String id) => _ids.contains(id);

  /// Метки удаления (id → мс удаления), живые на сейчас.
  @visibleForTesting
  Map<String, int> get removed {
    _prune();
    return Map<String, int>.unmodifiable(_removed);
  }

  static String _keyOf(String shop) => 'personalization.ui.favorites.$shop';

  String get _key => _keyOf(_shop);

  /// Покупатель магазина [sdk] забыт: его избранное и метки удаления уходят с устройства,
  /// живое хранилище пустеет. Не бросает: сбой — строка в лог.
  static Future<void> _forgetCustomer(PersonalizationSdk sdk) async {
    final shop = _shopOf(sdk);
    try {
      final live = _byShop[shop];
      if (live != null) return await live._wipe();
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_keyOf(shop));
    } catch (error) {
      debugPrint(
        'PersonalizationFavorites: the favorites of shop "$shop" are not all '
        'deleted — $error',
      );
    }
  }

  Future<void> _wipe() async {
    _wipes++;
    // Чтение после стирания вернуло бы стёртое: сначала дочитать.
    if (!_loaded) await ready;
    _removed.clear();
    _set(const <PersonalizationFavorite>[]);
    await _preferences?.remove(_key);
  }

  /// Добавить [product] наверх списка и отправить `wish`. Уже в избранном — ничего.
  /// Завершается, когда изменение сохранено.
  Future<void> add(PersonalizationProduct product) {
    if (!_loaded) return ready.then((_) => add(product));
    final id = product.id;
    if (id.isEmpty) {
      debugPrint(
        'PersonalizationFavorites: a product without an id is not added',
      );
      return Future<void>.value();
    }
    if (contains(id)) return Future<void>.value();
    _removed.remove(id);
    _set(<PersonalizationFavorite>[
      PersonalizationFavorite(product: _snapshot(product), addedAt: clock()),
      ..._items,
    ]);
    _send('wish $id', (sdk) => sdk.tracking.addToFavorites(id));
    return _save();
  }

  /// Убрать товар [id], поставить метку удаления и отправить `remove_wish`. Его нет в
  /// избранном — ничего. Завершается, когда изменение сохранено.
  Future<void> remove(String id) {
    if (!_loaded) return ready.then((_) => remove(id));
    if (!contains(id)) return Future<void>.value();
    _removed[id] = clock();
    _prune();
    _set(<PersonalizationFavorite>[
      for (final item in _items)
        if (item.id != id) item,
    ]);
    _send('remove_wish $id', (sdk) => sdk.tracking.removeFromFavorites(id));
    return _save();
  }

  /// Сердце карточки: [favorite] — [add], иначе [remove]. Подходит прямо в
  /// `onFavoriteChanged` карточек и блоков кита.
  Future<void> set(PersonalizationProduct product, bool favorite) =>
      favorite ? add(product) : remove(product.id);

  /// Ответ блока рекомендаций «Избранное» в список, по каждому товару по порядку:
  /// 1. есть метка удаления — пропустить (сервер мог ещё не обработать `remove_wish`);
  /// 2. уже в избранном — обновить снимок на месте: цена, старая цена и скидка — из
  ///    ответа, остальное — из ответа, где оно в нём есть;
  /// 3. иначе — в конец списка с происхождением [PersonalizationFavoriteOrigin.server].
  ///
  /// Товары, которых нет в ответе, остаются: блок отдаёт только товары в наличии и не
  /// больше 100, по умолчанию без товаров корзины и купленных. Событий не шлёт. Пустой
  /// ответ ничего не меняет.
  Future<void> merge(List<PersonalizationProduct> products) {
    if (!_loaded) return ready.then((_) => merge(products));
    _prune();
    final now = clock();
    final items = <PersonalizationFavorite>[..._items];
    final index = <String, int>{
      for (final (i, item) in items.indexed) item.id: i,
    };
    var changed = false;
    for (final product in products) {
      final id = product.id;
      if (id.isEmpty || _removed.containsKey(id)) continue;
      final at = index[id];
      if (at == null) {
        index[id] = items.length;
        items.add(
          PersonalizationFavorite(
            product: _snapshot(product),
            addedAt: now,
            origin: PersonalizationFavoriteOrigin.server,
          ),
        );
        changed = true;
        continue;
      }
      final item = items[at];
      final fresh = _refreshed(item.product, product);
      if (_sameProduct(fresh, item.product)) continue;
      items[at] = PersonalizationFavorite(
        product: fresh,
        addedAt: item.addedAt,
        origin: item.origin,
      );
      changed = true;
    }
    if (!changed) return Future<void>.value();
    _set(items);
    return _save();
  }

  /// [merge], если с поколения [wipes] избранное не стиралось; проверяется и после
  /// чтения с устройства, которого ждёт слияние.
  Future<void> _mergeUnlessWiped(
    int wipes,
    List<PersonalizationProduct> products,
  ) {
    if (wipes != _wipes) return Future<void>.value();
    if (!_loaded) {
      return ready.then((_) => _mergeUnlessWiped(wipes, products));
    }
    return merge(products);
  }

  void _set(List<PersonalizationFavorite> items) {
    _items = List<PersonalizationFavorite>.unmodifiable(items);
    _ids = Set<String>.unmodifiable(<String>[
      for (final item in items) item.id,
    ]);
    notifyListeners();
  }

  /// Событие уходит без ожидания ответа; сбой — только в лог.
  void _send(String what, Future<void> Function(PersonalizationSdk sdk) call) {
    final sdk = _sdk;
    unawaited(
      Future<void>.sync(() => call(sdk)).catchError((Object error) {
        debugPrint('PersonalizationFavorites: $what not tracked — $error');
      }),
    );
  }

  /// Метки старше [removedLifetime] уходят, сверх [removedLimit] — самые старые.
  void _prune() {
    final oldest = clock() - removedLifetime.inMilliseconds;
    _removed.removeWhere((_, at) => at < oldest);
    if (_removed.length <= removedLimit) return;
    final byAge = _removed.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _removed
      ..clear()
      ..addEntries(byAge.take(removedLimit));
  }

  // --- Устройство ---------------------------------------------------------------------------

  Future<void> _load() async {
    try {
      final preferences = _preferences = await SharedPreferences.getInstance();
      _read(preferences);
    } catch (error) {
      debugPrint(
        'PersonalizationFavorites: no storage, favorites of shop "$_shop" '
        'live for this launch — $error',
      );
    }
    _loaded = true;
    _prune();
    notifyListeners();
  }

  void _read(SharedPreferences preferences) {
    final List<Object?> storedItems;
    final List<Object?> storedRemoved;
    try {
      // Значение другого типа тоже бросает здесь.
      final text = preferences.getString(_key);
      if (text == null) return;
      final stored = jsonDecode(text) as Map<String, Object?>;
      storedItems = _list(stored['items']);
      storedRemoved = _list(stored['removed']);
    } catch (error) {
      debugPrint(
        'PersonalizationFavorites: the stored favorites of shop "$_shop" are '
        'unreadable, dropped — $error',
      );
      _forget(preferences);
      return;
    }
    final items = <PersonalizationFavorite>[];
    final seen = <String>{};
    for (final entry in storedItems) {
      try {
        final item = _itemFromJson(entry! as Map<String, Object?>);
        if (seen.add(item.id)) items.add(item);
      } catch (error) {
        debugPrint(
          'PersonalizationFavorites: a stored favorite is unreadable, dropped '
          '— $error',
        );
      }
    }
    for (final entry in storedRemoved) {
      try {
        final json = entry! as Map<String, Object?>;
        final id = json['id']! as String;
        if (id.isEmpty || seen.contains(id)) continue;
        _removed[id] = json['removed_at']! as int;
      } catch (error) {
        debugPrint(
          'PersonalizationFavorites: a stored removal mark is unreadable, '
          'dropped — $error',
        );
      }
    }
    _set(items);
  }

  static List<Object?> _list(Object? value) {
    if (value == null) return const <Object?>[];
    return value as List<Object?>;
  }

  void _forget(SharedPreferences preferences) {
    unawaited(
      Future<void>.sync(() => preferences.remove(_key)).catchError((
        Object error,
      ) {
        debugPrint('PersonalizationFavorites: $_key not removed — $error');
      }),
    );
  }

  /// Пишет список и метки; сбой записи — только в лог.
  Future<void> _save() async {
    final preferences = _preferences;
    if (preferences == null) return;
    final json = <String, Object?>{
      'items': <Object?>[for (final item in _items) _itemToJson(item)],
      'removed': <Object?>[
        for (final entry in _removed.entries)
          <String, Object?>{'id': entry.key, 'removed_at': entry.value},
      ],
    };
    try {
      await preferences.setString(_key, jsonEncode(json));
    } catch (error) {
      debugPrint('PersonalizationFavorites: $_key not kept — $error');
    }
  }

  static Map<String, Object?> _itemToJson(PersonalizationFavorite item) {
    final product = item.product;
    final image = product.image;
    final rating = product.rating;
    return <String, Object?>{
      'id': product.id,
      'name': product.name,
      'price': product.price,
      if (image is NetworkImage) 'image': image.url,
      'brand': ?product.brand,
      if (rating != null) 'rating': rating.value,
      if (rating != null) 'reviews': rating.reviews,
      'old_price': ?product.oldPrice,
      'discount': ?product.discount,
      'url': ?product.url,
      'deeplink': ?product.deeplink,
      'added_at': item.addedAt,
      'origin': item.origin.name,
    };
  }

  /// Бросает на всём, что не запись избранного.
  static PersonalizationFavorite _itemFromJson(Map<String, Object?> json) {
    final id = json['id']! as String;
    if (id.isEmpty) throw const FormatException('a favorite without an id');
    final image = json['image'] as String?;
    final rating = json['rating'] as String?;
    final origin = json['origin'] as String?;
    return PersonalizationFavorite(
      product: PersonalizationProduct(
        id: id,
        name: json['name']! as String,
        price: json['price']! as String,
        image: (image ?? '').isEmpty ? null : NetworkImage(image!),
        brand: json['brand'] as String?,
        rating: rating == null
            ? null
            : PersonalizationProductRating(
                value: rating,
                reviews: json['reviews'] as int? ?? 0,
              ),
        oldPrice: json['old_price'] as String?,
        discount: json['discount'] as String?,
        url: json['url'] as String?,
        deeplink: json['deeplink'] as String?,
      ),
      addedAt: json['added_at']! as int,
      origin: origin == PersonalizationFavoriteOrigin.server.name
          ? PersonalizationFavoriteOrigin.server
          : PersonalizationFavoriteOrigin.local,
    );
  }
}

/// `PersonalizationSdk.deleteUserCredentials`: стирает избранное покупателя магазина
/// [sdk] вместе с метками удаления. Из пакета не экспортируется.
Future<void> forgetFavoritesOf(PersonalizationSdk sdk) =>
    PersonalizationFavorites._forgetCustomer(sdk);

/// Поколение стираний [favorites] (`deleteUserCredentials`): экран избранного запоминает
/// его перед запросом блока. Из пакета не экспортируется.
int favoritesWipesOf(PersonalizationFavorites favorites) => favorites._wipes;

/// Ответ блока «Избранное», запрошенный при поколении стираний [wipes], в [favorites]
/// ([PersonalizationFavorites.merge]); стёрто с тех пор — ответ отбрасывается. Из пакета
/// не экспортируется.
Future<void> mergeFavoritesUnlessWiped(
  PersonalizationFavorites favorites,
  int wipes,
  List<PersonalizationProduct> products,
) => favorites._mergeUnlessWiped(wipes, products);

/// Снимок товара без подписи кнопки: её ставит экран, который рисует карточку.
PersonalizationProduct _snapshot(PersonalizationProduct product) =>
    product.actionText == null
    ? product
    : PersonalizationProduct(
        id: product.id,
        name: product.name,
        price: product.price,
        image: product.image,
        brand: product.brand,
        rating: product.rating,
        oldPrice: product.oldPrice,
        discount: product.discount,
        url: product.url,
        deeplink: product.deeplink,
      );

/// Снимок [local], обновлённый ответом сервера [server]: цена, старая цена и скидка —
/// из ответа (нет старой цены — скидка кончилась), остальное — из ответа, где оно там
/// есть (рейтинга в API нет — остаётся свой).
PersonalizationProduct _refreshed(
  PersonalizationProduct local,
  PersonalizationProduct server,
) => PersonalizationProduct(
  id: local.id,
  name: server.name.isNotEmpty ? server.name : local.name,
  price: server.price.isNotEmpty ? server.price : local.price,
  image: server.image ?? local.image,
  brand: server.brand ?? local.brand,
  rating: server.rating ?? local.rating,
  oldPrice: server.oldPrice,
  discount: server.discount,
  url: server.url ?? local.url,
  deeplink: server.deeplink ?? local.deeplink,
);

bool _sameProduct(PersonalizationProduct a, PersonalizationProduct b) =>
    a.id == b.id &&
    a.name == b.name &&
    a.price == b.price &&
    _sameImage(a.image, b.image) &&
    a.brand == b.brand &&
    a.rating?.value == b.rating?.value &&
    a.rating?.reviews == b.rating?.reviews &&
    a.oldPrice == b.oldPrice &&
    a.discount == b.discount &&
    a.url == b.url &&
    a.deeplink == b.deeplink &&
    a.actionText == b.actionText;

bool _sameImage(ImageProvider? a, ImageProvider? b) =>
    identical(a, b) ||
    (a is NetworkImage && b is NetworkImage && a.url == b.url) ||
    a == b;
