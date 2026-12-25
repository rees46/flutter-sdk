import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../personalization_elevation.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'owned_route.dart';

/// Пункт выпадающего меню.
class PersonalizationDropdownItem {
  const PersonalizationDropdownItem({required this.label, this.enabled = true});

  final String label;

  /// `false` — пункт виден, но не выбирается.
  final bool enabled;
}

/// Выпадающее меню: список под тем, из чего открыто, с одним выбранным пунктом.
///
/// Источник: Figma Mobile SDK UI Kit, фреймы Dropdown (733:18862) и Dropdown/Menuitem
/// (733:18837).
///
/// Виджет рисует якорь через [builder] — кнопку или поле типа Select; зовёт его `open`,
/// и меню раскрывается. То же без виджета — [show]. Закрывают его выбор, касание мимо и
/// системное «назад», а ещё уход самого якоря или его экрана: без них меню не остаётся и
/// под другим экраном не ждёт. Ширина — по пунктам, но не уже якоря. Не помещается под якорем —
/// раскрывается над ним; длиннее экрана — прокручивается.
class PersonalizationDropdown extends StatefulWidget {
  const PersonalizationDropdown({
    super.key,
    required this.items,
    this.selectedIndex,
    this.onSelected,
    required this.builder,
    this.dismissLabel = 'Dismiss',
    this.iconBuilder,
  });

  final List<PersonalizationDropdownItem> items;

  /// Выбранный пункт. `null` — ничего не выбрано.
  final int? selectedIndex;

  /// Пункт выбран. Что рисовать выбранным, решает хост.
  final ValueChanged<int>? onSelected;

  /// Якорь меню; `open` раскрывает его.
  final Widget Function(BuildContext context, VoidCallback open) builder;

  /// Подпись для скринридера: закрыть меню касанием мимо.
  final String dismissLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Раскрывает меню под виджетом [anchor]. Отдаёт выбранный пункт или `null`, если меню
  /// закрыли без выбора.
  static Future<int?> show(
    BuildContext anchor, {
    required List<PersonalizationDropdownItem> items,
    int? selectedIndex,
    String dismissLabel = 'Dismiss',
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    )?
    iconBuilder,
  }) {
    return Navigator.of(anchor).push(
      _route(
        anchor,
        items: items,
        selectedIndex: selectedIndex,
        dismissLabel: dismissLabel,
        iconBuilder: iconBuilder,
      ),
    );
  }

  static _DropdownRoute _route(
    BuildContext anchor, {
    required List<PersonalizationDropdownItem> items,
    required int? selectedIndex,
    required String dismissLabel,
    required Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    )?
    iconBuilder,
  }) {
    final box = anchor.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
    return _DropdownRoute(
      anchor: box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
      // Меню живёт вне поддерева якоря: яркость кита и направление берутся у него.
      brightness: PersonalizationTheme.brightnessOf(anchor),
      textDirection: Directionality.of(anchor),
      dismissLabel: dismissLabel,
      menu: (select) => PersonalizationDropdownMenu(
        items: items,
        selectedIndex: selectedIndex,
        onSelected: select,
        iconBuilder: iconBuilder,
      ),
    );
  }

  @override
  State<PersonalizationDropdown> createState() =>
      _PersonalizationDropdownState();
}

class _PersonalizationDropdownState extends State<PersonalizationDropdown> {
  final OwnedRoute _menu = OwnedRoute();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _menu.check(context);
  }

  @override
  void dispose() {
    _menu.close();
    super.dispose();
  }

  Future<void> _open() async {
    if (!mounted) return;
    final index = await _menu.push(
      Navigator.of(context),
      PersonalizationDropdown._route(
        context,
        items: widget.items,
        selectedIndex: widget.selectedIndex,
        dismissLabel: widget.dismissLabel,
        iconBuilder: widget.iconBuilder,
      ),
    );
    if (index != null && mounted) widget.onSelected?.call(index);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _open);
}

/// Само меню, без якоря и раскрытия: плашка с пунктами, для мест, где её показывает хост.
///
/// Background/Modal, радиус Button MD, поля 4, зазор 2, тень Elevation 2. Пункт высотой
/// 32, выбранный — на Text/Brand с галкой.
class PersonalizationDropdownMenu extends StatefulWidget {
  const PersonalizationDropdownMenu({
    super.key,
    required this.items,
    this.selectedIndex,
    this.onSelected,
    this.iconBuilder,
  });

  final List<PersonalizationDropdownItem> items;
  final int? selectedIndex;
  final ValueChanged<int>? onSelected;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<PersonalizationDropdownMenu> createState() =>
      _PersonalizationDropdownMenuState();
}

