import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../popups_v3/popup_v3_wheel.dart';
import 'css_color.dart';
import 'popup_v3_design.dart';
import 'popup_v3_view.dart';

/// Колесо фортуны (DEV-4955): диск с секторами по часовой стрелке от указателя сверху,
/// кнопка «Крутить» и результат под ней. Состояние — [PopupV3Wheel] показа
/// (`PopupV3Actions.wheel`), оно переживает перерисовку и перемонтирование.
///
/// Пока ждём ответ, диск медленно крутится (оборот за 0,9 с); по ответу — к центру
/// сектора за `wheelSpinDurationMs` с замедлением `cubic-bezier(0.2, 0.8, 0.2, 1)`, как
/// у скрипта сайта. С «Уменьшить движение» диск не крутится, а сразу встаёт на сектор.
class PopupV3WheelView extends StatefulWidget {
  const PopupV3WheelView({super.key, required this.element});

  final PopupV3Element element;

  /// Замедление вращения к сектору.
  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);

  @override
  State<PopupV3WheelView> createState() => _PopupV3WheelViewState();
}

class _PopupV3WheelViewState extends State<PopupV3WheelView>
    with SingleTickerProviderStateMixin {
  /// Поворот диска в градусах по часовой.
  late final AnimationController _rotation = AnimationController.unbounded(
    vsync: this,
  );
  PopupV3Wheel? _wheel;

  /// Нажатие, чей ответ уже показан на диске.
  int _landed = -1;
  bool _idle = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wheel != null) return;
    final scope = PopupV3Scope.of(context);
    final texts = scope.texts;
    final wheel = scope.actions.wheel(
      widget.element.id,
      PopupV3WheelConfig.parse(
        widget.element.style,
        spin: texts.spin,
        error: texts.wheelError,
        noPrizes: texts.wheelNoPrizes,
        formFirst: texts.wheelFormFirst,
      ),
    );
    _wheel = wheel..addListener(_changed);
    // Перемонтирование после ответа: диск сразу на секторе.
    final landing = wheel.landing;
    if (landing != null) {
      _landed = wheel.request;
      final index = landing.index;
      if (index != null) _jump(index);
    }
    _sync();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _sync();
  }

  /// Диск — по фазе колеса.
  void _sync() {
    final wheel = _wheel!;
    final count = wheel.config.sectors.length;
    final landing = wheel.landing;
    if (landing != null && _landed != wheel.request) {
      _landed = wheel.request;
      _idle = false;
      final index = landing.index;
      if (index == null) {
        _rotation.stop();
      } else if (landing.animate && !_reduceMotion) {
        _rotation.animateTo(
          popupV3WheelTarget(_rotation.value, index, count),
          duration: Duration(milliseconds: wheel.config.durationMs),
          curve: PopupV3WheelView.curve,
        );
      } else {
        _jump(index);
      }
      return;
    }
    if (wheel.phase == PopupV3WheelPhase.waiting) {
      if (!_idle && !_reduceMotion) {
        _idle = true;
        _turn();
      }
    } else if (_idle) {
      _idle = false;
      _rotation.stop();
    }
  }

  void _jump(int index) {
    _rotation.stop();
    _rotation.value =
        (_rotation.value / 360).floor() * 360 +
        popupV3WheelAngle(index, _wheel!.config.sectors.length);
  }

  /// Ещё оборот медленного вращения, пока ждём ответ.
  void _turn() {
    if (!mounted || !_idle) return;
    _rotation
        .animateTo(
          _rotation.value + 360,
          duration: popupV3WheelIdleTurn,
          curve: Curves.linear,
        )
        .then((_) => _turn());
  }

  void _press() => _wheel?.press(animate: !_reduceMotion);

  @override
  void dispose() {
    _wheel?.removeListener(_changed);
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = PopupV3Scope.of(context);
    final wheel = _wheel!;
    final config = wheel.config;
    final element = widget.element;
    final box = element.box;
    final border = element.color('wheelBorderColor', '#ffffff');
    final sectors = <({Color color, String label})>[
      for (final sector in config.sectors)
        (
          color: parseCssColor(sector.color) ?? parseCssColor('#f97316')!,
          label: sector.label,
        ),
    ];
    final enabled = wheel.enabled;
    final message = wheel.message;
    final resultStyle = popupV3TextStyle(box, fontWeight: 600);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.hasBoundedWidth
            ? math.min(config.size, constraints.maxWidth)
            : config.size;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox.square(
              dimension: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned.fill(
                    child: Semantics(
                      label: scope.texts.wheel,
                      image: true,
                      child: AnimatedBuilder(
                        animation: _rotation,
                        builder: (context, child) => Transform.rotate(
                          angle: _rotation.value * math.pi / 180,
                          child: child,
                        ),
                        child: CustomPaint(
                          key: const ValueKey<String>('popup-v3-wheel-disc'),
                          painter: _DiscPainter(
                            sectors: sectors,
                            border: border,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -4,
                    left: size / 2 - 10,
                    child: CustomPaint(
                      size: const Size(20, 18),
                      painter: _PointerPainter(
                        element.color('wheelPointerColor', '#111827'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              button: true,
              enabled: enabled,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? _press : null,
                child: Opacity(
                  opacity: enabled ? 1 : 0.6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: element.color('buttonBgColor', '#111827'),
                      borderRadius: BorderRadius.circular(
                        element.number('buttonRadius', 10),
                      ),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: element.number('buttonPaddingX', 18),
                      vertical: element.number('buttonPaddingY', 10),
                    ),
                    child: PopupV3RichText(
                      scope.variables.rich(config.buttonText),
                      textAlign: TextAlign.center,
                      style: popupV3TextStyle(
                        box,
                        fontSize: element.number('buttonFontSize', 14),
                        fontWeight: 600,
                        color: element.color('buttonTextColor', '#ffffff'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (message != null && message.text.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: message.kind == PopupV3WheelMessageKind.result
                    // Приз — витринная переменная: в готовых кусках разметки он
                    // остаётся текстом (`&`, кавычки, `<…>` как есть).
                    ? PopupV3RichText(
                        scope.variables.rich(message.text),
                        textAlign: TextAlign.center,
                        style: resultStyle,
                      )
                    : Text(
                        message.text,
                        textAlign: TextAlign.center,
                        style: resultStyle,
                      ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Диск по пропорциям SVG компилятора (`viewBox 0 0 200 200`): секторы с обводкой цвета
/// `wheelBorderColor`, подписи на 0,62 радиуса (кегль 9, жирный, `#111827`), ступица.
class _DiscPainter extends CustomPainter {
  _DiscPainter({required this.sectors, required this.border});

  final List<({Color color, String label})> sectors;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final scale = size.shortestSide / 200;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final count = sectors.length;
    final step = 2 * math.pi / count;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * scale
      ..color = border;
    for (var index = 0; index < count; index++) {
      final start = index * step - math.pi / 2;
      canvas.drawArc(
        rect,
        start,
        step,
        true,
        Paint()..color = sectors[index].color,
      );
      canvas.drawArc(rect, start, step, true, stroke);
    }
    for (var index = 0; index < count; index++) {
      final label = sectors[index].label;
      if (label.isEmpty) continue;
      final angle = (index * 360 / count + 180 / count - 90) * math.pi / 180;
      final at =
          center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.62;
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: const Color(0xff111827),
            fontSize: 9 * scale,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.shortestSide * 0.36);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(angle + math.pi / 2);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }
    canvas.drawCircle(center, 12 * scale, Paint()..color = border);
  }

  @override
  bool shouldRepaint(_DiscPainter oldDelegate) =>
      oldDelegate.border != border ||
      oldDelegate.sectors.length != sectors.length ||
      !_sameSectors(oldDelegate.sectors);

  bool _sameSectors(List<({Color color, String label})> other) {
    for (var index = 0; index < sectors.length; index++) {
      if (other[index] != sectors[index]) return false;
    }
    return true;
  }
}

/// Указатель — треугольник остриём вниз над диском.
class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) => oldDelegate.color != color;
}
