import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/ui/widgets/personalization_favorites.dart'
    show favoritesWipesOf, mergeFavoritesUnlessWiped;
import 'package:shared_preferences/shared_preferences.dart';

const String _shop = 'shop-1';
const String _key = 'personalization.ui.favorites.$_shop';
const int _day = 24 * 60 * 60 * 1000;

/// Host API that records the favorites events; nothing goes to a server.
class _FakeHostApi extends pigeon.PersonalizationHostApi {
  final List<String> wishes = <String>[];
  final List<String> removals = <String>[];
  final List<List<String>> fullWishes = <List<String>>[];

  @override
  Future<void> trackAddToFavorites(
    String itemId,
    pigeon.TrackingSourceWire? source,
    String? shopId,
  ) async => wishes.add(itemId);

  @override
  Future<void> trackRemoveFromFavorites(String itemId, String? shopId) async =>
      removals.add(itemId);

  @override
  Future<void> trackSyncFavorites(List<String> itemIds, String? shopId) async =>
      fullWishes.add(itemIds);

  /// The shops whose customer was forgotten; [forgetFailure] fails the call.
  final List<String?> forgotten = <String?>[];
  Object? forgetFailure;

  @override
  Future<pigeon.SdkSnapshotWire> deleteUserCredentials(String? shopId) async {
    if (forgetFailure != null) throw forgetFailure!;
    forgotten.add(shopId);
    return pigeon.SdkSnapshotWire(
      shopId: shopId ?? '',
      state: 'initializing',
      agentEnabled: false,
      pushTokens: <pigeon.PushTokenWire>[],
    );
  }
}

PersonalizationProduct _product(
  String id, {
  String price = '100 ₽',
  String? oldPrice,
  String? discount,
  PersonalizationProductRating? rating,
  String? image,
  String? brand = 'Brand',
  String? actionText,
}) => PersonalizationProduct(
  id: id,
  name: 'Item $id',
  price: price,
  image: image == null ? null : NetworkImage(image),
  brand: brand,
  rating: rating,
  oldPrice: oldPrice,
  discount: discount,
  actionText: actionText,
  url: 'https://shop.example/$id',
  deeplink: 'shop://product/$id',
);

List<String> _ids(PersonalizationFavorites favorites) => [
  for (final item in favorites.items) item.id,
];

