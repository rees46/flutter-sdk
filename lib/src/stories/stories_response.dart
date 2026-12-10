import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;

import '../json_number.dart';

part 'stories_poll.dart';
part 'stories_share_v3.dart';
part 'stories_header_v3.dart';
part 'stories_settings_v3.dart';
part 'stories_appearance_v3.dart';
part 'stories_layout_v3.dart';
part 'stories_widget_v3.dart';

// The `payload` of API v3 (`/api/v3/storefront/stories/{code}`) has the same keys and
// is parsed here too.

/// A stories block (`GET stories/{code}`), parsed from the server JSON both bridges hand
/// over untouched.
///
/// Parsing is tolerant, the way the native SDKs read the same payload: numbers may arrive
/// as strings (`font_size`, `y_offset`, `duration`), ids as numbers or strings, and a
/// missing field takes the native default. The block-level `settings` of the old feed
/// (legacy colours of the old stories) are not carried: the kit styles stories with its
/// own tokens; over API v3 they are read into [settings].
class StoriesBlock {
  /// Block id on the server.
  final String id;
  final List<Story> stories;

  /// The theme of the block over API v3 (`settings`); the old feed — the defaults.
  final StoriesSettings settings;

  /// Saved campaigns of the block for the "Saved" folder (`saved_count`, API v3); 0
  /// when the "Save" button is off.
  final int savedCount;

  const StoriesBlock({
    required this.id,
    required this.stories,
    this.settings = const StoriesSettings(),
    this.savedCount = 0,
  });

  factory StoriesBlock.fromJson(Map<String, dynamic> json) =>
      StoriesBlock._parse(json, v3: false);

  // [v3] — `payload` of API v3: its own elements (`header`) and text block rules, behind
  // the v3 gate ([parseStoriesBlockV3]); the old feed reads none of them.
  factory StoriesBlock._parse(Map<String, dynamic> json, {required bool v3}) {
    final settings = json['settings'];
    return StoriesBlock(
      id: json['id']?.toString() ?? '',
      stories: _maps(
        json['stories'],
      ).map((story) => Story._parse(story, v3: v3)).toList(),
      settings: v3 && settings is Map
          ? StoriesSettings.fromJson(Map<String, dynamic>.from(settings))
          : const StoriesSettings(),
      savedCount: v3 ? toIntOrNull(json['saved_count']) ?? 0 : 0,
    );
  }
}

/// Type of a campaign of the feed of API v3 (`story.type`).
enum StoryCampaignType {
  /// Slides of the dashboard (also the old feed and an unknown type).
  regular('default'),

  /// Slides the SDK builds from a recommendation block.
  product('product'),

  /// No slides: a tap on the preview follows its link, the player is not opened
  /// ([Story.link], [Story.linkIos], [Story.linkAndroid]).
  link('link');

  const StoryCampaignType(this.wire);

  final String wire;

  static StoryCampaignType fromWire(Object? value) => values.firstWhere(
    (type) => type.wire == value,
    orElse: () => StoryCampaignType.regular,
  );
}

/// One story: a cover in the bar and the slides the viewer plays.
class Story {
  final String id;
  final String name;

  /// Cover image URL; the poster of [avatarVideo] too.
  final String avatar;

  /// Video preview of the campaign in the feed (`avatar_video` of API v3): an http(s)
  /// link to a short mp4 the feed plays muted and looped instead of [avatar]; empty —
  /// none (also the old feed).
  final String avatarVideo;

  /// Seen by this device, as the server remembers it.
  final bool viewed;

  /// Pinned by the shop to the start of the bar.
  final bool pinned;

  /// Slide to start from — the first one the user has not seen yet.
  final int startPosition;
  final List<StorySlide> slides;

  /// Type of the campaign (`type` of API v3); the old feed — [StoryCampaignType.regular].
  final StoryCampaignType type;

  /// Links of a link campaign ([StoryCampaignType.link]): the website (`link`) and the
  /// deep links of the apps (`link_ios`, `link_android`); empty — none.
  final String link;
  final String linkIos;
  final String linkAndroid;

  // Sharing of API v3: behind the v3 gate, read through [StoryShareV3].
  final bool _shareable;
  final String _shareUrl;

  // The state of the visitor from the feed of API v3.
  final StoryReaction? _reaction;
  final bool _favorite;
  final num? _widgetScore;

