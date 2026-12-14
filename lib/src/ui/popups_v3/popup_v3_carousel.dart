import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../popups_v3/popup_v3_values.dart';
import 'popup_v3_design.dart';
import 'popup_v3_view.dart';

/// Карусель попапов v3 (элемент `slide`, DEV-4953; контракт «Карусель»).
///
/// - Стрелки и автопрокрутка идут по кругу; свайп на краях не зацикливается.
/// - Автопрокрутка выключается после первого ручного переключения: свайп, стрелка,
///   точка, «Далее». «Далее» на последнем слайде ничего не делает.
/// - `click` — только ссылка слайда и кнопка-ссылка; навигация событий не шлёт.

/// Слайдов не больше.
const int popupV3CarouselMaxSlides = 12;

/// Свайп листает, если сдвиг больше (и больше вертикального).
const double popupV3CarouselSwipe = 40;

/// Ссылка карусели: только безопасные схемы — без `javascript:`, `data:`, `vbscript:`,
/// `file:` (схема — по строке без управляющих символов и пробелов, как `safe_url`
/// компилятора). http(s), mailto, tel, относительные и схемы приложения остаются.
String? popupV3CarouselLink(String? value) {
  final link = value?.trim() ?? '';
  if (link.isEmpty) return null;
  final compact = link
      .replaceAll(RegExp(r'[\u0000- \u007f]'), '')
      .toLowerCase();
  return RegExp(r'^(javascript|data|vbscript|file):').hasMatch(compact)
      ? null
      : link;
}

/// Действие кнопки слайда.
enum PopupV3SlideAction { link, next, close }

/// Кнопка слайда.
typedef PopupV3SlideButton = ({
  PopupV3SlideAction action,
  String text,
  String? href,
});

/// Слайд карусели.
class PopupV3Slide {
  const PopupV3Slide({
    this.imageUrl,
    this.imageAlt = '',
    this.message = '',
    this.linkHref,
    this.button,
  });

  /// Картинка (http/https) или `null`.
  final String? imageUrl;
  final String imageAlt;

  /// Подпись с разметкой; пусто — без подписи.
  final String message;

  /// Ссылка тапа по слайду (безопасная) или `null`.
  final String? linkHref;
  final PopupV3SlideButton? button;
}

/// Слайды элемента [element]: объекты из `style.slides`, не больше 12, по порядку.
/// Ссылки — с переменными дизайна (платформенные `key_ios` / `key_android`) и только
/// безопасные; кнопка `link` без адреса (`buttonHref`, затем `linkHref`) не выводится.
List<PopupV3Slide> popupV3CarouselSlides(
  PopupV3Element element,
  PopupV3Variables variables,
) {
  final raw = element.style['slides'];
  if (raw is! List) return const <PopupV3Slide>[];
  String? link(Object? value) {
    final text = cssPresent(value);
    return text == null ? null : popupV3CarouselLink(variables.applyLink(text));
  }

  return <PopupV3Slide>[
    for (final slide in raw.whereType<Map<Object?, Object?>>().take(
      popupV3CarouselMaxSlides,
    ))
      () {
        final href = link(slide['linkHref']);
        final text = cssString(slide['buttonText']).trim();
        final action = switch (slide['buttonAction']) {
          'next' => PopupV3SlideAction.next,
          'close' => PopupV3SlideAction.close,
          _ => PopupV3SlideAction.link,
        };
        final buttonHref = action == PopupV3SlideAction.link
            ? link(slide['buttonHref']) ?? href
            : null;
        return PopupV3Slide(
          imageUrl: popupV3ImageUrl(cssPresent(slide['imageUrl']), variables),
          imageAlt: cssString(slide['imageAlt']),
          message: cssString(slide['message']).trim(),
          linkHref: href,
          button:
              text.isEmpty ||
                  (action == PopupV3SlideAction.link && buttonHref == null)
              ? null
              : (action: action, text: text, href: buttonHref),
        );
      }(),
  ];
}

/// Переключение ленты.
sealed class PopupV3CarouselMove {
  const PopupV3CarouselMove();
}

/// Автопрокрутка: следующий по кругу, пока она идёт.
class PopupV3CarouselAuto extends PopupV3CarouselMove {
  const PopupV3CarouselAuto();
}

/// Стрелка: ±1 по кругу.
class PopupV3CarouselArrow extends PopupV3CarouselMove {
  const PopupV3CarouselArrow(this.step);
  final int step;
}

/// Точка: на слайд.
class PopupV3CarouselDot extends PopupV3CarouselMove {
  const PopupV3CarouselDot(this.index);
  final int index;
}

/// Свайп: ±1 без зацикливания.
class PopupV3CarouselSwipeMove extends PopupV3CarouselMove {
  const PopupV3CarouselSwipeMove(this.step);
  final int step;
}

/// «Далее»: следующий, на последнем — ничего.
class PopupV3CarouselNext extends PopupV3CarouselMove {
  const PopupV3CarouselNext();
}

