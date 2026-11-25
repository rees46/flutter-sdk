import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_button.dart';
import 'personalization_checkbox.dart';
import 'personalization_icon_button.dart';
import 'personalization_input_field.dart';
import 'personalization_product_image.dart';
import 'personalization_touch_target.dart';
import 'personalization_wrap_row.dart';

/// Товар корзины: картинка с отметкой, цены и название, под ними избранное, удаление,
/// количество и кнопка.
///
/// Источник: Figma Mobile SDK UI Kit, фрейм Card/Shopping cart (657:12418).
/// Картинка 120 с радиусом Button SM, зазоры 4; старая цена не зачёркнута. Часть без своего
/// колбэка не рисуется; поле количества остаётся, но без [onQuantityChanged] недоступно.
/// Нижняя строка не сжимается: не влезает — переносится на вторую.
///
/// Всё, что меняется, держит хост: отметку, избранное и количество карточка рисует такими,
/// какими их дали.
class PersonalizationCartItem extends StatelessWidget {
  const PersonalizationCartItem({
    super.key,
    this.image,
    required this.price,
    this.oldPrice,
    required this.name,
    this.selected = false,
    this.onSelectedChanged,
    this.isFavorite = false,
    this.onFavoriteChanged,
    this.onRemove,
    this.quantity = 1,
    this.minQuantity = 1,
    this.maxQuantity,
    this.quantityEnabled = true,
    this.onQuantityChanged,
    this.actionText,
    this.onAction,
    this.onTap,
    this.favoriteLabel = 'Favorites',
    this.removeLabel = 'Remove',
    this.quantityLabel = 'Quantity',
    this.decreaseLabel = 'Decrease',
    this.increaseLabel = 'Increase',
    this.iconBuilder,
  });

  final ImageProvider? image;
  final String price;

  /// Старая цена. `null` — без неё.
  final String? oldPrice;

  /// Название, не длиннее четырёх строк.
  final String name;

  /// Отмечен ли товар. Отметка рисуется с [onSelectedChanged].
  final bool selected;
  final ValueChanged<bool>? onSelectedChanged;

  /// В избранном ли товар. Сердце рисуется с [onFavoriteChanged].
  final bool isFavorite;
  final ValueChanged<bool>? onFavoriteChanged;

  /// Удаление из корзины. `null` — без кнопки.
  final VoidCallback? onRemove;

  final int quantity;
  final int minQuantity;

  /// `null` — без верхней границы.
  final int? maxQuantity;
  final bool quantityEnabled;

  /// Выбрано другое количество. `null` — поле недоступно.
  final ValueChanged<int>? onQuantityChanged;

  /// Кнопка справа внизу; рисуется с [onAction].
  final String? actionText;
  final VoidCallback? onAction;

  /// Нажатие на картинку, цены и название.
  final VoidCallback? onTap;

