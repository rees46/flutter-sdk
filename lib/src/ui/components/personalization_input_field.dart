import 'dart:math' as math;

import 'package:flutter/material.dart'
    show InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../personalization_colors.dart';
import '../personalization_theme.dart';
import '../personalization_icons.dart';
import 'personalization_field_label.dart';
import 'personalization_field_message.dart';

/// Размер поля ввода.
enum PersonalizationInputFieldSize { lg, md, sm }

/// Тип поля ввода.
///
/// - [number] — число с кнопками минус и плюс, см. [PersonalizationInputField.min],
///   [PersonalizationInputField.max], [PersonalizationInputField.step];
/// - [password] — скрытый текст, иконка справа показывает и прячет его.
enum PersonalizationInputFieldType { search, input, select, number, password }

/// Поле ввода дизайн-системы.
///
/// Источник: Figma Mobile SDK UI Kit, секция Input (167:3746), фрейм Input Field (205:10194).
/// Матрица: 3 размера x 5 состояний x 4 типа; тип password собран на тех же размерах.
///
/// Состояния из макета не задаются снаружи, а выводятся из самого поля: Default — пусто,
/// Filled — есть текст, Focus — поле в фокусе, Disabled — [enabled]. Danger — [danger]:
/// рамка, подпись и сообщение Semantic/Danger, и в фокусе тоже.
///
/// Тип Input бывает многострочным, см. [multiline].
///
/// Над полем — подпись [label], под ним — сообщение [message]; без них поле рисуется
/// одно.
///
/// Иконки отдаются путями к SVG-ассетам: пакет не рисует SVG сам,
/// отрисовку выбирает потребитель через [iconBuilder].
///
/// Поле построено на [TextField] ради выделения и меню копирования. [TextField]
/// требует в предках `Material` и `MaterialLocalizations`. Первое компонент
/// добавляет сам, так что его можно класть в любой оверлей. Второе даёт
/// `MaterialApp`; в `CupertinoApp` нужно добавить делегат:
/// ```dart
/// CupertinoApp(
///   localizationsDelegates: [DefaultMaterialLocalizations.delegate],
/// )
/// ```
class PersonalizationInputField extends StatefulWidget {
  const PersonalizationInputField({
    super.key,
    this.controller,
    this.placeholder,
    this.size = PersonalizationInputFieldSize.lg,
    this.type = PersonalizationInputFieldType.search,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onSelectTap,
    this.iconBuilder,
    this.label,
    this.message,
    this.danger = false,
    this.min,
    this.max,
    this.step = 1,
    this.onNumberChanged,
    this.clearLabel = 'Clear',
    this.decreaseLabel = 'Decrease',
    this.increaseLabel = 'Increase',
    this.showPasswordLabel = 'Show password',
    this.hidePasswordLabel = 'Hide password',
    this.multiline = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints = const <String>[],
    this.scrollPadding = const EdgeInsets.all(20),
    this.iconEnd,
    this.iconEndColor,
    this.iconEndLabel,
    this.focusNode,
    this.autocorrect,
  }) : assert(step > 0);

  final TextEditingController? controller;
  final String? placeholder;
  final PersonalizationInputFieldSize size;
  final PersonalizationInputFieldType type;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  /// Кнопка «искать» на клавиатуре у типа Search, «готово» у остальных.
  final ValueChanged<String>? onSubmitted;

  /// Нажатие на крестик у типа Search. Поле очищается в любом случае.
  final VoidCallback? onClear;

  /// Нажатие на поле у типа Select: список открывает потребитель.
  final VoidCallback? onSelectTap;

  /// Подпись над полем. `null` — без подписи.
  final String? label;

  /// Сообщение под полем: подсказка или, при [danger], ошибка. `null` — без него.
  final String? message;

  /// Ошибка в поле. Недоступное поле ([enabled] `false`) её не показывает.
  final bool danger;

  /// Границы числа у типа Number: у границы кнопка гаснет, введённое вне границ
  /// приводится к ним, когда ввод закончен.
  final num? min;
  final num? max;

