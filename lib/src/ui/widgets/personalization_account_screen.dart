import 'package:flutter/widgets.dart';

import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../../popups_v3/popups_v3.dart';
import '../components/personalization_loyalty_card.dart';
import '../components/personalization_menu_item.dart';
import '../components/personalization_profile_card.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';

/// Карточка покупателя на [PersonalizationAccountScreen].
///
/// Имени и телефона покупателя API без секрета не отдаёт — их даёт хост.
@immutable
class PersonalizationAccountProfile {
  const PersonalizationAccountProfile({
    required this.name,
    this.details,
    this.onEdit,
  });

  /// Имя покупателя; пустое — карточки нет. Инициалы аватара экран собирает из него
  /// сам ([PersonalizationAccountScreen.initialsOf]).
  final String name;

  /// Строка под именем — телефон или почта; `null` или пусто — без неё.
  final String? details;

  /// Нажата правка профиля; `null` — кнопки с карандашом нет.
  final VoidCallback? onEdit;
}

/// Карта лояльности на [PersonalizationAccountScreen].
///
/// Баланс бонусов (`loyalty/bonuses/balance`) отдаётся только с секретом магазина и по
/// телефону участника — всё содержимое карты даёт хост, экран только раскладывает его в
/// [PersonalizationLoyaltyCard].
@immutable
class PersonalizationAccountLoyalty {
  const PersonalizationAccountLoyalty({
    required this.balance,
    this.balanceLabel,
    this.level,
    this.levelLabel,
    this.code,
    this.stamps = 0,
    this.stampsTotal = 0,
    this.logo,
    this.stripe,
    this.emblem,
    this.cardColor,
    this.contentColor,
  });

  /// Баланс уже отформатированным — в макете «50 550»; пусто — шапка без баланса.
  final String balance;

  /// Подпись баланса; `null` или пусто —
  /// [PersonalizationAccountScreen.defaultBalanceLabelText]. Карта печатает её
  /// прописными.
  final String? balanceLabel;

  /// Уровень участника — в макете «Базовый»; `null` или пусто — поля уровня нет.
  final String? level;

  /// Подпись поля уровня; `null` или пусто —
  /// [PersonalizationAccountScreen.defaultLevelLabelText].
  final String? levelLabel;

  /// Номер карты для штрихкода; `null`, пусто или не кодируется — без штрихкода.
  final String? code;

  /// Сколько штампов собрано и сколько мест под них; [stampsTotal] 0 — ряда нет.
  final int stamps;
  final int stampsTotal;

  /// Картинки карты — как у [PersonalizationLoyaltyCard]: логотип виджетом, полоса и
  /// эмблема уровня [ImageProvider]. Кит сеть не тянет.
  final Widget? logo;
  final ImageProvider? stripe;
  final ImageProvider? emblem;

  /// Фон карты и цвет её текста; `null` — токены темы.
  final Color? cardColor;
  final Color? contentColor;
}

/// Главная личного кабинета: карточка покупателя, карта лояльности и меню кабинета.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Main» (651:8253). Собрана из
/// компонентов кита: [PersonalizationProfileCard], [PersonalizationLoyaltyCard],
/// [PersonalizationMenuItem]. Заголовка страницы нет — экран стоит под шапкой магазина.
/// Прокручивается всё содержимое; низ списка не уходит под нижнюю панель системы
/// (`MediaQuery.paddingOf(context).bottom`).
///
/// Данные — только от хоста: имени, телефона и бонусов покупателя API без секрета не
/// отдаёт. [profile] — карточка покупателя (инициалы аватара — первые буквы двух первых
/// слов имени, карандаш — с [PersonalizationAccountProfile.onEdit]); [loyalty] — карта
/// лояльности. `null` — карточки или карты нет. Тонкая настройка карты —
/// [loyaltyCardBuilder].
///
/// Меню по порядку макета: Orders, Favorites, Messages, Reviews, Subscriptions, Log out. У
/// каждого пункта свой обработчик ([onOrders] … [onLogout]); пункт без обработчика не
/// показывается. Бейджи — [ordersBadge], [favoritesBadge], [messagesBadge],
/// [reviewsBadge], [subscriptionsBadge]: число больше нуля; `null` и 0 — без бейджа.
/// Навигацию кит не делает: избранное, подписки и остальное открывает хост (обычно
/// экранами кита — `PersonalizationFavoritesScreen`, `PersonalizationSubscriptionsScreen`).
///
/// «Log out» — действие, а не переход: стрелки у него нет, и он только зовёт [onLogout].
/// Кит сам ничего не стирает: сбросить покупателя (например,
/// `sdk.deleteUserCredentials()`) решает приложение.
///
/// Ни профиля, ни карты, ни одного пункта — пустой экран.
///
/// Попапы v3: при каждом показе — первом и после возврата со страницы, открытой поверх, —
/// экран сам сообщает `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Его
/// маршрут поэтому не называют кодом экрана для `PersonalizationScreenObserver`, иначе
/// экран будет сообщён дважды. Инстанс SDK экрану нужен только для этого: [sdk] явно,
/// иначе [shopId] или единственный зарегистрированный (`REES46.getInstance`), и ищется он
/// только при непустом [screenName]. Без инстанса экран работает и ничего не сообщает.
class PersonalizationAccountScreen extends StatefulWidget {
  const PersonalizationAccountScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.profile,
    this.loyalty,
    this.loyaltyCardBuilder,
    this.onOrders,
    this.onFavorites,
    this.onMessages,
    this.onReviews,
    this.onSubscriptions,
    this.onLogout,
    this.ordersBadge,
    this.favoritesBadge,
    this.messagesBadge,
    this.reviewsBadge,
    this.subscriptionsBadge,
    this.ordersText = defaultOrdersText,
    this.favoritesText = defaultFavoritesText,
    this.messagesText = defaultMessagesText,
    this.reviewsText = defaultReviewsText,
    this.subscriptionsText = defaultSubscriptionsText,
    this.logoutText = defaultLogoutText,
    this.editLabel = defaultEditLabel,
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Карточка покупателя; `null` — её нет.
  final PersonalizationAccountProfile? profile;

