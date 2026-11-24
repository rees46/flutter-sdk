import 'dart:math' as math;
import 'dart:ui' show clampDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Зона касания не меньше [size] по каждой стороне вокруг контрола, который в макете
/// нарисован мельче. Место в раскладке и вид не меняются.
///
/// Касание рядом с контролом приходит в ближайшую его точку. Дальше границ родителя зона
/// не выходит: касание за ними до неё не доходит. Для скринридера контрол — один узел
/// с той же увеличенной областью, подписи и действия внутри сливаются в него.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationTouchTarget extends SingleChildRenderObjectWidget {
  const PersonalizationTouchTarget({
    super.key,
    this.enabled = true,
    required Widget super.child,
  });

  static const double size = 44;

  /// `false` — контрол не нажимается: зона остаётся по его размеру.
  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchTarget(enabled);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTouchTarget).enabled = enabled;
}

class _RenderTouchTarget extends RenderProxyBox {
  _RenderTouchTarget(this._enabled);

  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    markNeedsSemanticsUpdate();
  }

  Rect get _target => _enabled
      ? Rect.fromCenter(
          center: size.center(Offset.zero),
          width: math.max(size.width, PersonalizationTouchTarget.size),
          height: math.max(size.height, PersonalizationTouchTarget.size),
        )
      : Offset.zero & size;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.isEmpty || !_target.contains(position)) return false;
    final nearest = Offset(
      // Правый и нижний края в коробку не входят.
      clampDouble(position.dx, 0, size.width - 0.01),
      clampDouble(position.dy, 0, size.height - 0.01),
    );
    return result.addWithPaintOffset(
      offset: position - nearest,
      position: position,
      hitTest: (result, position) => super.hitTest(result, position: position),
    );
  }

  @override
  Rect get semanticBounds => _target;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }
}
