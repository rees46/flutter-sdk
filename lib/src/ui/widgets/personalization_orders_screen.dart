import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_button.dart';
import '../components/personalization_button_group.dart';
import '../components/personalization_empty_state.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_order_card.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_state.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_order.dart';
import 'personalization_showings.dart';

/// Экран заказов кабинета: заголовок страницы, вкладки «Current» / «Finished» и карточки
/// заказов ([PersonalizationOrderCard]).
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Orders / Current»
/// (672:20183), «… / Finished» (667:16275) и «… / No orders» (651:8254). Собран из
/// компонентов кита: [PersonalizationPageTitle], [PersonalizationButtonGroup] (Secondary
/// MD, текст, на всю ширину), [PersonalizationOrderCard], [PersonalizationState],
/// [PersonalizationEmptyState] (ошибка), [PersonalizationLoader]. Заголовок
/// прокручивается вместе с экраном; низ ленты не уходит под нижнюю безопасную зону.
///
/// Заказы даёт хост: [loader]. История заказов API (`orders/by_user`) требует секрет
/// магазина, а кит его не хранит и не шлёт, — хост берёт заказы у своего бэкенда (или
/// у SDK, `sdk.profile.getOrders`, если секрет у него есть) и отдаёт их уже
/// отформатированными: даты, статусы словами, способ получения кит не переводит.
/// [loader] зовётся на каждом показе экрана — первом и после возврата со страницы,
/// открытой поверх (статусы меняются). Пока идёт первая загрузка — загрузчик по центру;
/// её ошибка — [errorText] с кнопкой [retryText] и [onError]. Повторная загрузка
/// список на экране не прячет; её ошибка — только [onError], список остаётся; повторной
/// она бывает только после ответа [loader]. Без [loader] загружать нечего: экран не
/// говорит «заказов нет», а показывает загрузчик, пока ничего не загружено (загруженное
/// остаётся). [loader], заданный экрану, который уже на экране и ничего не загрузил
/// (до того его не было), сразу запускает загрузку — хост часто задаёт его позже; это
/// первая загрузка: загрузчик, а при ошибке — [errorText] с [retryText]. Ответ
/// загрузки, которую обогнала следующая, отбрасывается. [loader] не зовётся посреди
/// сборки (экран вставлен или перестроен с ним): только после неё, так что он может
/// менять состояние хоста (`setState`, `notifyListeners`) и до первого `await`.
///
/// Заказы раскладываются по вкладкам по [PersonalizationOrder.finished], порядок — как
/// отдал хост. Вкладка по умолчанию — «Current»; если текущих нет, а завершённые есть, —
/// «Finished». Пока покупатель сам не нажал вкладку, она выбирается так заново на каждой
/// загрузке; нажатая остаётся при обновлениях списка. Пустая вкладка (в
/// другой заказы есть) — короткий текст [noCurrentText] / [noFinishedText] по центру
/// места под вкладками, LG Default Text/Hint, без иконки и кнопки. Заказов нет совсем —
/// без вкладок: сумки, [emptyText] и кнопка [startShoppingText] (только с
/// [onStartShopping]).
///
/// Нажатие на карточку — [onOrderClick] (детали заказа — [PersonalizationOrderScreen]
/// хоста), на товар — [onProductClick], кнопка карточки
/// ([PersonalizationOrder.actionText]) — [onOrderAction]; без обработчика кнопки нет.
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Показ — экран снова
/// виден после любой непрозрачной страницы (`MaterialPageRoute`, `PageRouteBuilder`,
/// `fullscreenDialog`, страница корневого навигатора); закрытый диалог или шит — не
/// показ, жест «назад», отпущенный на полпути, — тоже. Его маршрут поэтому не называют
/// кодом экрана для `PersonalizationScreenObserver`, иначе экран будет сообщён дважды.
/// Инстанс SDK экрану нужен только для этого: [sdk] явно, иначе [shopId] или
/// единственный зарегистрированный (`REES46.getInstance`), и ищется он только при
/// непустом [screenName]. Без инстанса экран работает и ничего не сообщает.
class PersonalizationOrdersScreen extends StatefulWidget {
  const PersonalizationOrdersScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.loader,
    this.onOrderClick,
    this.onProductClick,
    this.onOrderAction,
    this.onStartShopping,
    this.onBack,
    this.onError,
    this.titleText = defaultTitleText,
    this.currentText = defaultCurrentText,
    this.finishedText = defaultFinishedText,
    this.noCurrentText = defaultNoCurrentText,
    this.noFinishedText = defaultNoFinishedText,
    this.emptyText = defaultEmptyText,
    this.startShoppingText = defaultStartShoppingText,
    this.errorText = defaultErrorText,
    this.retryText = defaultRetryText,
    this.quantityText = defaultQuantityText,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Заказы покупателя от хоста; зовётся на каждом показе. `null` — загружать нечего:
  /// пока ничего не загружено, на экране загрузчик.
  final Future<List<PersonalizationOrder>> Function()? loader;

