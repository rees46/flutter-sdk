import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../personalization_colors.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_icon_button.dart';

/// Раздел меню каталога: узел дерева.
class PersonalizationDrawerItem {
  const PersonalizationDrawerItem({
    required this.id,
    required this.title,
    this.children = const <PersonalizationDrawerItem>[],
  });

  /// Идентификатор раздела, один на всё дерево.
  final String id;
  final String title;

  /// Подразделы. Пусто — раздел выбирается, а не открывается.
  final List<PersonalizationDrawerItem> children;
}

/// Меню каталога на весь экран: дерево разделов по уровням.
///
/// Источник: Figma Mobile SDK UI Kit, фреймы Drawer/Catalog (815:14081), Drawer/Menuitem
/// (735:21277) и Scrollbar (746:21622).
///
/// Первый экран — разделы верхнего уровня. Раздел с подразделами открывает следующий
/// экран: его подразделы, и под каждым сразу его собственные. Раздел без подразделов —
/// [onSelect]. Какой экран открыт, помнит само меню; «назад», в том числе системное,
/// возвращает на экран выше, туда же, где его список был прокручен.
///
/// Заголовок — Text/Primary, «назад» — Text/Secondary, крестик — Text/Hint: так меню
/// собрано на экране каталога.
///
/// Фон — до краёв экрана, содержимое — в безопасной зоне. Полоса прокрутки видна, когда
/// список длиннее экрана; за неё не тянут.
class PersonalizationDrawer extends StatefulWidget {
  const PersonalizationDrawer({
    super.key,
    required this.title,
    required this.items,
    this.activeId,
    this.onSelect,
    this.onBack,
    this.onClose,
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.iconBuilder,
  });

  /// Заголовок первого экрана («Каталог»); дальше — название открытого раздела.
  final String title;
  final List<PersonalizationDrawerItem> items;

  /// Текущий раздел: цвета Text/Brand, со второго уровня — с уголком перед названием.
  final String? activeId;

  /// Выбран раздел без подразделов.
  final ValueChanged<PersonalizationDrawerItem>? onSelect;

  /// Меню вернулось на экран выше.
  final VoidCallback? onBack;

  /// Нажат крестик; меню прячет хост. `null` — без крестика.
  final VoidCallback? onClose;

  /// Подписи кнопок для скринридера.
  final String backLabel;
  final String closeLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<PersonalizationDrawer> createState() => _PersonalizationDrawerState();
}

/// Открытый раздел.
class _OpenItem {
  _OpenItem(this.item, this.level, this.returnOffset);

  PersonalizationDrawerItem item;

  /// Уровень раздела в дереве, с единицы.
  final int level;

  /// Где был прокручен экран, с которого раздел открыли.
  final double returnOffset;
}

class _PersonalizationDrawerState extends State<PersonalizationDrawer> {
  final List<_OpenItem> _path = <_OpenItem>[];
  ScrollController _controller = ScrollController();

  /// Прокрутка списка для полосы. `null` — ещё не известна.
  final ValueNotifier<ScrollMetrics?> _scroll = ValueNotifier<ScrollMetrics?>(
    null,
  );

