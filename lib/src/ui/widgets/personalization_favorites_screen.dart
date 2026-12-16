import 'package:flutter/widgets.dart';

import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../../popups_v3/popups_v3.dart';
import '../components/personalization_catalog.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_product.dart';
import '../components/personalization_product_image.dart';
import '../components/personalization_products_list.dart';
import '../components/personalization_state.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_favorites.dart';
import 'personalization_load_state.dart';
import 'product_mapping.dart';

/// Экран избранного с данными SDK: заголовок страницы и плитка карточек товара в две
/// колонки из [PersonalizationFavorites] магазина, пустое состояние с сердцем и кнопкой
/// «к покупкам», загрузчик. Заголовок прокручивается вместе с плиткой, как у экранов
/// категории и поиска.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Favorites» (651:8256) и
/// «PersonalAccount / Favorites / No favorites» (730:12669). Собран из компонентов кита:
/// [PersonalizationPageTitle], [PersonalizationCatalog] (карточки с сердцем, загрузчик),
/// [PersonalizationState].
///
/// Инстанс SDK: [sdk] явно, иначе [shopId] или единственный зарегистрированный
/// (`REES46.getInstance`).
///
/// Источник правды — избранное на устройстве: экран сразу рисует его и подписан на
/// изменения (сердце в корзине или в блоке видно здесь сразу). С [blockCode] — кодом
/// блока рекомендаций с алгоритмом «Избранное» — на каждый показ экрана (первый и после
/// возврата со страницы, открытой поверх) уходит один запрос рекомендаций (как у
/// `PersonalizationRecommenderBlock`), ответ сливается в избранное
/// ([PersonalizationFavorites.merge]) и никогда его не урезает. Ошибка и пустой ответ
/// список не трогают: строка в лог и [onError], без экрана ошибки. Без [blockCode]
/// сервер не трогается. Пока первый запрос идёт и избранное пусто — загрузчик, а не
/// пустое состояние; повторные запросы загрузчика не показывают.
///
/// Сердце карточки здесь всегда залито; нажатие убирает товар из избранного
/// (`remove_wish`), карточка уходит. Нажатие на карточку отдаёт товар в [onProductTap]
/// без источника перехода, кнопка карточки ([productActionText]) — в [onProductAction];
/// без обработчика кнопки нет.
///
/// Попапы v3: при каждом показе — первом и после возврата со страницы, открытой поверх, —
/// экран сам сообщает `sdk.popups.screenOpened(screenName)`; `null` — не сообщать. Его
/// маршрут поэтому не называют кодом экрана для `PersonalizationScreenObserver`, иначе
/// экран будет сообщён дважды.
class PersonalizationFavoritesScreen extends StatefulWidget {
  const PersonalizationFavoritesScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.blockCode,
    this.screenName = defaultScreenName,
    this.titleText = defaultTitleText,
    this.emptyText = defaultEmptyText,
    this.continueShoppingText = defaultContinueShoppingText,
    this.onContinueShopping,
    this.productActionText = defaultProductActionText,
    this.onProductTap,
    this.onProductAction,
    this.onBack,
    this.backLabel = 'Back',
    this.showRating = true,
    this.imageAspect = PersonalizationProductImageAspect.square,
    this.favoriteLabel = 'Favorites',
    this.onError,
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код блока рекомендаций с алгоритмом «Избранное»; `null` или пустая строка — только
  /// избранное на устройстве.
  final String? blockCode;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Заголовок экрана.
  final String titleText;

  /// Текст пустого избранного.
  final String emptyText;

  /// Кнопка под пустым избранным; рисуется, когда задан [onContinueShopping].
  final String continueShoppingText;
  final VoidCallback? onContinueShopping;

  /// Подпись кнопки на карточке. Кнопка рисуется, только когда задан и
  /// [onProductAction]; `null` — без кнопки.
  final String? productActionText;

  /// Нажатие на карточку: снимок товара с [PersonalizationProduct.url] и
  /// [PersonalizationProduct.deeplink].
  final ValueChanged<PersonalizationProduct>? onProductTap;
  final ValueChanged<PersonalizationProduct>? onProductAction;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Подпись «назад» для скринридера.
  final String backLabel;

