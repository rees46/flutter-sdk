import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/popups_v3/popup_v3.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_engine.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_frequency.dart';
import 'package:rees46_sdk/src/popups_v3/popups_v3_preload.dart';
import 'package:rees46_sdk/src/ui/popups_v3/popup_v3_design.dart';

import 'harness.dart';

/// Pictures of the preload: they count their loads and fail while [failing].
class _Images {
  _Images(this.image);

  final ui.Image image;
  int loads = 0;
  bool failing = false;

  ImageProvider<Object> provider(String url) => _CountedImage(url, this);
}

class _CountedImage extends ImageProvider<_CountedImage> {
  const _CountedImage(this.url, this.images);

  final String url;
  final _Images images;

  @override
  Future<_CountedImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_CountedImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _CountedImage key,
    ImageDecoderCallback decode,
  ) {
    images.loads++;
    return OneFrameImageStreamCompleter(
      images.failing
          ? () async {
              // As NetworkImage does: a failed image leaves the cache.
              scheduleMicrotask(() => imageCache.evict(key));
              throw StateError('404');
            }()
          : SynchronousFuture<ImageInfo>(
              ImageInfo(image: images.image.clone()),
            ),
    );
  }

  @override
  bool operator ==(Object other) => other is _CountedImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// Попап ленты: окно с текстом [text], крестиком-кнопкой и картинкой [image].
Map<String, Object?> _popup(
  int id, {
  String layout = 'modal',
  String text = 'Баннер',
  String? image,
  Map<String, Object?>? group,
  int? priority,
  Map<String, Object?>? limits,
  String frequency = 'every_page',
}) => <String, Object?>{
  'id': id,
  'layout': layout,
  'placement': 'center',
  'trigger_type': 'manual',
  'frequency': frequency,
  'cooldown_minutes': 0,
  'promo_code_list_id': null,
  'target_screens': <Object?>[],
  'banner_group': ?group,
  'priority': ?priority,
  'show_limits': ?limits,
  'design': <String, Object?>{
    'frameStyle': <String, Object?>{'bgColor': '#ffffff'},
    'rows': <Object?>[
      <String, Object?>{
        'id': 'row-1',
        'columns': <Object?>[100],
        'cells': <Object?>[<String, Object?>{}],
      },
    ],
    'elements': <Object?>[
      <String, Object?>{
        'id': 'el-text',
        'type': 'text',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{'message': text},
      },
      <String, Object?>{
        'id': 'el-close',
        'type': 'button',
        'rowId': 'row-1',
        'partIndex': 0,
        'style': <String, Object?>{
          'buttonText': 'Скрыть $id',
          'buttonAction': 'close',
        },
      },
      if (image != null)
        <String, Object?>{
          'id': 'el-image',
          'type': 'image',
          'rowId': 'row-1',
          'partIndex': 0,
          'style': <String, Object?>{'imageUrl': image},
        },
    ],
  },
};

Map<String, Object?> _banner(
  int id, {
  String code = 'home',
  String rotation = 'priority',
  int? interval,
  int priority = 0,
  Map<String, Object?>? limits,
  String? image,
}) => _popup(
  id,
  layout: 'inline',
  text: 'Баннер $id',
  image: image,
  priority: priority,
  limits: limits,
  group: <String, Object?>{
    'code': code,
    'rotation': rotation,
    'interval_seconds': ?interval,
  },
);

EngineHarness _harness(List<Map<String, Object?>> popups) {
  final harness = EngineHarness(server: FakeServer(popups: popups));
  harness.engine.loadImages = (_) async {};
  harness.engine.loadImagesAhead = (_) {};
  return harness;
}

