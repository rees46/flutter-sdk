import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/popups_v3/popups_v3_api.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_attribution.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';
import 'harness.dart';

/// The bridge with the tracking calls: what went natively and through the raw queue.
class _TrackingHostApi extends FakeHostApi {
  final List<String> calls = <String>[];

  @override
  Future<void> trackProductView(
    String itemId,
    pigeon.TrackingSourceWire? source,
    String? shopId,
  ) async => calls.add(
    'view $itemId ${source == null ? '-' : '${source.type}:${source.code}'}',
  );

  @override
  Future<void> trackAddToCart(
    pigeon.TrackingItemWire item,
    pigeon.TrackingSourceWire? source,
    String? shopId,
  ) async => calls.add(
    'cart ${item.id} ${source == null ? '-' : '${source.type}:${source.code}'}',
  );

  @override
  Future<void> trackSetSource(
    pigeon.TrackingSourceWire source,
    String? shopId,
  ) async => calls.add('setSource ${source.type}:${source.code}');

  @override
  Future<void> trackQueueEvent(
    String path,
    String bodyJson,
    String? shopId,
  ) async => calls.add('queue $path $bodyJson');
}

const String _shop = 'c1140c8254976de297c3caf971701a';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PopupsV3Slots.reset();
    PopupsV3Attribution.reset();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('stream', () {
    test('of the events: the own stream of the app, else the platform', () {
      expect(PopupsV3Api.streamOf(null), 'android');
      expect(PopupsV3Api.streamOf('flutter'), 'android');
      expect(PopupsV3Api.streamOf(' '), 'android');
      expect(
        PopupsV3Api.streamOf('flutter', platform: TargetPlatform.iOS),
        'ios',
      );
      expect(PopupsV3Api.streamOf('ios'), 'ios');
      expect(PopupsV3Api.streamOf('my_app'), 'my_app');
      const id = (shopId: 's', did: 'd', sid: 'x');
      expect(PopupsV3Api.eventBody(id, PopupV3Event.show, stream: 'ios'), {
        'shop_id': 's',
        'did': 'd',
        'sid': 'x',
        'event': 'show',
        'stream': 'ios',
      });
      expect(
        PopupsV3Api.eventBody(
          id,
          PopupV3Event.click,
          stream: 'a' * 80,
        )['stream'],
        'a' * 64,
      );
      expect(
        PopupsV3Api.eventBody(id, PopupV3Event.click).containsKey('stream'),
        isFalse,
      );
    });

    test('every event of a popup carries it', () async {
      final harness = EngineHarness(
        server: FakeServer(
          popups: <Map<String, Object?>>[
            popupsV3Fixture('element-button.json'),
          ],
        ),
      );
      harness.engine.stream = () => 'ios';
      await harness.engine.start();
      await harness.engine.show(9103);
      await pumpEventQueue();
      final actions = harness.presenter.actions[9103]!;
      actions.event(PopupV3Event.click);
      actions.event(PopupV3Event.subscribe, channel: 'email');
      await pumpEventQueue();
      final events = harness.server.where(
        (request) => request.uri.path.endsWith('/events'),
      );
      expect(events, hasLength(3));
      for (final event in events) {
        expect(event.body!['stream'], 'ios');
      }
      expect(events.last.body!['channel'], 'email');
    });
  });

  group('the marks of a link', () {
    test('recommended_by=popup and recommended_code=<id> at the end of the '
        'query, the hash last', () {
      String mark(String url) => PopupsV3Attribution.mark(url, 77);
      const marks = 'recommended_by=popup&recommended_code=77';
      expect(mark('https://shop.example/a'), 'https://shop.example/a?$marks');
      expect(
        mark('https://shop.example/a?x=1#top'),
        'https://shop.example/a?x=1&$marks#top',
      );
      expect(mark('https://shop.example/a?'), 'https://shop.example/a?$marks');
      expect(mark('shop://product/1'), 'shop://product/1?$marks');
      // Its own source, no page with parameters, a variable or no scheme — as is.
      for (final url in <String>[
        'https://shop.example/a?recommended_by=bulk&recommended_code=x',
        'mailto:hi@shop.example',
        'tel:+79990000000',
        'sms:123',
        'https://shop.example/{{promo_code}}',
        '/relative/path',
      ]) {
        expect(mark(url), url, reason: url);
      }
    });
  });

  group('the source popup for 48 h', () {
    test('remembered, expires, forgotten', () {
      var now = DateTime(2026, 12, 9, 12);
      PopupsV3Attribution.now = () => now;
      expect(PopupsV3Attribution.known('s').code, isNull);
      PopupsV3Attribution.remember('s', '9103');
      expect(PopupsV3Attribution.known('s').code, '9103');
      expect(PopupsV3Attribution.known('other').code, isNull);
      now = now.add(const Duration(hours: 47, minutes: 59));
      expect(PopupsV3Attribution.known('s').code, '9103');
      now = now.add(const Duration(minutes: 1));
      expect(PopupsV3Attribution.known('s').code, isNull);
      PopupsV3Attribution.remember('s', '1');
      PopupsV3Attribution.forget('s');
      expect(PopupsV3Attribution.known('s').code, isNull);
    });

    test('kept on the device: the next run reads it', () async {
      PopupsV3Attribution.now = () => DateTime(2026, 12, 9, 12);
      PopupsV3Attribution.remember('s', '9103');
      await pumpEventQueue();
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString('personalization.popupsV3.s.source');
      expect(jsonDecode(stored!), <String, Object?>{
        'code': '9103',
        'expires': DateTime(2026, 12, 11, 12).millisecondsSinceEpoch,
      });

      // A new run of the app.
      PopupsV3Attribution.reset();
      PopupsV3Attribution.now = () => DateTime(2026, 12, 10);
      expect(PopupsV3Attribution.known('s').loaded, isFalse);
      expect(await PopupsV3Attribution.current('s'), '9103');
      PopupsV3Attribution.forget('s');
      await pumpEventQueue();
      expect(
        preferences.getString('personalization.popupsV3.s.source'),
        isNull,
      );
    });

    test('a tap on a link of a popup: the next view and cart without a source '
        'carry it through the raw queue', () async {
      final host = _TrackingHostApi();
      final harness = EngineHarness(
        host: host,
        server: FakeServer(
          popups: <Map<String, Object?>>[
            popupsV3Fixture('element-button.json'),
          ],
        ),
      );
      await harness.engine.start();
      await harness.engine.show(9103);
      await pumpEventQueue();
      final tracking = harness.sdk.tracking;

      await tracking.productView('sku-0');
      expect(host.calls, <String>['view sku-0 -']);
      host.calls.clear();

      harness.presenter.actions[9103]!.openLink('https://demo.rees46.ru/sale');
      await tracking.productView('sku-1');
      await tracking.addToCart(
        const TrackingItem(
          id: 'sku-2',
          quantity: 2,
          price: 99.5,
          fashionSize: 'M',
        ),
      );
      // Its own source wins.
      await tracking.productView(
        'sku-3',
        source: const TrackingSource(
          type: TrackingSourceType.stories,
          code: 'b1',
        ),
      );
      expect(host.calls, <String>[
        'queue push ${jsonEncode(<String, Object?>{
          'event': 'view',
          'items': <Object?>[
            <String, Object?>{'id': 'sku-1'},
          ],
          'recommended_by': 'popup',
          'recommended_code': '9103',
        })}',
        'queue push ${jsonEncode(<String, Object?>{
          'event': 'cart',
          'items': <Object?>[
            <String, Object?>{'id': 'sku-2', 'amount': 2, 'price': 99.5, 'fashion_size': 'M'},
          ],
          'recommended_by': 'popup',
          'recommended_code': '9103',
        })}',
        'view sku-3 stories:b1',
      ]);

      // Another stored source replaces the popup's.
      host.calls.clear();
      tracking.setSource(
        const TrackingSource(type: TrackingSourceType.bulk, code: 'm1'),
      );
      await pumpEventQueue();
      await tracking.productView('sku-4');
      expect(host.calls, <String>['setSource bulk:m1', 'view sku-4 -']);
    });

    test(
      'a product of the recommendations a host opens itself attributes too',
      () async {
        final harness = EngineHarness(
          host: _TrackingHostApi(),
          server: FakeServer(
            popups: <Map<String, Object?>>[
              popupsV3Fixture('element-recommendation.json'),
            ],
          ),
        );
        harness.engine.onProductClick = (product) => true;
        await harness.engine.start();
        await harness.engine.show(9110);
        await pumpEventQueue();
        expect(
          harness.presenter.actions[9110]!.openProduct(fakeProduct),
          isTrue,
        );
        expect(PopupsV3Attribution.known(_shop).code, '9110');
      },
    );

    test(
      'cold-start tracking restores the source before popups start',
      () async {
        PopupsV3Attribution.remember('shop', '55');
        await pumpEventQueue();
        PopupsV3Attribution.reset();
        final host = _TrackingHostApi();
        final sdk = PersonalizationSdk(api: host, shopId: 'shop');
        await sdk.tracking.productView('sku-1');
        await sdk.tracking.addToCart(const TrackingItem(id: 'sku-2'));
        expect(host.calls, hasLength(2));
        for (final call in host.calls) {
          expect(call, startsWith('queue push '));
          expect(call, contains('"recommended_code":"55"'));
        }
      },
    );

    test('setSource(popup) and an own popup source of an event', () async {
      final host = _TrackingHostApi();
      final sdk = PersonalizationSdk(api: host, shopId: 'shop');
      sdk.tracking.setSource(
        const TrackingSource(type: TrackingSourceType.popup, code: '55'),
      );
      await sdk.tracking.productView('sku-1');
      await sdk.tracking.addToFavorites(
        'sku-2',
        source: const TrackingSource(
          type: TrackingSourceType.popup,
          code: '56',
        ),
      );
      expect(host.calls, <String>[
        'queue push {"event":"view","items":[{"id":"sku-1"}],'
            '"recommended_by":"popup","recommended_code":"55"}',
        'queue push {"event":"wish","items":[{"id":"sku-2"}],'
            '"recommended_by":"popup","recommended_code":"56"}',
      ]);
      expect(TrackingSourceType.popup.wireValue, 'popup');
    });
  });
}
