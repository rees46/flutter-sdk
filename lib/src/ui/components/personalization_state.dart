import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_button.dart';

/// Вид состояния: цвет иконки — Neutral Subtle или Semantic/Success.
enum PersonalizationStateView { neutral, success }

/// Состояние экрана: иконка, заголовок, сообщение и кнопка. Пустая корзина, «заказ
/// оформлен», «ничего не найдено».
///
/// Источник: Figma Mobile SDK UI Kit, фрейм State (657:12298).
/// Поля 16 сверху и по бокам и 64 снизу, до кнопки 24, внутри 8; всё по центру. Любая
/// часть необязательна. Состояние из одной строки текста — `PersonalizationEmptyState`.
class PersonalizationState extends StatelessWidget {
  const PersonalizationState({
    super.key,
    this.icon,
    this.view = PersonalizationStateView.neutral,
    this.title,
    this.message,
    this.actionText,
    this.onAction,
    this.iconBuilder,
  });

  /// Ассет иконки, см. `PersonalizationIcons`.
  final String? icon;
  final PersonalizationStateView view;
  final String? title;
  final String? message;

  /// Подпись кнопки. `null` — без кнопки.
  final String? actionText;
  final VoidCallback? onAction;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double _iconSize = 80;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final icon = this.icon;
    final title = this.title;
    final message = this.message;
    final actionText = this.actionText;

    final texts = <Widget>[
      if (icon != null)
        SizedBox.square(
          dimension: _iconSize,
          child: iconBuilder?.call(context, icon, _iconSize, switch (view) {
            PersonalizationStateView.neutral => colors.neutralSubtle,
            PersonalizationStateView.success => colors.semanticSuccess,
          }),
        ),
      if (title != null)
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            height: 36 / 24,
            letterSpacing: 0,
            fontWeight: FontWeight.w600,
            fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
            package: theme.fontFamily.package,
            color: colors.textPrimary,
          ),
        ),
      if (message != null)
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            height: 28 / 18,
            letterSpacing: 0,
            fontWeight: FontWeight.w400,
            fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
            package: theme.fontFamily.package,
            color: colors.textSecondary,
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(
        left: PersonalizationSpacing.paddingX,
        right: PersonalizationSpacing.paddingX,
        top: PersonalizationSpacing.paddingY,
        bottom: PersonalizationSpacing.xl7,
      ),
      // Дана высота — состояние по её центру, не дана — по содержимому.
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: PersonalizationSpacing.xl3,
          children: <Widget>[
            if (texts.isNotEmpty)
              Column(
                mainAxisSize: MainAxisSize.min,
                spacing: PersonalizationSpacing.md,
                children: texts,
              ),
            if (actionText != null)
              PersonalizationButton(
                label: actionText,
                size: PersonalizationButtonSize.md,
                onPressed: onAction,
              ),
          ],
        ),
      ),
    );
  }
}
