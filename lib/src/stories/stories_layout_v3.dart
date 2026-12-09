part of 'stories_response.dart';

// The free layout of a slide (`docs/architecture/stories/free_layout.md`, the web's
// `stories-layout`): the elements lie on a 9:16 canvas by their frames, the order of
// `elements` is the order of layers, `image` elements lie over the background. The
// bounds are the same as on the server and in the web SDK — change them everywhere.

/// The design size of the free layout canvas: every px size of the elements (font
/// sizes, paddings, radii, borders) is given for it and scales with the canvas width.
abstract final class StoryCanvas {
  /// `layout` of a slide in the free layout.
  static const int freeLayout = 2;

  /// Width and height, px (711, not 711.11: so count the dashboard and the web SDK).
  static const double width = 400;
  static const double height = 711;

  /// The smallest width and height of a frame, % of the canvas.
  static const double minFrameSize = 2;

  /// The canvas fitted into a window of [size] (contain) and centred, and the scale of
  /// the design size; an empty window — an empty rect, scale 0.
  static (Rect, double) fit(Size size) {
    if (!(size.width > 0) || !(size.height > 0)) return (Rect.zero, 0);
    final scale = math.min(size.width / width, size.height / height);
    final w = width * scale;
    final h = height * scale;
    return (
      Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h),
      scale,
    );
  }
}

/// The frame of an element on the free layout canvas (`frame`), % of the canvas: [x],
/// [y] — the top left corner, [w] — the width, [h] — the height; a text block, a poll
/// and a widget have no height, theirs follows the content. Clamped like the web's
/// `frameOf`: the frame does not leave the canvas, the smallest size is 2 %.
class StoryElementFrame {
  const StoryElementFrame({
    required this.x,
    required this.y,
    required this.w,
    this.h,
  });

  final double x;
  final double y;
  final double w;
  final double? h;

  /// The frame of [value]; [auto] — the height follows the content. Not a map or a
  /// coordinate is not a number — `null`.
  static StoryElementFrame? tryParse(Object? value, {required bool auto}) {
    if (value is! Map) return null;
    double? number(String key) {
      final raw = value[key];
      return raw is num && raw.isFinite ? raw.toDouble() : null;
    }

    final x = number('x');
    final y = number('y');
    final w = number('w');
    final h = auto ? 0.0 : number('h');
    if (x == null || y == null || w == null || h == null) return null;
    const min = StoryCanvas.minFrameSize;
    final width = w.clamp(min, 100).toDouble();
    final left = x.clamp(0, 100 - width).toDouble();
    if (auto) {
      return StoryElementFrame(
        x: left,
        y: y.clamp(0, 100 - min).toDouble(),
        w: width,
      );
    }
    final height = h.clamp(min, 100).toDouble();
    return StoryElementFrame(
      x: left,
      y: y.clamp(0, 100 - height).toDouble(),
      w: width,
      h: height,
    );
  }

  /// The frame in a canvas of [size].
  Rect rectIn(Size size) => Rect.fromLTWH(
    size.width * x / 100,
    size.height * y / 100,
    size.width * w / 100,
    size.height * (h ?? 0) / 100,
  );

  @override
  bool operator ==(Object other) =>
      other is StoryElementFrame &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);

  @override
  String toString() => 'StoryElementFrame($x, $y, $w, $h)';
}

// Frames of the elements of the free layout slides: set while parsing the feed.
final Expando<StoryElementFrame> _frames = Expando<StoryElementFrame>(
  'StoryElement.frame',
);

/// How an `image` element fills its frame (`fit`, as `object-fit`).
enum StoryImageFit {
  /// Fitted in whole (the default).
  contain,

  /// Fills the frame, cropped.
  cover;

  static StoryImageFit fromWire(Object? value) =>
      value == 'cover' ? cover : contain;
}

/// `image`: a picture over the background of a free layout slide (API v3). Not a link:
/// touches go through it to the slide.
class StoryImageElement extends StoryElement {
  const StoryImageElement({
    required this.src,
    this.fit = StoryImageFit.contain,
    this.borderRadius = 0,
    this.animation,
  });

  /// An http(s) link to the picture.
  final String src;
  final StoryImageFit fit;

  /// Corner radius, px of the 400 canvas, 0–200.
  final double borderRadius;

  /// How the picture appears on its slide; `null` — at once.
  final StoryElementAnimation? animation;

  static const int maxBorderRadius = 200;

  /// The element of [json]; without an http(s) `src` — `null`.
  static StoryImageElement? tryParse(Map<String, dynamic> json) {
    final src = _httpLink(json['src']);
    if (src.isEmpty) return null;
    return StoryImageElement(
      src: src,
      fit: StoryImageFit.fromWire(json['fit']),
      borderRadius: _bounded(
        json['border_radius'],
        0,
        maxBorderRadius,
        0,
      ).toDouble(),
      animation: StoryElementAnimation.fromJson(json),
    );
  }
}