  /// Карта лояльности; `null` — её нет.
  final PersonalizationAccountLoyalty? loyalty;

  /// Тонкая настройка карты: получает карту, собранную экраном из [loyalty], и
  /// возвращает то, что рисовать на её месте, — её же в обёртке или новую
  /// [PersonalizationLoyaltyCard] с её значениями. Зовётся только при [loyalty].
  final Widget Function(BuildContext context, PersonalizationLoyaltyCard card)?
  loyaltyCardBuilder;

  /// Пункты меню; `null` — пункта нет.
  final VoidCallback? onOrders;
  final VoidCallback? onFavorites;
  final VoidCallback? onMessages;
  final VoidCallback? onReviews;
  final VoidCallback? onSubscriptions;

  /// «Log out»: только зовёт хоста, кит ничего не стирает.
  final VoidCallback? onLogout;

  /// Бейджи пунктов; `null`, 0 и меньше — без бейджа.
  final int? ordersBadge;
  final int? favoritesBadge;
  final int? messagesBadge;
  final int? reviewsBadge;
  final int? subscriptionsBadge;

  final String ordersText;
  final String favoritesText;
  final String messagesText;
  final String reviewsText;
  final String subscriptionsText;
  final String logoutText;

  /// Подпись карандаша профиля для скринридера.
  final String editLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'account';

  static const String defaultOrdersText = 'Orders';
  static const String defaultFavoritesText = 'Favorites';
  static const String defaultMessagesText = 'Messages';
  static const String defaultReviewsText = 'Reviews';
  static const String defaultSubscriptionsText = 'Subscriptions';
  static const String defaultLogoutText = 'Log out';
  static const String defaultEditLabel = 'Edit';

  /// Подписи карты по умолчанию; карта печатает их прописными.
  static const String defaultBalanceLabelText = 'bonuses';
  static const String defaultLevelLabelText = 'LEVEL';

  /// Зазор между блоками экрана и между пунктами меню.
  static const double gap = PersonalizationSpacing.xl3;

  /// Инициалы аватара: первые буквы двух первых слов имени, прописными
  /// («User Name» → «UN», «oleg» → «O»); пустое имя — пустая строка.
  static String initialsOf(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      // Первая буква целиком (графема), а не половина суррогатной пары.
      .map((word) => word.characters.first.toUpperCase())
      .join();

  @override
  State<PersonalizationAccountScreen> createState() =>
      _PersonalizationAccountScreenState();
}

/// Пункт меню экрана: подпись, иконка, бейдж и обработчик.
typedef _Item = ({
  String label,
  String icon,
  int? badge,
  VoidCallback? onPressed,
  bool chevron,
});

class _PersonalizationAccountScreenState
    extends State<PersonalizationAccountScreen> {
  static const String _name = 'PersonalizationAccountScreen';

  /// Вторичная анимация маршрута экрана: идёт вперёд, когда поверх открывают страницу,
  /// назад до конца — когда её закрыли и экран снова виден.
  Animation<double>? _covering;
  bool _covered = false;

  /// Инстанс не нашёлся — в лог один раз, а не на каждый показ.
  bool _unresolvedLogged = false;

  @override
  void initState() {
    super.initState();
    // После кадра: попап, который вызовет показ, не встаёт посреди сборки.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _report();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covering = ModalRoute.of(context)?.secondaryAnimation;
    if (identical(covering, _covering)) return;
    _covering?.removeStatusListener(_coveringChanged);
    _covering = covering;
    _covered = covering != null && covering.status != AnimationStatus.dismissed;
    covering?.addStatusListener(_coveringChanged);
  }

  @override
  void didUpdateWidget(PersonalizationAccountScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _unresolvedLogged = false;
    }
  }

  @override
  void dispose() {
    _covering?.removeStatusListener(_coveringChanged);
    super.dispose();
  }