/// Состояние ленты: текущий слайд и идёт ли автопрокрутка.
typedef PopupV3CarouselState = ({int index, bool autoplay});

/// Начало: первый слайд, автопрокрутка — если включена и слайдов два и больше.
PopupV3CarouselState popupV3CarouselInitial(bool autoplay, int count) =>
    (index: 0, autoplay: autoplay && count > 1);

/// Ход [move] ленты из [count] слайдов. Всё, кроме автопрокрутки, — ручное и
/// выключает её.
PopupV3CarouselState popupV3CarouselReduce(
  PopupV3CarouselState state,
  PopupV3CarouselMove move,
  int count,
) {
  if (count < 1) return state;
  int wrap(int index) => ((index % count) + count) % count;
  switch (move) {
    case PopupV3CarouselAuto():
      return state.autoplay
          ? (index: wrap(state.index + 1), autoplay: true)
          : state;
    case PopupV3CarouselArrow(:final step):
      return (index: wrap(state.index + (step < 0 ? -1 : 1)), autoplay: false);
    case PopupV3CarouselDot(:final index):
      return (index: index.clamp(0, count - 1), autoplay: false);
    case PopupV3CarouselSwipeMove(:final step):
      final index = state.index + (step < 0 ? -1 : 1);
      return index < 0 || index >= count
          ? state
          : (index: index, autoplay: false);
    case PopupV3CarouselNext():
      return state.index < count - 1
          ? (index: state.index + 1, autoplay: false)
          : state;
  }
}

/// Свайп по ленте: `1` — к следующему (влево), `-1` — к предыдущему, `0` — не листает.
int popupV3CarouselSwipeStep(double dx, double dy) {
  if (dx.abs() <= popupV3CarouselSwipe || dx.abs() < dy.abs()) return 0;
  return dx < 0 ? 1 : -1;
}

/// Лента карусели: слайды высотой `slideHeight`, стрелки по бокам, точки снизу,
/// кнопка у нижнего края слайда. Лента не идёт за пальцем, листается по отпусканию,
/// как на сайте; с «Уменьшить движение» — без анимации. Справа налево (RTL) лента
/// зеркальна: первый слайд у правого края, следующий приходит слева, свайп вправо —
/// к следующему, «назад» — справа.
class PopupV3Carousel extends StatefulWidget {
  const PopupV3Carousel({super.key, required this.element});

  final PopupV3Element element;

  @override
  State<PopupV3Carousel> createState() => _PopupV3CarouselState();
}

class _PopupV3CarouselState extends State<PopupV3Carousel> {
  late List<PopupV3Slide> _slides;
  late PopupV3CarouselState _state;
  Timer? _timer;
  bool _ready = false;
  Offset? _dragStart;
  Offset _dragAt = Offset.zero;