  @override
  void didUpdateWidget(PersonalizationDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.items, widget.items)) return;
    // Дерево новое: открытые разделы ищутся в нём по идентификаторам. Пропавший
    // закрывается вместе с теми, что глубже.
    for (int index = 0; index < _path.length; index++) {
      final item = _find(widget.items, _path[index].item.id);
      if (item == null || item.children.isEmpty) {
        final offset = _path[index].returnOffset;
        _path.removeRange(index, _path.length);
        _resetScroll(offset);
        return;
      }
      _path[index].item = item;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static PersonalizationDrawerItem? _find(
    List<PersonalizationDrawerItem> items,
    String id,
  ) {
    for (final item in items) {
      if (item.id == id) return item;
      final found = _find(item.children, id);
      if (found != null) return found;
    }
    return null;
  }

  void _press(PersonalizationDrawerItem item, int level) {
    if (item.children.isEmpty) {
      widget.onSelect?.call(item);
      return;
    }
    setState(() {
      _path.add(
        _OpenItem(item, level, _controller.hasClients ? _controller.offset : 0),
      );
      _resetScroll(0);
    });
  }

  void _back() {
    if (_path.isEmpty) return;
    setState(() => _resetScroll(_path.removeLast().returnOffset));
    widget.onBack?.call();
  }

  /// У каждого экрана своя прокрутка: список с новым контроллером строится заново.
  void _resetScroll(double offset) {
    final old = _controller;
    _controller = ScrollController(initialScrollOffset: offset);
    _scroll.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Строки открытого экрана с их уровнями.
  List<(PersonalizationDrawerItem, int)> get _rows {
    if (_path.isEmpty) {
      return <(PersonalizationDrawerItem, int)>[
        for (final item in widget.items) (item, 1),
      ];
    }
    final level = _path.last.level + 1;
    return <(PersonalizationDrawerItem, int)>[
      for (final item in _path.last.item.children) ...[
        (item, level),
        // Глубже четвёртого уровня макета строк нет: такие разделы — на своём экране.
        if (level < _DrawerRow.maxLevel)
          for (final child in item.children) (child, level + 1),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = PersonalizationTheme.of(context).colors;
    return PopScope<Object?>(
      canPop: _path.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ColoredBox(
        color: colors.backgroundGeneric,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(PersonalizationSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _title(context),
                Expanded(child: _list(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    Widget button(String icon, Color color, String label, VoidCallback onTap) =>
        PersonalizationIconTap(
          icon: icon,
          size: 24,
          color: color,
          label: label,
          onTap: onTap,
          iconBuilder: widget.iconBuilder,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: PersonalizationSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PersonalizationSpacing.md,
        children: <Widget>[
          if (_path.isNotEmpty)
            button(
              PersonalizationIcons.angleLargeLeft,
              colors.textSecondary,
              widget.backLabel,
              _back,
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                _path.isEmpty ? widget.title : _path.last.item.title,
                style: TextStyle(
                  fontSize: 20,
                  height: 24 / 20,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                  fontFamily: theme.fontFamily.familyFor(FontWeight.w600),
                  package: theme.fontFamily.package,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          if (widget.onClose != null)
            button(
              PersonalizationIcons.crossLarge,
              colors.textHint,
              widget.closeLabel,
              widget.onClose!,
            ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final rows = _rows;
    return Stack(
      // Полоса стоит в правом поле меню, вне списка.
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: <Widget>[
        NotificationListener<Notification>(
          onNotification: (notification) {
            switch (notification) {
              case ScrollMetricsNotification(:final metrics):
              case ScrollUpdateNotification(:final metrics):
                _scroll.value = metrics.copyWith();
            }
            return false;
          },
          child: ListView.builder(
            key: ValueKey<String?>(_path.isEmpty ? null : _path.last.item.id),
            controller: _controller,
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final (item, level) = rows[index];
              return _DrawerRow(
                item: item,
                level: math.min(level, _DrawerRow.maxLevel),
                active: item.id == widget.activeId,
                onTap: () => _press(item, level),
                iconBuilder: widget.iconBuilder,
              );
            },
          ),
        ),
        PositionedDirectional(
          end: -_ScrollbarPainter.width,
          top: 0,
          bottom: 0,
          width: _ScrollbarPainter.width,
          child: IgnorePointer(
            child: ValueListenableBuilder<ScrollMetrics?>(
              valueListenable: _scroll,
              builder: (context, metrics, _) =>
                  metrics == null ||
                      !metrics.hasContentDimensions ||
                      metrics.maxScrollExtent <= 0
                  ? const SizedBox.shrink()
                  : CustomPaint(
                      painter: _ScrollbarPainter(
                        colors: theme.colors,
                        radius: theme.radius.rounded,
                        metrics: metrics,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Строка меню: раздел своего уровня.
class _DrawerRow extends StatelessWidget {
  const _DrawerRow({
    required this.item,
    required this.level,
    required this.active,
    required this.onTap,
    required this.iconBuilder,
  });

  /// Уровней в макете четыре.
  static const int maxLevel = 4;

  static const double _iconSize = 24;
  static const double _gap = PersonalizationSpacing.md;

  final PersonalizationDrawerItem item;
  final int level;
  final bool active;
  final VoidCallback onTap;
  final PersonalizationIconBuilder? iconBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final hasChildren = item.children.isNotEmpty;
    final top = level == 1;
    // Отступ подписи: 32, 40, 48 на уровнях 2–4. Уголок текущего раздела встаёт внутрь.
    final double indent = top ? 0 : 32 + (level - 2) * 8;
    final weight = top || hasChildren ? FontWeight.w600 : FontWeight.w400;

    return Semantics(
      container: true,
      button: true,
      selected: active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: top ? 40 : 32),
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: active && !top ? indent - _iconSize - _gap : indent,
            ),
            child: Row(
              spacing: _gap,
              children: <Widget>[
                if (active && !top) _icon(context, colors.textBrand),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 24 / 16,
                      letterSpacing: 0,
                      fontWeight: weight,
                      fontFamily: theme.fontFamily.familyFor(weight),
                      package: theme.fontFamily.package,
                      color: active
                          ? colors.textBrand
                          : weight == FontWeight.w600
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                ),
                if (top && hasChildren) _icon(context, colors.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(BuildContext context, Color color) => SizedBox.square(
    dimension: _iconSize,
    child: iconBuilder?.call(
      context,
      PersonalizationIcons.angleRight,
      _iconSize,
      color,
    ),
  );
}

/// Полоса прокрутки: дорожка 10 Line/Generic Subtle, в ней бегунок 6 Line/Generic.
class _ScrollbarPainter extends CustomPainter {
  const _ScrollbarPainter({
    required this.colors,
    required this.radius,
    required this.metrics,
  });

  static const double width = 10;
  static const double _padding = 2;

  /// Короче бегунок не бывает: в длинном списке он иначе превратился бы в точку.
  static const double _minThumb = 24;

  final PersonalizationColors colors;
  final double radius;
  final ScrollMetrics metrics;

  @override
  void paint(Canvas canvas, Size size) {
    final corner = Radius.circular(radius);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, corner),
      Paint()..color = colors.lineGenericSubtle,
    );
    final length = size.height - _padding * 2;
    if (length <= 0) return;
    final content = metrics.viewportDimension + metrics.maxScrollExtent;
    final thumb = math.min(
      length,
      math.max(_minThumb, length * metrics.viewportDimension / content),
    );
    final progress = (metrics.pixels / metrics.maxScrollExtent).clamp(0, 1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          _padding,
          _padding + (length - thumb) * progress,
          size.width - _padding * 2,
          thumb,
        ),
        corner,
      ),
      Paint()..color = colors.lineGeneric,
    );
  }

  @override
  bool shouldRepaint(_ScrollbarPainter old) =>
      old.colors != colors || old.radius != radius || old.metrics != metrics;
}