  const Story({
    required this.id,
    required this.name,
    required this.avatar,
    this.avatarVideo = '',
    this.viewed = false,
    this.pinned = false,
    this.startPosition = 0,
    required this.slides,
    this.type = StoryCampaignType.regular,
    this.link = '',
    this.linkIos = '',
    this.linkAndroid = '',
  }) : _shareable = true,
       _shareUrl = '',
       _reaction = null,
       _favorite = false,
       _widgetScore = null;

  const Story._json(
    this._shareable,
    this._shareUrl,
    this._reaction,
    this._favorite,
    this._widgetScore, {
    required this.id,
    required this.name,
    required this.avatar,
    required this.avatarVideo,
    required this.viewed,
    required this.pinned,
    required this.startPosition,
    required this.slides,
    required this.type,
    required this.link,
    required this.linkIos,
    required this.linkAndroid,
  });

  /// Reaction of the visitor to the campaign (`reaction` of API v3): the one set in this
  /// process (`PersonalizationStoriesController.setReaction`), else the feed's; `null` —
  /// none.
  StoryReaction? get reaction {
    final local = _localReactions[this];
    return local == null ? _reaction : local.value;
  }

  /// The campaign is in the visitor's favorites (`favorite` of API v3): the state set in
  /// this process (`PersonalizationStoriesController.setFavorite`), else the feed's.
  bool get favorite => _localFavorites[this] ?? _favorite;

  /// Score of the visitor for the answers to the widgets of the campaign (`widget_score`
  /// of API v3): the one the server returned to an answer in this process, else the
  /// feed's; `null` — none (no scores or no answers).
  num? get widgetScore => _widgetScores[this] ?? _widgetScore;

  factory Story.fromJson(Map<String, dynamic> json) =>
      Story._parse(json, v3: false);

  factory Story._parse(Map<String, dynamic> json, {required bool v3}) {
    return Story._json(
      json['shareable'] != false,
      _text(json['share_url']),
      v3 ? StoryReaction.fromWire(json['reaction']) : null,
      v3 && json['favorite'] == true,
      v3 ? _finite(json['widget_score']) : null,
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      avatar: json['avatar'] as String? ?? '',
      avatarVideo: v3 ? _httpLink(json['avatar_video']) : '',
      viewed: json['viewed'] == true,
      pinned: json['pinned'] == true,
      startPosition: toIntOrNull(json['start_position']) ?? 0,
      slides: _maps(
        json['slides'],
      ).map((slide) => StorySlide._parse(slide, v3: v3)).toList(),
      type: v3
          ? StoryCampaignType.fromWire(json['type'])
          : StoryCampaignType.regular,
      link: v3 ? _text(json['link']).trim() : '',
      linkIos: v3 ? _text(json['link_ios']).trim() : '',
      linkAndroid: v3 ? _text(json['link_android']).trim() : '',
    );
  }
}

/// What a slide shows behind its elements.
enum StorySlideType {
  /// `image`: [StorySlide.background] is a picture.
  image,

  /// `video`: [StorySlide.background] is a video, [StorySlide.preview] its poster.
  video,

  /// `""`: a dynamic product slide, the product comes in a [StoryProductElement].
  product,
}

/// One slide of a story.
class StorySlide {
  /// Slide id: a number for media slides, a string like `"39_0"` for dynamic ones.
  final String id;
  final StorySlideType type;

  /// Image or video URL; empty on product slides.
  final String background;

  /// Colour behind the background, `#RRGGBB`; empty when not set.
  final String backgroundColor;

  /// Poster of a video slide; empty when not set.
  final String preview;

  /// How long the slide stays on screen.
  final Duration duration;
  final List<StoryElement> elements;

  /// The overlay of the background (`overlay`); `null` — none.
  final StorySlideOverlay? overlay;

  /// Layout of the slide (`layout` of API v3): 1 — the vertical one, as before;
  /// [StoryCanvas.freeLayout] — the free one ([isFreeLayout]).
  final int layout;

  /// The slide is in the free layout: its elements with a [StoryElement.frame] lie on the
  /// 9:16 canvas, in the order of [elements] (the first one at the bottom).
  bool get isFreeLayout => layout == StoryCanvas.freeLayout;

  // Sharing of API v3: behind the v3 gate, read through [StorySlideShareV3].
  final String _shareUrl;

  /// Seconds a slide lasts when the server does not say (or says 0) — the same on every
  /// platform.
  static const int defaultDurationSeconds = 10;