  PopupV3Element get _element => widget.element;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slides = popupV3CarouselSlides(
      _element,
      PopupV3Scope.of(context).variables,
    );
    if (_ready) return;
    _ready = true;
    _state = popupV3CarouselInitial(_flag('slideAutoplay'), _slides.length);
    if (_state.autoplay) {
      final interval = math.max(1000, _element.number('slideIntervalMs', 4000));
      _timer = Timer.periodic(
        Duration(milliseconds: interval.round()),
        (_) => _go(const PopupV3CarouselAuto()),
      );
    }
  }

  void _go(PopupV3CarouselMove move) {
    if (!mounted) return;
    final next = popupV3CarouselReduce(_state, move, _slides.length);
    if (!next.autoplay) {
      _timer?.cancel();
      _timer = null;
    }
    if (next != _state) setState(() => _state = next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Флаг с умолчанием «да»: выключает только `false`.
  bool _flag(String key) => cssBool(_element.value(key)) != false;

  @override
  Widget build(BuildContext context) {
    final scope = PopupV3Scope.of(context);
    final element = _element;
    final count = _slides.length;
    final height = math.max(80.0, element.number('slideHeight', 220));
    final background = element.color('bgColor', '#0f172a');
    final textColor = element.color('textColor', '#ffffff');
    final radius = math.max(0.0, element.number('borderRadius', 12));
    final borderWidth = math.max(0.0, element.number('borderWidth', 0));
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final index = _state.index.clamp(0, math.max(0, count - 1));
    final arrows = count > 1 && _flag('slideShowArrows');
    final dots = count > 1 && _flag('slideShowDots');
    final track = SizedBox(
      height: height,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (details) =>
                  _dragStart = _dragAt = details.globalPosition,
              onHorizontalDragUpdate: (details) =>
                  _dragAt = details.globalPosition,
              onHorizontalDragEnd: (_) {
                final start = _dragStart;
                _dragStart = null;
                if (start == null) return;
                final delta = _dragAt - start;
                // Справа налево следующий слайд лежит слева: к нему — свайп вправо.
                final step = popupV3CarouselSwipeStep(
                  rtl ? -delta.dx : delta.dx,
                  delta.dy,
                );
                if (step != 0) _go(PopupV3CarouselSwipeMove(step));
              },
              child: Stack(
                children: <Widget>[
                  AnimatedPositionedDirectional(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 320),
                    curve: Curves.ease,
                    // Ряд слайдов идёт от начала строки: справа налево первый — справа.
                    start: -index * width,
                    top: 0,
                    bottom: 0,
                    width: width * count,
                    child: Row(
                      children: <Widget>[
                        for (final (i, slide) in _slides.indexed)
                          SizedBox(
                            width: width,
                            child: ExcludeSemantics(
                              excluding: i != index,
                              child: _slide(
                                scope,
                                slide,
                                background,
                                textColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (arrows) ...<Widget>[
                    _arrow(
                      rtl ? '›' : '‹',
                      scope.texts.previous,
                      start: 8,
                      onTap: () => _go(const PopupV3CarouselArrow(-1)),
                    ),
                    _arrow(
                      rtl ? '‹' : '›',
                      scope.texts.next,
                      end: 8,
                      onTap: () => _go(const PopupV3CarouselArrow(1)),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        border: borderWidth > 0
            ? Border.all(
                color: element.color('borderColor', '#e2e8f0'),
                width: borderWidth,
              )
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          track,
          if (dots)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (var i = 0; i < count; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      selected: i == index,
                      label: '${scope.texts.slide} ${i + 1}',
                      child: GestureDetector(
                        key: ValueKey<String>('popup-v3-carousel-dot-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _go(PopupV3CarouselDot(i)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: AnimatedContainer(
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            width: i == index ? 16 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == index
                                  ? textColor
                                  : const Color(0x73ffffff),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Стрелка у начала ([start]) или конца ([end]) строки.
  Widget _arrow(
    String glyph,
    String label, {
    double? start,
    double? end,
    required VoidCallback onTap,
  }) => PositionedDirectional(
    start: start,
    end: end,
    top: 0,
    bottom: 0,
    child: Center(
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x8c0f172a),
              borderRadius: BorderRadius.circular(999),
            ),
            child: ExcludeSemantics(
              child: Text(
                glyph,
                style: const TextStyle(
                  color: Color(0xffffffff),
                  fontSize: 18,
                  height: 1,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _slide(
    PopupV3Scope scope,
    PopupV3Slide slide,
    Color background,
    Color textColor,
  ) {
    final element = _element;
    final box = element.box;
    final image = slide.imageUrl;
    final button = slide.button;
    final spans = scope.variables.rich(slide.message);
    final style = popupV3TextStyle(
      box,
      color: textColor,
      fontSize: cssNum(
        element.value('messageFontSize'),
        element.number('fontSize', 16),
      ),
      fontWeight: cssNum(
        element.value('messageFontWeight'),
        element.number('fontWeight', 600),
      ),
      height: element.number('lineHeight', 1.35),
    );
    final align = switch (element.value('messageAlign')) {
      'left' => TextAlign.left,
      'right' => TextAlign.right,
      _ => TextAlign.center,
    };
    final caption = spans.isEmpty
        ? null
        : PopupV3RichText(spans, style: style, textAlign: align);
    final bottom = button == null ? 0.0 : 56.0;
    Widget content = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(color: background),
        if (image != null)
          Image.network(
            image,
            fit: element.imageFit,
            semanticLabel: slide.imageAlt.isEmpty
                ? scope.texts.image
                : slide.imageAlt,
            errorBuilder: (context, error, _) => const SizedBox.shrink(),
          ),
        if (caption != null && image != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0x00000000), Color(0x8c000000)],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + bottom),
                child: caption,
              ),
            ),
          )
        else if (caption != null)
          Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottom),
            child: Center(child: caption),
          ),
      ],
    );
    final link = slide.linkHref;
    if (link != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => scope.openLink(link),
        child: content,
      );
    }
    if (button == null) return content;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        content,
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Center(
            child: Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _press(scope, button),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: element.color('slideButtonBgColor', '#ffffff'),
                    borderRadius: BorderRadius.circular(
                      element.number('slideButtonRadius', 10),
                    ),
                  ),
                  child: PopupV3RichText(
                    scope.variables.rich(button.text),
                    textAlign: TextAlign.center,
                    style: popupV3TextStyle(
                      box,
                      color: element.color('slideButtonTextColor', '#0f172a'),
                      fontSize: 14,
                      fontWeight: 600,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _press(PopupV3Scope scope, PopupV3SlideButton button) {
    switch (button.action) {
      case PopupV3SlideAction.next:
        _go(const PopupV3CarouselNext());
      case PopupV3SlideAction.close:
        _timer?.cancel();
        scope.onClose();
      case PopupV3SlideAction.link:
        scope.openLink(button.href!);
    }
  }
}
