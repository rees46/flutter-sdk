import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/owned_route.dart';
import '../components/personalization_button.dart';
import '../components/personalization_count.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_menu_item.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_review_photo_viewer.dart';
import '../components/personalization_review_photos.dart';
import '../components/personalization_section_title.dart';
import '../components/personalization_state.dart';
import '../components/personalization_toast.dart';
import '../components/personalization_user_review.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_inbox.dart' show InboxFailure;
import 'personalization_order.dart' show OrderScreenReporter;
import 'personalization_review.dart';
import 'personalization_showings.dart';

/// Экран отзывов кабинета: товары, которые ждут отзыва, одной строкой и оставленные
/// отзывы ([PersonalizationUserReview]) страницами.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Reviews / My reviews»
/// (708:10818) и «… / No reviews» (651:8255). Собран из компонентов кита:
/// [PersonalizationPageTitle], [PersonalizationMenuItem] в рамке с бейджем,
/// [PersonalizationSectionTitle], [PersonalizationUserReview] через черту (12 / 1 / 12),
/// [PersonalizationCount], кнопка «загрузить ещё», [PersonalizationState],
/// [PersonalizationLoader]. Прокручивается целиком, с заголовком; низ не уходит под
/// нижнюю безопасную зону. Статуса модерации у отзыва в макете нет: новый отзыв сначала
/// на модерации, и кит его показывает ([PersonalizationReviewRecord.statusText]).
///
/// Отзывы даёт хост: [loader] — страницу по номеру с 1. Отзывы покупателя API
/// (`reviews/client`) требуют секрет магазина, а кит его не хранит и не шлёт, — хост
/// берёт их у своего бэкенда и отдаёт уже отформатированными. Первая загрузка —
/// загрузчик по центру, её ошибка — [errorText] с кнопкой [retryText] и [onError]. Без
/// [loader] — загрузчик, пока ничего не загружено; заданный позже сразу запускает
/// загрузку. [loader] не зовётся посреди сборки.
///
/// Следующая страница — кнопкой [loadMoreText], пока есть
/// [PersonalizationReviewsPage.hasMore]; пока она грузится, кнопка неактивна. Повторы по id убираются, пустая
/// страница — конец списка. Ошибка — тост [loadMoreErrorText] и [onError], список
/// остаётся, кнопка снова активна. Над кнопкой — «Showed 10 from 55», если хост дал
/// [PersonalizationReviewsPage.total].
///
/// На каждом повторном показе (возврат со страницы, открытой поверх, — и из просмотра
/// фото) загружается страница 1; список при этом не прячется, ошибка — только [onError].
/// Её отзывы те же, что были на странице 1, — по id и содержимому, картинки сравниваются
/// как [ImageProvider], — загруженные страницы остаются, обновляются только число ждущих
/// и «всего» (и есть ли ещё, если кроме неё ничего не загружено). Изменились — на экране
/// новая страница 1, остальные отброшены. Ответ загрузки, которую обогнала следующая,
/// отбрасывается. Другой [sdk] или [shopId] — экран начинается заново.
///
/// Строка [waitingText] с числом ждущих — при [onWaitingClick] и числе больше нуля
/// (форма хоста — [PersonalizationNewReviewScreen]). Отзывов нет: под ней — `star` и
/// [emptyText] без кнопки; без строки — с кнопкой [startShoppingText] (только с
/// [onStartShopping]). Нажатие на товар отзыва — [onProductClick], на фото —
/// [PersonalizationReviewPhotoViewer] без удаления.
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)` ([defaultScreenName] — `reviews`); `null` — не
/// сообщать. Показ — как у [PersonalizationOrdersScreen]; маршрут поэтому не называют
/// кодом экрана для `PersonalizationScreenObserver`, иначе экран будет сообщён дважды.
/// Инстанс SDK — [sdk], иначе [shopId] или единственный зарегистрированный; без него
/// экран работает и ничего не сообщает.
class PersonalizationReviewsScreen extends StatefulWidget {
  const PersonalizationReviewsScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.loader,
    this.onWaitingClick,
    this.onProductClick,
    this.onStartShopping,
    this.onBack,
    this.onError,
    this.titleText = defaultTitleText,
    this.waitingText = defaultWaitingText,
    this.reviewsTitleText = defaultReviewsTitleText,
    this.showedText = defaultShowedText,
    this.fromText = defaultFromText,
    this.loadMoreText = defaultLoadMoreText,
    this.loadMoreErrorText = defaultLoadMoreErrorText,
    this.emptyText = defaultEmptyText,
    this.startShoppingText = defaultStartShoppingText,
    this.errorText = defaultErrorText,
    this.retryText = defaultRetryText,
    this.photoLabel = PersonalizationReviewPhotos.defaultPhotoLabel,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Страница отзывов от хоста, номер — с 1; страница 1 зовётся на каждом показе.
  /// `null` — загружать нечего: пока ничего не загружено, на экране загрузчик.
  final Future<PersonalizationReviewsPage> Function(int page)? loader;

  /// Нажата строка [waitingText]; `null` — без строки.
  final VoidCallback? onWaitingClick;

  /// Нажат товар отзыва; `null` — товары не нажимаются.
  final ValueChanged<PersonalizationReviewRecord>? onProductClick;

  /// Кнопка [startShoppingText] под «отзывов нет»; `null` — без кнопки.
  final VoidCallback? onStartShopping;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Не удалась загрузка [loader].
  final ValueChanged<Object>? onError;

  final String titleText;

  /// Строка с числом ждущих отзыва.
  final String waitingText;

  /// Подзаголовок над отзывами.
  final String reviewsTitleText;

  /// Слова «Showed 10 from 55».
  final String showedText;
  final String fromText;

  final String loadMoreText;

  /// Тост, когда не загрузилась следующая страница.
  final String loadMoreErrorText;

  /// Отзывов нет, и кнопка под этим.
  final String emptyText;
  final String startShoppingText;

  /// Текст вместо списка, когда первая загрузка не удалась, и кнопка повтора под ним.
  final String errorText;
  final String retryText;

  /// Подпись фото для скринридера: номер с единицы и сколько их.
  final String Function(int number, int count) photoLabel;

  /// Подпись «назад» для скринридера: у заголовка и в просмотре фото.
  final String backLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'reviews';

  static const String defaultTitleText = 'Reviews';
  static const String defaultWaitingText = 'Waiting for your reviews';
  static const String defaultReviewsTitleText = 'Your reviews';
  static const String defaultShowedText = 'Showed';
  static const String defaultFromText = 'from';
  static const String defaultLoadMoreText = 'Load more';
  static const String defaultLoadMoreErrorText =
      'Could not load more reviews. Try again.';
  static const String defaultEmptyText = 'You have not left any reviews yet.';
  static const String defaultStartShoppingText = 'Start shopping';
  static const String defaultErrorText = 'Could not load the reviews.';
  static const String defaultRetryText = 'Retry';

  @override
  State<PersonalizationReviewsScreen> createState() =>
      _PersonalizationReviewsScreenState();
}

class _PersonalizationReviewsScreenState
    extends State<PersonalizationReviewsScreen>
    with PersonalizationShowings<PersonalizationReviewsScreen> {
  static const String _name = 'PersonalizationReviewsScreen';

  /// Поле внутри рамки строки ждущих: 13 по вертикали и 17 по горизонтали вместе с
  /// рамкой 1.
  static const EdgeInsets _waitingInset = EdgeInsets.symmetric(
    horizontal: PersonalizationSpacing.paddingX + 1,
    vertical: PersonalizationSpacing.lg + 1,
  );

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);

  /// Загруженные отзывы без повторов; `null` — ещё ни одной удачной загрузки.
  List<PersonalizationReviewRecord>? _reviews;

  /// Отзывы страницы 1, с которой начат [_reviews]: с ней сличается следующая.
  List<PersonalizationReviewRecord> _first =
      const <PersonalizationReviewRecord>[];
  int _waiting = 0;
  int? _total;

  /// Последняя загруженная страница и есть ли следующая.
  int _page = 0;
  bool _hasMore = false;
  bool _loadingMore = false;

  /// Первая загрузка: идёт или не удалась.
  bool _loading = false;
  bool _failed = false;

  /// Номер загрузки страницы 1: ответ обогнанной загрузки отбрасывается.
  int _loads = 0;

  /// Номер запроса следующей страницы: список начался заново — его ответ не нужен.
  int _moreAsked = 0;

  /// Просмотр фото: уходит вместе с экраном и с его списком.
  final OwnedRoute _viewer = OwnedRoute();

  @override
  void initState() {
    super.initState();
    _load(inBuild: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewer.check(context);
  }

  @override
  void dispose() {
    _viewer.close();
    super.dispose();
  }

  @override
  void didUpdateWidget(PersonalizationReviewsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
      _viewer.close();
      _reviews = null;
      _failed = false;
      _forgetMore();
      _load(inBuild: true);
      return;
    }
    // Загрузчик пришёл, когда экран уже стоит, а загружено ничего не было.
    if (oldWidget.loader == null && widget.loader != null && _reviews == null) {
      _load(inBuild: true);
    }
  }

  /// Показ: попапам v3; повторный — и страница 1 заново (первая ушла со сборкой).
  @override
  void shown({required bool first}) {
    _reporter.report(
      sdk: widget.sdk,
      shopId: widget.shopId,
      screenName: widget.screenName,
    );
    if (!first) _load();
  }

  /// Страница 1; [inBuild] — из [initState] или [didUpdateWidget], где сборка и так
  /// следует и `setState` не нужен.
  void _load({bool inBuild = false}) {
    final load = ++_loads;
    final loader = widget.loader;
    void update(VoidCallback change) => inBuild ? change() : setState(change);
    if (loader == null) {
      update(() {
        _loading = false;
        _failed = false;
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

  void _ask(
    int load,
    Future<PersonalizationReviewsPage> Function(int page) loader,
  ) {
    Future<PersonalizationReviewsPage>.sync(() => loader(1)).then(
      (page) {
        if (!mounted || load != _loads) return;
        setState(() {
          _loading = false;
          _failed = false;
          _showFirst(page);
        });
      },
      onError: (Object error) {
        if (!mounted || load != _loads) return;
        // Список уже на экране — он остаётся, ошибка только хосту.
        setState(() {
          _loading = false;
          _failed = _reviews == null;
        });
        _report(error);
      },
    );
  }

  /// Ответ страницы 1: отзывы те же — загруженное остаётся, изменились — список заново.
  void _showFirst(PersonalizationReviewsPage page) {
    final first = _fresh(const <PersonalizationReviewRecord>[], page.reviews);
    final more = page.hasMore && first.isNotEmpty;
    _waiting = page.waitingCount;
    _total = page.total;
    if (_reviews != null && sameReviews(first, _first)) {
      if (_page == 1) _hasMore = more;
      return;
    }
    _forgetMore();
    _first = first;
    _reviews = first;
    _page = 1;
    _hasMore = more;
  }

  /// Следующая страница, если она в пути, больше не нужна.
  void _forgetMore() {
    _moreAsked++;
    _loadingMore = false;
  }

  void _loadMore() {
    final loader = widget.loader;
    if (loader == null || _loadingMore || !_hasMore) return;
    final asked = ++_moreAsked;
    final number = _page + 1;
    setState(() => _loadingMore = true);
    Future<PersonalizationReviewsPage>.sync(() => loader(number)).then(
      (page) {
        if (!mounted || asked != _moreAsked) return;
        setState(() {
          _loadingMore = false;
          _page = number;
          _hasMore = page.hasMore && page.reviews.isNotEmpty;
          _total = page.total ?? _total;
          final before = _reviews!;
          _reviews = <PersonalizationReviewRecord>[
            ...before,
            ..._fresh(before, page.reviews),
          ];
        });
      },
      onError: (Object error) {
        if (!mounted || asked != _moreAsked) return;
        setState(() => _loadingMore = false);
        _report(error);
        if (mounted && onScreen) _toast(widget.loadMoreErrorText);
      },
    );
  }

  /// Отзывы [page], которых нет в [known], каждый один раз.
  static List<PersonalizationReviewRecord> _fresh(
    List<PersonalizationReviewRecord> known,
    List<PersonalizationReviewRecord> page,
  ) {
    final ids = <String>{for (final review in known) review.id};
    return <PersonalizationReviewRecord>[
      for (final review in page)
        if (ids.add(review.id)) review,
    ];
  }

  void _report(Object error) {
    // Только тип: в тексте ошибки хоста может быть адрес с секретом и телефоном.
    debugPrint('$_name: reviews not loaded — ${error.runtimeType}');
    widget.onError?.call(error);
  }

  /// Сверху: снизу тост закрыл бы кнопку, которую просят нажать снова.
  void _toast(String text) {
    if (text.isEmpty || Overlay.maybeOf(context, rootOverlay: true) == null) {
      return;
    }
    PersonalizationToast.show(
      context,
      text,
      position: PersonalizationToastPosition.top,
    );
  }

  void _openPhotos(PersonalizationReviewRecord review, int index) =>
      _viewer.push(
        Navigator.of(context, rootNavigator: true),
        reviewPhotoViewerRoute(
          photos: AlwaysStoppedAnimation<List<ImageProvider>>(review.photos),
          initialIndex: index,
          photoLabel: widget.photoLabel,
          backLabel: widget.backLabel,
          iconBuilder: widget.iconBuilder,
          closesWhenCovered: true,
        ),
      );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PersonalizationTheme.of(context).colors.backgroundGeneric,
    child: LayoutBuilder(builder: _layout),
  );

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    const side = EdgeInsets.symmetric(
      horizontal: PersonalizationSpacing.paddingX,
    );
    final bounded = constraints.hasBoundedHeight;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final reviews = _reviews;
    final waiting =
        reviews != null && _waiting > 0 && widget.onWaitingClick != null;
    final head = Padding(
      padding: side,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PersonalizationPageTitle(
            title: widget.titleText,
            onBack: widget.onBack,
            backLabel: widget.backLabel,
            iconBuilder: widget.iconBuilder,
          ),
          if (waiting) ...<Widget>[
            const SizedBox(height: PersonalizationSpacing.paddingY),
            _waitingRow(context),
          ],
          if (reviews != null && reviews.isNotEmpty) ...<Widget>[
            const SizedBox(height: PersonalizationSpacing.paddingY),
            PersonalizationSectionTitle(title: widget.reviewsTitleText),
            const SizedBox(height: PersonalizationSpacing.lg),
          ],
        ],
      ),
    );

    // Состояние вместо списка: загрузка, ошибка, отзывов нет.
    final Widget? state = switch (reviews) {
      null when _failed && !_loading => InboxFailure(
        errorText: widget.errorText,
        retryText: widget.retryText,
        onRetry: _load,
        iconBuilder: widget.iconBuilder,
      ),
      null => const PersonalizationLoader(),
      [] => PersonalizationState(
        icon: PersonalizationIcons.star,
        message: widget.emptyText,
        // Есть строка ждущих — дело покупателя там, а не в покупках.
        actionText: waiting || widget.onStartShopping == null
            ? null
            : widget.startShoppingText,
        onAction: widget.onStartShopping,
        iconBuilder: widget.iconBuilder,
      ),
      _ => null,
    };
    if (state != null) {
      final padded = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: reviews == null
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
          children: <Widget>[head, padded],
        );
      }
      return CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(child: head),
          SliverFillRemaining(hasScrollBody: false, child: padded),
        ],
      );
    }

    final divider = Padding(
      padding: const EdgeInsets.symmetric(vertical: PersonalizationSpacing.lg),
      child: SizedBox(
        height: 1,
        child: ColoredBox(
          color: PersonalizationTheme.of(context).colors.lineGeneric,
        ),
      ),
    );
    final foot = Padding(
      padding: EdgeInsets.fromLTRB(
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY,
        PersonalizationSpacing.paddingX,
        bottom,
      ),
      child: _footer(reviews!),
    );
    if (!bounded) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          head,
          for (final (index, review) in reviews.indexed) ...<Widget>[
            if (index > 0) Padding(padding: side, child: divider),
            Padding(padding: side, child: _review(review)),
          ],
          foot,
        ],
      );
    }
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(child: head),
        SliverPadding(
          padding: side,
          sliver: SliverList.separated(
            itemCount: reviews.length,
            separatorBuilder: (_, _) => divider,
            itemBuilder: (context, index) => _review(reviews[index]),
          ),
        ),
        SliverToBoxAdapter(child: foot),
      ],
    );
  }

  /// «Ждут отзыва»: строка меню в рамке 58; нажимается вся рамка.
  Widget _waitingRow(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final onWaitingClick = widget.onWaitingClick;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Скринридеру кнопка — сама строка.
      excludeFromSemantics: true,
      onTap: onWaitingClick,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(theme.radius.card),
          border: Border.all(color: theme.colors.lineGeneric),
        ),
        child: Padding(
          padding: _waitingInset,
          child: PersonalizationMenuItem(
            label: widget.waitingText,
            badge: '$_waiting',
            onPressed: onWaitingClick,
            iconBuilder: widget.iconBuilder,
          ),
        ),
      ),
    );
  }

  Widget _review(PersonalizationReviewRecord review) {
    final onProductClick = widget.onProductClick;
    return PersonalizationUserReview(
      productImage: reviewImage(review.image, review.imageUrl),
      productBrand: review.brand,
      productName: review.name,
      onProductTap: onProductClick == null
          ? null
          : () => onProductClick(review),
      rating: review.rating,
      date: review.date,
      time: review.time,
      statusText: review.statusText,
      status: review.status,
      recommendation: review.recommendation,
      sections: review.sections,
      photos: review.photos,
      onPhotoTap: (index) => _openPhotos(review, index),
      photoLabel: widget.photoLabel,
      iconBuilder: widget.iconBuilder,
    );
  }

  /// Под отзывами (и полем 16 под ними): сколько показано и «загрузить ещё», каждое в 16
  /// от того, что над ним, и 16 внизу; нет ни того, ни другого — ничего.
  Widget _footer(List<PersonalizationReviewRecord> reviews) {
    final total = _total;
    if (total == null && !_hasMore) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.gapY,
      children: <Widget>[
        const SizedBox.shrink(),
        if (total != null)
          PersonalizationCount(
            prefix: widget.showedText,
            shown: reviews.length,
            separator: widget.fromText,
            total: total,
          ),
        if (_hasMore)
          PersonalizationButton(
            label: widget.loadMoreText,
            size: PersonalizationButtonSize.md,
            view: PersonalizationButtonView.secondary,
            iconStart: PersonalizationIcons.arrowRotateCw,
            iconBuilder: widget.iconBuilder,
            onPressed: _loadingMore ? null : _loadMore,
          ),
        const SizedBox.shrink(),
      ],
    );
  }
}
