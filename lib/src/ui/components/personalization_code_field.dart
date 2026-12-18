import 'dart:math' as math;

import 'package:flutter/material.dart'
    show InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart'
    show
        AutofillHints,
        TextEditingValue,
        TextInputAction,
        TextInputFormatter,
        TextInputType,
        TextRange,
        TextSelection;
import 'package:flutter/widgets.dart';

import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import '../personalization_typography.dart';

/// Код [PersonalizationCodeField] и его ошибка.
///
/// Поле само пишет сюда набранное и само снимает ошибку, когда покупатель вводит
/// или стирает цифру. Хост ставит ошибку ([showError]) и очищает поле ([clear]).
class PersonalizationCodeFieldController extends ChangeNotifier {
  PersonalizationCodeFieldController({String code = ''})
    : _code = _digitsOf(code);

  String _code;
  bool _hasError = false;
  String? _errorMessage;

  /// Набранные цифры. Записанное сюда хостом — только цифры: остальное отбрасывается;
  /// длиннее поля — поле обрезает до своей длины.
  String get code => _code;
  set code(String value) {
    final digits = _digitsOf(value);
    if (digits == _code) return;
    _code = digits;
    notifyListeners();
  }

  /// Поле в состоянии ошибки: ячейки Danger, под ними сообщение.
  bool get hasError => _hasError;

  /// Сообщение ошибки; `null` — [PersonalizationCodeField.errorText] поля.
  String? get errorMessage => _errorMessage;

  /// Ошибка с сообщением [message] (`null` — [PersonalizationCodeField.errorText]).
  /// Набранное остаётся; ввод или стирание цифры ошибку снимает.
  void showError([String? message]) {
    if (_hasError && _errorMessage == message) return;
    _hasError = true;
    _errorMessage = message;
    notifyListeners();
  }

  /// Снимает ошибку; набранное остаётся.
  void clearError() {
    if (!_hasError) return;
    _hasError = false;
    _errorMessage = null;
    notifyListeners();
  }

  /// Очищает поле: и цифры, и ошибку.
  void clear() {
    if (_code.isEmpty && !_hasError) return;
    _code = '';
    _hasError = false;
    _errorMessage = null;
    notifyListeners();
  }

  static String _digitsOf(String text) => text.replaceAll(_nonDigits, '');
}

final RegExp _nonDigits = RegExp(r'\D');

/// Поле кода подтверждения из SMS: ячейка на каждую цифру.
///
/// Источник: Figma, страница PersonalAccount, кадры «Registration» (678:20330), «Submit
/// code» (678:20467), «Code error» (678:20547), «Code fill» (679:23558). Ячейка 36×56,
/// зазор 4; при [length], кратной 3, ячейки идут группами по 3 с зазором 16 между
/// группами («123 456»), иначе — одной группой. Ячейки не шире места: в узкой колонке
/// они сужаются поровну. Фон, рамка и Danger — токены Input Field: Background/Input,
/// Line/Input, в фокусе у ячейки следующей цифры — Line/Input Focus, ошибка —
/// Semantic/Danger, недоступное поле — Background/Input Disabled; скругление — как у
/// Input Field LG (12). Цифра — 2XL 24/36 Text/Primary по центру ячейки, пустая ячейка —
/// «_» Text/Hint, как в макете.
///
/// Ввод — одно поле системы под ячейками, во всю их ширину и высоту: касание любой
/// ячейки ставит в него фокус. Принимает только цифры, клавиатура цифровая,
/// автозаполнение кода из SMS (`AutofillHints.oneTimeCode`: подсказка над клавиатурой
/// iOS, сервис автозаполнения Android). Вставка из буфера (долгое нажатие) и
/// автозаполнение раскладывают код по ячейкам; лишнее отбрасывается, а вставленный
/// поверх набранного код его заменяет. Каретка всегда за последней цифрой, маркеров
/// выделения нет: новые цифры дописываются в конец. Стирание назад убирает последнюю
/// цифру. Скринридер видит одно поле — [semanticsLabel] и набранные цифры, — а не
/// ячейки.
///
/// [onComplete] зовётся, когда набраны все цифры: один раз на набор, и снова — после
/// стирания и нового набора или вставки другого кода. Код, записанный хостом в
/// [controller], его не зовёт.
///
/// Ошибка — [PersonalizationCodeFieldController.showError]: ячейки Danger и сообщение
/// под ними (по умолчанию [errorText], 18/28 Semantic/Danger по центру, 16 от ячеек;
/// пустое сообщение — без строки). Ввод или стирание цифры её снимает.
/// [PersonalizationCodeFieldController.clear] очищает поле.
///
/// Недоступное поле ([enabled] `false`) ввода не принимает, рисуется Disabled и для
/// скринридера недоступно, но фокус и клавиатуру не теряет: пока хост проверяет код,
/// клавиатура не прячется, и после «неверного кода» его можно сразу набрать заново.
///
/// Поле построено на [TextField]: в предках нужны `MaterialLocalizations`, как у
/// `PersonalizationInputField`.
class PersonalizationCodeField extends StatefulWidget {
  const PersonalizationCodeField({
    super.key,
    this.controller,
    this.focusNode,
    this.length = defaultLength,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onComplete,
    this.errorText = defaultErrorText,
    this.semanticsLabel = defaultSemanticsLabel,
    this.scrollPadding = const EdgeInsets.all(20),
  }) : assert(length > 0);