  /// Подписи для скринридера. Отметка читается с названием товара.
  final String favoriteLabel;
  final String removeLabel;
  final String quantityLabel;
  final String decreaseLabel;
  final String increaseLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  static const double _imageSide = 120;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.sm,
      children: <Widget>[_top(context, theme), _bottom(context, theme)],
    );
  }

  Widget _top(BuildContext context, PersonalizationTheme theme) {
    final colors = theme.colors;
    TextStyle style(
      double fontSize,
      double lineHeight,
      FontWeight weight,
      Color color, {
      double letterSpacing = 0,
    }) => TextStyle(
      fontSize: fontSize,
      height: lineHeight / fontSize,
      letterSpacing: letterSpacing,
      fontWeight: weight,
      fontFamily: theme.fontFamily.familyFor(weight),
      package: theme.fontFamily.package,
      color: color,
    );
    final oldPrice = this.oldPrice;
    final onSelectedChanged = this.onSelectedChanged;

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PersonalizationSpacing.lg,
      children: <Widget>[
        SizedBox.square(
          dimension: _imageSide,
          child: Stack(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(theme.radius.buttonSm),
                child: PersonalizationProductImage(image: image),
              ),
              if (onSelectedChanged != null)
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  child: _CheckboxCorner(
                    selected: selected,
                    onChanged: onSelectedChanged,
                    semanticLabel: name,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ConstrainedBox(
            // Пустое место под названием тоже нажимается.
            constraints: const BoxConstraints(minHeight: _imageSide),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: PersonalizationSpacing.sm,
              children: <Widget>[
                PersonalizationWrapRow(
                  horizontalGap: PersonalizationSpacing.sm,
                  verticalGap: 0,
                  alignBaseline: true,
                  textDirection: Directionality.of(context),
                  children: <Widget>[
                    Text(
                      price,
                      style: style(16, 24, FontWeight.w600, colors.textPrimary),
                    ),
                    if (oldPrice != null)
                      Text(
                        oldPrice,
                        style: style(
                          14,
                          20,
                          FontWeight.w400,
                          colors.textHint,
                          letterSpacing: 0.05,
                        ),
                      ),
                  ],
                ),
                Text(
                  name,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: style(
                    14,
                    20,
                    FontWeight.w400,
                    colors.textPrimary,
                    letterSpacing: 0.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: row,
      ),
    );
  }

  Widget _bottom(BuildContext context, PersonalizationTheme theme) {
    final colors = theme.colors;
    final onFavoriteChanged = this.onFavoriteChanged;
    final actionText = this.actionText;
    final enabled = quantityEnabled && onQuantityChanged != null;

    Widget button(
      String icon,
      Color color,
      String label,
      VoidCallback onPressed, {
      bool? toggled,
    }) => PersonalizationIconButton(
      icon: icon,
      label: label,
      color: color,
      toggled: toggled,
      buttonSize: PersonalizationButtonSize.sm,
      onPressed: onPressed,
      iconBuilder: iconBuilder,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: PersonalizationWrapRow(
        horizontalGap: PersonalizationSpacing.lg,
        verticalGap: PersonalizationSpacing.md,
        pinEnd: true,
        textDirection: Directionality.of(context),
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: PersonalizationSpacing.md,
            children: <Widget>[
              if (onFavoriteChanged != null)
                button(
                  isFavorite
                      ? PersonalizationIcons.heartFill
                      : PersonalizationIcons.heart,
                  isFavorite ? colors.semanticDanger : colors.textSecondary,
                  favoriteLabel,
                  () => onFavoriteChanged(!isFavorite),
                  toggled: isFavorite,
                ),
              if (onRemove != null)
                button(
                  PersonalizationIcons.trashCanAlt,
                  colors.textSecondary,
                  removeLabel,
                  onRemove!,
                ),
            ],
          ),
          Wrap(
            spacing: PersonalizationSpacing.xl,
            runSpacing: PersonalizationSpacing.md,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Semantics(
                container: true,
                explicitChildNodes: true,
                label: quantityLabel,
                child: SizedBox(
                  // Место числа растёт вместе с системным шрифтом.
                  width: 72 + MediaQuery.textScalerOf(context).scale(38),
                  child: _Quantity(
                    value: quantity,
                    min: minQuantity,
                    max: maxQuantity,
                    onChanged: enabled ? onQuantityChanged : null,
                    decreaseLabel: decreaseLabel,
                    increaseLabel: increaseLabel,
                    iconBuilder: iconBuilder,
                  ),
                ),
              ),
              if (actionText != null && onAction != null)
                Semantics(
                  container: true,
                  button: true,
                  child: PersonalizationButton(
                    label: actionText,
                    size: PersonalizationButtonSize.sm,
                    view: PersonalizationButtonView.secondary,
                    onPressed: onAction,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Отметка в углу картинки на плашке цвета экрана. Нажимается угол 44, а не плашка 24.
class _CheckboxCorner extends StatelessWidget {
  const _CheckboxCorner({
    required this.selected,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool selected;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    return Semantics(
      container: true,
      checked: selected,
      enabled: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!selected),
        child: SizedBox.square(
          dimension: PersonalizationTouchTarget.size,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colors.brandBackground,
                borderRadius: BorderRadiusDirectional.only(
                  bottomEnd: Radius.circular(theme.radius.md),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 4, bottom: 4),
                child: PersonalizationCheckbox(
                  state: selected
                      ? PersonalizationCheckboxState.checked
                      : PersonalizationCheckboxState.unchecked,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Количество: поле Number SM, в котором стоит число хоста.
class _Quantity extends StatefulWidget {
  const _Quantity({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.decreaseLabel,
    required this.increaseLabel,
    required this.iconBuilder,
  });

  final int value;
  final int min;
  final int? max;
  final ValueChanged<int>? onChanged;
  final String decreaseLabel;
  final String increaseLabel;
  final PersonalizationIconBuilder? iconBuilder;

  @override
  State<_Quantity> createState() => _QuantityState();
}

class _QuantityState extends State<_Quantity> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );

  @override
  void didUpdateWidget(_Quantity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync() {
    if (int.tryParse(_controller.text) == widget.value) return;
    _controller.text = '${widget.value}';
  }

  void _changed(num value) {
    widget.onChanged?.call(value.toInt());
    // Хост оставил своё число — поле возвращается к нему.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    // Ввод закончен, а числа в поле нет — в нём снова число хоста.
    onFocusChange: (focused) {
      if (!focused) _sync();
    },
    child: PersonalizationInputField(
      type: PersonalizationInputFieldType.number,
      size: PersonalizationInputFieldSize.sm,
      controller: _controller,
      min: widget.min,
      max: widget.max,
      enabled: widget.onChanged != null,
      onNumberChanged: _changed,
      decreaseLabel: widget.decreaseLabel,
      increaseLabel: widget.increaseLabel,
      iconBuilder: widget.iconBuilder,
    ),
  );
}