  const StorySlide({
    required this.id,
    required this.type,
    this.background = '',
    this.backgroundColor = '',
    this.preview = '',
    this.duration = const Duration(seconds: defaultDurationSeconds),
    this.elements = const [],
    this.overlay,
    this.layout = 1,
  }) : _shareUrl = '';

  const StorySlide._json(
    this._shareUrl, {
    required this.id,
    required this.type,
    required this.background,
    required this.backgroundColor,
    required this.preview,
    required this.duration,
    required this.elements,
    required this.overlay,
    required this.layout,
  });

  factory StorySlide.fromJson(Map<String, dynamic> json) =>
      StorySlide._parse(json, v3: false);

  factory StorySlide._parse(Map<String, dynamic> json, {required bool v3}) {
    final seconds = toIntOrNull(json['duration']);
    // The free layout exists only in API v3; the old feed never sends it.
    final free = v3 && toIntOrNull(json['layout']) == StoryCanvas.freeLayout;
    return StorySlide._json(
      _text(json['share_url']),
      id: json['id']?.toString() ?? '',
      type: switch (json['type']) {
        'image' => StorySlideType.image,
        'video' => StorySlideType.video,
        _ => StorySlideType.product,
      },
      background: json['background'] as String? ?? '',
      backgroundColor: json['background_color'] as String? ?? '',
      preview: json['preview'] as String? ?? '',
      duration: Duration(
        seconds: seconds == null || seconds <= 0
            ? defaultDurationSeconds
            : seconds,
      ),
      elements: _maps(json['elements'])
          .map((element) => StoryElement._parse(element, v3: v3, free: free))
          .whereType<StoryElement>()
          .toList(),
      overlay: StorySlideOverlay.tryParse(json['overlay']),
      layout: free ? StoryCanvas.freeLayout : 1,
    );
  }

  /// The product of a dynamic product slide, if it has one.
  StoryProduct? get product {
    for (final element in elements) {
      if (element is StoryProductElement) return element.item;
    }
    return null;
  }
}

/// An element placed on a slide. Unknown types and `header` (not drawn by the kit) are
/// dropped while parsing, and so is a `poll` of a kind the kit does not draw.
sealed class StoryElement {
  const StoryElement();

  /// Place of the element on the canvas of a free layout slide (`frame`); `null` — none
  /// (the vertical layout, the old feed): the element is drawn where it was before.
  StoryElementFrame? get frame => _frames[this];

  /// The element for [json], or `null` for a type the kit does not draw.
  static StoryElement? fromJson(Map<String, dynamic> json) =>
      _parse(json, v3: false);

  // [v3] adds `header` and the text block rules of API v3; [free] — a slide of the free
  // layout: frames and `image`.
  static StoryElement? _parse(
    Map<String, dynamic> json, {
    required bool v3,
    bool free = false,
  }) {
    final type = json['type'];
    final frame = free
        ? StoryElementFrame.tryParse(
            json['frame'],
            auto: type == 'text_block' || type == 'poll' || type == 'widget',
          )
        : null;
    final element = switch (type) {
      'button' => StoryButtonElement.fromJson(json),
      'product' => StoryProductElement.fromJson(json),
      'products' => StoryProductsElement.fromJson(json),
      'text_block' => StoryTextBlockElement._parse(json, v3: v3),
      'poll' => StoryPollElement.tryParse(json),
      'header' when v3 => StoryHeaderElement.fromJson(json),
      // Images exist only in the free layout and only on the canvas.
      'image' when frame != null => StoryImageElement.tryParse(json),
      // Widgets exist only in the free layout and only on the canvas.
      'widget' when frame != null => StoryWidgetElement.tryParse(json),
      _ => null,
    };
    if (element != null && frame != null) _frames[element] = frame;
    return element;
  }
}

/// `button`: a call to action with a link.
/// What a slide button does (`action`, DEV-4968).
enum StoryButtonAction {
  /// Follows its link (the default, and any unknown value).
  link,

  /// Opens the game [StoryButtonElement.gameCode] over the player; the links are the
  /// fallback of SDKs without games.
  game,
}

class StoryButtonElement extends StoryElement {
  final String title;
  final String link;
  final String linkAndroid;
  final String linkIos;

  /// Legacy colours of the old stories; the kit draws its own primary button.
  final String background;
  final String color;
  final bool textBold;

  /// Corner radius (`border_radius`, 0–28); `null` — the kit's.
  final double? borderRadius;

  /// Border width (`border_width`, 0–4); 0 — no border.
  final double borderWidth;

  /// Border colour (`border_color`, `#RGB` / `#RRGGBB`); empty — no border.
  final String borderColor;

