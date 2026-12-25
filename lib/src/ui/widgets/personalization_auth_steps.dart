// Общее у экранов входа и регистрации: шаг «код», вызовы источника хоста, кнопка с
// загрузчиком, раскладка экрана. Из пакета экспортируется только
// [PersonalizationAuthController].

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../components/personalization_button.dart';
import '../components/personalization_code_field.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_toast.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import '../personalization_typography.dart';
import 'personalization_auth.dart';

typedef AuthIconBuilder =
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    );

/// Тексты шага «код».
@immutable
class AuthCodeTexts {
  const AuthCodeTexts({
    required this.codeSentText,
    required this.confirmText,
    required this.resendText,
    required this.resendInText,
    required this.wrongCodeText,
    required this.errorText,
    required this.codeLabel,
  });

  final String Function(String phone) codeSentText;
  final String confirmText;
  final String resendText;
  final String Function(int seconds) resendInText;
  final String wrongCodeText;
  final String errorText;
  final String codeLabel;
}

/// Через сколько секунд можно отправить код снова.
const int authResendSeconds = 30;

/// Тексты экранов по умолчанию, общие для входа и регистрации.
abstract final class AuthDefaults {
  static const String phoneLabel = 'Phone';
  static const String emptyPhoneText = 'Enter your phone number';
  static const String confirmText = 'Confirm';
  static const String resendText = 'Send the code again';
  static const String wrongCodeText = PersonalizationCodeField.defaultErrorText;
  static const String errorText = 'Something went wrong. Try again.';
  static const String codeLabel =
      PersonalizationCodeField.defaultSemanticsLabel;

  static String codeSentText(String phone) =>
      'We sent an SMS with a confirmation code to $phone';

  static String resendInText(int seconds) => 'Resend code in $seconds s';
}

/// Ошибка телефона: текст хоста ([validate]) или, без проверки хоста, [emptyText] для
/// пустого; `null` — телефон годится.
String? authPhoneError(
  String phone,
  String? Function(String phone)? validate,
  String emptyText,
) {
  if (validate != null) return validate(phone);
  return phone.isEmpty ? emptyText : null;
}

/// Ответ источника хоста и ошибка для `onError`: ответ-ошибка сам, брошенное —
/// исключение. Брошенное — ошибка без сообщения.
Future<(PersonalizationAuthResult, Object?)> authAsk(
  Future<PersonalizationAuthResult> Function() call,
) async {
  try {
    final result = await call();
    return (result, result is PersonalizationAuthError ? result : null);
  } catch (error) {
    return (const PersonalizationAuthError(), error);
  }
}

/// Неудачный ответ хоста: тост сверху с его сообщением (или [fallback]) и `onError`.
void authFailed(
  BuildContext context,
  String name,
  PersonalizationAuthResult result,
  Object? error,
  String fallback,
  ValueChanged<Object>? onError,
) {
  final failure = error ?? const PersonalizationAuthError();
  debugPrint('$name: $failure');
  final message = result is PersonalizationAuthError ? result.message : null;
  final text = message == null || message.isEmpty ? fallback : message;
  // Сверху: снизу тост закрыл бы кнопку над клавиатурой.
  if (text.isNotEmpty && Overlay.maybeOf(context, rootOverlay: true) != null) {
    PersonalizationToast.show(
      context,
      text,
      position: PersonalizationToastPosition.top,
    );
  }
  onError?.call(failure);
}

/// Иконка кнопки на время запроса: вместо неё рисуется загрузчик кита.
const String _busyIcon = 'personalization:auth-busy';

/// Основная кнопка экрана: LG (или [size]) на всю ширину; пока идёт запрос ([busy]) —
/// недоступна, с загрузчиком на месте иконки.
Widget authButton({
  required String label,
  required bool busy,
  required VoidCallback? onPressed,
  PersonalizationButtonSize size = PersonalizationButtonSize.lg,
  AuthIconBuilder? iconBuilder,
}) => PersonalizationButton(
  label: label,
  size: size,
  iconStart: busy ? _busyIcon : null,
  iconBuilder: (context, asset, size, color) => asset == _busyIcon
      ? FittedBox(child: PersonalizationLoader(size: size))
      : iconBuilder?.call(context, asset, size, color) ??
            const SizedBox.shrink(),
  onPressed: busy ? null : onPressed,
);

/// Мелкая подпись хоста под формой.
Widget authNote(BuildContext context, String text) {
  final theme = PersonalizationTheme.of(context);
  return Text(
    text,
    textAlign: TextAlign.center,
    style: PersonalizationTypography.smDefault.copyWith(
      fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
      package: theme.fontFamily.package,
      color: theme.colors.textHint,
    ),
  );
}