  /// Рисовать ли рейтинг на карточках, где он есть в снимке.
  final bool showRating;
  final PersonalizationProductImageAspect imageAspect;

  /// Подпись сердца для скринридера.
  final String favoriteLabel;

  /// Не нашёлся инстанс SDK или не удался запрос блока.
  final ValueChanged<Object>? onError;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'favorites';

  static const String defaultTitleText = 'Favorites';

  static const String defaultEmptyText =
      'You have not added any products to favorites yet.';

  static const String defaultContinueShoppingText = 'Continue shopping';

  static const String defaultProductActionText = 'Add to cart';

  @override
  State<PersonalizationFavoritesScreen> createState() =>
      _PersonalizationFavoritesScreenState();
}

class _PersonalizationFavoritesScreenState
    extends State<PersonalizationFavoritesScreen> {
  static const String _name = 'PersonalizationFavoritesScreen';

  PersonalizationSdk? _sdk;
  PersonalizationFavorites? _favorites;

  /// Ответ блока и избранное вместе — то, за чем следит экран.
  late Listenable _watched;

  /// Ответ блока «Избранное» картами кита.
  final PersonalizationLoadController<List<PersonalizationProduct>> _load =
      PersonalizationLoadController<List<PersonalizationProduct>>();

  /// Вторичная анимация маршрута экрана: идёт вперёд, когда поверх открывают страницу,
  /// назад до конца — когда её закрыли и экран снова виден.
  Animation<double>? _covering;
  bool _covered = false;

  /// Запрос блока с этим кодом уже ответил: повторный показ загрузчика не рисует.
  bool _answeredOnce = false;

  @override
  void initState() {
    super.initState();
    _load.addListener(_answered);
    _resolve();
    _request();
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
  void didUpdateWidget(PersonalizationFavoritesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _resolve();
      _request();
    } else if ((oldWidget.blockCode ?? '').trim() !=
        (widget.blockCode ?? '').trim()) {
      _request();
    }
  }

  @override
  void dispose() {
    _covering?.removeStatusListener(_coveringChanged);
    _load
      ..removeListener(_answered)
      ..dispose();
    super.dispose();
  }

  void _resolve() {
    PersonalizationSdk? sdk = widget.sdk;
    if (sdk == null) {
      try {
        sdk = REES46.getInstance(widget.shopId);
      } catch (error) {
        debugPrint(
          '$_name: cannot resolve an SDK for shopId=${widget.shopId} — $error',
        );
        widget.onError?.call(error);
      }
    }
    _sdk = sdk;
    final favorites = _favorites = sdk == null
        ? null
        : PersonalizationFavorites.of(sdk);
    _watched = Listenable.merge(<Listenable>[_load, ?favorites]);
  }

  /// Один запрос блока на показ; без кода блока — ни одного. [again] — повторный показ
  /// с тем же кодом: загрузчика уже не будет.
  void _request({bool again = false}) {
    if (!again) _answeredOnce = false;
    final code = (widget.blockCode ?? '').trim();
    final sdk = _sdk;
    if (code.isEmpty || sdk == null) {
      _load.reset();
      return;
    }
    _load.load(() async {
      final response = await sdk.getRecommendation(code);
      return <PersonalizationProduct>[
        for (final product in response.products)
          productFromRecommendation(product),
      ];
    });
  }

  /// Ответ блока пришёл: товары — в избранное, пустота и ошибка — только в лог.
  void _answered() {
    switch (_load.value) {
      case PersonalizationLoadContent<List<PersonalizationProduct>>(
        :final data,
      ):
        _answeredOnce = true;
        _favorites?.merge(data);
      case PersonalizationLoadEmpty<List<PersonalizationProduct>>():
        _answeredOnce = true;
        debugPrint(
          '$_name: the block ${widget.blockCode} is empty, favorites unchanged',
        );
      case PersonalizationLoadError<List<PersonalizationProduct>>(:final error):
        _answeredOnce = true;
        debugPrint(
          '$_name: the block ${widget.blockCode} failed, favorites unchanged '
          '— $error',
        );
        widget.onError?.call(error);
      case PersonalizationLoadIdle<List<PersonalizationProduct>>() ||
          PersonalizationLoadLoading<List<PersonalizationProduct>>():
        break;
    }
  }

  void _coveringChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      if (!_covered) return;
      _covered = false;
      _report();
      _request(again: true);
    } else {
      _covered = true;
    }
  }

  /// Экран показан — попапам v3.
  void _report() {
    final name = widget.screenName?.trim() ?? '';
    final sdk = _sdk;
    if (name.isEmpty || sdk == null) return;
    try {
      sdk.popups.screenOpened(name);
    } catch (error) {
      debugPrint('$_name: screen $name not reported — $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = _favorites;
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: ListenableBuilder(
        listenable: _watched,
        builder: (context, _) => _content(favorites),
      ),
    );
  }

  Widget _content(PersonalizationFavorites? favorites) {
    final items = favorites?.items ?? const <PersonalizationFavorite>[];
    final loading =
        !(favorites?.loaded ?? true) ||
        (!_answeredOnce &&
            _load.value
                is PersonalizationLoadLoading<List<PersonalizationProduct>>);
    final title = PersonalizationPageTitle(
      title: widget.titleText,
      onBack: widget.onBack,
      backLabel: widget.backLabel,
      iconBuilder: widget.iconBuilder,
    );
    if (items.isEmpty && !loading) return _empty(title);
    // Кнопка без обработчика была бы мёртвой: рисуется, только когда есть и подпись,
    // и [onProductAction].
    final actionText = widget.onProductAction == null
        ? null
        : widget.productActionText;
    return PersonalizationCatalog(
      // Поля экрана — поля ленты, как у экранов выдачи: над заголовком поля нет.
      padding: const EdgeInsets.fromLTRB(
        PersonalizationSpacing.paddingX,
        0,
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY,
      ),
      header: title,
      layout: PersonalizationProductsLayout.grid,
      products: <PersonalizationProduct>[
        for (final item in items) _card(item.product, actionText),
      ],
      imageAspect: widget.imageAspect,
      showRating: widget.showRating,
      loading: items.isEmpty && loading,
      onProductTap: widget.onProductTap,
      onProductAction: widget.onProductAction,
      // Здесь всё в избранном: сердце залито, нажатие убирает товар.
      favoriteIds: favorites?.ids ?? const <String>{},
      onFavoriteChanged: favorites == null
          ? null
          : (product, _) => favorites.remove(product.id),
      favoriteLabel: widget.favoriteLabel,
      iconBuilder: widget.iconBuilder,
    );
  }

  /// Заголовок и под ним состояние «пусто» с сердцем по центру остального места.
  Widget _empty(Widget title) {
    final onContinue = widget.onContinueShopping;
    final state = PersonalizationState(
      icon: PersonalizationIcons.heart,
      message: widget.emptyText,
      actionText: onContinue == null ? null : widget.continueShoppingText,
      onAction: onContinue,
      iconBuilder: widget.iconBuilder,
    );
    const side = EdgeInsets.symmetric(
      horizontal: PersonalizationSpacing.paddingX,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Высота не ограничена (колонка, чужой скролл) — по содержимому.
        if (!constraints.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(padding: side, child: title),
              state,
            ],
          );
        }
        return CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: side,
              sliver: SliverToBoxAdapter(child: title),
            ),
            SliverFillRemaining(hasScrollBody: false, child: state),
          ],
        );
      },
    );
  }

  static PersonalizationProduct _card(
    PersonalizationProduct product,
    String? actionText,
  ) => actionText == product.actionText
      ? product
      : PersonalizationProduct(
          id: product.id,
          name: product.name,
          price: product.price,
          image: product.image,
          brand: product.brand,
          rating: product.rating,
          oldPrice: product.oldPrice,
          discount: product.discount,
          actionText: actionText,
          url: product.url,
          deeplink: product.deeplink,
        );
}
