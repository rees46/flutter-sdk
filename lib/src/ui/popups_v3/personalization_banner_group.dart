import 'dart:async';

import 'package:flutter/material.dart';

import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../../popups_v3/popup_v3.dart';
import '../../popups_v3/popups_v3.dart';
import '../../popups_v3/popups_v3_api.dart';
import '../../popups_v3/popups_v3_engine.dart';
import 'popup_v3_design.dart';
import 'popup_v3_elements.dart';
import 'popup_v3_texts.dart';
import 'popup_v3_view.dart';

/// Группа встроенных баннеров (DEV-4875): место на экране приложения по коду группы из
/// ЛК (Витрина → Попапы → Группы баннеров). Баннеры — in-app попапы v3 с макетом
/// `inline`: группа берёт из ленты попапов магазина свои (`banner_group.code ==`
/// [code]), прошедшие частоту и лимиты показов на устройстве, и рисует их по дизайну.
///
/// - `priority` — один баннер с наибольшим `priority`; при равных — следующий по кругу
///   при каждой отрисовке группы;
/// - `carousel` — все по убыванию `priority`, смена через `interval_seconds`, свайп,
///   точки.
///
/// Ширина — ширина места, высота — по дизайну; пустая группа места не занимает. Группа
/// появляется после загрузки картинок баннеров (не дольше 3 с). Баннер с персональным
/// промокодом берёт его из своего списка один раз, пока группа на экране; без кода он не
/// показывается, как попап. `show` уходит, когда
/// баннер стал виден на экране, — раз за отрисовку группы: после прокрутки, а пока он не
/// показан — и после каждого кадра приложения (его могла открыть раскладка без
/// прокрутки); `click` и `close` — как у попапов, крестик убирает баннер из группы.
/// Новая лента перестраивает группу.
///
/// Работает, когда попапы v3 магазина включены (`sdk.popups.enabled`).
class PersonalizationBannerGroup extends StatefulWidget {
  const PersonalizationBannerGroup({
    super.key,
    required this.code,
    this.sdk,
    this.shopId,
  });

  /// Код группы из ЛК.
  final String code;

  /// Инстанс магазина; без него — `REES46.getInstance(shopId)`.
  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Тестам: забыть очередь ротации `priority`.
  @visibleForTesting
  static void resetRotation() =>
      _PersonalizationBannerGroupState._turns.clear();

  /// Тестам: свой движок вместо движка инстанса.
  @visibleForTesting
  static PopupsV3Engine Function(PersonalizationSdk sdk)? engineOf;

  @override
  State<PersonalizationBannerGroup> createState() =>
      _PersonalizationBannerGroupState();
}

typedef _Banner = ({PopupV3 popup, PopupV3Design design});