/// Экран входа или регистрации: заголовок страницы над шагом, всё прокручивается вместе;
/// поля 16, над заголовком поля нет, как у экранов кабинета; низ не уходит под нижнюю
/// безопасную зону. Без ограничения высоты (колонка, чужой скролл) — по содержимому.
/// [center] — шаг по центру высоты (успех регистрации).
Widget authScreen(
  BuildContext context, {
  Widget? title,
  required List<Widget> children,
  bool center = false,
}) {
  final colors = PersonalizationTheme.of(context).colors;
  final bottom = MediaQuery.paddingOf(context).bottom;
  final body = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
  final content = Padding(
    padding: EdgeInsets.fromLTRB(
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY,
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY + bottom,
    ),
    child: center ? Center(child: body) : body,
  );
  final head = title == null
      ? null
      : Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PersonalizationSpacing.paddingX,
          ),
          child: title,
        );
  return ColoredBox(
    color: colors.backgroundGeneric,
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[?head, content],
          );
        }
        return CustomScrollView(
          slivers: <Widget>[
            if (head != null) SliverToBoxAdapter(child: head),
            if (center)
              SliverFillRemaining(hasScrollBody: false, child: content)
            else
              SliverToBoxAdapter(child: content),
          ],
        );
      },
    ),
  );
}

/// Заголовок страницы экрана: «назад» — [onBack], без него кнопки нет.
Widget authTitle({
  required String title,
  required VoidCallback? onBack,
  required String backLabel,
  AuthIconBuilder? iconBuilder,
}) => PersonalizationPageTitle(
  title: title,
  onBack: onBack,
  backLabel: backLabel,
  iconBuilder: iconBuilder,
);

/// Сколько места под полем держать видимым, когда клавиатура открылась: до низа кнопки
/// под ним и чуть дальше ([below] — высота того, что между полем и низом кнопки).
EdgeInsets authScrollPadding(double below) =>
    EdgeInsets.fromLTRB(20, 20, 20, 20 + below);

/// Управление экраном входа ([PersonalizationLoginScreen]) или регистрации
/// ([PersonalizationRegistrationScreen]) снаружи. Один контроллер — на один экран.
class PersonalizationAuthController {
  _AuthCodeStepState? _step;

  /// Подставить код в поле шага «код» — как будто покупатель набрал его сам: код из SMS,
  /// который хост получил сам (SMS Retriever, SMS User Consent и т. п.). Берутся только
  /// цифры, не больше длины поля; набранное заменяется, ошибка поля снимается; полный
  /// код сразу уходит на проверку, «Confirm» включается. Когда поле ввода не принимает
  /// (экран не на шаге кода, код проверяется, отправляется заново или уже принят), —
  /// ничего. Колбэки самого поля занимает экран, их хост не переназначает.
  void fillCode(String code) => _step?._fill(code);
}

/// Шаг «код»: иконка, «код отправлен на телефон», поле кода, «Confirm» и таймер
/// повтора — общий у входа и регистрации. Код уже отправлен, когда шаг появляется:
/// таймер идёт с [authResendSeconds] по часам ([clock]: время в фоне и во сне тоже идёт
/// в счёт), потом — ссылка повтора, которая снова зовёт `sendCode` и перезапускает
/// таймер. «Confirm» доступна, когда код набран; набранный до конца код уходит сразу.
/// Пока идёт проверка, кнопка с загрузчиком, поле ввода не принимает, ссылка повтора не
/// работает; пока идёт повтор, поле тоже не принимает, а «Confirm» не отправляет.
/// `wrongCode` — ошибка поля; `error` — тост с сообщением, `onError` и очистка поля;
/// `ok` — [onVerified], один раз: шаг больше ничего не принимает. Ответ после ухода с
/// шага не показывается.
///
/// [active] — экран показан (`PersonalizationShowings.showing`). Фокус в поле кода (и
/// клавиатура) ставится, когда шаг впервые показан: ответ `sendCode`, пришедший, пока
/// экран накрыт, клавиатуру поверх чужого экрана не поднимет. Таймер идёт, только пока
/// шаг показан; при показе и при возврате приложения на экран остаток пересчитывается
/// сразу.
class AuthCodeStep extends StatefulWidget {
  const AuthCodeStep({
    super.key,
    required this.name,
    required this.phone,
    required this.phoneText,
    required this.purpose,
    required this.source,
    required this.texts,
    required this.onVerified,
    required this.active,
    this.codeLength = PersonalizationCodeField.defaultLength,
    this.form,
    this.controller,
    this.onError,
    this.iconBuilder,
  });