  /// Нажата карточка заказа.
  final ValueChanged<PersonalizationOrder>? onOrderClick;

  /// Нажат товар в ленте карточки.
  final void Function(
    PersonalizationOrder order,
    PersonalizationOrderItem item,
  )?
  onProductClick;

  /// Нажата кнопка карточки ([PersonalizationOrder.actionText], «Rate products»).
  final ValueChanged<PersonalizationOrder>? onOrderAction;

  /// Кнопка [startShoppingText] под «заказов нет»; `null` — без кнопки.
  final VoidCallback? onStartShopping;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Не удалась загрузка [loader].
  final ValueChanged<Object>? onError;

  final String titleText;

  /// Вкладки.
  final String currentText;
  final String finishedText;

  /// Пустая вкладка, когда в другой заказы есть.
  final String noCurrentText;
  final String noFinishedText;

  /// Заказов нет совсем, и кнопка под этим.
  final String emptyText;
  final String startShoppingText;

  /// Текст вместо списка, когда первая загрузка не удалась, и кнопка повтора под ним.
  final String errorText;
  final String retryText;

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
  static const String defaultScreenName = 'orders';

  static const String defaultTitleText = 'Orders';
  static const String defaultCurrentText = 'Current';
  static const String defaultFinishedText = 'Finished';
  static const String defaultNoCurrentText = 'No current orders';
  static const String defaultNoFinishedText = 'No finished orders';
  static const String defaultEmptyText = "You haven't ordered anything yet.";
  static const String defaultStartShoppingText = 'Place an order';
  static const String defaultErrorText = 'Could not load the orders.';
  static const String defaultRetryText = 'Retry';

  /// Бейдж количества по умолчанию: «1 pc», «2 pcs».
  static String defaultQuantityText(int quantity) =>
      defaultOrderQuantityText(quantity);

  @override
  State<PersonalizationOrdersScreen> createState() =>
      _PersonalizationOrdersScreenState();
}

