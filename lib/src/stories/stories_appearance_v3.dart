part of 'stories_response.dart';

// The appearance of a slide (`docs/architecture/stories/appearance.md`, the web's
// `stories-appearance`): the overlay of the background, the appearance animations of the
// elements and the border of a button. The bounds are the same as on the server and in
// the web SDK — change them everywhere.

/// Appearance animation of a `text_block`, `button` or `poll` (`animation`).
enum StoryAnimationType {
  /// Only the opacity.
  fade('fade'),

  /// From 32 below: moves up.
  slideUp('slide_up'),

  /// From 32 above: moves down.
  slideDown('slide_down'),

  /// From 32 to the right: moves left.
  slideLeft('slide_left'),

  /// From 32 to the left: moves right.
  slideRight('slide_right'),

  /// From the scale 0.8.
  zoom('zoom');

  const StoryAnimationType(this.wire);

  final String wire;

  /// The type of [value]; an unknown one (and `none`) — `null`: no animation.
  static StoryAnimationType? fromWire(Object? value) {
    for (final type in values) {
      if (type.wire == value) return type;
    }
    return null;
  }
}

/// How an element appears on its slide: from the start state of [type] to its place,
/// ease-out, the opacity 0 → 1, [delay] after the start of the slide, for [duration].
/// Invisible before the start.
class StoryElementAnimation {
  const StoryElementAnimation({
    required this.type,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: defaultDurationMs),
  });

  final StoryAnimationType type;
  final Duration delay;
  final Duration duration;

  static const int maxDelayMs = 10000;
  static const int minDurationMs = 100;
  static const int maxDurationMs = 3000;
  static const int defaultDurationMs = 500;

  /// The shift of the `slide_*` animations and the start scale of `zoom`.
  static const double shift = 32;
  static const double zoomFrom = 0.8;

  /// The animation of an element ([json] — `animation`, `animation_delay`,
  /// `animation_duration` in ms); without a known `animation` — `null`, the element is
  /// shown at once. The delay is 0–10000 (else 0), the duration 100–3000 (else 500).
  static StoryElementAnimation? fromJson(Map<String, dynamic> json) {
    final type = StoryAnimationType.fromWire(json['animation']);
    if (type == null) return null;
    return StoryElementAnimation(
      type: type,
      delay: Duration(
        milliseconds: _bounded(json['animation_delay'], 0, maxDelayMs, 0),
      ),
      duration: Duration(
        milliseconds: _bounded(
          json['animation_duration'],
          minDurationMs,
          maxDurationMs,
          defaultDurationMs,
        ),
      ),
    );
  }
}

/// The overlay of a slide (`overlay`): a layer of [color] with the opacity [opacity] %
/// over the background and under the elements, the whole frame.
class StorySlideOverlay {
  const StorySlideOverlay({this.color = '', required this.opacity});

  /// `#RGB` or `#RRGGBB`; empty (not sent or another value) — black.
  final String color;

  /// 0–100.
  final int opacity;

  /// The overlay of [value] (`overlay` of the slide); without it or with the opacity 0 —
  /// `null`.
  static StorySlideOverlay? tryParse(Object? value) {
    if (value is! Map) return null;
    final opacity = _bounded(value['opacity'], 0, 100, 0);
    if (opacity == 0) return null;
    return StorySlideOverlay(color: _hex(value['color']), opacity: opacity);
  }
}

/// The bounds of a button (`border_radius` 0–28, `border_width` 0–4).
abstract final class StoryButtonBorder {
  static const double maxRadius = 28;
  static const int maxWidth = 4;
}

final RegExp _hexColor = RegExp(
  r'^#([0-9a-f]{3}|[0-9a-f]{6})$',
  caseSensitive: false,
);

/// A colour of the appearance (`#RGB`, `#RRGGBB`), else empty.
String _hex(Object? value) {
  final text = _text(value).trim();
  return _hexColor.hasMatch(text) ? text : '';
}

/// A number (a string too) rounded into [min]…[max]; not a number — [fallback].
int _bounded(Object? value, int min, int max, int fallback) {
  final number = toDoubleOrNull(value);
  if (number == null || !number.isFinite) return fallback;
  return number.round().clamp(min, max);
}
