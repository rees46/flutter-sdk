// A feed of API v3 behind a fake network for the widget tests of the stories player: the
// feed, the "Saved" folder and the events, the bar and the frames that move the clocks.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';
import 'package:rees46_sdk/src/events/sdk_events.dart';
import 'package:rees46_sdk/src/pigeon/personalization_api.g.dart' as pigeon;
import 'package:rees46_sdk/src/ui/widgets/stories_api_v3.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_playback.dart';
import 'package:rees46_sdk/src/ui/widgets/stories_seen_store.dart';

const String harnessCode = 'block';

class HarnessHostApi extends pigeon.PersonalizationHostApi {
  final List<String> opened = <String>[];

  /// What the plugin says about the network (`storiesSlowNetwork`).
  bool slowNetwork = false;

  /// What the plugin says about the network for the feed previews
  /// (`storiesSlowNetworkForPreview`): 3G counts; null — as [slowNetwork].
  bool? slowPreviewNetwork;

  @override
  Future<String?> getDid(String? shopId) async => 'did-1';

  @override
  Future<String> getSid(String? shopId) async => 'sid-1';

  @override
  Future<Map<String, List<String>>> getStoriesSeen(String shop) async =>
      <String, List<String>>{};

  @override
  Future<void> setStorySlideSeen(
    String shop,
    String story,
    String slide,
  ) async {}

  @override
  Future<void> trackSetSource(
    pigeon.TrackingSourceWire source,
    String? shopId,
  ) async {}

  @override
  Future<bool> storiesSlowNetwork() async => slowNetwork;

  @override
  Future<bool> storiesSlowNetworkForPreview() async =>
      slowPreviewNetwork ?? slowNetwork;

  @override
  Future<void> beginStoriesAudio() async {}

  @override
  Future<void> updateStoriesAudio(bool muted) async {}

  @override
  Future<void> endStoriesAudio() async {}

  @override
  Future<bool?> storiesVideoHasAudio(String source) async => false;

  @override
  Future<bool> openUrl(String url) async {
    opened.add(url);
    return true;
  }
}

/// The last colour each icon was drawn with.
final Map<String, Color> harnessIconColors = <String, Color>{};

Widget harnessIcon(
  BuildContext context,
  String asset,
  double size,
  Color color,
) {
  harnessIconColors[asset] = color;
  return SizedBox.square(key: ValueKey<String>(asset), dimension: size);
}

Map<String, dynamic> harnessStory(
  int id,
  List<Map<String, dynamic>> slides, {
  Object? reaction,
  Object? favorite,
  bool viewed = false,
  bool pinned = false,
  Map<String, dynamic> extra = const <String, dynamic>{},
}) => <String, dynamic>{
  'id': id,
  'name': 'Story $id',
  'avatar': '',
  'start_position': 0,
  'viewed': viewed,
  'pinned': pinned,
  'reaction': ?reaction,
  'favorite': ?favorite,
  'slides': slides,
  ...extra,
};

/// A slide that runs at once: no media URL, a text naming it.
Map<String, dynamic> harnessSlide(String id, {int duration = 30}) =>
    <String, dynamic>{
      'id': id,
      'type': 'image',
      'background': '',
      'duration': duration,
      'elements': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'text_block',
          'text_input': 'Slide $id',
          'font_size': 20,
          'y_offset': 60,
        },
      ],
    };

/// The fake network and the SDK: [setUp] in `setUp`, [tearDown] in `tearDown`.
class StoriesV3Harness {
  late HarnessHostApi api;
  late PersonalizationSdk sdk;
  late PersonalizationStoriesController controller;

  /// Events sent to API v3.
  final List<Map<String, dynamic>> events = <Map<String, dynamic>>[];

  /// GET requests.
  final List<Uri> gets = <Uri>[];

  /// What the listener of SDK events got.
  final List<SdkEvent> got = <SdkEvent>[];

  /// The feed: campaigns, `settings`, `saved_count`.
  List<Map<String, dynamic>> stories = <Map<String, dynamic>>[];
  Map<String, dynamic>? settings;
  int? savedCount;

  /// The "Saved" folder.
  List<Map<String, dynamic>> saved = <Map<String, dynamic>>[];

  Duration now = Duration.zero;

  void setUp() {
    now = Duration.zero;
    StoriesViewTimer.clock = () => now;
    controller = PersonalizationStoriesController();
    StoriesSeenStore.instance = StoriesSeenStore();
    api = HarnessHostApi();
    sdk = PersonalizationSdk(api: api, shopId: 'shop');
    events.clear();
    gets.clear();
    got.clear();
    stories = <Map<String, dynamic>>[];
    saved = <Map<String, dynamic>>[];
    settings = null;
    savedCount = null;
    SdkEvents.debugReset();
    REES46.addEventListener(got.add, source: SdkEventSource.stories);
    StoriesApiV3.domain = 'app.example';
    StoriesApiV3.send = (method, uri, body) async {
      if (method == 'POST') {
        events.add(jsonDecode(body!) as Map<String, dynamic>);
        return (status: 200, body: '{"status":"success"}');
      }
      gets.add(uri);
      final folder = uri.pathSegments.last == 'saved';
      return (
        status: 200,
        body: jsonEncode(<String, dynamic>{
          'status': 'success',
          'payload': <String, dynamic>{
            'id': 35,
            'settings': ?settings,
            'saved_count': ?(folder ? null : savedCount),
            'stories': folder ? saved : stories,
          },
        }),
      );
    };
  }

  void tearDown() {
    StoriesApiV3.domain = null;
    SdkEvents.debugReset();
  }

  /// Events sent to API v3: `event story/slide`.
  List<String> sent() => <String>[
    for (final event in events)
      '${event['event']} ${event['story_id']}/${event['slide_id']}',
  ];

  /// Events the listener got: `type campaign/slide`.
  List<String> heard() => <String>[
    for (final event in got)
      '${event.type} ${event.campaignId}/${event.slideId}',
  ];

  Future<void> bar(
    WidgetTester tester, {
    ValueChanged<String>? onLinkClick,
    PersonalizationStoryImageProvider? imageProvider,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 800,
              child: PersonalizationStories(
                code: harnessCode,
                sdk: sdk,
                controller: controller,
                iconBuilder: harnessIcon,
                onLinkClick: onLinkClick,
                imageProvider: imageProvider,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Lets [time] pass in 100 ms frames, the clock of view_time too.
  Future<void> wait(WidgetTester tester, Duration time) async {
    const frame = Duration(milliseconds: 100);
    for (var left = time; left > Duration.zero; left -= frame) {
      final step = left < frame ? left : frame;
      now += step;
      await tester.pump(step);
    }
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await wait(tester, const Duration(milliseconds: 300));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await settle(tester);
  }

  Future<void> tapCross(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey<String>(PersonalizationIcons.cross)),
      warnIfMissed: false,
    );
    await settle(tester);
  }

  /// Labels of the bar in order.
  List<String> barLabels(WidgetTester tester) => <String>[
    for (final preview in tester.widgetList<PersonalizationStoryPreview>(
      find.byType(PersonalizationStoryPreview),
    ))
      preview.label,
  ];
}