  /// How the button appears on its slide; `null` — at once.
  final StoryElementAnimation? animation;

  /// What the button does (`action`); without the key — [StoryButtonAction.link].
  final StoryButtonAction action;

  /// The game of a [StoryButtonAction.game] button (`game_code`); empty — none.
  final String gameCode;

  const StoryButtonElement({
    required this.title,
    this.link = '',
    this.linkAndroid = '',
    this.linkIos = '',
    this.background = '',
    this.color = '',
    this.textBold = false,
    this.borderRadius,
    this.borderWidth = 0,
    this.borderColor = '',
    this.animation,
    this.action = StoryButtonAction.link,
    this.gameCode = '',
  });

  /// The button has a border: a width above 0 and a colour.
  bool get hasBorder => borderWidth > 0 && borderColor.isNotEmpty;

  /// The button opens a game: `action: game` with a `game_code`. A game button without
  /// a code works as a link.
  bool get opensGame =>
      action == StoryButtonAction.game && gameCode.trim().isNotEmpty;

  factory StoryButtonElement.fromJson(Map<String, dynamic> json) {
    return StoryButtonElement(
      title: json['title'] as String? ?? '',
      link: json['link'] as String? ?? '',
      linkAndroid: json['link_android'] as String? ?? '',
      linkIos: json['link_ios'] as String? ?? '',
      background: json['background'] as String? ?? '',
      color: json['color'] as String? ?? '',
      textBold: json['text_bold'] == true || json['bold'] == true,
      borderRadius: toDoubleOrNull(json['border_radius']) == null
          ? null
          : _bounded(
              json['border_radius'],
              0,
              StoryButtonBorder.maxRadius.toInt(),
              0,
            ).toDouble(),
      borderWidth: _bounded(
        json['border_width'],
        0,
        StoryButtonBorder.maxWidth,
        0,
      ).toDouble(),
      borderColor: _hex(json['border_color']),
      animation: StoryElementAnimation.fromJson(json),
      action: json['action'] == 'game'
          ? StoryButtonAction.game
          : StoryButtonAction.link,
      gameCode: json['game_code'] is String
          ? (json['game_code'] as String).trim()
          : '',
    );
  }
}

/// `product`: the product of a dynamic product slide.
class StoryProductElement extends StoryElement {
  final String title;
  final StoryProduct? item;

  const StoryProductElement({this.title = '', this.item});

  factory StoryProductElement.fromJson(Map<String, dynamic> json) {
    final item = json['item'];
    return StoryProductElement(
      title: json['title'] as String? ?? '',
      item: item is Map && item.isNotEmpty
          ? StoryProduct.fromJson(Map<String, dynamic>.from(item))
          : null,
    );
  }
}

/// `products`: the products "used" on a media slide, behind a show / hide toggle.
class StoryProductsElement extends StoryElement {
  /// Toggle label while collapsed (`labels.show_carousel`); empty when not set.
  final String showLabel;

  /// Toggle label while expanded (`labels.hide_carousel`); empty when not set.
  final String hideLabel;
  final List<StoryProduct> products;

  const StoryProductsElement({
    this.showLabel = '',
    this.hideLabel = '',
    required this.products,
  });

  factory StoryProductsElement.fromJson(Map<String, dynamic> json) {
    final labels = json['labels'];
    String label(String key) =>
        labels is Map ? (labels[key] as String? ?? '') : '';
    return StoryProductsElement(
      showLabel: label('show_carousel'),
      hideLabel: label('hide_carousel'),
      products: _maps(json['products']).map(StoryProduct.fromJson).toList(),
    );
  }
}

/// `text_block`: a text over a media slide.
class StoryTextBlockElement extends StoryElement {
  final String text;

  /// Font size in logical pixels; 14 when not set, as in the native SDKs.
  /// API v3 clamps finite server values to 8–96, not only the old list 11…36.
  final double fontSize;

  /// `serif`, `sans-serif`, `monospaced` or empty. The fallback of [fontFamily].
  final String fontType;

  /// Font of the project (`font_family`, API v3): the family name the font is built into
  /// the app under; empty — none, the text uses [fontType]. A name other than letters,
  /// digits, space, `.`, `-`, `_` up to 64 characters is not taken.
  final String fontFamily;
  final bool bold;
  final bool italic;

  /// `left`, `center`, `right` or empty.
  final String textAlign;

  /// `#RRGGBB`; empty — the kit's colour.
  final String textColor;

