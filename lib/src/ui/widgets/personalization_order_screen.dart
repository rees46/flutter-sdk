import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_button.dart';
import '../components/personalization_order_card.dart';
import '../components/personalization_order_product.dart';
import '../components/personalization_order_totals.dart';
import '../components/personalization_page_title.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_order.dart';
import 'personalization_orders_screen.dart';
import 'personalization_showings.dart';

/// Экран деталей заказа кабинета: заголовок «Order #…», шапка со статусом, лента
/// товаров, итоги и закреплённая внизу панель кнопок.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Orders / Order details» —
/// завершённый (686:7267) и текущий (686:7568). Собран из компонентов кита:
/// [PersonalizationPageTitle], шапка карточки заказа (полоса 4 цвета статуса, статус
/// 20/28, доставка 16/20 Text/Hint, через 12), [PersonalizationOrderProduct] (через 4,
/// лента уходит под правый край), [PersonalizationOrderTotalsView] и кнопки
/// [PersonalizationButton] Secondary MD с иконкой. Поля 16, между блоками 16.
///
/// Заказ — готовый [order] (тот, что пришёл в списке [PersonalizationOrdersScreen]):
/// экран ничего не грузит. Заголовок — [titleFormat] с номером
/// ([PersonalizationOrder.number], без него — [PersonalizationOrder.id]) на месте
/// `%s`. Итоги — [PersonalizationOrder.totals] как есть; без них (или пустых) блока
/// нет.
///
/// Кнопки панели — «Repeat» ([onRepeat]), «Return» ([onReturn]), «Cancel» ([onCancel]):
/// каждая рисуется, только если задан её обработчик — что можно сделать с этим заказом,
/// решает хост. Кнопки делят ширину поровну, иконка с подписью — по центру кнопки,
/// подпись, которой тесно, обрезается многоточием; нет ни одной — нет и панели.
/// Содержимое прокручивается над панелью, а панель (или, без неё, низ содержимого) не
/// уходит под нижнюю безопасную зону.
///
/// Нажатие на товар — [onProductClick].
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Показ — как у
/// [PersonalizationOrdersScreen]. Инстанс SDK экрану нужен только для этого: [sdk]
/// явно, иначе [shopId] или единственный зарегистрированный (`REES46.getInstance`), и
/// ищется он только при непустом [screenName]. Без инстанса экран работает и ничего не
/// сообщает.
class PersonalizationOrderScreen extends StatefulWidget {
  const PersonalizationOrderScreen({
    super.key,
    required this.order,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.onProductClick,
    this.onRepeat,
    this.onReturn,
    this.onCancel,
    this.onBack,
    this.titleFormat = defaultTitleFormat,
    this.repeatText = defaultRepeatText,
    this.returnText = defaultReturnText,
    this.cancelText = defaultCancelText,
    this.quantityText = defaultQuantityText,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  final PersonalizationOrder order;

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Нажат товар в ленте.
  final void Function(
    PersonalizationOrder order,
    PersonalizationOrderItem item,
  )?
  onProductClick;

  /// Кнопки панели; `null` — кнопки нет.
  final ValueChanged<PersonalizationOrder>? onRepeat;
  final ValueChanged<PersonalizationOrder>? onReturn;
  final ValueChanged<PersonalizationOrder>? onCancel;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Заголовок: `%s` — номер заказа.
  final String titleFormat;

  final String repeatText;
  final String returnText;
  final String cancelText;

  /// Текст бейджа количества на товаре по числу штук (больше 0): «1 pc», «2 pcs».
  /// Пустая строка — без бейджа.
  final String Function(int quantity) quantityText;

  /// Подпись «назад» для скринридера.
  final String backLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'order';

  static const String defaultTitleFormat = 'Order #%s';
  static const String defaultRepeatText = 'Repeat';
  static const String defaultReturnText = 'Return';
  static const String defaultCancelText = 'Cancel';

  /// Бейдж количества по умолчанию: «1 pc», «2 pcs».
  static String defaultQuantityText(int quantity) =>
      defaultOrderQuantityText(quantity);

  /// Заголовок заказа [order] по [format]: номер, без него — id, на месте `%s`.
  static String titleOf(PersonalizationOrder order, String format) {
    final number = order.number ?? '';
    return format.replaceAll('%s', number.isEmpty ? order.id : number);
  }

  @override
  State<PersonalizationOrderScreen> createState() =>
      _PersonalizationOrderScreenState();
}

class _PersonalizationOrderScreenState extends State<PersonalizationOrderScreen>
    with PersonalizationShowings<PersonalizationOrderScreen> {
  static const String _name = 'PersonalizationOrderScreen';

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  @override
  void didUpdateWidget(PersonalizationOrderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
  }

  /// Каждый показ — попапам v3.
  @override
  void shown({required bool first}) => _reporter.report(
    sdk: widget.sdk,
    shopId: widget.shopId,
    screenName: widget.screenName,
  );

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final panel = _panel(bottom);
    const side = EdgeInsets.symmetric(
      horizontal: PersonalizationSpacing.paddingX,
    );
    final onProductClick = widget.onProductClick;
    final products = orderCardProducts(order, widget.quantityText);
    final totals = order.totals;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: side,
          child: PersonalizationPageTitle(
            title: PersonalizationOrderScreen.titleOf(
              order,
              widget.titleFormat,
            ),
            onBack: widget.onBack,
            backLabel: widget.backLabel,
            iconBuilder: widget.iconBuilder,
          ),
        ),
        const SizedBox(height: PersonalizationSpacing.paddingY),
        Padding(
          padding: side,
          child: PersonalizationOrderStatusHeader(
            title: order.statusText,
            delivery: order.delivery,
            status: order.status,
            hintDelivery: true,
          ),
        ),
        if (products.isNotEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.gapY),
          // От поля экрана и под его правый край.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: side,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: PersonalizationSpacing.sm,
              children: <Widget>[
                for (final (index, product) in products.indexed)
                  PersonalizationOrderProduct(
                    image: product.image,
                    price: product.price,
                    quantityText: product.quantityText,
                    onTap: onProductClick == null
                        ? null
                        : () => onProductClick(order, order.items[index]),
                  ),
              ],
            ),
          ),
        ],
        if (totals != null && !totals.isEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.gapY),
          Padding(
            padding: side,
            child: PersonalizationOrderTotalsView(totals: totals),
          ),
        ],
        SizedBox(
          height:
              PersonalizationSpacing.paddingY + (panel == null ? bottom : 0),
        ),
      ],
    );
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Высота не ограничена (колонка, чужой скролл) — по содержимому.
          if (!constraints.hasBoundedHeight) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[content, ?panel],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: SingleChildScrollView(child: content)),
              ?panel,
            ],
          );
        },
      ),
    );
  }

  /// Кнопки с обработчиками, поровну; ни одной — панели нет.
  Widget? _panel(double bottom) {
    final order = widget.order;
    final buttons = <Widget>[
      for (final (text, icon, handler)
          in <(String, String, ValueChanged<PersonalizationOrder>?)>[
            (
              widget.repeatText,
              PersonalizationIcons.arrowRotateCw,
              widget.onRepeat,
            ),
            (
              widget.returnText,
              PersonalizationIcons.arrowToTopBar,
              widget.onReturn,
            ),
            (
              widget.cancelText,
              PersonalizationIcons.crossLarge,
              widget.onCancel,
            ),
          ])
        if (handler != null)
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              child: PersonalizationButton(
                label: text,
                size: PersonalizationButtonSize.md,
                view: PersonalizationButtonView.secondary,
                iconStart: icon,
                iconBuilder: widget.iconBuilder,
                onPressed: () => handler(order),
              ),
            ),
          ),
    ];
    if (buttons.isEmpty) return null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY,
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY + bottom,
      ),
      child: Row(spacing: PersonalizationSpacing.gapX, children: buttons),
    );
  }
}