void main() {
  setUp(() {
    PopupsV3Slots.reset();
    PersonalizationBannerGroup.resetRotation();
    PersonalizationBannerGroup.engineOf = null;
  });

  group('parsing', () {
    test('show_limits: integers from 1, else none', () {
      final limits = PopupV3ShowLimits.parse(<String, Object?>{
        'user_day': 2,
        'user_total': '5',
      })!;
      expect(limits.userDay, 2);
      expect(limits.userTotal, 5);
      expect(
        PopupV3ShowLimits.parse(<String, Object?>{'user_day': 1.7})!.userDay,
        1,
      );
      expect(
        PopupV3ShowLimits.parse(<String, Object?>{
          'user_day': 0,
          'user_total': null,
        }),
        isNull,
      );
      expect(PopupV3ShowLimits.parse(null), isNull);
      expect(PopupV3ShowLimits.parse('x'), isNull);
    });

    test('banner_group: code, rotation, interval of at least a second', () {
      final group = PopupV3BannerGroup.parse(<String, Object?>{
        'code': ' home ',
        'rotation': 'carousel',
        'interval_seconds': 3,
      })!;
      expect(group.code, 'home');
      expect(group.rotation, PopupV3BannerRotation.carousel);
      expect(group.interval, const Duration(seconds: 3));
      final defaults = PopupV3BannerGroup.parse(<String, Object?>{
        'code': 'x',
        'rotation': 'weird',
        'interval_seconds': 0.2,
      })!;
      expect(defaults.rotation, PopupV3BannerRotation.priority);
      expect(defaults.interval, const Duration(seconds: 1));
      expect(
        PopupV3BannerGroup.parse(<String, Object?>{'code': 'x'})!.interval,
        PopupV3BannerGroup.defaultInterval,
      );
      expect(PopupV3BannerGroup.parse(<String, Object?>{'code': ''}), isNull);
      expect(PopupV3BannerGroup.parse(null), isNull);
    });

    test('inline: a banner of its group without a trigger and screens; '
        'without a group — skipped', () {
      final skipped = <String>[];
      final popup = PopupV3.tryParse(<String, Object?>{
        ..._banner(1, priority: 2000),
        'trigger_type': 'delay',
        'trigger_value': 3,
        'target_screens': <Object?>['home'],
      }, onSkip: (id, reason) => skipped.add(reason))!;
      expect(popup.isInline, isTrue);
      expect(popup.isModal, isFalse);
      expect(popup.placement, PopupV3Placement.slot);
      expect(popup.trigger, PopupV3Trigger.manual);
      expect(popup.targetScreens, isEmpty);
      expect(popup.bannerGroup!.code, 'home');
      expect(popup.priority, 1000);
      expect(
        PopupV3.tryParse(
          _popup(2, layout: 'inline'),
          onSkip: (id, reason) => skipped.add(reason),
        ),
        isNull,
      );
      expect(skipped, <String>['inline without banner_group']);
      // Приоритет и группа — только встроенным.
      final modal = PopupV3.tryParse(
        _popup(
          3,
          priority: 5,
          group: <String, Object?>{'code': 'home'},
          limits: <String, Object?>{'user_total': 1},
        ),
      )!;
      expect(modal.priority, 0);
      expect(modal.bannerGroup, isNull);
      expect(modal.isModal, isTrue);
      expect(modal.showLimits!.userTotal, 1);
    });

    test('inline frame: the width of the place, own paddings', () {
      final design = PopupV3Design.parse(
        _banner(1)['design']! as Map<String, Object?>,
        layout: PopupV3Layout.inline,
        types: const <String>{'text', 'button'},
        runtime: const <String, String>{},
      );
      final metrics = design.frame.metrics(const Size(320, 800));
      expect(metrics.width, 320);
      expect(metrics.padding, 16);
      expect(metrics.radius, 12);
    });
  });

  group('show limits on the device', () {
    test('user_total: no more shows after the limit', () async {
      final harness = _harness(<Map<String, Object?>>[
        _popup(1, limits: <String, Object?>{'user_total': 2}),
      ]);
      final rules = harness.engine.frequency;
      final popup = PopupV3.tryParse(harness.server.popups.first)!;
      final now = harness.clock.now();
      expect(await rules.check(popup, now: now), isNull);
      await rules.record(popup, now: now);
      rules.newPage();
      await rules.record(popup, now: now.add(const Duration(days: 3)));
      rules.newPage();
      expect(
        await rules.check(popup, now: now.add(const Duration(days: 10))),
        'show limit: 2 in total',
      );
      expect(harness.storage.counts[1]!.total, 2);
    });

    test(
      'user_day: by the local day of the device, the next day — again',
      () async {
        final harness = _harness(const <Map<String, Object?>>[]);
        final rules = PopupsV3FrequencyRules(harness.storage);
        final popup = PopupV3.tryParse(
          _popup(1, limits: <String, Object?>{'user_day': 1, 'user_total': 3}),
        )!;
        final evening = DateTime(2026, 12, 9, 23, 30);
        await rules.record(popup, now: evening);
        rules.newPage();
        expect(
          await rules.check(popup, now: DateTime(2026, 12, 9, 23, 59)),
          'show limit: 1 per day',
        );
        // Полночь по часам устройства — новые сутки, хотя 24 ч не прошли.
        final midnight = DateTime(2026, 12, 10, 0, 1);
        expect(await rules.check(popup, now: midnight), isNull);
        await rules.record(popup, now: midnight);
        expect(harness.storage.counts[1], (
          total: 2,
          day: '2026-12-10',
          today: 1,
        ));
        expect(PopupsV3FrequencyRules.dayOf(midnight), '2026-12-10');
      },
    );

    test('test mode counts nothing; manual show ignores the limits', () async {
      final harness = _harness(<Map<String, Object?>>[
        _popup(9, limits: <String, Object?>{'user_total': 1}),
      ]);
      final rules = harness.engine.frequency;
      final popup = PopupV3.tryParse(harness.server.popups.first)!;
      await rules.record(popup, now: harness.clock.now(), testMode: true);
      expect(harness.storage.counts, isEmpty);

      harness.storage.counts[9] = (total: 1, day: null, today: 0);
      await harness.engine.start();
      await harness.engine.show(9);
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[9]);
      expect(harness.storage.counts[9]!.total, 1);
    });

    test('the limit stops an automatic show', () async {
      final popup = <String, Object?>{
        ..._popup(9, limits: <String, Object?>{'user_total': 1}),
        'trigger_type': 'delay',
        'trigger_value': 1,
      };
      final harness = _harness(<Map<String, Object?>>[popup]);
      harness.storage.counts[9] = (total: 1, day: null, today: 0);
      await harness.engine.start();
      harness.clock.advance(const Duration(seconds: 2));
      await pumpEventQueue();
      expect(harness.presenter.shown, isEmpty);
    });
  });

  group('ttl', () {
    test(
      'a screen after the ttl of the response asks for the feed again',
      () async {
        final harness = _harness(<Map<String, Object?>>[_popup(1)]);
        harness.server.listReply = (
          status: 200,
          body: '{"status":"success","payload":{"ttl":60,"popups":[]}}',
        );
        await harness.engine.start();
        expect(harness.server.lists, hasLength(1));
        harness.engine.screenOpened('home');
        await pumpEventQueue();
        expect(harness.server.lists, hasLength(1));
        harness.clock.advance(const Duration(seconds: 61));
        harness.engine.screenOpened('cart');
        await pumpEventQueue();
        expect(harness.server.lists, hasLength(2));
      },
    );
  });

  group('preload', () {
    test('image urls of a design: http(s), without variables, once', () {
      expect(
        popupV3ImageUrls(<String, Object?>{
          'elements': <Object?>[
            <String, Object?>{
              'style': <String, Object?>{'imageUrl': ' https://cdn.x/a.jpg '},
            },
            <String, Object?>{
              'style': <String, Object?>{'imageUrl': 'https://cdn.x/a.jpg'},
            },
            <String, Object?>{
              'style': <String, Object?>{'imageUrl': '{{banner}}'},
            },
            <String, Object?>{
              'style': <String, Object?>{'imageUrl': 'data:image/png;base64,x'},
            },
            <String, Object?>{
              'style': <String, Object?>{
                'slides': <Object?>[
                  <String, Object?>{'imageUrl': 'http://cdn.x/b.jpg'},
                ],
              },
            },
          ],
          'rows': <Object?>[
            <String, Object?>{'bgImageUrl': 'https://cdn.x/c.jpg'},
          ],
        }),
        <String>[
          'https://cdn.x/a.jpg',
          'http://cdn.x/b.jpg',
          'https://cdn.x/c.jpg',
        ],
      );
      final many = <String, Object?>{
        'elements': <Object?>[
          for (var i = 0; i < 30; i++)
            <String, Object?>{'imageUrl': 'https://cdn.x/$i.jpg'},
        ],
      };
      expect(popupV3ImageUrls(many), hasLength(popupV3PreloadLimit));
    });

    test('a show waits for the images', () async {
      final harness = _harness(<Map<String, Object?>>[
        _popup(1, image: 'https://cdn.x/a.jpg'),
      ]);
      final loading = Completer<void>();
      final asked = <List<String>>[];
      harness.engine.loadImages = (urls) {
        asked.add(urls);
        return loading.future;
      };
      await harness.engine.start();
      unawaited(harness.engine.show(1));
      await pumpEventQueue();
      expect(asked, <List<String>>[
        <String>['https://cdn.x/a.jpg'],
      ]);
      expect(harness.presenter.shown, isEmpty);
      loading.complete();
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1]);
    });

    test('at most 3 s; a failed load does not hold the show', () async {
      final harness = _harness(<Map<String, Object?>>[
        _popup(1, image: 'https://cdn.x/a.jpg'),
        _popup(2, image: 'https://cdn.x/b.jpg'),
      ]);
      harness.engine.loadImages = (urls) => urls.first.endsWith('a.jpg')
          ? Completer<void>().future
          : Future<void>.error(StateError('404'));
      await harness.engine.start();
      unawaited(harness.engine.show(1));
      await pumpEventQueue();
      harness.clock.advance(const Duration(milliseconds: 2900));
      await pumpEventQueue();
      expect(harness.presenter.shown, isEmpty);
      harness.clock.advance(const Duration(milliseconds: 100));
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1]);

      harness.presenter.close(1);
      await pumpEventQueue();
      await harness.engine.show(2);
      await pumpEventQueue();
      expect(harness.presenter.shown, <int>[1, 2]);
    });

    test(
      'ahead: the images of the popups that may show, after the feed',
      () async {
        final harness = _harness(<Map<String, Object?>>[
          _popup(1, image: 'https://cdn.x/a.jpg'),
          _popup(
            2,
            image: 'https://cdn.x/b.jpg',
            limits: <String, Object?>{'user_total': 1},
          ),
          _banner(3, image: 'https://cdn.x/c.jpg'),
        ]);
        harness.storage.counts[2] = (total: 1, day: null, today: 0);
        final ahead = <List<String>>[];
        harness.engine.loadImagesAhead = ahead.add;
        await harness.engine.start();
        await pumpEventQueue();
        expect(ahead, <List<String>>[
          <String>['https://cdn.x/a.jpg', 'https://cdn.x/c.jpg'],
        ]);
      },
    );

    testWidgets('the loader: an image that fails counts as done', (
      tester,
    ) async {
      await tester.runAsync(
        () => popupV3LoadImages(<String>['https://127.0.0.1:1/none.jpg']),
      );
    });

    testWidgets('the loader keeps no ended load: an image the cache let go '
        'and one that failed load again', (tester) async {
      final images = _Images((await tester.runAsync(createTestImage))!);
      popupV3PreloadImage = images.provider;
      addTearDown(() => popupV3PreloadImage = NetworkImage.new);
      imageCache.clear();
      const urls = <String>['https://cdn.x/kept.jpg'];
      Future<void> load() => tester.runAsync(() => popupV3LoadImages(urls));

      await load();
      expect(images.loads, 1);
      await load();
      expect(images.loads, 1, reason: 'in the image cache');
      imageCache.clear();
      await load();
      expect(images.loads, 2, reason: 'the cache let it go: loaded again');

      imageCache.clear();
      images.failing = true;
      await load();
      expect(images.loads, 3);
      await load();
      expect(images.loads, 4, reason: 'failed: asked again');
      images.failing = false;
      await load();
      expect(images.loads, 5);
      imageCache.clear();
    });

    testWidgets('the loader: an error at once is not a loaded image', (
      tester,
    ) async {
      final images = _Images((await tester.runAsync(createTestImage))!);
      addTearDown(() => popupV3PreloadImage = NetworkImage.new);
      imageCache.clear();
      const urls = <String>['https://cdn.x/at-once.jpg'];
      popupV3PreloadImage = (url) => throw StateError('no image');
      await tester.runAsync(() => popupV3LoadImages(urls));
      popupV3PreloadImage = images.provider;
      await tester.runAsync(() => popupV3LoadImages(urls));
      expect(images.loads, 1);
      imageCache.clear();
    });
  });

  group('engine: a banner group', () {
    test('by priority, then the order of the feed; frequency and limits; '
        'not shown by triggers or show()', () async {
      final harness = _harness(<Map<String, Object?>>[
        _banner(1, priority: 1),
        _banner(2, priority: 5),
        _banner(3, priority: 1),
        _banner(4, code: 'other'),
        _banner(5, priority: 9, limits: <String, Object?>{'user_total': 1}),
      ]);
      harness.storage.counts[5] = (total: 1, day: null, today: 0);
      await harness.engine.start();
      final banners = await harness.engine.bannerGroup('home');
      expect(banners.map((popup) => popup.id), <int>[2, 1, 3]);
      expect(await harness.engine.bannerGroup('none'), isEmpty);

      await harness.engine.show(1);
      await pumpEventQueue();
      expect(harness.presenter.shown, isEmpty);

      await harness.engine.bannerShown(banners.first);
      await pumpEventQueue();
      expect(harness.server.events, <String>['2:show']);
      expect(harness.storage.counts[2]!.total, 1);
    });

    test('a stale feed is asked again', () async {
      final harness = _harness(<Map<String, Object?>>[_banner(1)]);
      await harness.engine.start();
      harness.clock.advance(const Duration(seconds: 301));
      await harness.engine.bannerGroup('home');
      await pumpEventQueue();
      expect(harness.server.lists, hasLength(2));
    });
  });

  group('PersonalizationBannerGroup', () {
    Future<EngineHarness> pumpGroup(
      WidgetTester tester,
      List<Map<String, Object?>> popups, {
      Widget Function(Widget group)? wrap,
    }) async {
      final harness = _harness(popups);
      PersonalizationBannerGroup.engineOf = (_) => harness.engine;
      await harness.engine.start();
      final group = PersonalizationBannerGroup(code: 'home', sdk: harness.sdk);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: wrap?.call(group) ?? Column(children: [group])),
        ),
      );
      await tester.pump();
      await tester.pump();
      return harness;
    }

    testWidgets('an empty group takes no place', (tester) async {
      await pumpGroup(tester, <Map<String, Object?>>[_popup(1)]);
      final box = tester.renderObject<RenderBox>(
        find.byType(PersonalizationBannerGroup),
      );
      expect(box.size.height, 0);
    });

    testWidgets('priority: the top banner, ties in turn on each render; '
        'show once when visible', (tester) async {
      final popups = <Map<String, Object?>>[
        _banner(1, priority: 1),
        _banner(2, priority: 5),
        _banner(3, priority: 5),
      ];
      final harness = await pumpGroup(tester, popups);
      expect(find.text('Баннер 2'), findsOneWidget);
      expect(find.text('Баннер 1'), findsNothing);
      await tester.pump();
      expect(harness.server.events, <String>['2:show']);

      // Перерисовка без нового монтирования — тот же баннер, без нового show.
      await tester.pump(const Duration(seconds: 1));
      expect(harness.server.events, <String>['2:show']);

      // Новая отрисовка группы — следующий из равных.
      await tester.pumpWidget(const SizedBox());
      final group = PersonalizationBannerGroup(code: 'home', sdk: harness.sdk);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Column(children: [group])),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Баннер 3'), findsOneWidget);
    });

    testWidgets('close hides the banner and sends close', (tester) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        _banner(1),
      ]);
      expect(find.text('Баннер 1'), findsOneWidget);
      await tester.tap(find.text('Скрыть 1'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Баннер 1'), findsNothing);
      expect(harness.server.events, <String>['1:show', '1:close']);
    });

    testWidgets('not visible — no show until scrolled into view', (
      tester,
    ) async {
      final harness = await pumpGroup(
        tester,
        <Map<String, Object?>>[_banner(1)],
        wrap: (group) =>
            ListView(children: <Widget>[const SizedBox(height: 2000), group]),
      );
      expect(harness.server.events, isEmpty);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      await tester.pump();
      expect(harness.server.events, <String>['1:show']);
    });

    testWidgets('a banner the layout brings on the screen without a scroll '
        'sends show', (tester) async {
      final top = ValueNotifier<double>(2000);
      addTearDown(top.dispose);
      final harness = await pumpGroup(
        tester,
        <Map<String, Object?>>[_banner(1)],
        wrap: (group) => Stack(
          children: <Widget>[
            ValueListenableBuilder<double>(
              valueListenable: top,
              builder: (context, value, child) =>
                  Positioned(top: value, left: 0, right: 0, child: child!),
              child: group,
            ),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(harness.server.events, isEmpty);
      // Something above it shrank: the group itself is not built again.
      top.value = 100;
      await tester.pump();
      await tester.pump();
      expect(harness.server.events, <String>['1:show']);
      top.value = 2000;
      await tester.pump();
      top.value = 100;
      await tester.pump();
      await tester.pump();
      expect(harness.server.events, <String>['1:show'], reason: 'once');
    });

    testWidgets('carousel: all by priority, interval, swipe, dots', (
      tester,
    ) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        _banner(1, rotation: 'carousel', interval: 2, priority: 1),
        _banner(2, rotation: 'carousel', interval: 2, priority: 3),
      ]);
      expect(find.text('Баннер 2'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('banner-dot-1')),
        findsOneWidget,
      );
      await tester.pump();
      expect(harness.server.events, <String>['2:show']);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Баннер 1'), findsOneWidget);
      expect(harness.server.events, <String>['2:show', '1:show']);

      await tester.fling(find.text('Баннер 1'), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Баннер 2'), findsOneWidget);
      // Каждый — один show за отрисовку.
      expect(harness.server.events, <String>['2:show', '1:show']);
    });

    testWidgets('a new feed rebuilds the group', (tester) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        _banner(1),
      ]);
      expect(find.text('Баннер 1'), findsOneWidget);
      harness.server.popups = <Map<String, Object?>>[_banner(2)];
      await harness.engine.refresh(force: true);
      await tester.pump();
      await tester.pump();
      expect(find.text('Баннер 1'), findsNothing);
      expect(find.text('Баннер 2'), findsOneWidget);

      harness.engine.stop();
      await tester.pump();
      await tester.pump();
      expect(find.text('Баннер 2'), findsNothing);
    });
  });

  group('PersonalizationBannerGroup: personal promo codes', () {
    Future<EngineHarness> pumpGroup(
      WidgetTester tester,
      List<Map<String, Object?>> popups, {
      void Function(EngineHarness harness)? before,
    }) async {
      final harness = _harness(popups);
      before?.call(harness);
      PersonalizationBannerGroup.engineOf = (_) => harness.engine;
      await harness.engine.start();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PersonalizationBannerGroup(code: 'home', sdk: harness.sdk),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      return harness;
    }

    Map<String, Object?> promoBanner(int id) {
      final banner = _banner(id);
      banner['promo_code_list_id'] = '77';
      final design = banner['design'] as Map<String, Object?>;
      design['elements'] = <Object?>[
        <String, Object?>{
          'id': 'el-text',
          'type': 'text',
          'rowId': 'row-1',
          'partIndex': 0,
          'style': <String, Object?>{'message': 'Код {{promo_code}}'},
        },
        <String, Object?>{
          'id': 'el-promo',
          'type': 'promoCode',
          'rowId': 'row-1',
          'partIndex': 0,
          'style': <String, Object?>{'promoSource': 'personal'},
        },
      ];
      return banner;
    }

    List<FakeRequest> promoRequests(EngineHarness harness) =>
        harness.server.where((r) => r.uri.path == '/promo_codes/fetch');

    testWidgets('a banner with a personal promo code shows the code, asked '
        'once while the group is on the screen', (tester) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        promoBanner(1),
      ], before: (harness) => harness.server.promoCode = 'SALE');
      expect(
        find.textContaining('Код SALE', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('{{promo_code}}', findRichText: true),
        findsNothing,
      );
      expect(promoRequests(harness), hasLength(1));

      await harness.engine.refresh(force: true);
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('Код SALE', findRichText: true),
        findsOneWidget,
      );
      expect(promoRequests(harness), hasLength(1));
    });

    testWidgets('a banner whose promo code does not come is not shown', (
      tester,
    ) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        promoBanner(1),
        _banner(2),
      ]);
      expect(find.text('Баннер 2'), findsOneWidget);
      expect(find.textContaining('Код', findRichText: true), findsNothing);
      expect(harness.server.events, <String>['2:show']);
    });
  });

  group('PersonalizationBannerGroup: a carousel and a new feed', () {
    Future<EngineHarness> pumpGroup(
      WidgetTester tester,
      List<Map<String, Object?>> popups, {
      void Function(EngineHarness harness)? before,
    }) async {
      final harness = _harness(popups);
      before?.call(harness);
      PersonalizationBannerGroup.engineOf = (_) => harness.engine;
      await harness.engine.start();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PersonalizationBannerGroup(code: 'home', sdk: harness.sdk),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      return harness;
    }

    testWidgets('a carousel keeps the banner on the screen when the feed '
        'comes again', (tester) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        for (final id in <int>[1, 2, 3])
          _banner(id, rotation: 'carousel', interval: 2)
            ..['frequency'] = 'once_session',
      ]);
      expect(find.text('Баннер 1'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Баннер 2'), findsOneWidget);

      await harness.engine.refresh(force: true);
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Баннер 2'), findsOneWidget);
      // The rotation goes on from it, in the order of the feed.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Баннер 3'), findsOneWidget);
    });

    testWidgets('a carousel keeps its banner by id when one leaves the feed', (
      tester,
    ) async {
      final harness = await pumpGroup(tester, <Map<String, Object?>>[
        for (final id in <int>[1, 2, 3])
          _banner(id, rotation: 'carousel', interval: 2),
      ]);
      for (var turn = 0; turn < 2; turn++) {
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
      }
      expect(find.text('Баннер 3'), findsOneWidget);

      // The first one leaves: the third stays on the screen, now the second page.
      harness.server.popups = <Map<String, Object?>>[
        for (final id in <int>[2, 3])
          _banner(id, rotation: 'carousel', interval: 2),
      ];
      await harness.engine.refresh(force: true);
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Баннер 3'), findsOneWidget);
      expect(find.text('Баннер 2'), findsNothing);
    });
  });
}