  /// `#RRGGBB` behind the text; see [backgroundOpacity].
  final String backgroundColor;

  /// 0…1, from `"0%"`…`"100%"`. 0 — the text has no frame.
  final double backgroundOpacity;

  /// Line height as a multiple of the font size; 0 — the font's own.
  final double lineSpacing;

  /// Top of the block, in percent of the slide height.
  final double yOffset;

  /// A code the block copies on tap; `null` when it has none.
  final String? promocode;

  /// How the block appears on its slide; `null` — at once.
  final StoryElementAnimation? animation;

  static const double defaultFontSize = 14;

  // The server sent `font_size`: behind the v3 gate, read through [StoryTextBlockV3].
  final bool _hasFontSize;

  // API v3 sent a valid background opacity: read through [StoryTextBlockV3].
  final bool _hasOpacity;

  const StoryTextBlockElement({
    required this.text,
    this.fontSize = defaultFontSize,
    this.fontType = '',
    this.fontFamily = '',
    this.bold = false,
    this.italic = false,
    this.textAlign = '',
    this.textColor = '',
    this.backgroundColor = '',
    this.backgroundOpacity = 0,
    this.lineSpacing = 0,
    this.yOffset = 0,
    this.promocode,
    this.animation,
  }) : _hasFontSize = true,
       _hasOpacity = false;

  const StoryTextBlockElement._json(
    this._hasFontSize,
    this._hasOpacity, {
    required this.text,
    required this.fontSize,
    required this.fontType,
    required this.fontFamily,
    required this.bold,
    required this.italic,
    required this.textAlign,
    required this.textColor,
    required this.backgroundColor,
    required this.backgroundOpacity,
    required this.lineSpacing,
    required this.yOffset,
    required this.promocode,
    required this.animation,
  });

  factory StoryTextBlockElement.fromJson(Map<String, dynamic> json) =>
      StoryTextBlockElement._parse(json, v3: false);

  // [v3] — the text block rules of API v3 ([StoryTextBlockV3]); the old feed reads the
  // fields as before.
  factory StoryTextBlockElement._parse(
    Map<String, dynamic> json, {
    required bool v3,
  }) {
    final promocode = json['promocode'];
    final rawFontSize = toDoubleOrNull(json['font_size']);
    final fontSize = v3
        ? rawFontSize != null && rawFontSize.isFinite
              ? rawFontSize.clamp(8.0, 96.0)
              : null
        : rawFontSize;
    final opacity = v3
        ? _cssOpacity(json['text_background_color_opacity'])
        : null;
    return StoryTextBlockElement._json(
      fontSize != null,
      opacity != null,
      text: json['text_input'] as String? ?? '',
      fontSize: fontSize ?? defaultFontSize,
      fontType: json['font_type'] as String? ?? '',
      fontFamily: v3 ? _fontFamily(json['font_family']) : '',
      bold: v3
          ? _firstFlag(json, 'bold', 'text_bold')
          : json['bold'] == true || json['text_bold'] == true,
      italic: v3
          ? _firstFlag(json, 'italic', 'text_italic')
          : json['italic'] == true,
      textAlign: json['text_align'] as String? ?? '',
      textColor: json['text_color'] as String? ?? '',
      backgroundColor: json['text_background_color'] as String? ?? '',
      backgroundOpacity: v3
          ? opacity ?? 1
          : parseStoryOpacity(json['text_background_color_opacity']),
      lineSpacing: toDoubleOrNull(json['text_line_spacing']) ?? 0,
      yOffset: toDoubleOrNull(json['y_offset']) ?? 0,
      promocode: promocode is String && promocode.isNotEmpty ? promocode : null,
      animation: StoryElementAnimation.fromJson(json),
    );
  }
}

/// A product of a stories block — the fields the kit shows and links to.
class StoryProduct {
  final String id;
  final String name;
  final String brand;

  /// Resized copy of the image (`picture`), the one to show; empty when not set.
  final String picture;

  /// Original image (`image_url`).
  final String imageUrl;
  final double price;
  final String priceFormatted;

  /// Price before the discount, 0 when there is none.
  final double oldPrice;
  final String oldPriceFormatted;

  /// Discount in percent (`discount_percent`), 0 when there is none. Kept fractional:
  /// the admin may send `12.5`.
  final double discountPercent;

  /// Promo code for this product, empty when there is none.
  final String promocode;

  /// Price with the promo code applied (`price_with_promocode`), 0 when not sent.
  final double priceWithPromocode;

