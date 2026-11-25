import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Нижняя панель экрана: подложка под содержимое хоста — итог корзины с кнопкой.
///
/// Источник: Figma Mobile SDK UI Kit, секция Modal/Template (665:13604).
/// Background/Modal, верхние углы с радиусом Modal (содержимое по ним обрезано), поля 16 и
/// 20, содержимое в ряд с зазором 20 по центру высоты. Панель стоит у нижнего края: безопасную зону под собой
/// закрывает фоном.
class PersonalizationModalBar extends StatelessWidget {
  const PersonalizationModalBar({super.key, required this.children});

  /// Содержимое в ряд. То, что тянется, хост оборачивает в [Expanded].
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PersonalizationModalBarSurface(
    child: Row(spacing: PersonalizationSpacing.gapModal, children: children),
  );
}

/// Подложка нижней панели: фон, углы с обрезкой и поля.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationModalBarSurface extends StatelessWidget {
  const PersonalizationModalBarSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(theme.radius.modal),
      ),
      child: ColoredBox(
        color: theme.colors.backgroundModal,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(
                vertical: PersonalizationSpacing.xl,
                horizontal: PersonalizationSpacing.paddingModal,
              ) +
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: child,
        ),
      ),
    );
  }
}
