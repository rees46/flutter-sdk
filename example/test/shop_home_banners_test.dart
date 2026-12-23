import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
// The feed of popups v3 is internal to the SDK: the tests put their own under the
// group, on the fakes of the SDK's own popup tests.
// ignore_for_file: implementation_imports
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk_example/demo_app.dart';
import 'package:rees46_sdk_example/main_shop.dart';
import 'package:rees46_sdk_example/shop/shop.dart';
import 'package:rees46_sdk_example/shop/shop_cart_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/popups_v3/harness.dart';

/// A banner of the group [code], with a text only.
Map<String, Object?> _banner(
  int id, {
  String code = 'mntest',
  String rotation = 'priority',
}) => <String, Object?>{
  'id': id,
  'layout': 'inline',
  'placement': 'slot',
  'trigger_type': null,
  'frequency': 'every_page',
  'priority': 100 - id,
  'banner_group': <String, Object?>{
    'code': code,
    'rotation': rotation,
    'interval_seconds': 5,
  },
  'design': <String, Object?>{
    'rows': <Object?>[
      <String, Object?>{
        'id': 'r',
        'columns': <Object?>[100],
        'cells': <Object?>[<String, Object?>{}],
      },
    ],
    'elements': <Object?>[
      <String, Object?>{
        'id': 't',
        'type': 'text',
        'rowId': 'r',
        'partIndex': 0,
        'style': <String, Object?>{'message': 'Banner $id'},
      },
    ],
  },
};

void main() {
  late EngineHarness harness;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ShopStores.reset();
    PopupsV3Slots.reset();
    PersonalizationBannerGroup.resetRotation();
  });
  tearDown(() => PersonalizationBannerGroup.engineOf = null);

  /// The shop's home with a feed of [banners] under its group.
  Future<void> pumpHome(
    WidgetTester tester,
    List<Map<String, Object?>> banners,
  ) async {
    harness = EngineHarness(server: FakeServer(popups: banners));
    harness.engine.loadImages = (_) async {};
    harness.engine.loadImagesAhead = (_) {};
    PersonalizationBannerGroup.engineOf = (_) => harness.engine;
    await harness.engine.start();
    await tester.pumpWidget(const ShopApp());
    await _settle(tester);
  }

  final group = find.byType(PersonalizationBannerGroup, skipOffstage: false);
  final stories = find.byType(PersonalizationStories, skipOffstage: false);
  final field = find.byType(PersonalizationInputField);

  /// The bottom of the search row at rest: its highest part is the round button.
  double rowBottom(WidgetTester tester) => tester
      .getRect(find.ancestor(of: field, matching: find.byType(Row)).first)
      .bottom;

  testWidgets(
    'a banner is a card of the page\'s width, 12 under the search row '
    'and 24 over the stories',
    (tester) async {
      await pumpHome(tester, [_banner(1)]);
      expect(find.text('Banner 1'), findsOneWidget);
      expect(
        tester.widget<PersonalizationBannerGroup>(group).code,
        shopBannerGroupCode,
      );
      final rect = tester.getRect(group);
      expect(rect.left, 16);
      expect(rect.right, tester.getSize(find.byType(ShopApp)).width - 16);
      expect(rect.height, greaterThan(0));
      expect(rect.top - rowBottom(tester), 12);
      expect(tester.getRect(stories).top - rect.bottom, 24);
      expect(harness.server.events, ['1:show']);
      await _unmount(tester);
    },
  );

  testWidgets('a carousel has the same gaps, its dots inside the group', (
    tester,
  ) async {
    await pumpHome(tester, [
      _banner(1, rotation: 'carousel'),
      _banner(2, rotation: 'carousel'),
    ]);
    final rect = tester.getRect(group);
    final dot = tester.getRect(
      find.byKey(const ValueKey<String>('banner-dot-1')),
    );
    expect(dot.bottom, lessThanOrEqualTo(rect.bottom));
    expect(rect.top - rowBottom(tester), 12);
    expect(tester.getRect(stories).top - rect.bottom, 24);
    expect(harness.server.events, ['1:show']);
    await _unmount(tester);
  });

  testWidgets('without banners of the group the stories stay 12 under the '
      'search row', (tester) async {
    for (final feed in [
      <Map<String, Object?>>[],
      [_banner(1, code: 'other')],
    ]) {
      await pumpHome(tester, feed);
      expect(tester.getRect(stories).top - rowBottom(tester), 12);
      expect(harness.server.events, isEmpty);
      await _unmount(tester);
    }
  });

  testWidgets(
    'the search mode hides the group, a banner that comes meanwhile is '
    'shown only after it',
    (tester) async {
      await pumpHome(tester, []);
      await tester.tap(field, warnIfMissed: false);
      await _settle(tester);
      harness.server.popups = [_banner(1)];
      await harness.engine.refresh(force: true);
      await _settle(tester);
      // The banner is in the group, which is not on screen: no show.
      expect(find.text('Banner 1', skipOffstage: false), findsOneWidget);
      expect(find.text('Banner 1'), findsNothing);
      expect(harness.server.events, isEmpty);

      await tester.tap(find.text('Cancel'));
      await _settle(tester);
      expect(find.text('Banner 1'), findsOneWidget);
      expect(harness.server.events, ['1:show']);
      final rect = tester.getRect(group);
      expect(rect.top - rowBottom(tester), 12);
      expect(tester.getRect(stories).top - rect.bottom, 24);
      await _unmount(tester);
    },
  );
}

/// The loaders of home keep animating: a few frames, not until it settles.
Future<void> _settle(WidgetTester tester) async {
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Drops the shop and runs out the timeouts of its requests, which have no host here.
Future<void> _unmount(WidgetTester tester) async {
  // The shop turns on the popups of its own, whose feed is asked again without end.
  REES46.getInstance(demoShopId).popups.enabled = false;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(minutes: 1));
}
