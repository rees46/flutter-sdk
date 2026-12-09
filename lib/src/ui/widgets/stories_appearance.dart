import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../stories/stories_response.dart';
import 'stories_support.dart';

/// Цвет слоя затемнения слайда (`overlay`, как `overlayColor` веба): `color` (`#RGB`,
/// `#RRGGBB`, иначе чёрный) с непрозрачностью `opacity / 100`; нет затемнения — `null`.
Color? storySlideOverlayColor(StorySlide slide) {
  final overlay = slide.overlay;
  if (overlay == null || overlay.opacity <= 0) return null;
  final color = parseStoryColor(overlay.color) ?? const Color(0xFF000000);
  return color.withValues(alpha: overlay.opacity.clamp(0, 100) / 100);
}

/// Доля анимации появления [animation] через [elapsed] от старта слайда, 0…1, уже по
/// кривой ease-out: до конца задержки — 0, после конца — 1.
double storyAppearProgress(StoryElementAnimation animation, Duration elapsed) {
  final local = elapsed - animation.delay;
  if (local <= Duration.zero) return 0;
  final duration = animation.duration;
  if (duration <= Duration.zero || local >= duration) return 1;
  return Curves.easeOut.transform(
    local.inMicroseconds / duration.inMicroseconds,
  );
}

/// Элемент слайда — текстовый блок, кнопка, карточка опроса — с анимацией появления
/// ([StoryElementAnimation], как `stories-appearance` веба): из начального состояния вида
/// в своё место, непрозрачность 0 → 1. Время — [clock], время слайда: идёт со старта
/// слайда (после загрузки фона) и стоит на его паузе (удержание, шторка товаров, опрос),
/// с каждым заходом — с нуля. Нет часов (соседняя страница) — начальное состояние.
///
/// Пока анимация не началась, элемент невидим и не нажимается. Без анимации или при
/// системной настройке «уменьшить движение» ([MediaQueryData.disableAnimations]) — сразу
/// на месте. Дерево одно и то же во всех состояниях: состояние элемента (поле опроса) не
/// теряется.
class StoryAppear extends StatelessWidget {
  const StoryAppear({
    super.key,
    required this.animation,
    required this.clock,
    required this.child,
  });

  final StoryElementAnimation? animation;
  final ValueListenable<Duration>? clock;
  final Widget child;

  static const ValueListenable<Duration> _stopped = _StoppedClock();

  @override
  Widget build(BuildContext context) {
    final animation = this.animation;
    if (animation == null ||
        MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return child;
    }
    return ValueListenableBuilder<Duration>(
      valueListenable: clock ?? _stopped,
      child: child,
      builder: (context, elapsed, child) {
        final t = storyAppearProgress(animation, elapsed);
        final left = 1 - t;
        const shift = StoryElementAnimation.shift;
        final offset = switch (animation.type) {
          StoryAnimationType.slideUp => Offset(0, shift * left),
          StoryAnimationType.slideDown => Offset(0, -shift * left),
          StoryAnimationType.slideLeft => Offset(shift * left, 0),
          StoryAnimationType.slideRight => Offset(-shift * left, 0),
          _ => Offset.zero,
        };
        final scale = animation.type == StoryAnimationType.zoom
            ? StoryElementAnimation.zoomFrom +
                  (1 - StoryElementAnimation.zoomFrom) * t
            : 1.0;
        return IgnorePointer(
          ignoring: t <= 0,
          child: Opacity(
            opacity: t,
            child: Transform.translate(
              offset: offset,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
    );
  }
}

class _StoppedClock implements ValueListenable<Duration> {
  const _StoppedClock();

  @override
  Duration get value => Duration.zero;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
