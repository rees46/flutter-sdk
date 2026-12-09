// The player's "Like", "Dislike", "Save" buttons and the "Saved" folder at the end of the
// feed (DEV-4937): the theme of the block turns them on, the state comes from the feed.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/rees46_sdk.dart';

import 'stories_v3_harness.dart';

const Map<String, dynamic> _allOn = <String, dynamic>{
  'like_button': 'visible',
  'dislike_button': 'visible',
  'save_button': 'visible',
};

Finder _action(String name) =>
    find.byKey(ValueKey<String>('story-action-$name'));

/// The icon inside the player (the folder of the bar under it has one too).
Finder _icon(String asset) => find.descendant(
  of: find.byType(PersonalizationStoryViewer),
  matching: find.byKey(ValueKey<String>(asset)),
);

void main() {
  final h = StoriesV3Harness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  List<String> reactions() => <String>[
    for (final event in h.sent())
      if (RegExp(r'^(un)?(like|dislike|favorite)').hasMatch(event)) event,
  ];

  group('buttons of the player', () {
    testWidgets('hidden without the theme, shown with it', (tester) async {
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      expect(_action('like'), findsNothing);
      expect(_action('save'), findsNothing);
      await h.tapCross(tester);

      h.settings = <String, dynamic>{
        'like_button': 'visible',
        'dislike_button': 'hidden',
        'save_button': 'visible',
      };
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      expect(_action('like'), findsOneWidget);
      expect(_action('dislike'), findsNothing);
      expect(_action('save'), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('colours of the theme: plain and pressed', (tester) async {
      h.settings = <String, dynamic>{
        ..._allOn,
        'action_color': '#112233',
        'action_active_color': '#ff0000',
      };
      h.stories.add(harnessStory(5, [harnessSlide('101')], reaction: 'like'));
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      Color colorOf(String asset) => harnessIconColors[asset]!;

      // The pressed like is the filled heart; dislike and save are outlined.
      expect(_icon(PersonalizationIcons.heartFill), findsOneWidget);
      expect(_icon(PersonalizationIcons.thumbDown), findsOneWidget);
      expect(_icon(PersonalizationIcons.bookmark), findsOneWidget);
      expect(colorOf(PersonalizationIcons.heartFill), const Color(0xFFFF0000));
      expect(colorOf(PersonalizationIcons.bookmark), const Color(0xFF112233));
      await h.tapCross(tester);
    });

    testWidgets('like, a second tap unlikes, dislike switches; save toggles', (
      tester,
    ) async {
      h.settings = _allOn;
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      final story = h.controller.currentStory!;
      await tester.tap(_action('like'));
      await tester.pump();
      expect(story.reaction, StoryReaction.like);
      expect(_icon(PersonalizationIcons.heartFill), findsOneWidget);
      await tester.tap(_action('like'));
      await tester.pump();
      expect(story.reaction, isNull);
      expect(_icon(PersonalizationIcons.heart), findsOneWidget);
      await tester.tap(_action('like'));
      await tester.pump();
      await tester.tap(_action('dislike'));
      await tester.pump();
      expect(story.reaction, StoryReaction.dislike);
      expect(_icon(PersonalizationIcons.thumbDownFill), findsOneWidget);
      expect(_icon(PersonalizationIcons.heart), findsOneWidget);
      await tester.tap(_action('save'));
      await tester.pump();
      expect(story.favorite, isTrue);
      expect(_icon(PersonalizationIcons.bookmarkFill), findsOneWidget);
      await tester.tap(_action('save'));
      await tester.pump();
      expect(story.favorite, isFalse);
      await h.settle(tester);
      expect(reactions(), <String>[
        'like 5/101',
        'unlike 5/101',
        'like 5/101',
        'dislike 5/101',
        'favorite 5/101',
        'unfavorite 5/101',
      ]);
      expect(
        h.heard(),
        containsAllInOrder(<String>['like 5/101', 'favorite 5/101']),
      );
      await h.tapCross(tester);
    });

    testWidgets('the state comes from the feed', (tester) async {
      h.settings = _allOn;
      h.stories.add(
        harnessStory(
          5,
          [harnessSlide('101')],
          reaction: 'dislike',
          favorite: true,
        ),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      expect(_icon(PersonalizationIcons.heart), findsOneWidget);
      expect(_icon(PersonalizationIcons.thumbDownFill), findsOneWidget);
      expect(_icon(PersonalizationIcons.bookmarkFill), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('the controller changes the buttons too', (tester) async {
      h.settings = _allOn;
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      await h.controller.setReaction(StoryReaction.like);
      await tester.pump();
      expect(_icon(PersonalizationIcons.heartFill), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('a tap does not turn the slide, a long press does not pause', (
      tester,
    ) async {
      h.settings = _allOn;
      h.stories.add(
        harnessStory(5, [
          harnessSlide('101', duration: 2),
          harnessSlide('102'),
        ]),
      );
      await h.bar(tester);
      await h.open(tester, 'Story 5');
      // The buttons sit on the right third: a tap there would turn the slide.
      await tester.tap(_action('save'));
      await tester.pump();
      expect(find.text('Slide 101'), findsOneWidget);
      // Held for longer than the slide: the clock runs, the next slide comes.
      final gesture = await tester.startGesture(
        tester.getCenter(_action('like')),
      );
      await h.wait(tester, const Duration(milliseconds: 2500));
      await gesture.up();
      await h.settle(tester);
      expect(find.text('Slide 102'), findsOneWidget);
      expect(h.sent(), contains('view 5/102'));
      await h.tapCross(tester);
    });

    testWidgets('the old feed has no buttons', (tester) async {
      // The theme comes only with API v3: the old feed has the defaults.
      final block = StoriesBlock.fromJson(<String, dynamic>{
        'id': 1,
        'settings': _allOn,
        'stories': <Object>[],
      });
      expect(block.settings.likeButton, isFalse);
    });
  });

  group('the "Saved" folder', () {
    testWidgets('at the end of the feed with save_button and saved_count > 0', (
      tester,
    ) async {
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      final folder = find.byType(PersonalizationStorySavedFolder);
      h.settings = _allOn;
      h.savedCount = 2;
      await h.bar(tester);
      expect(folder, findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      // After the last preview.
      expect(
        tester.getTopLeft(folder).dx,
        greaterThan(tester.getTopLeft(find.text('Story 5')).dx),
      );

      h.savedCount = 0;
      await h.bar(tester);
      expect(folder, findsNothing);

      h.settings = <String, dynamic>{'save_button': 'hidden'};
      h.savedCount = 3;
      await h.bar(tester);
      expect(folder, findsNothing);
    });

    testWidgets('a tap opens the saved campaigns in the player', (
      tester,
    ) async {
      h.settings = _allOn;
      h.savedCount = 1;
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      h.saved.add(harnessStory(9, [harnessSlide('901')], favorite: true));
      await h.bar(tester);
      await tester.tap(find.byType(PersonalizationStorySavedFolder));
      await h.settle(tester);
      expect(h.gets.last.path, '/api/v3/storefront/stories/$harnessCode/saved');
      expect(h.gets.last.queryParameters['did'], 'did-1');
      expect(h.gets.last.queryParameters['shop_id'], 'shop');
      expect(find.text('Slide 901'), findsOneWidget);
      expect(h.sent().take(2), <String>['preview_click 9/901', 'view 9/901']);
      expect(_icon(PersonalizationIcons.bookmarkFill), findsOneWidget);
      await h.tapCross(tester);
    });

    testWidgets('"Save" shows and hides the folder without a new feed', (
      tester,
    ) async {
      h.settings = _allOn;
      h.savedCount = 0;
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      await h.bar(tester);
      final feeds = h.gets.length;
      final folder = find.byType(PersonalizationStorySavedFolder);
      expect(folder, findsNothing);
      await h.open(tester, 'Story 5');
      await tester.tap(_action('save'));
      await h.tapCross(tester);
      expect(folder, findsOneWidget);
      await h.open(tester, 'Story 5');
      await tester.tap(_action('save'));
      await h.tapCross(tester);
      expect(folder, findsNothing);
      expect(h.gets, hasLength(feeds));
    });

    testWidgets('an empty folder disappears', (tester) async {
      h.settings = _allOn;
      h.savedCount = 1;
      h.stories.add(harnessStory(5, [harnessSlide('101')]));
      await h.bar(tester);
      await tester.tap(find.byType(PersonalizationStorySavedFolder));
      await h.settle(tester);
      expect(find.byType(PersonalizationStoryViewer), findsNothing);
      expect(find.byType(PersonalizationStorySavedFolder), findsNothing);
    });

    testWidgets('reactions and saves of the folder go to the feed', (
      tester,
    ) async {
      h.settings = _allOn;
      h.savedCount = 1;
      h.stories.add(harnessStory(5, [harnessSlide('101')], favorite: true));
      h.saved.add(harnessStory(5, [harnessSlide('101')], favorite: true));
      await h.bar(tester);
      await tester.tap(find.byType(PersonalizationStorySavedFolder));
      await h.settle(tester);
      await tester.tap(_action('like'));
      await tester.tap(_action('save'));
      await h.tapCross(tester);
      // Unsaved in the folder: none left, the folder is gone.
      expect(find.byType(PersonalizationStorySavedFolder), findsNothing);
      await h.open(tester, 'Story 5');
      final story = h.controller.currentStory!;
      expect(story.reaction, StoryReaction.like);
      expect(story.favorite, isFalse);
      expect(_icon(PersonalizationIcons.heartFill), findsOneWidget);
      await h.tapCross(tester);
    });
  });

  test('settings: the folder needs the button and saved campaigns', () {
    const on = StoriesSettings(saveButton: true);
    expect(on.savedFolderShown(1), isTrue);
    expect(on.savedFolderShown(0), isFalse);
    expect(const StoriesSettings().savedFolderShown(5), isFalse);
  });

  testWidgets('pinned: the badge of a pinned story, the old name still works', (
    tester,
  ) async {
    // ignore: deprecated_member_use_from_same_package
    const Widget old = PersonalizationFavoritesBadge();
    expect(old, isA<PersonalizationPinnedBadge>());
  });
}
