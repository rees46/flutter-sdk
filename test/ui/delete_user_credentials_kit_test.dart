import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/ui/widgets/search_support.dart';
import 'package:shared_preferences/shared_preferences.dart';

// deleteUserCredentials and the UI kit's data of the customer on the device: the
// recent searches of the search field (the favorites: personalization_favorites_test).

/// Host API that answers deleteUserCredentials from memory; [failure] fails it.
class _FakeHostApi extends pigeon.PersonalizationHostApi {
  Object? failure;

  @override
  Future<pigeon.SdkSnapshotWire> deleteUserCredentials(String? shopId) async {
    if (failure != null) throw failure!;
    return pigeon.SdkSnapshotWire(
      shopId: shopId ?? '',
      state: 'initializing',
      agentEnabled: false,
      pushTokens: <pigeon.PushTokenWire>[],
    );
  }
}

/// The history of [shopKey] as the search field reads it.
Future<List<String>> _recent(String shopKey) =>
    RecentSearches(shopKey: shopKey, limit: 10).load();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeHostApi api;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SharedPreferences.resetStatic();
    PersonalizationFavorites.resetForTesting();
    api = _FakeHostApi();
    await RecentSearches(shopKey: 'shop-1', limit: 10).add('boots');
    await RecentSearches(shopKey: 'shop-2', limit: 10).add('bag');
  });

  tearDown(PersonalizationFavorites.resetForTesting);

  test('the shop\'s recent searches go with its customer; another shop keeps '
      'its own', () async {
    await PersonalizationSdk(
      api: api,
      shopId: 'shop-1',
    ).deleteUserCredentials();

    expect(await _recent('shop-1'), isEmpty);
    expect(await _recent('shop-2'), ['bag']);
  });

  test('a handle without a shop id wipes the history the search field keeps '
      'for it', () async {
    await RecentSearches(shopKey: 'default', limit: 10).add('lamp');

    await PersonalizationSdk(api: api).deleteUserCredentials();

    expect(await _recent('default'), isEmpty);
    expect(await _recent('shop-1'), ['boots']);
  });

  test('a failed call deletes nothing', () async {
    api.failure = StateError('native failed');

    await expectLater(
      PersonalizationSdk(api: api, shopId: 'shop-1').deleteUserCredentials(),
      throwsA(anything),
    );

    expect(await _recent('shop-1'), ['boots']);
  });
}