  /// Имя экрана для лога.
  final String name;

  /// Телефон, на который ушёл код, и он же для показа ([phoneText]).
  final String phone;
  final String phoneText;
  final PersonalizationAuthPurpose purpose;
  final PersonalizationAuthSource source;
  final PersonalizationRegistrationForm? form;
  final AuthCodeTexts texts;
  final VoidCallback onVerified;
  final bool active;

  /// Сколько цифр в коде.
  final int codeLength;
  final PersonalizationAuthController? controller;
  final ValueChanged<Object>? onError;
  final AuthIconBuilder? iconBuilder;

  /// Иконка шага.
  static const double iconSize = 80;

  /// Высота строки повтора.
  static const double resendHeight = 28;

  /// Часы таймера повтора: настенное время, как у таймеров других платформ. Тесты
  /// подменяют.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  State<AuthCodeStep> createState() => _AuthCodeStepState();
}

class _AuthCodeStepState extends State<AuthCodeStep>
    with WidgetsBindingObserver {
  static const Duration _resendIn = Duration(seconds: authResendSeconds);

  final PersonalizationCodeFieldController _code =
      PersonalizationCodeFieldController();
  final FocusNode _focus = FocusNode(debugLabel: 'AuthCodeStep');

  /// Когда можно отправить код снова.
  late DateTime _deadline;
  Timer? _timer;
  int _left = authResendSeconds;
  bool _checking = false;
  bool _resending = false;
  bool _verified = false;

  /// Фокус ещё не ставили: поставим, как только шаг показан.
  bool _wantsFocus = true;
  bool _focusPending = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(_codeChanged);
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._step = this;
    _startTimer();
    _focusWhenShown();
  }

  @override
  void didUpdateWidget(AuthCodeStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.controller;
    if (old != widget.controller) {
      if (old?._step == this) old?._step = null;
      widget.controller?._step = this;
    }
    if (oldWidget.active != widget.active) {
      if (widget.active) {
        // Снова показан: остаток — по часам, сразу.
        _tick(rebuild: false);
        _focusWhenShown();
      } else {
        _stopTimer();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Приложение вернулось на экран: пока его не было, время шло.
    if (state == AppLifecycleState.resumed && mounted) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.controller?._step == this) widget.controller?._step = null;
    _stopTimer();
    _code
      ..removeListener(_codeChanged)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _codeChanged() => setState(() {});

  void _focusWhenShown() {
    if (!_wantsFocus || _focusPending || !widget.active) return;
    _focusPending = true;
    // После кадра: поле уже в дереве фокуса.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusPending = false;
      if (!mounted || !_wantsFocus || !widget.active) return;
      _wantsFocus = false;
      _focus.requestFocus();
    });
  }

  /// Таймер с начала: [authResendSeconds] от этой минуты.
  void _startTimer() {
    final now = AuthCodeStep.clock();
    _deadline = now.add(_resendIn);
    _left = authResendSeconds;
    _schedule(now);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  /// Остаток по часам; таймер — до следующей смены числа, пока шаг показан.
  void _tick({bool rebuild = true}) {
    // Код принят: отсчёт стоит, и после показа, и после возврата приложения.
    if (_verified) return;
    final now = AuthCodeStep.clock();
    var left = _deadline.difference(now);
    if (left > _resendIn) {
      // Часы перевели назад: не ждать дольше, чем положено.
      _deadline = now.add(_resendIn);
      left = _resendIn;
    }
    final seconds = left <= Duration.zero
        ? 0
        : (left.inMicroseconds + Duration.microsecondsPerSecond - 1) ~/
              Duration.microsecondsPerSecond;
    if (seconds != _left) {
      if (rebuild) {
        setState(() => _left = seconds);
      } else {
        _left = seconds;
      }
    }
    _schedule(now);
  }

  void _schedule(DateTime now) {
    _stopTimer();
    if (_left <= 0 || !widget.active) return;
    // Число сменится, когда до срока останется на секунду меньше, чем показано.
    _timer = Timer(
      _deadline.difference(now) - Duration(seconds: _left - 1),
      () {
        _timer = null;
        if (mounted) _tick();
      },
    );
  }

  bool get _complete => _code.code.length == widget.codeLength;

  /// Поле принимает ввод: код не проверяется, не отправляется заново и ещё не принят.
  bool get _accepting => !_checking && !_resending && !_verified;

  void _fill(String code) {
    if (!_accepting) return;
    final length = widget.codeLength;
    final digits = code.replaceAll(RegExp(r'\D'), '');
    _code
      ..code = digits.length > length ? digits.substring(0, length) : digits
      ..clearError();
    if (_complete) _check();
  }

  Future<void> _check() async {
    final code = _code.code;
    if (!_accepting || !_complete) return;
    setState(() => _checking = true);
    final (result, error) = await authAsk(
      () => widget.source.checkCode(
        widget.phone,
        code,
        widget.purpose,
        widget.form,
      ),
    );
    // Ушли с шага или с экрана — ответ уже никому не нужен.
    if (!mounted) return;
    setState(() => _checking = false);
    switch (result) {
      case PersonalizationAuthOk():
        // Шаг остановлен: отсчёт стоит, фокуса и клавиатуры нет.
        setState(() {
          _verified = true;
          _wantsFocus = false;
          _stopTimer();
        });
        _focus.unfocus();
        widget.onVerified();
      case PersonalizationAuthWrongCode():
        _code.showError();
      case PersonalizationAuthError():
        _code.clear();
        authFailed(
          context,
          widget.name,
          result,
          error,
          widget.texts.errorText,
          widget.onError,
        );
    }
  }

  Future<void> _resend() async {
    if (!_accepting || _left > 0) return;
    setState(() => _resending = true);
    final (result, error) = await authAsk(
      () => widget.source.sendCode(widget.phone, widget.purpose),
    );
    if (!mounted) return;
    setState(() => _resending = false);
    if (result is PersonalizationAuthOk) {
      // Новый код: старые цифры ни к чему.
      _code.clear();
      setState(_startTimer);
      return;
    }
    authFailed(
      context,
      widget.name,
      result,
      error,
      widget.texts.errorText,
      widget.onError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final texts = widget.texts;
    final hint = PersonalizationTypography.lgDefault.copyWith(
      fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
      package: theme.fontFamily.package,
    );
    final Widget resend;
    if (_left > 0) {
      resend = Text(
        texts.resendInText(_left),
        textAlign: TextAlign.center,
        style: hint.copyWith(color: colors.textHint),
      );
    } else if (_resending) {
      resend = const PersonalizationLoader(size: 24);
    } else {
      // Тем же 18/28, что и отсчёт, цветом бренда: строка не меняет кегля.
      resend = _ResendLink(
        label: texts.resendText,
        style: hint.copyWith(color: colors.brandPrimary),
        onTap: _accepting ? _resend : null,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PersonalizationSpacing.xl,
      children: <Widget>[
        Center(
          child: SizedBox.square(
            dimension: AuthCodeStep.iconSize,
            child: widget.iconBuilder?.call(
              context,
              PersonalizationIcons.checkRosette,
              AuthCodeStep.iconSize,
              // Semantic/Success, как розетка «подтверждено» профиля.
              colors.semanticSuccess,
            ),
          ),
        ),
        Text(
          texts.codeSentText(widget.phoneText),
          textAlign: TextAlign.center,
          style: hint.copyWith(color: colors.textSecondary),
        ),
        PersonalizationCodeField(
          controller: _code,
          focusNode: _focus,
          length: widget.codeLength,
          enabled: _accepting,
          onComplete: (_) => _check(),
          errorText: texts.wrongCodeText,
          semanticsLabel: texts.codeLabel,
          // Под ячейками — ошибка, кнопка и таймер: клавиатура их не закрывает.
          scrollPadding: authScrollPadding(
            PersonalizationCodeField.messageGap +
                28 +
                16 +
                48 +
                16 +
                AuthCodeStep.resendHeight,
          ),
        ),
        authButton(
          label: texts.confirmText,
          busy: _checking,
          onPressed: _complete && _accepting ? _check : null,
          iconBuilder: widget.iconBuilder,
        ),
        // Строка повтора в 28 по макету — и с таймером, и со ссылкой, и с загрузчиком:
        // ничего под ней не прыгает, когда одно сменяет другое.
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AuthCodeStep.resendHeight,
          ),
          child: Center(child: resend),
        ),
      ],
    );
  }
}

/// Ссылка «Send the code again»: текст стилем строки повтора, под пальцем слегка гаснет,
/// как `PersonalizationLink`; без [onTap] — недоступна.
class _ResendLink extends StatefulWidget {
  const _ResendLink({required this.label, required this.style, this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  State<_ResendLink> createState() => _ResendLinkState();
}

class _ResendLinkState extends State<_ResendLink> {
  bool _pressed = false;

  void _press(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onTapDown: onTap == null ? null : (_) => _press(true),
        onTapUp: onTap == null ? null : (_) => _press(false),
        onTapCancel: onTap == null ? null : () => _press(false),
        child: Opacity(
          opacity: _pressed ? 0.6 : 1,
          child: Text(
            widget.label,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: widget.style,
          ),
        ),
      ),
    );
  }
}