class _PersonalizationDropdownMenuState
    extends State<PersonalizationDropdownMenu> {
  final GlobalKey _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Длинное меню открывается на выбранном пункте. Прокручивается только оно само, а не
    // прокрутка, в которой оно стоит.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selected = _selected.currentContext;
      final box = selected?.findRenderObject();
      if (selected == null || box == null) return;
      Scrollable.of(selected).position.ensureVisible(box, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundModal,
        borderRadius: BorderRadius.circular(theme.radius.buttonMd),
        boxShadow: <BoxShadow>[
          for (final shadow in PersonalizationElevation.e2)
            shadow.copyWith(color: colors.shadowHeavy),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(PersonalizationSpacing.sm),
        child: IntrinsicWidth(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: PersonalizationSpacing.xs,
              children: <Widget>[
                for (final (index, item) in widget.items.indexed)
                  _item(context, theme, index, item),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    PersonalizationTheme theme,
    int index,
    PersonalizationDropdownItem item,
  ) {
    final colors = theme.colors;
    final selected = index == widget.selectedIndex;
    final enabled = item.enabled && widget.onSelected != null;
    final color = selected
        ? colors.textLightPrimary
        : item.enabled
        ? colors.textSecondary
        : colors.textHint;
    return Semantics(
      key: selected ? _selected : null,
      container: true,
      button: true,
      selected: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => widget.onSelected!(index) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: PersonalizationSpacing.sm,
            horizontal: PersonalizationSpacing.lg,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.textBrand : null,
            borderRadius: BorderRadius.circular(theme.radius.md),
          ),
          child: Row(
            spacing: PersonalizationSpacing.md,
            children: <Widget>[
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    height: 24 / 16,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w400,
                    fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                    package: theme.fontFamily.package,
                    color: color,
                  ),
                ),
              ),
              if (selected)
                SizedBox.square(
                  dimension: _checkSize,
                  child: widget.iconBuilder?.call(
                    context,
                    PersonalizationIcons.checkLarge,
                    _checkSize,
                    color,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _checkSize = 20;
}

class _DropdownRoute extends PopupRoute<int> {
  _DropdownRoute({
    required this.anchor,
    required this.brightness,
    required this.textDirection,
    required this.dismissLabel,
    required this.menu,
  });

  final Rect anchor;
  final Brightness brightness;
  final TextDirection textDirection;
  final String dismissLabel;
  final Widget Function(ValueChanged<int> select) menu;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => dismissLabel;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 120);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final insets =
        MediaQuery.paddingOf(context) +
        EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom);
    return Directionality(
      textDirection: textDirection,
      child: PersonalizationBrightness(
        brightness: brightness,
        // Над меню нет Material, и Text взял бы аварийный стиль приложения.
        child: DefaultTextStyle(
          style: const TextStyle(),
          child: CustomSingleChildLayout(
            delegate: _DropdownLayout(
              anchor: anchor,
              insets: insets,
              textDirection: textDirection,
            ),
            child: FadeTransition(
              opacity: animation,
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                child: ClosesWhenCovered(
                  child: menu((index) => Navigator.of(context).pop(index)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Место меню на экране: под якорем, по его началу; не влезает — над ним; не влезает и
/// там — сколько видно, с прокруткой внутри.
class _DropdownLayout extends SingleChildLayoutDelegate {
  const _DropdownLayout({
    required this.anchor,
    required this.insets,
    required this.textDirection,
  });

  final Rect anchor;
  final EdgeInsets insets;
  final TextDirection textDirection;

  /// До якоря и до краёв экрана.
  static const double _gap = PersonalizationSpacing.sm;
  static const double _edge = PersonalizationSpacing.md;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final maxWidth = math.max(0.0, size.width - _edge * 2);
    return BoxConstraints(
      minWidth: math.min(anchor.width, maxWidth),
      maxWidth: maxWidth,
      maxHeight: math.max(0, size.height - insets.vertical - _edge * 2),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double top = insets.top + _edge;
    final double bottom = size.height - insets.bottom - _edge;
    double y = anchor.bottom + _gap;
    if (y + childSize.height > bottom) {
      final above = anchor.top - _gap - childSize.height;
      y = above >= top ? above : math.max(top, bottom - childSize.height);
    }
    final double x = textDirection == TextDirection.rtl
        ? anchor.right - childSize.width
        : anchor.left;
    return Offset(
      x.clamp(_edge, math.max(_edge, size.width - _edge - childSize.width)),
      y,
    );
  }

  @override
  bool shouldRelayout(_DropdownLayout old) =>
      old.anchor != anchor ||
      old.insets != insets ||
      old.textDirection != textDirection;
}