  /// На сколько кнопки типа Number меняют число.
  final num step;

  /// Число типа Number изменилось — кнопкой или вводом. [onChanged] зовётся тоже.
  /// Пустое поле и недописанное число сюда не приходят.
  final ValueChanged<num>? onNumberChanged;

  /// Много строк — у типа Input: поле не ниже двух с половиной строк, текст сверху, растёт
  /// до шести строк и дальше прокручивается внутри. Return — новая строка, поэтому
  /// [onSubmitted] не зовётся. На другие типы не влияет.
  final bool multiline;

  /// Клавиатура поля вместо той, что даёт тип: телефон, почта. `null` — по типу (у
  /// Number — цифры, у Password — видимый пароль, у многострочного — текст со строками).
  final TextInputType? keyboardType;

  /// Кнопка действия на клавиатуре вместо той, что даёт тип: «дальше» в форме. `null` —
  /// «искать» у Search, новая строка у многострочного, «готово» у остальных.
  final TextInputAction? textInputAction;

  /// Что автозаполнение системы может подставить в поле
  /// (`AutofillHints.telephoneNumber`, `AutofillHints.email`). По умолчанию пусто — как
  /// у [TextField]: поле участвует в автозаполнении без подсказок, как до этого
  /// параметра; `null` — автозаполнение у поля выключено.
  final Iterable<String>? autofillHints;

  /// Сколько места вокруг поля держать видимым, когда к нему прокручивают (клавиатура
  /// открылась): снизу — чтобы кнопка под полем не уходила под клавиатуру.
  final EdgeInsets scrollPadding;

  /// Иконка справа в однострочном поле типа Input — признак, а не кнопка: например,
  /// «подтверждено» (`PersonalizationIcons.checkRosetteFill`). Размер — иконки поля
  /// (32 · 24 · 24), от правого края — тот же отступ, что у текста слева, от текста — 8.
  /// `null` — без неё; у других типов и у многострочного поля не рисуется.
  final String? iconEnd;

  /// Цвет [iconEnd]; `null` — Text/Hint.
  final Color? iconEndColor;

  /// Что скринридер читает за [iconEnd] («Verified»); `null` — иконку он пропускает.
  final String? iconEndLabel;

  /// Фокус поля, если хосту нужно ставить его сам (перевести к полю с ошибкой);
  /// `null` — поле держит свой.
  final FocusNode? focusNode;

  /// Автоисправление клавиатуры; `null` — как у [TextField] (у Password выключено
  /// всегда). Имена — `false`: исправление подменяет фамилии.
  final bool? autocorrect;

  /// Подписи кнопок-иконок для скринридера: крестик Search, минус и плюс Number, иконка
  /// Password (по тому, что она сделает).
  final String clearLabel;
  final String decreaseLabel;
  final String increaseLabel;
  final String showPasswordLabel;
  final String hidePasswordLabel;

  /// Как нарисовать иконку заданного размера и цвета из ассета. Не задан —
  /// место под иконку остаётся пустым, но отступы сохраняются.
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<PersonalizationInputField> createState() =>
      _PersonalizationInputFieldState();
}