/// The device's storage as the last [restart] read it.
SharedPreferences? _prefs;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeHostApi api;
  late PersonalizationSdk sdk;
  late int now;

  /// The store of the shop as a new launch reads it from the device.
  Future<PersonalizationFavorites> restart() async {
    PersonalizationFavorites.resetForTesting();
    PersonalizationFavorites.clock = () => now;
    SharedPreferences.resetStatic();
    _prefs = await SharedPreferences.getInstance();
    final favorites = PersonalizationFavorites.of(sdk);
    await favorites.ready;
    return favorites;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    api = _FakeHostApi();
    sdk = PersonalizationSdk(api: api, shopId: _shop);
    now = 1000 * _day;
  });

  tearDown(PersonalizationFavorites.resetForTesting);

  test('one store per shop for the whole process; a new handle of the shop '
      'gets the same one', () async {
    final favorites = await restart();
    expect(PersonalizationFavorites.of(sdk), same(favorites));
    final again = PersonalizationSdk(api: api, shopId: _shop);
    expect(PersonalizationFavorites.of(again), same(favorites));
    final other = PersonalizationSdk(api: api, shopId: 'shop-2');
    expect(PersonalizationFavorites.of(other), isNot(same(favorites)));
  });

  test('new additions go on top; the snapshot, the time and the origin '
      'survive a restart, the button label does not', () async {
    var favorites = await restart();
    await favorites.add(
      _product(
        '1',
        oldPrice: '150 ₽',
        discount: '-33%',
        rating: const PersonalizationProductRating(value: '4,7', reviews: 257),
        image: 'https://img.example/1.jpg',
        actionText: 'Add to cart',
      ),
    );
    now += 5;
    await favorites.add(_product('2', brand: null));
    expect(_ids(favorites), ['2', '1']);
    expect(favorites.ids, {'2', '1'});
    expect(favorites.contains('1'), isTrue);

    favorites = await restart();
    expect(_ids(favorites), ['2', '1']);
    final first = favorites.items[1];
    expect(first.addedAt, 1000 * _day);
    expect(first.origin, PersonalizationFavoriteOrigin.local);
    final product = first.product;
    expect(product.name, 'Item 1');
    expect(product.price, '100 ₽');
    expect(product.oldPrice, '150 ₽');
    expect(product.discount, '-33%');
    expect(product.brand, 'Brand');
    expect(product.rating?.value, '4,7');
    expect(product.rating?.reviews, 257);
    expect((product.image! as NetworkImage).url, 'https://img.example/1.jpg');
    expect(product.url, 'https://shop.example/1');
    expect(product.deeplink, 'shop://product/1');
    expect(product.actionText, isNull);
    expect(favorites.items[0].product.brand, isNull);
    expect(favorites.items[0].addedAt, 1000 * _day + 5);
  });

  test('unreadable data is dropped with the key, never thrown', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{_key: 'not json'});
    var favorites = await restart();
    expect(favorites.loaded, isTrue);
    expect(favorites.items, isEmpty);
    expect(_prefs!.containsKey(_key), isFalse);

    // A value of another type.
    SharedPreferences.setMockInitialValues(<String, Object>{_key: 42});
    favorites = await restart();
    expect(favorites.items, isEmpty);

    // The wrong shape.
    SharedPreferences.setMockInitialValues(<String, Object>{
      _key: jsonEncode(<String, Object>{'items': 'nope'}),
    });
    favorites = await restart();
    expect(favorites.items, isEmpty);
    expect(_prefs!.containsKey(_key), isFalse);

    // A broken record among good ones: only it goes.
    SharedPreferences.setMockInitialValues(<String, Object>{
      _key: jsonEncode(<String, Object>{
        'items': <Object>[
          <String, Object>{
            'id': 'a',
            'name': 'A',
            'price': '1 ₽',
            'added_at': 1,
            'origin': 'server',
          },
          <String, Object>{'id': 'b', 'name': 'B'},
          'garbage',
          <String, Object>{
            'id': 'c',
            'name': 'C',
            'price': '3 ₽',
            'added_at': 3,
          },
        ],
        'removed': <Object>[
          <String, Object>{'id': 'x', 'removed_at': now},
          <String, Object>{'id': 'y'},
        ],
      }),
    });
    favorites = await restart();
    expect(_ids(favorites), ['a', 'c']);
    expect(favorites.items.first.origin, PersonalizationFavoriteOrigin.server);
    expect(favorites.removed.keys, ['x']);
  });

  test('add sends wish and remove sends remove_wish; a repeat of the same '
      'state sends nothing, and full_wish never goes', () async {
    final favorites = await restart();
    await favorites.add(_product('1'));
    await favorites.add(_product('1'));
    await favorites.set(_product('2'), true);
    await favorites.remove('1');
    await favorites.remove('1');
    await favorites.remove('never-added');
    await favorites.set(_product('2'), false);
    await favorites.set(_product('2'), false);
    expect(api.wishes, ['1', '2']);
    expect(api.removals, ['1', '2']);
    expect(api.fullWishes, isEmpty);
    expect(favorites.items, isEmpty);
  });

  test('listeners hear every change and nothing else', () async {
    final favorites = await restart();
    var changes = 0;
    favorites.addListener(() => changes++);
    await favorites.add(_product('1'));
    await favorites.add(_product('1'));
    await favorites.remove('2');
    await favorites.merge(<PersonalizationProduct>[]);
    await favorites.remove('1');
    expect(changes, 2);
  });

  test('changes before the device is read wait for it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _key: jsonEncode(<String, Object>{
        'items': <Object>[
          <String, Object>{
            'id': 'stored',
            'name': 'S',
            'price': '1 ₽',
            'added_at': 1,
          },
        ],
      }),
    });
    PersonalizationFavorites.resetForTesting();
    PersonalizationFavorites.clock = () => now;
    SharedPreferences.resetStatic();
    final favorites = PersonalizationFavorites.of(sdk);
    expect(favorites.loaded, isFalse);
    final added = favorites.add(_product('stored'));
    final fresh = favorites.add(_product('new'));
    await Future.wait([added, fresh]);
    expect(_ids(favorites), ['new', 'stored']);
    // `stored` was in favorites already: no second wish.
    expect(api.wishes, ['new']);
  });

  group('removal marks', () {
    test('a removed product keeps a mark that survives a restart; adding it '
        'again lifts the mark', () async {
      var favorites = await restart();
      await favorites.add(_product('1'));
      now += 10;
      await favorites.remove('1');
      expect(favorites.removed, {'1': 1000 * _day + 10});

      favorites = await restart();
      expect(favorites.removed, {'1': 1000 * _day + 10});
      await favorites.add(_product('1'));
      expect(favorites.removed, isEmpty);
      favorites = await restart();
      expect(favorites.removed, isEmpty);
      expect(_ids(favorites), ['1']);
    });

    test('a mark lives 30 days', () async {
      var favorites = await restart();
      await favorites.add(_product('1'));
      await favorites.remove('1');
      now += 30 * _day;
      favorites = await restart();
      expect(favorites.removed.keys, ['1']);
      await favorites.merge([_product('1')]);
      expect(favorites.items, isEmpty);

      now += 1;
      favorites = await restart();
      expect(favorites.removed, isEmpty);
      await favorites.merge([_product('1')]);
      expect(_ids(favorites), ['1']);
    });

    test('no more than 500 marks: the oldest go first', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        _key: jsonEncode(<String, Object>{
          'items': <Object>[
            <String, Object>{
              'id': 'last',
              'name': 'L',
              'price': '1 ₽',
              'added_at': 1,
            },
          ],
          'removed': <Object>[
            for (var i = 0; i < 500; i++)
              <String, Object>{'id': 'r$i', 'removed_at': now - 500 + i},
          ],
        }),
      });
      final favorites = await restart();
      expect(favorites.removed, hasLength(500));
      await favorites.remove('last');
      final removed = favorites.removed;
      expect(removed, hasLength(500));
      expect(removed.containsKey('r0'), isFalse);
      expect(removed.containsKey('r1'), isTrue);
      expect(removed['last'], now);
      final stored = jsonDecode(_prefs!.getString(_key)!) as Map;
      expect(stored['removed'] as List, hasLength(500));
    });
  });

  group('merge of the favorites block', () {
    test('a product with a removal mark is skipped', () async {
      final favorites = await restart();
      await favorites.add(_product('1'));
      await favorites.remove('1');
      await favorites.merge([_product('1'), _product('2')]);
      expect(_ids(favorites), ['2']);
    });

    test('a product already there takes the fresh snapshot in its place: the '
        'prices and the discount from the answer, the rest where the answer '
        'has it', () async {
      final favorites = await restart();
      await favorites.add(
        _product(
          '1',
          price: '100 ₽',
          oldPrice: '150 ₽',
          discount: '-33%',
          rating: const PersonalizationProductRating(value: '4,7', reviews: 3),
          image: 'https://img.example/old.jpg',
        ),
      );
      now += 1;
      await favorites.add(_product('2'));
      await favorites.merge([
        _product('1', price: '90 ₽', image: 'https://img.example/new.jpg'),
      ]);
      expect(_ids(favorites), ['2', '1']);
      final item = favorites.items[1];
      expect(item.origin, PersonalizationFavoriteOrigin.local);
      expect(item.addedAt, 1000 * _day);
      expect(item.product.price, '90 ₽');
      expect(item.product.oldPrice, isNull);
      expect(item.product.discount, isNull);
      expect(item.product.rating?.value, '4,7');
      expect(
        (item.product.image! as NetworkImage).url,
        'https://img.example/new.jpg',
      );
    });

    test('a new product goes after everything there, in the order of the '
        'answer, from the server; nothing is sent', () async {
      final favorites = await restart();
      await favorites.add(_product('local'));
      now += 7;
      await favorites.merge([
        _product('s2', actionText: 'Add to cart'),
        _product('local'),
        _product('s1'),
        _product('s2'),
      ]);
      expect(_ids(favorites), ['local', 's2', 's1']);
      final server = favorites.items[1];
      expect(server.origin, PersonalizationFavoriteOrigin.server);
      expect(server.addedAt, 1000 * _day + 7);
      expect(server.product.actionText, isNull);
      expect(api.wishes, ['local']);
      expect(api.removals, isEmpty);
      expect(api.fullWishes, isEmpty);

      // A later addition still goes on top.
      await favorites.add(_product('newest'));
      expect(_ids(favorites), ['newest', 'local', 's2', 's1']);
    });

    test('products missing from the answer stay; an empty answer changes '
        'nothing', () async {
      final favorites = await restart();
      await favorites.add(_product('1'));
      await favorites.add(_product('2'));
      await favorites.merge([_product('2')]);
      expect(_ids(favorites), ['2', '1']);
      await favorites.merge(<PersonalizationProduct>[]);
      expect(_ids(favorites), ['2', '1']);
    });
  });
  group('deleteUserCredentials', () {
    test(
      'wipes the shop\'s favorites and removal marks: the live store turns '
      'empty at once, a restart reads nothing; another shop keeps its own',
      () async {
        final favorites = await restart();
        await favorites.add(_product('1'));
        await favorites.add(_product('2'));
        await favorites.remove('2');
        final other = PersonalizationFavorites.of(
          PersonalizationSdk(api: api, shopId: 'shop-2'),
        );
        await other.ready;
        await other.add(_product('kept'));
        var heard = 0;
        favorites.addListener(() => heard++);
        api.wishes.clear();
        api.removals.clear();

        await sdk.deleteUserCredentials();

        expect(api.forgotten, [_shop]);
        expect(favorites.items, isEmpty);
        expect(favorites.ids, isEmpty);
        expect(favorites.removed, isEmpty);
        expect(heard, greaterThan(0));
        expect(_prefs!.containsKey(_key), isFalse);
        // Forgetting is not removing: nothing goes to the server.
        expect(api.removals, isEmpty);
        expect(api.fullWishes, isEmpty);
        expect(other.ids, {'kept'});
        expect(
          _prefs!.containsKey('personalization.ui.favorites.shop-2'),
          isTrue,
        );

        final again = await restart();
        expect(again.items, isEmpty);
        expect(again.removed, isEmpty);
        // The mark went with the rest: a server answer brings the product back.
        await again.merge([_product('2')]);
        expect(_ids(again), ['2']);
      },
    );

    test('the favorites stored by an earlier launch go even when this one '
        'never opened them', () async {
      final favorites = await restart();
      await favorites.add(_product('1'));
      PersonalizationFavorites.resetForTesting();
      expect(_prefs!.containsKey(_key), isTrue);

      await sdk.deleteUserCredentials();

      expect(_prefs!.containsKey(_key), isFalse);
      expect((await restart()).items, isEmpty);
    });

    test(
      'an answer of the favorites block asked before the wipe is the '
      'earlier customer\'s and is dropped; one asked after it merges',
      () async {
        final favorites = await restart();
        await favorites.add(_product('1'));
        final before = favoritesWipesOf(favorites);

        await sdk.deleteUserCredentials();
        await mergeFavoritesUnlessWiped(favorites, before, [_product('old')]);
        expect(favorites.items, isEmpty);
        expect(_prefs!.containsKey(_key), isFalse);

        await mergeFavoritesUnlessWiped(
          favorites,
          favoritesWipesOf(favorites),
          [_product('new')],
        );
        expect(_ids(favorites), ['new']);
        expect(
          favorites.items.single.origin,
          PersonalizationFavoriteOrigin.server,
        );
        // The public merge takes any answer, as before.
        await favorites.merge([_product('any')]);
        expect(_ids(favorites), ['new', 'any']);
      },
    );

    test('a failed call deletes nothing', () async {
      final favorites = await restart();
      await favorites.add(_product('1'));
      api.forgetFailure = StateError('native failed');

      await expectLater(sdk.deleteUserCredentials(), throwsA(anything));

      expect(favorites.ids, {'1'});
      expect(_prefs!.containsKey(_key), isTrue);
    });
  });
}