  /// Код и ошибка; `null` — поле держит их само.
  final PersonalizationCodeFieldController? controller;

  /// Фокус поля: по нему хост сам ставит фокус и открывает клавиатуру; `null` — поле
  /// держит его само.
  final FocusNode? focusNode;

  /// Сколько цифр в коде.
  final int length;

  final bool enabled;
  final bool autofocus;

  /// Набранное изменилось вводом.
  final ValueChanged<String>? onChanged;

  /// Набраны все [length] цифр.
  final ValueChanged<String>? onComplete;

  /// Сообщение ошибки, когда хост не дал своего.
  final String errorText;

  /// Подпись поля для скринридера.
  final String semanticsLabel;

  /// Сколько места вокруг поля держать видимым, когда к нему прокручивают (клавиатура
  /// открылась): снизу — чтобы кнопка под полем не уходила под клавиатуру.
  final EdgeInsets scrollPadding;

  static const int defaultLength = 6;
  static const String defaultErrorText = 'Wrong code';
  static const String defaultSemanticsLabel = 'Confirmation code';

  /// Что стоит в пустой ячейке.
  static const String emptyCellText = '_';

  /// Ячейка по макету.
  static const double cellWidth = 36;
  static const double cellHeight = 56;

  /// Между ячейками группы и между группами.
  static const double cellGap = PersonalizationSpacing.sm;
  static const double groupGap = PersonalizationSpacing.xl;

  /// Сообщение ошибки — на таком расстоянии под ячейками.
  static const double messageGap = PersonalizationSpacing.xl;

  /// Группы ячеек: по 3, если [length] кратна трём, иначе одна.
  static List<int> groupsOf(int length) => length > 3 && length % 3 == 0
      ? List<int>.filled(length ~/ 3, 3)
      : <int>[length];

  @override
  State<PersonalizationCodeField> createState() =>
      _PersonalizationCodeFieldState();
}

class _PersonalizationCodeFieldState extends State<PersonalizationCodeField> {
  PersonalizationCodeFieldController? _ownController;
  final TextEditingController _text = _EndCaretController();
  FocusNode? _ownFocus;

  /// Код, на котором последний раз звали onComplete; набор заново — снова.
  String? _completed;