  void _coveringChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      if (!_covered) return;
      _covered = false;
      _report();
    } else {
      _covered = true;
    }
  }

  /// Инстанс для попапов: явный или найденный по [PersonalizationAccountScreen.shopId];
  /// не нашёлся — `null`, экран работает дальше.
  PersonalizationSdk? _resolve() {
    final sdk = widget.sdk;
    if (sdk != null) return sdk;
    try {
      return REES46.getInstance(widget.shopId);
    } catch (error) {
      if (!_unresolvedLogged) {
        _unresolvedLogged = true;
        debugPrint(
          '$_name: no SDK for shopId=${widget.shopId}, the screen is not '
          'reported — $error',
        );
      }
      return null;
    }
  }

  /// Экран показан — попапам v3.
  void _report() {
    final name = widget.screenName?.trim() ?? '';
    if (name.isEmpty) return;
    final sdk = _resolve();
    if (sdk == null) return;
    try {
      sdk.popups.screenOpened(name);
    } catch (error) {
      debugPrint('$_name: screen $name not reported — $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[?_profile(), ?_loyalty(context), ?_menu()];
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationAccountScreen.gap,
      children: children,
    );
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = EdgeInsets.fromLTRB(
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY,
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY +
                MediaQuery.paddingOf(context).bottom,
          );
          // Высота не ограничена (колонка, чужой скролл) — по содержимому.
          if (!constraints.hasBoundedHeight) {
            return Padding(padding: padding, child: column);
          }
          // Экран занимает всю высоту, даже когда содержимое короче: фон до низа.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(padding: padding, child: column),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget? _profile() {
    final profile = widget.profile;
    final name = profile?.name.trim() ?? '';
    if (profile == null || name.isEmpty) return null;
    final details = profile.details;
    return PersonalizationProfileCard(
      name: name,
      details: details == null || details.isEmpty ? null : details,
      initials: PersonalizationAccountScreen.initialsOf(name),
      onEdit: profile.onEdit,
      editLabel: widget.editLabel,
      iconBuilder: widget.iconBuilder,
    );
  }

  Widget? _loyalty(BuildContext context) {
    final loyalty = widget.loyalty;
    if (loyalty == null) return null;
    final hasBalance = loyalty.balance.isNotEmpty;
    final level = loyalty.level ?? '';
    final card = PersonalizationLoyaltyCard(
      logo: loyalty.logo,
      balanceLabel: hasBalance
          ? _or(
              loyalty.balanceLabel,
              PersonalizationAccountScreen.defaultBalanceLabelText,
            )
          : null,
      balanceValue: hasBalance ? loyalty.balance : null,
      stripe: loyalty.stripe,
      emblem: loyalty.emblem,
      stamps: loyalty.stamps,
      stampsTotal: loyalty.stampsTotal,
      fields: <PersonalizationLoyaltyCardField>[
        if (level.isNotEmpty)
          PersonalizationLoyaltyCardField(
            label: _or(
              loyalty.levelLabel,
              PersonalizationAccountScreen.defaultLevelLabelText,
            ),
            value: level,
          ),
      ],
      code: (loyalty.code ?? '').isEmpty ? null : loyalty.code,
      cardColor: loyalty.cardColor,
      contentColor: loyalty.contentColor,
      iconBuilder: widget.iconBuilder,
    );
    return widget.loyaltyCardBuilder?.call(context, card) ?? card;
  }

  Widget? _menu() {
    final items = <_Item>[
      (
        label: widget.ordersText,
        icon: PersonalizationIcons.bags,
        badge: widget.ordersBadge,
        onPressed: widget.onOrders,
        chevron: true,
      ),
      (
        label: widget.favoritesText,
        icon: PersonalizationIcons.heart,
        badge: widget.favoritesBadge,
        onPressed: widget.onFavorites,
        chevron: true,
      ),
      (
        label: widget.messagesText,
        icon: PersonalizationIcons.messageCenter,
        badge: widget.messagesBadge,
        onPressed: widget.onMessages,
        chevron: true,
      ),
      (
        label: widget.reviewsText,
        icon: PersonalizationIcons.star,
        badge: widget.reviewsBadge,
        onPressed: widget.onReviews,
        chevron: true,
      ),
      (
        label: widget.subscriptionsText,
        icon: PersonalizationIcons.envelope,
        badge: widget.subscriptionsBadge,
        onPressed: widget.onSubscriptions,
        chevron: true,
      ),
      // «Log out» — действие, а не переход: без стрелки.
      (
        label: widget.logoutText,
        icon: PersonalizationIcons.logOut,
        badge: null,
        onPressed: widget.onLogout,
        chevron: false,
      ),
    ].where((item) => item.onPressed != null).toList();
    if (items.isEmpty) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationAccountScreen.gap,
      children: <Widget>[
        for (final item in items)
          PersonalizationMenuItem(
            label: item.label,
            icon: item.icon,
            badge: _badge(item.badge),
            showChevron: item.chevron,
            onPressed: item.onPressed,
            iconBuilder: widget.iconBuilder,
          ),
      ],
    );
  }

  static String? _badge(int? count) =>
      count == null || count <= 0 ? null : '$count';

  static String _or(String? text, String fallback) =>
      text == null || text.isEmpty ? fallback : text;
}