class _PersonalizationInputFieldState extends State<PersonalizationInputField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final FocusNode _ownFocusNode = FocusNode();

  FocusNode get _focusNode => widget.focusNode ?? _ownFocusNode;

  /// Поле остаётся тем же, когда над или под ним появляется текст: ошибка приходит во
  /// время ввода, и терять из-за неё фокус нельзя.
  final GlobalKey _fieldKey = GlobalKey();
  bool _focused = false;
  bool _revealed = false;

  bool get _ownsController => widget.controller == null;

  bool get _danger => widget.danger && widget.enabled;

  bool get _multiline =>
      widget.multiline && widget.type == PersonalizationInputFieldType.input;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(PersonalizationInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.focusNode ?? _ownFocusNode;
    if (old != _focusNode) {
      old.removeListener(_onFocusChanged);
      _focusNode.addListener(_onFocusChanged);
      _focused = _focusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _ownFocusNode.dispose();
    _controller.removeListener(_onTextChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) _normalizeNumber();
    setState(() => _focused = _focusNode.hasFocus);
  }

  void _onTextChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final field = KeyedSubtree(key: _fieldKey, child: _field(context));
    final label = widget.label;
    final message = widget.message;
    if (label == null && message == null) return field;

    final state = !widget.enabled
        ? PersonalizationFieldState.disabled
        : _danger
        ? PersonalizationFieldState.danger
        : PersonalizationFieldState.normal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (label != null)
          // Скринридер читает подпись у самого поля.
          ExcludeSemantics(
            child: PersonalizationFieldLabel(
              text: label,
              size: widget.size,
              state: state,
            ),
          ),
        field,
        if (message != null)
          PersonalizationFieldMessage(
            text: message,
            size: widget.size,
            state: state,
          ),
      ],
    );
  }

  Widget _field(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final metrics = _inputMetrics[widget.size]!;
    final filled = _controller.text.isNotEmpty;

    final style = TextStyle(
      fontSize: metrics.fontSize,
      height: metrics.lineHeight / metrics.fontSize,
      letterSpacing: metrics.letterSpacing,
      fontWeight: FontWeight.w400,
      fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
      package: theme.fontFamily.package,
      color: filled && widget.enabled ? colors.textPrimary : colors.textHint,
    );

    // Рамка добавляется к размеру сверх отступов, поэтому отступ уменьшен на её
    // толщину: иначе поле выходит на 2px выше макета.
    final double inset = metrics.paddingVertical - _border;
    final start = _start(context, colors, metrics, inset);
    final end = _end(context, colors, metrics, inset);

    final field = Container(
      decoration: BoxDecoration(
        color: widget.enabled
            ? colors.backgroundInput
            : colors.backgroundInputDisabled,
        borderRadius: BorderRadius.circular(
          theme.radius.resolve(metrics.radius),
        ),
        border: Border.all(
          color: !widget.enabled
              ? colors.lineInput
              : _danger
              ? colors.semanticDanger
              : _focused
              ? colors.lineInputFocus
              : colors.lineInput,
          width: _border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ?start,
          Expanded(
            child: _body(
              style,
              colors,
              // Высота многострочного поля — в строках, с учётом системного шрифта.
              MediaQuery.textScalerOf(context).scale(metrics.lineHeight),
              // По направлению текста: в RTL строка зеркалится, отступы — с ней.
              EdgeInsetsDirectional.only(
                start: start == null ? _textInset(metrics) - _border : 0,
                end: end == null ? _textInset(metrics) - _border : 0,
                top: inset,
                bottom: inset,
              ),
            ),
          ),
          ?end,
        ],
      ),
    );

    // Select — не поле ввода: список открывает потребитель по нажатию на всю строку.
    if (widget.type == PersonalizationInputFieldType.select) {
      return Semantics(
        container: true,
        button: true,
        enabled: widget.enabled,
        label: widget.label,
        child: GestureDetector(
          onTap: widget.enabled ? widget.onSelectTap : null,
          child: field,
        ),
      );
    }
    return field;
  }

  /// Отступ текста от края поля, у которого нет иконки.
  double _textInset(_InputMetrics metrics) => switch (widget.type) {
    PersonalizationInputFieldType.search ||
    PersonalizationInputFieldType.number => metrics.paddingVertical,
    PersonalizationInputFieldType.input => metrics.paddingInput,
    PersonalizationInputFieldType.select ||
    PersonalizationInputFieldType.password => metrics.paddingSelectStart,
  };

  /// Иконка перед текстом вместе с отступами.
  Widget? _start(
    BuildContext context,
    PersonalizationColors colors,
    _InputMetrics metrics,
    double inset,
  ) => switch (widget.type) {
    PersonalizationInputFieldType.search => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(inset, inset, _gap, inset),
      child: _icon(
        context,
        PersonalizationIcons.magnifier,
        metrics,
        colors.textSecondary,
      ),
    ),
    PersonalizationInputFieldType.number => _stepButton(
      context,
      colors,
      metrics,
      inset,
      direction: -1,
    ),
    _ => null,
  };

  /// Иконка после текста вместе с отступами.
  Widget? _end(
    BuildContext context,
    PersonalizationColors colors,
    _InputMetrics metrics,
    double inset,
  ) {
    final padding = EdgeInsetsDirectional.fromSTEB(_gap, inset, inset, inset);
    switch (widget.type) {
      case PersonalizationInputFieldType.input:
        final icon = widget.iconEnd;
        if (icon == null || _multiline) return null;
        final mark = Padding(
          // Справа — отступ текста типа Input: иконка стоит там, где кончился бы текст.
          padding: EdgeInsetsDirectional.fromSTEB(
            _gap,
            inset,
            metrics.paddingInput - _border,
            inset,
          ),
          child: _icon(
            context,
            icon,
            metrics,
            widget.iconEndColor ?? colors.textHint,
          ),
        );
        // Значок — часть поля: нажатие на него ставит фокус в поле, как на текст.
        final tappable = GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.enabled ? _focusNode.requestFocus : null,
          child: mark,
        );
        final label = widget.iconEndLabel;
        return label == null
            ? ExcludeSemantics(child: tappable)
            : Semantics(container: true, label: label, child: tappable);
      case PersonalizationInputFieldType.search:
        // Крестик — это очистка, поэтому он появляется только когда есть что чистить.
        if (_controller.text.isEmpty || !widget.enabled) return null;
        return _iconButton(
          context,
          asset: PersonalizationIcons.cross,
          label: widget.clearLabel,
          color: colors.textHint,
          metrics: metrics,
          padding: padding,
          onTap: _clear,
        );
      case PersonalizationInputFieldType.select:
        return Padding(
          padding: padding,
          child: _icon(
            context,
            PersonalizationIcons.angleDown,
            metrics,
            colors.textHint,
          ),
        );
      case PersonalizationInputFieldType.password:
        return _iconButton(
          context,
          asset: PersonalizationIcons.eyeSlash,
          label: _revealed
              ? widget.hidePasswordLabel
              : widget.showPasswordLabel,
          // Показанного пароля в макете нет: та же иконка цвета Text/Brand.
          color: _revealed && widget.enabled
              ? colors.textBrand
              : colors.textHint,
          metrics: metrics,
          padding: padding,
          onTap: widget.enabled
              ? () => setState(() => _revealed = !_revealed)
              : null,
        );
      case PersonalizationInputFieldType.number:
        return _stepButton(context, colors, metrics, inset, direction: 1);
    }
  }

  Widget _stepButton(
    BuildContext context,
    PersonalizationColors colors,
    _InputMetrics metrics,
    double inset, {
    required int direction,
  }) {
    final minus = direction < 0;
    final number = _number;
    final bound = minus ? widget.min : widget.max;
    final atBound =
        number != null &&
        bound != null &&
        (minus ? number <= bound : number >= bound);
    final enabled = widget.enabled && !atBound;
    return _iconButton(
      context,
      asset: minus
          ? PersonalizationIcons.minusLarge
          : PersonalizationIcons.plusLarge,
      label: minus ? widget.decreaseLabel : widget.increaseLabel,
      color: enabled ? colors.textSecondary : colors.textHint,
      metrics: metrics,
      padding: minus
          ? EdgeInsetsDirectional.fromSTEB(inset, inset, _gap, inset)
          : EdgeInsetsDirectional.fromSTEB(_gap, inset, inset, inset),
      onTap: enabled ? () => _stepBy(direction) : null,
    );
  }

  /// Кнопка-иконка поля: нажимается вместе с отступами до краёв и до текста.
  Widget _iconButton(
    BuildContext context, {
    required String asset,
    required String label,
    required Color color,
    required _InputMetrics metrics,
    required EdgeInsetsGeometry padding,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: _icon(context, asset, metrics, color),
        ),
      ),
    );
  }

  Widget _body(
    TextStyle style,
    PersonalizationColors colors,
    double lineHeight,
    EdgeInsetsGeometry padding,
  ) {
    if (widget.type == PersonalizationInputFieldType.select) {
      final filled = _controller.text.isNotEmpty;
      return Padding(
        padding: padding,
        child: Text(
          filled ? _controller.text : (widget.placeholder ?? ''),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    final number = widget.type == PersonalizationInputFieldType.number;
    final password = widget.type == PersonalizationInputFieldType.password;
    // TextField требует предка Material — без этой обёртки он падает на ассерте
    // везде, кроме Scaffold. Прозрачный тип ничего не рисует поверх нашего фона.
    Widget field = Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
        onChanged: _changed,
        onSubmitted: _submitted,
        textInputAction:
            widget.textInputAction ??
            (widget.type == PersonalizationInputFieldType.search
                ? TextInputAction.search
                : _multiline
                ? TextInputAction.newline
                : TextInputAction.done),
        minLines: _multiline ? 1 : null,
        maxLines: _multiline ? _maxLines : 1,
        textAlignVertical: _multiline ? TextAlignVertical.top : null,
        textAlign: number ? TextAlign.center : TextAlign.start,
        keyboardType:
            widget.keyboardType ??
            (number
                ? TextInputType.numberWithOptions(
                    signed: _signed,
                    decimal: _decimal,
                  )
                : password
                ? TextInputType.visiblePassword
                : _multiline
                ? TextInputType.multiline
                : null),
        autofillHints: widget.autofillHints,
        scrollPadding: widget.scrollPadding,
        inputFormatters: number
            ? <FilteringTextInputFormatter>[
                FilteringTextInputFormatter.allow(
                  RegExp(
                    '^${_signed ? '-?' : ''}\\d*${_decimal ? '[.,]?\\d*' : ''}',
                  ),
                ),
              ]
            : null,
        obscureText: password && !_revealed,
        enableSuggestions: !password,
        autocorrect: password ? false : widget.autocorrect,
        style: style,
        // Отступы внутри: строка текста ниже поля, а нажимается всё поле.
        decoration:
            InputDecoration.collapsed(
              hintText: widget.placeholder,
              hintStyle: style.copyWith(color: colors.textHint),
            ).copyWith(
              contentPadding: padding,
              constraints: _multiline
                  ? BoxConstraints(
                      minHeight: lineHeight * _minLines + padding.vertical,
                    )
                  : null,
            ),
      ),
    );
    final label = widget.label;
    if (label != null) {
      field = MergeSemantics(
        child: Semantics(label: label, child: field),
      );
    }
    return field;
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  void _changed(String text) {
    widget.onChanged?.call(text);
    if (widget.type != PersonalizationInputFieldType.number) return;
    final number = _number;
    if (number != null && number == _clamp(number)) {
      widget.onNumberChanged?.call(number);
    }
  }

  void _submitted(String text) {
    _normalizeNumber();
    widget.onSubmitted?.call(_controller.text);
  }

  // --- Number ---------------------------------------------------------------

  bool get _signed => widget.min == null || widget.min! < 0;

  bool get _decimal => <num?>[
    widget.step,
    widget.min,
    widget.max,
  ].any((value) => value != null && value != value.roundToDouble());

  num? get _number {
    final text = _controller.text.trim().replaceAll(',', '.');
    return int.tryParse(text) ?? double.tryParse(text);
  }

  num _clamp(num value) {
    final min = widget.min;
    final max = widget.max;
    if (max != null && value > max) value = max;
    if (min != null && value < min) value = min;
    return value;
  }

  /// Шаг кнопкой. Пустое поле считается нулём.
  void _stepBy(int direction) {
    final current = _number ?? 0;
    final fraction = <num>[
      current,
      widget.step,
      ?widget.min,
      ?widget.max,
    ].map(_fraction).reduce(math.max);
    _setNumber(_clamp(current + direction * widget.step), fraction);
  }

  /// Ввод закончен: число приводится к границам, недописанное — к нулю. Пустое поле
  /// остаётся пустым.
  void _normalizeNumber() {
    if (widget.type != PersonalizationInputFieldType.number ||
        _controller.text.isEmpty) {
      return;
    }
    final number = _number;
    final next = _clamp(number ?? 0);
    if (next == number) return;
    _setNumber(next, _fraction(next));
  }

  void _setNumber(num value, int fraction) {
    final text = _format(value, fraction);
    if (text == _controller.text) return;
    _controller.text = text;
    widget.onChanged?.call(text);
    widget.onNumberChanged?.call(num.parse(text));
  }

  /// Знаков после запятой. У шага 0.1 сумма 0.1 + 0.2 — 0.3, а не 0.30000000000000004.
  static int _fraction(num value) {
    final text = value.toString();
    final dot = text.indexOf('.');
    if (dot < 0 || value == value.roundToDouble()) return 0;
    // Больше двадцати знаков toStringAsFixed не принимает.
    return math.min(text.length - dot - 1, 20);
  }

  /// Без хвостовых нулей: 2.50 — это 2.5, 3.0 — 3.
  static String _format(num value, int fraction) {
    final number = num.parse(value.toStringAsFixed(fraction));
    return number == number.roundToDouble()
        ? number.round().toString()
        : number.toString();
  }

  Widget _icon(
    BuildContext context,
    String asset,
    _InputMetrics metrics,
    Color color,
  ) {
    return SizedBox(
      width: metrics.iconSize,
      height: metrics.iconSize,
      child: widget.iconBuilder?.call(context, asset, metrics.iconSize, color),
    );
  }
}

const double _border = 1;

/// Между иконкой и текстом.
const double _gap = 8;

/// Строк в многострочном поле: сколько оно занимает пустым и до скольких растёт.
const double _minLines = 2.5;
const int _maxLines = 6;

class _InputMetrics {
  const _InputMetrics({
    required this.fontSize,
    required this.lineHeight,
    required this.letterSpacing,
    required this.radius,
    required this.paddingVertical,
    required this.paddingInput,
    required this.paddingSelectStart,
    required this.iconSize,
  });

  final double fontSize;
  final double lineHeight;
  final double letterSpacing;
  final PersonalizationRadiusToken radius;
  final double paddingVertical;

  /// Горизонтальный отступ типа Input. У Search и Number он равен вертикальному.
  final double paddingInput;

  /// Отступ слева у типов Select и Password. Справа там тоже вертикальный.
  final double paddingSelectStart;
  final double iconSize;
}

// LG берёт кегль со ступени lg, а интерлиньяж со ступени xl: в макете 18/32,
// тогда как ступень lg — это 18/28. SM так же смешан: 14/24 против 14/20.
const Map<PersonalizationInputFieldSize, _InputMetrics> _inputMetrics =
    <PersonalizationInputFieldSize, _InputMetrics>{
      PersonalizationInputFieldSize.lg: _InputMetrics(
        fontSize: 18,
        lineHeight: 32,
        letterSpacing: 0,
        radius: PersonalizationRadiusToken.buttonLg,
        paddingVertical: 12,
        paddingInput: 16,
        paddingSelectStart: 16,
        iconSize: 32,
      ),
      PersonalizationInputFieldSize.md: _InputMetrics(
        fontSize: 16,
        lineHeight: 24,
        letterSpacing: 0,
        radius: PersonalizationRadiusToken.buttonMd,
        paddingVertical: 8,
        paddingInput: 12,
        paddingSelectStart: 12,
        iconSize: 24,
      ),
      PersonalizationInputFieldSize.sm: _InputMetrics(
        fontSize: 14,
        lineHeight: 24,
        letterSpacing: 0.05,
        radius: PersonalizationRadiusToken.buttonSm,
        paddingVertical: 4,
        paddingInput: 12,
        paddingSelectStart: 8,
        iconSize: 24,
      ),
    };