class _PersonalizationBannerGroupState extends State<PersonalizationBannerGroup>
    with WidgetsBindingObserver {
  /// Сколько раз группа уже отрисована — очередь баннеров с равным `priority`.
  static final Map<String, int> _turns = <String, int>{};

  PopupsV3Engine? _engine;
  List<_Banner> _banners = const <_Banner>[];

  /// Выбранный при этой отрисовке баннер `priority`.
  int? _chosen;
  int _page = 0;
  Timer? _rotate;
  int _loads = 0;

  /// Показанные и закрытые в этой отрисовке.
  final Set<int> _shown = <int>{};
  final Set<int> _closed = <int>{};
  final Map<int, GlobalKey> _keys = <int, GlobalKey>{};

  /// Действия баннеров этой отрисовки: колесо фортуны и приз переживают перерисовку.
  final Map<int, PopupV3Actions> _actions = <int, PopupV3Actions>{};

  /// Персональные промокоды баннеров: один запрос на баннер, пока группа на экране.
  final Map<int, Future<String?>> _promoCodes = <int, Future<String?>>{};
  ScrollPosition? _scroll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attach();
  }

  @override
  void didUpdateWidget(PersonalizationBannerGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code ||
        oldWidget.sdk != widget.sdk ||
        oldWidget.shopId != widget.shopId) {
      _engine?.changes.removeListener(_reload);
      _engine = null;
      _banners = const <_Banner>[];
      _chosen = null;
      _shown.clear();
      _closed.clear();
      _promoCodes.clear();
      _disposeActions();
      _attach();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (!identical(scroll, _scroll)) {
      _scroll?.removeListener(_checkVisible);
      _scroll = scroll?..addListener(_checkVisible);
    }
    _afterFrame();
  }

  void _attach() {
    PersonalizationSdk sdk;
    try {
      sdk = widget.sdk ?? REES46.getInstance(widget.shopId);
    } catch (error) {
      debugPrint('PersonalizationBannerGroup(${widget.code}): no SDK — $error');
      return;
    }
    final engine =
        PersonalizationBannerGroup.engineOf?.call(sdk) ??
        PopupsV3.of(sdk).engine;
    _engine = engine;
    engine.changes.addListener(_reload);
    unawaited(_load(first: true));
  }

  void _reload() => unawaited(_load(first: false));

  Future<void> _load({required bool first}) async {
    final engine = _engine;
    if (engine == null) return;
    final load = ++_loads;
    final eligible = await engine.bannerGroup(widget.code);
    if (!mounted || load != _loads) return;
    // Показанные в этой отрисовке остаются, пока они в ленте: частота после показа
    // их не убирает.
    final listed = <int, PopupV3>{
      for (final popup in engine.popups)
        if (popup.isInline && popup.bannerGroup?.code == widget.code)
          popup.id: popup,
    };
    // По убыванию `priority`, при равных — в порядке ленты: так же при каждой ленте.
    final order = <int, int>{
      for (final (index, id) in listed.keys.indexed) id: index,
    };
    final popups =
        <PopupV3>[
          for (final popup in eligible)
            if (!_closed.contains(popup.id)) popup,
          for (final id in _shown)
            if (listed[id] != null &&
                !_closed.contains(id) &&
                !eligible.any((popup) => popup.id == id))
              listed[id]!,
        ]..sort((a, b) {
          final byPriority = b.priority.compareTo(a.priority);
          return byPriority != 0
              ? byPriority
              : (order[a.id] ?? 0).compareTo(order[b.id] ?? 0);
        });
    // Группа появляется с картинками (не дольше 3 с) и персональными промокодами.
    final codes = <int, String>{};
    await Future.wait(<Future<void>>[
      ...popups.map(engine.preload),
      for (final popup in popups)
        if (popup.needsPromoCode)
          (_promoCodes[popup.id] ??= engine.promoCodeOf(popup)).then((code) {
            if (code != null) codes[popup.id] = code;
          }),
    ]);
    if (!mounted || load != _loads) return;
    final banners = <_Banner>[];
    for (final popup in popups) {
      final code = codes[popup.id];
      if (popup.needsPromoCode && code == null) {
        engine.log(
          'banner ${popup.id} of group ${widget.code} skipped: no promo code',
          always: true,
        );
        continue;
      }
      final design = PopupV3Design.parse(
        popup.design,
        layout: PopupV3Layout.inline,
        types: popupV3ElementBuilders.keys.toSet(),
        runtime: <String, String>{'promo_code': ?code},
      );
      if (!design.isEmpty) banners.add((popup: popup, design: design));
    }
    // Карусель держит баннер на экране по id; тот же состав — ни сдвига, ни нового
    // отсчёта смены.
    final current = _banners.isEmpty
        ? null
        : _banners[_page.clamp(0, _banners.length - 1)].popup.id;
    final same =
        banners.length == _banners.length &&
        banners.indexed.every(
          (entry) => entry.$2.popup.id == _banners[entry.$1].popup.id,
        );
    setState(() {
      _banners = banners;
      _choose();
      final at = banners.indexWhere((banner) => banner.popup.id == current);
      if (at >= 0) {
        _page = at;
      } else if (_page >= banners.length) {
        _page = 0;
      }
    });
    if (!same || _rotate == null) _restartRotation();
    _afterFrame();
  }

  PopupV3BannerGroup? get _group =>
      _banners.isEmpty ? null : _banners.first.popup.bannerGroup;

  bool get _carousel => _group?.rotation == PopupV3BannerRotation.carousel;

  /// `priority`: наибольший приоритет; при равных — следующий по кругу на каждой
  /// отрисовке. Выбранный остаётся, пока он в группе.
  void _choose() {
    if (_carousel || _banners.isEmpty) return;
    if (_chosen != null && _banners.any((b) => b.popup.id == _chosen)) return;
    final top = _banners.first.popup.priority;
    final ties = _banners.where((b) => b.popup.priority == top).toList();
    final turn = _turns[widget.code] ?? 0;
    _turns[widget.code] = turn + 1;
    _chosen = ties[turn % ties.length].popup.id;
  }

  List<_Banner> get _visible => _carousel
      ? _banners
      : _banners.where((b) => b.popup.id == _chosen).toList();

  void _restartRotation() {
    _rotate?.cancel();
    _rotate = null;
    final group = _group;
    if (!_carousel || group == null || _banners.length < 2) return;
    _rotate = Timer.periodic(group.interval, (_) => _go(_page + 1));
  }

  void _go(int page, {bool byHand = false}) {
    final count = _banners.length;
    if (count < 2 || !mounted) return;
    setState(() => _page = (page % count + count) % count);
    if (byHand) _restartRotation();
    _afterFrame();
  }

  void _disposeActions() {
    for (final actions in _actions.values) {
      actions.dispose();
    }
    _actions.clear();
  }

  void _close(PopupV3 popup) {
    _actions.remove(popup.id)?.dispose();
    _engine?.sendEvent(popup, PopupV3Event.close);
    setState(() {
      _closed.add(popup.id);
      _banners = _banners.where((b) => b.popup.id != popup.id).toList();
      if (_chosen == popup.id) _chosen = null;
      if (_page >= _banners.length) _page = 0;
    });
    _restartRotation();
  }

  /// Проверка видимости после ближайшего кадра; уже ждёт — не повторяется.
  bool _checking = false;

  void _afterFrame() {
    if (_checking) return;
    _checking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      _checkVisible();
    });
  }

  /// Баннер на экране стал виден: `show`, раз за отрисовку группы. Пока на месте есть
  /// не показанный баннер, проверка повторяется после каждого следующего кадра: его могла
  /// вывести на экран раскладка без прокрутки (над ним что-то сжалось). Кадры она не
  /// заказывает — на неподвижном экране не работает.
  void _checkVisible() {
    final engine = _engine;
    if (!mounted || engine == null || _banners.isEmpty) return;
    final current = _carousel
        ? <_Banner>[_banners[_page.clamp(0, _banners.length - 1)]]
        : _visible;
    if (current.every((banner) => _shown.contains(banner.popup.id))) return;
    _afterFrame();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    if (!TickerMode.valuesOf(context).enabled) return;
    for (final banner in current) {
      final id = banner.popup.id;
      if (_shown.contains(id) || !_onScreen(_keys[id])) continue;
      _shown.add(id);
      unawaited(engine.bannerShown(banner.popup));
    }
  }

  bool _onScreen(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    if (box.size.isEmpty) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    var visible = rect.intersect(screen);
    final scroll = Scrollable.maybeOf(context);
    final viewport = scroll?.context.findRenderObject();
    if (viewport is RenderBox && viewport.attached && viewport.hasSize) {
      visible = visible.intersect(
        viewport.localToGlobal(Offset.zero) & viewport.size,
      );
    }
    return visible.width > 0 && visible.height > 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _afterFrame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engine?.changes.removeListener(_reload);
    _scroll?.removeListener(_checkVisible);
    _rotate?.cancel();
    _disposeActions();
    super.dispose();
  }

  Widget _banner(_Banner banner, double width, double height) {
    final engine = _engine!;
    final popup = banner.popup;
    return KeyedSubtree(
      key: _keys.putIfAbsent(popup.id, GlobalKey.new),
      child: PopupV3LiveScope(
        design: banner.design,
        actions: _actions.putIfAbsent(popup.id, () => engine.actionsOf(popup)),
        texts: PopupV3Texts.device,
        onClose: () => _close(popup),
        // Ссылку открыл хост: баннер — часть экрана и остаётся.
        onDismiss: () {},
        clock: engine.clock,
        child: Material(
          type: MaterialType.transparency,
          child: PopupV3FrameView(
            design: banner.design,
            layout: PopupV3Layout.inline,
            screen: Size(width, height),
            maxWidth: width,
            maxHeight: double.infinity,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_engine == null || _banners.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final height = MediaQuery.sizeOf(context).height;
        if (!_carousel) {
          final chosen = _visible;
          if (chosen.isEmpty) return const SizedBox.shrink();
          return _banner(chosen.first, width, height);
        }
        final page = _page.clamp(0, _banners.length - 1);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity.abs() < 100) return;
                final rtl = Directionality.of(context) == TextDirection.rtl;
                final forward = (velocity < 0) != rtl;
                _go(page + (forward ? 1 : -1), byHand: true);
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey<int>(_banners[page].popup.id),
                  child: _banner(_banners[page], width, height),
                ),
              ),
            ),
            if (_banners.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (var index = 0; index < _banners.length; index++)
                      Container(
                        key: ValueKey<String>('banner-dot-$index'),
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index == page
                              ? const Color(0xff71717a)
                              : const Color(0x4d71717a),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