  /// Price with the promo code applied, formatted.
  final String priceWithPromocodeFormatted;
  final String currency;
  final String url;
  final String deeplinkAndroid;
  final String deeplinkIos;

  const StoryProduct({
    required this.id,
    required this.name,
    this.brand = '',
    this.picture = '',
    this.imageUrl = '',
    this.price = 0,
    this.priceFormatted = '',
    this.oldPrice = 0,
    this.oldPriceFormatted = '',
    this.discountPercent = 0,
    this.promocode = '',
    this.priceWithPromocode = 0,
    this.priceWithPromocodeFormatted = '',
    this.currency = '',
    this.url = '',
    this.deeplinkAndroid = '',
    this.deeplinkIos = '',
  });

  factory StoryProduct.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString() ?? '';
    return StoryProduct(
      id: text('id'),
      name: text('name'),
      brand: text('brand'),
      picture: text('picture'),
      imageUrl: text('image_url'),
      price: toDoubleOrNull(json['price']) ?? 0,
      priceFormatted: text('price_formatted'),
      oldPrice: toDoubleOrNull(json['oldprice']) ?? 0,
      oldPriceFormatted: text('oldprice_formatted'),
      discountPercent: toDoubleOrNull(json['discount_percent']) ?? 0,
      promocode: text('promocode'),
      priceWithPromocode: toDoubleOrNull(json['price_with_promocode']) ?? 0,
      priceWithPromocodeFormatted: text('price_with_promocode_formatted'),
      currency: text('currency'),
      url: text('url'),
      deeplinkAndroid: text('deeplink_android'),
      deeplinkIos: text('deeplink_ios'),
    );
  }

  /// The old price is worth showing: it is set and above the current one.
  bool get hasOldPrice => oldPrice > price && oldPriceFormatted.isNotEmpty;

  /// The image to show: the resized copy, else the original; empty when neither is set.
  String get image => picture.isNotEmpty ? picture : imageUrl;
}

/// Reads an opacity into 0…1. A string is percents with or without the sign (`"50%"`,
/// `"50"`), as the admin sends it and the native SDKs read it; a number above 1 is
/// percents too, otherwise a fraction.
double parseStoryOpacity(dynamic value) {
  final isText = value is String;
  final number = toDoubleOrNull(isText ? value.replaceAll('%', '') : value);
  if (number == null || number <= 0) return 0;
  final fraction = isText || number > 1 ? number / 100 : number;
  return fraction.clamp(0, 1).toDouble();
}

// A flag of API v3 under [key], or under its old name [legacy] when [key] is not sent:
// true is `true`, `1` or `"true"` ([_flag]).
bool _firstFlag(Map<String, dynamic> json, String key, String legacy) =>
    _flag(json[key] ?? json[legacy]);

final RegExp _leadingNumber = RegExp(
  r'^\s*[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?',
);

// The opacity of a text block's background over API v3, as the web's calculateOpacity
// reads it: the number (or the number a string starts with, as parseFloat) is percents —
// `"0.5"` is 0.5 %, `"50"` and `"50%"` are 50 %; nothing (`null`, `""`, `0`, `false`), not
// a number or out of 0…100 — `null`: no opacity, the colour as it is.
double? _cssOpacity(Object? value) {
  if (value == null || value == false || value == '' || value == 0) return null;
  final double? percent = switch (value) {
    final num number => number.toDouble(),
    final String text => switch (_leadingNumber.firstMatch(text)) {
      final match? => double.tryParse(match.group(0)!.trim()),
      null => null,
    },
    _ => null,
  };
  if (percent == null || percent.isNaN || percent < 0 || percent > 100) {
    return null;
  }
  return percent / 100;
}

final RegExp _fontName = RegExp(r'^[\p{L}\p{N} ._-]{1,64}$', unicode: true);

// The name of a project font as the dashboard takes it; anything else is empty.
String _fontFamily(Object? value) {
  final name = _text(value).trim();
  return _fontName.hasMatch(name) ? name : '';
}

final RegExp _http = RegExp(r'^https?://', caseSensitive: false);

// An http(s) link, as `avatarVideo` of the web reads it; anything else is empty.
String _httpLink(Object? value) {
  final link = _text(value).trim();
  return _http.hasMatch(link) ? link : '';
}

// A string field; JSON `null` (API v3 sends it for empty fields) and other types are empty.
String _text(dynamic value) => value is String ? value : '';

Iterable<Map<String, dynamic>> _maps(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map(Map<String, dynamic>.from);
}
