part of 'stories_response.dart';

/// Reaction of the visitor to a campaign over API v3 (`story.reaction`).
enum StoryReaction {
  like('like'),
  dislike('dislike');

  const StoryReaction(this.wire);

  /// The value of the feed and the name of the event.
  final String wire;

  /// The reaction of [value] (`like`, `dislike`); anything else — none.
  static StoryReaction? fromWire(Object? value) {
    for (final reaction in values) {
      if (reaction.wire == value) return reaction;
    }
    return null;
  }
}

/// Which vertical swipe closes the player (`settings.close_swipe`).
enum StoriesCloseSwipe {
  /// Up or down (the default).
  any('any'),
  down('down'),
  up('up');

  const StoriesCloseSwipe(this.wire);

  final String wire;
}

/// A video slide on a slow network (`settings.slow_network_video`).
enum StoriesSlowNetworkVideo {
  /// Shown by its poster (the default).
  poster('poster'),

  /// Played anyway.
  video('video');

  const StoriesSlowNetworkVideo(this.wire);

  final String wire;
}

/// Where the viewed campaigns stand in the feed (`settings.viewed_order`).
enum StoriesViewedOrder {
  /// Where the block rules put them (the default).
  keep('keep'),

  /// After the pinned and the unviewed ones.
  end('end');

  const StoriesViewedOrder(this.wire);

  final String wire;
}

/// The theme of a block over API v3 the mobile SDKs follow (`payload.settings`): the
/// player's buttons, the swipe that closes it, video on a slow network, the order of the
/// viewed campaigns. A missing or unknown value takes the default, which keeps the
/// behaviour from before the settings; the old feed always has the defaults.
class StoriesSettings {
  const StoriesSettings({
    this.likeButton = false,
    this.dislikeButton = false,
    this.saveButton = false,
    this.actionColor = '',
    this.actionActiveColor = '',
    this.closeSwipe = StoriesCloseSwipe.any,
    this.slowNetworkVideo = StoriesSlowNetworkVideo.poster,
    this.viewedOrder = StoriesViewedOrder.keep,
  });

  /// `settings` of the feed: the buttons are on only with `visible`, the choices take
  /// their default for anything else.
  factory StoriesSettings.fromJson(Map<String, dynamic> json) {
    bool visible(String key) => json[key] == 'visible';

    return StoriesSettings(
      likeButton: visible('like_button'),
      dislikeButton: visible('dislike_button'),
      saveButton: visible('save_button'),
      actionColor: _text(json['action_color']).trim(),
      actionActiveColor: _text(json['action_active_color']).trim(),
      closeSwipe: StoriesCloseSwipe.values.firstWhere(
        (value) => value.wire == json['close_swipe'],
        orElse: () => StoriesCloseSwipe.any,
      ),
      slowNetworkVideo: StoriesSlowNetworkVideo.values.firstWhere(
        (value) => value.wire == json['slow_network_video'],
        orElse: () => StoriesSlowNetworkVideo.poster,
      ),
      viewedOrder: StoriesViewedOrder.values.firstWhere(
        (value) => value.wire == json['viewed_order'],
        orElse: () => StoriesViewedOrder.keep,
      ),
    );
  }

  /// The "Like" button of the player (`like_button: visible`).
  final bool likeButton;

  /// The "Dislike" button (`dislike_button: visible`).
  final bool dislikeButton;

  /// The "Save" button and the "Saved" folder (`save_button: visible`).
  final bool saveButton;

  /// Colour of the buttons (`action_color`); empty when not set.
  final String actionColor;

  /// Colour of a pressed button (`action_active_color`); empty when not set.
  final String actionActiveColor;

  /// Which vertical swipe closes the player.
  final StoriesCloseSwipe closeSwipe;

  /// A video slide on a slow network.
  final StoriesSlowNetworkVideo slowNetworkVideo;

  /// Where the viewed campaigns stand in the feed.
  final StoriesViewedOrder viewedOrder;

  /// The "Saved" folder stands at the end of the feed: the "Save" button is on and the
  /// visitor has [savedCount] saved campaigns of the block.
  bool savedFolderShown(int savedCount) => saveButton && savedCount > 0;
}

/// The state of the visitor set in this process over the one of the feed: the object of
/// the campaign keeps it, a new feed brings the server's again.
final Expando<({StoryReaction? value})> _localReactions =
    Expando<({StoryReaction? value})>('storyReaction');
final Expando<bool> _localFavorites = Expando<bool>('storyFavorite');

/// The reaction and the favorite of a campaign set by the SDK (`PersonalizationStoriesController`
/// `.setReaction` / `.setFavorite`): [Story.reaction] and [Story.favorite] read them first.
/// Each change bumps [storyStateChanges]: the open player redraws its buttons.
void setStoryReaction(Story story, StoryReaction? reaction) {
  _localReactions[story] = (value: reaction);
  storyStateChanges.value++;
}

void setStoryFavorite(Story story, bool favorite) {
  _localFavorites[story] = favorite;
  storyStateChanges.value++;
}

/// Grows on every [setStoryReaction] and [setStoryFavorite]: the player's buttons follow
/// the state set from anywhere (the controller, the "Saved" folder).
final ValueNotifier<int> storyStateChanges = ValueNotifier<int>(0);