class _PersonalizationOrdersScreenState
    extends State<PersonalizationOrdersScreen>
    with PersonalizationShowings<PersonalizationOrdersScreen> {
  static const String _name = 'PersonalizationOrdersScreen';

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  /// Заказы последней удачной загрузки [PersonalizationOrdersScreen.loader]; `null` —
  /// ещё ни одной.
  List<PersonalizationOrder>? _orders;

  /// Ошибка загрузки, пока списка нет.
  Object? _error;
  bool _loading = false;

  /// Номер загрузки: ответ обогнанной загрузки отбрасывается.
  int _loads = 0;

  /// Открыта вкладка «Finished».
  bool _finishedTab = false;

  /// Вкладку нажал покупатель: дальше открыта она, а не вкладка по умолчанию.
  bool _tabChosen = false;

  /// Была удачная загрузка [PersonalizationOrdersScreen.loader].
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load(inBuild: true);
  }

  @override
  void didUpdateWidget(PersonalizationOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
    // Загрузчик пришёл, когда экран уже стоит, а загружено ничего не было: грузим
    // сразу, не дожидаясь следующего показа.
    if (oldWidget.loader == null && widget.loader != null && !_loaded) {
      _load(inBuild: true);
    }
  }

  /// Показ: попапам v3; повторный — и новая загрузка (первая ушла со сборкой).
  @override
  void shown({required bool first}) {
    _reporter.report(
      sdk: widget.sdk,
      shopId: widget.shopId,
      screenName: widget.screenName,
    );
    if (!first) _load();
  }

  /// Новая загрузка; [inBuild] — из [initState] или [didUpdateWidget], где сборка и так
  /// следует и `setState` не нужен.
  void _load({bool inBuild = false}) {
    final load = ++_loads;
    final loader = widget.loader;
    void update(VoidCallback change) => inBuild ? change() : setState(change);
    if (loader == null) {
      // Загружать нечего: не «заказов нет», а загрузчик, пока ничего не загружено;
      // загруженное остаётся.
      update(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    update(() => _loading = true);
    if (!inBuild) {
      _ask(load, loader);
      return;
    }
    // Загрузчик хоста — после сборки: до первого await он может тронуть состояние
    // хоста, а посреди сборки это ошибка фреймворка.
    scheduleMicrotask(() {
      if (mounted && load == _loads) _ask(load, loader);
    });
  }

  /// Зовёт [loader] загрузки номер [load] и показывает её ответ.
  void _ask(int load, Future<List<PersonalizationOrder>> Function() loader) {
    Future<List<PersonalizationOrder>>.sync(loader).then(
      (orders) {
        if (!mounted || load != _loads) return;
        setState(() {
          _loading = false;
          _loaded = true;
          _error = null;
          _show(orders);
        });
      },
      onError: (Object error) {
        if (!mounted || load != _loads) return;
        debugPrint('$_name: orders not loaded — $error');
        // Список уже на экране — он остаётся, ошибка только хосту.
        setState(() {
          _loading = false;
          if (_orders == null) _error = error;
        });
        widget.onError?.call(error);
      },
    );
  }

  /// Новый список; пока покупатель не нажал вкладку — вкладка по умолчанию: «Current»,
  /// а если текущих нет, а завершённые есть, — «Finished».
  void _show(List<PersonalizationOrder> orders) {
    _orders = List<PersonalizationOrder>.unmodifiable(orders);
    if (_tabChosen) return;
    _finishedTab = orders.isNotEmpty && orders.every((order) => order.finished);
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PersonalizationTheme.of(context).colors.backgroundGeneric,
    child: LayoutBuilder(builder: _layout),
  );

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final title = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PersonalizationSpacing.paddingX,
      ),
      child: PersonalizationPageTitle(
        title: widget.titleText,
        onBack: widget.onBack,
        backLabel: widget.backLabel,
        iconBuilder: widget.iconBuilder,
      ),
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    final orders = _orders;
    // Состояние вместо списка: загрузка, ошибка, заказов нет.
    final Widget? state = switch (orders) {
      null when _error != null && !_loading => _failure(),
      null => const PersonalizationLoader(),
      [] => PersonalizationState(
        icon: PersonalizationIcons.bags,
        message: widget.emptyText,
        actionText: widget.onStartShopping == null
            ? null
            : widget.startShoppingText,
        onAction: widget.onStartShopping,
        iconBuilder: widget.iconBuilder,
      ),
      _ => null,
    };
    final bounded = constraints.hasBoundedHeight;
    if (state != null) {
      final padded = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: orders == null
            ? Padding(
                padding: const EdgeInsets.all(PersonalizationSpacing.paddingX),
                child: Center(child: state),
              )
            : state,
      );
      // Высота не ограничена (колонка, чужой скролл) — по содержимому.
      if (!bounded) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[title, padded],
        );
      }
      return CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(child: title),
          SliverFillRemaining(hasScrollBody: false, child: padded),
        ],
      );
    }

    final finished = _finishedTab;
    final shown = <PersonalizationOrder>[
      for (final order in orders!)
        if (order.finished == finished) order,
    ];
    final tabs = PersonalizationButtonGroup(
      items: <PersonalizationButtonGroupItem>[
        PersonalizationButtonGroupItem.text(widget.currentText),
        PersonalizationButtonGroupItem.text(widget.finishedText),
      ],
      selectedIndex: finished ? 1 : 0,
      view: PersonalizationButtonGroupView.secondary,
      expanded: true,
      onSelected: (index) => setState(() {
        _finishedTab = index == 1;
        _tabChosen = true;
      }),
    );
    final theme = PersonalizationTheme.of(context);
    final empty = Text(
      finished ? widget.noFinishedText : widget.noCurrentText,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 18,
        height: 28 / 18,
        letterSpacing: 0,
        fontWeight: FontWeight.w400,
        fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
        package: theme.fontFamily.package,
        color: theme.colors.textHint,
      ),
    );
    final padding = EdgeInsets.fromLTRB(
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY,
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY + bottom,
    );
    if (!bounded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          title,
          Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: PersonalizationSpacing.gapY,
              children: <Widget>[
                tabs,
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: PersonalizationSpacing.xl4,
                    ),
                    child: empty,
                  ),
                for (final order in shown) _card(order),
              ],
            ),
          ),
        ],
      );
    }
    if (shown.isEmpty) {
      // Текст — по центру места под вкладками.
      return CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(child: title),
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: tabs),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: padding,
              child: Center(child: empty),
            ),
          ),
        ],
      );
    }
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(child: title),
        SliverPadding(
          padding: padding,
          sliver: SliverList.separated(
            itemCount: 1 + shown.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: PersonalizationSpacing.gapY),
            itemBuilder: (context, index) =>
                index == 0 ? tabs : _card(shown[index - 1]),
          ),
        ),
      ],
    );
  }

  /// Ошибка первой загрузки: текст и «повторить», как у экрана подписок.
  Widget _failure() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PersonalizationEmptyState(message: widget.errorText),
      PersonalizationButton(
        label: widget.retryText,
        size: PersonalizationButtonSize.md,
        view: PersonalizationButtonView.secondary,
        iconStart: PersonalizationIcons.arrowRotateCw,
        iconBuilder: widget.iconBuilder,
        onPressed: _load,
      ),
    ],
  );

  Widget _card(PersonalizationOrder order) {
    final onOrderClick = widget.onOrderClick;
    final onProductClick = widget.onProductClick;
    final onOrderAction = widget.onOrderAction;
    return PersonalizationOrderCard(
      title: order.statusText,
      delivery: order.delivery,
      status: order.status,
      products: orderCardProducts(order, widget.quantityText),
      onProductTap: onProductClick == null
          ? null
          : (index) => onProductClick(order, order.items[index]),
      actionText: order.actionText,
      onAction: onOrderAction == null ? null : () => onOrderAction(order),
      onTap: onOrderClick == null ? null : () => onOrderClick(order),
    );
  }
}
