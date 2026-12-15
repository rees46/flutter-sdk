import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'personalization_heart_badge.dart';
import 'personalization_touch_target.dart';

/// Сердце в правом верхнем углу картинки (в RTL — в левом). Место в раскладке — весь угол:
/// зона касания 44 целиком внутри картинки, сердце стоит в [inset] от её краёв.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationHeartCorner extends StatelessWidget {
  const PersonalizationHeartCorner({
    super.key,
    required this.checked,
    required this.onChanged,
    required this.inset,
    required this.semanticLabel,
    this.size = PersonalizationHeartBadgeSize.md,
  });

  final bool checked;
  final ValueChanged<bool> onChanged;
  final double inset;
  final String semanticLabel;
  final PersonalizationHeartBadgeSize size;

  @override
  Widget build(BuildContext context) {
    final double side = switch (size) {
      PersonalizationHeartBadgeSize.md => 24,
      PersonalizationHeartBadgeSize.lg => 32,
    };
    return Semantics(
      container: true,
      button: true,
      toggled: checked,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!checked),
        child: SizedBox.square(
          dimension: math.max(PersonalizationTouchTarget.size, inset + side),
          child: Align(
            alignment: AlignmentDirectional.topEnd,
            child: Padding(
              padding: EdgeInsetsDirectional.only(top: inset, end: inset),
              // Роль, подпись и состояние — у всего угла.
              child: ExcludeSemantics(
                child: PersonalizationHeartBadge(checked: checked, size: size),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