  PersonalizationCodeFieldController get _controller =>
      widget.controller ??
      (_ownController ??= PersonalizationCodeFieldController());

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_controllerChanged);
    _focus.addListener(_focusChanged);
    _syncText();
  }

  @override
  void didUpdateWidget(PersonalizationCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.controller ?? _ownController;
    if (!identical(old, _controller)) {
      old?.removeListener(_controllerChanged);
      _controller.addListener(_controllerChanged);
    }
    final oldFocus = oldWidget.focusNode ?? _ownFocus;
    if (!identical(oldFocus, _focus)) {
      oldFocus?.removeListener(_focusChanged);
      _focus.addListener(_focusChanged);
    }
    if (oldWidget.length != widget.length) _completed = null;
    _syncText();
  }

  @override
  void dispose() {
    _controller.removeListener(_controllerChanged);
    _ownController?.dispose();
    _focus.removeListener(_focusChanged);
    _ownFocus?.dispose();
    _text.dispose();
    super.dispose();
  }

  void _focusChanged() => setState(() {});

  void _controllerChanged() {
    if (!mounted) return;
    setState(_syncText);
  }

  /// Поле системы — по коду контроллера, не длиннее [PersonalizationCodeField.length].
  void _syncText() {
    final code = _controller.code;
    if (code.length > widget.length) {
      // Обрезка пишется обратно: хост видит то, что на экране.
      _controller.code = code.substring(0, widget.length);
      return;
    }
    if (code.isEmpty) _completed = null;
    if (_text.text == code) return;
    _text.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  /// Ввод покупателя (уже только цифры и не длиннее поля).
  void _typed(String code) {
    final controller = _controller;
    controller.code = code;
    controller.clearError();
    widget.onChanged?.call(code);
    if (code.length == widget.length && code != _completed) {
      _completed = code;
      widget.onComplete?.call(code);
    } else if (code.length < widget.length) {
      _completed = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final message = controller.hasError
        ? controller.errorMessage ?? widget.errorText
        : null;
    final theme = PersonalizationTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(builder: _cells),
        if (message != null && message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(
              top: PersonalizationCodeField.messageGap,
            ),
            // Ошибка приходит, пока покупатель в поле: скринридер зачитывает её сам.
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: PersonalizationTypography.lgDefault.copyWith(
                  fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
                  package: theme.fontFamily.package,
                  color: theme.colors.semanticDanger,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _cells(BuildContext context, BoxConstraints constraints) {
    final length = widget.length;
    final groups = PersonalizationCodeField.groupsOf(length);
    final gaps =
        (length - groups.length) * PersonalizationCodeField.cellGap +
        (groups.length - 1) * PersonalizationCodeField.groupGap;
    final natural = length * PersonalizationCodeField.cellWidth + gaps;
    final width = constraints.hasBoundedWidth
        ? math.min(natural, constraints.maxWidth)
        : natural;
    final cell = math.max(0.0, (width - gaps) / length);

    final code = _controller.code;
    final cells = <Widget>[];
    var index = 0;
    for (var group = 0; group < groups.length; group++) {
      if (group > 0) {
        cells.add(const SizedBox(width: PersonalizationCodeField.groupGap));
      }
      for (var i = 0; i < groups[group]; i++, index++) {
        if (i > 0) {
          cells.add(const SizedBox(width: PersonalizationCodeField.cellGap));
        }
        cells.add(
          SizedBox(
            width: cell,
            height: PersonalizationCodeField.cellHeight,
            child: _cell(
              context,
              index < code.length ? code[index] : '',
              current: index == math.min(code.length, length - 1),
            ),
          ),
        );
      }
    }
    return Center(
      child: SizedBox(
        width: width,
        height: PersonalizationCodeField.cellHeight,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Поле системы — под ячейками: ячейки его закрывают, а касания идут к нему
            // (вставка долгим нажатием). Недоступное поле касаний не принимает.
            IgnorePointer(ignoring: !widget.enabled, child: _input(context)),
            IgnorePointer(
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, children: cells),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, String digit, {required bool current}) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final enabled = widget.enabled;
    final danger = enabled && _controller.hasError;
    final focused = enabled && _focus.hasFocus && current;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: enabled
            ? colors.backgroundInput
            : colors.backgroundInputDisabled,
        // Как у Input Field LG: поля экранов кита этого размера.
        borderRadius: BorderRadius.circular(
          theme.radius.resolve(PersonalizationRadiusToken.buttonLg),
        ),
        border: Border.all(
          color: danger
              ? colors.semanticDanger
              : focused
              ? colors.lineInputFocus
              : colors.lineInput,
        ),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            digit.isEmpty ? PersonalizationCodeField.emptyCellText : digit,
            maxLines: 1,
            style: PersonalizationTypography.xl2Default.copyWith(
              fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
              package: theme.fontFamily.package,
              color: enabled && digit.isNotEmpty
                  ? colors.textPrimary
                  : colors.textHint,
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(BuildContext context) {
    const transparent = Color(0x00000000);
    final enabled = widget.enabled;
    // Ни текста, ни каретки, ни выделения поля системы не видно: их рисуют ячейки.
    return DefaultSelectionStyle(
      selectionColor: transparent,
      cursorColor: transparent,
      child: Material(
        type: MaterialType.transparency,
        child: MergeSemantics(
          // Своё «доступно» у поля системы всегда да (его не выключить, не потеряв
          // фокус), а при слиянии оно перекрыло бы обёртку: у недоступного поля
          // скринридер слышит только обёртку — подпись, цифры и «недоступно».
          child: Semantics(
            label: widget.semanticsLabel,
            value: enabled ? null : _controller.code,
            textField: true,
            enabled: enabled,
            focused: enabled ? null : _focus.hasFocus,
            child: ExcludeSemantics(
              excluding: !enabled,
              child: TextField(
                controller: _text,
                focusNode: _focus,
                autofocus: widget.autofocus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.oneTimeCode],
                inputFormatters: <TextInputFormatter>[
                  _CodeFormatter(
                    length: widget.length,
                    enabled: () => widget.enabled,
                  ),
                ],
                onChanged: _typed,
                showCursor: false,
                enableSuggestions: false,
                autocorrect: false,
                // Без маркеров выделения: каретка всё равно стоит в конце
                // (_EndCaretController), а меню долгого нажатия со «Вставить» —
                // системное, как у любого поля.
                selectionControls: _noHandles,
                scrollPadding: widget.scrollPadding,
                style: const TextStyle(color: transparent, fontSize: 1),
                decoration: const InputDecoration.collapsed(hintText: null),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Поле системы, у которого каретка всегда за последней цифрой: касание, маркер или
/// клавиши её не сдвинут, выделить часть кода нельзя. Вставка и автозаполнение идут
/// через ту же каретку — в конец.
class _EndCaretController extends TextEditingController {
  @override
  set value(TextEditingValue newValue) {
    final end = newValue.text.length;
    final composing = newValue.composing;
    super.value = newValue.copyWith(
      selection: TextSelection.collapsed(offset: end),
      composing: composing.isValid && composing.end <= end
          ? composing
          : TextRange.empty,
    );
  }
}

/// Маркеров выделения нет; меню (вставка) строит `contextMenuBuilder` поля.
class _NoHandleControls extends EmptyTextSelectionControls
    with TextSelectionHandleControls {}

final TextSelectionControls _noHandles = _NoHandleControls();

/// Только цифры и не больше [length]; вставленный код целиком заменяет набранное.
/// Недоступное поле правок не принимает.
class _CodeFormatter extends TextInputFormatter {
  _CodeFormatter({required this.length, required this.enabled});

  final int length;
  final bool Function() enabled;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!enabled()) return oldValue;
    final old = oldValue.text;
    final next = newValue.text;
    var digits = next.replaceAll(_nonDigits, '');
    if (digits.length > length) {
      // Вставка или автозаполнение поверх набранного: побеждает вставленный код.
      var start = 0;
      while (start < old.length &&
          start < next.length &&
          old[start] == next[start]) {
        start++;
      }
      var end = 0;
      while (end < old.length - start &&
          end < next.length - start &&
          old[old.length - 1 - end] == next[next.length - 1 - end]) {
        end++;
      }
      final inserted = next
          .substring(start, next.length - end)
          .replaceAll(_nonDigits, '');
      digits = inserted.length >= length
          ? inserted.substring(0, length)
          : digits.substring(0, length);
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
