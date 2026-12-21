import 'package:flutter/services.dart'
    show AutofillHints, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_code_field.dart';
import '../components/personalization_input_field.dart';
import '../components/personalization_link.dart';
import '../personalization_spacing.dart';
import 'personalization_auth.dart';
import 'personalization_auth_steps.dart';
import 'personalization_order.dart' show OrderScreenReporter;
import 'personalization_showings.dart';

/// Вход по телефону и коду из SMS: шаг «телефон», затем шаг «код».
///
/// Макет: Figma, страница PersonalAccount, «Login / Form» (651:8250), «Form fill»
/// (679:23466) и кадры кода регистрации («Registration» 678:20330, «Submit code»
/// 678:20467, «Code error» 678:20547, «Code fill» 679:23558) — шаг кода у входа и
/// регистрации общий. Поля пароля и «Забыли пароль?» из макета нет: вход только по
/// коду из SMS, как в приложении лояльности. Собран из компонентов кита:
/// [PersonalizationPageTitle], [PersonalizationInputField], [PersonalizationButton],
/// [PersonalizationLink], [PersonalizationCodeField], [PersonalizationToast]. Заголовок
/// прокручивается вместе с экраном; клавиатура не закрывает поле и кнопку под ним.
///
/// Шаг «телефон»: заголовок [titleText] (с «назад» — [onBack]), поле [phoneLabel] с
/// телефонной клавиатурой и автозаполнением номера, кнопка [getCodeText] и ссылка
/// [registerText] — только с [onRegister]. Телефон проверяет [validatePhone] хоста
/// (текст ошибки или `null`); без неё пустой телефон — Danger [emptyPhoneText]. Ошибка
/// уходит, когда телефон правят. Затем `source.sendCode(phone, login)`; пока он идёт,
/// кнопка с загрузчиком, а ссылка [registerText] не работает; `ok` — шаг «код», ошибка —
/// тост сверху с сообщением хоста (или [errorText]) и [onError].
///
/// Шаг «код»: [codeSentText] с телефоном, как его показывает [formatPhone] (по
/// умолчанию — как введён), поле кода из [codeLength] цифр (по умолчанию 6), кнопка
/// [confirmText] и таймер повтора [resendInText] с 30 секунд, затем ссылка
/// [resendText] — она снова зовёт `sendCode` и перезапускает таймер. Код уходит в
/// `source.checkCode(phone, code, login, null)` по кнопке или сразу, как набран; пока
/// идёт проверка, кнопка с загрузчиком, а поле ввода не принимает. `wrongCode` — ошибка
/// поля [wrongCodeText]; `error` — тост, [onError] и пустое поле; `ok` — [onSignedIn] с
/// телефоном, один раз: поле и кнопка после этого выключены. Своего экрана успеха у входа нет: что дальше, решает хост.
/// Код из SMS, который хост получил сам, он подставляет через [controller]
/// ([PersonalizationAuthController.fillCode]) — как будто его набрали.
///
/// «Назад» заголовка на шаге кода, системная кнопка «назад» Android и жест «назад»
/// возвращают к телефону, а не закрывают экран. На iOS жест «назад» края экрана, пока
/// открыт шаг кода, не работает ([PopScope]): назад — кнопкой заголовка. «Назад»
/// экран перехватывает, только пока он показан — признак тот же, что у показов для
/// попапов ниже: скрытая вкладка `IndexedStack` или страница под другой «назад» не
/// забирают. Фокус в поле кода и клавиатура — тоже только на показанном экране: код,
/// отправленный, пока экран накрыт, клавиатуру поверх чужого экрана не поднимет, фокус
/// встанет при следующем показе.
///
/// Без [source] поле есть, а кнопка [getCodeText] недоступна; в лог — предупреждение,
/// один раз. Кит ничего не хранит о входе и сам в REES46 не ходит: сохранить
/// покупателя (`sdk.profile.set`) — дело хоста. Ответ хоста, пришедший после ухода с
/// экрана или с шага, не показывается. [noteText] — мелкая подпись хоста под формой
/// на обоих шагах (условия, подсказка).
///
/// Попапы v3: при каждом показе экран сам сообщает `sdk.popups.screenOpened(screenName)`
/// ([defaultScreenName] — `login`); `null` — не сообщать. Показ — как у остальных
/// экранов кабинета: первый, после возврата со страницы, открытой поверх, и после
/// возврата на вкладку `IndexedStack`. Инстанс SDK
/// нужен только для этого: [sdk] явно, иначе [shopId] или единственный
/// зарегистрированный (`REES46.getInstance`). Без инстанса экран работает и ничего не
/// сообщает.
class PersonalizationLoginScreen extends StatefulWidget {
  const PersonalizationLoginScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.source,
    this.controller,
    this.onSignedIn,
    this.onRegister,
    this.onBack,
    this.onError,
    this.validatePhone,
    this.formatPhone,
    this.noteText,
    this.titleText = defaultTitleText,
    this.phoneLabel = defaultPhoneLabel,
    this.phonePlaceholder,
    this.getCodeText = defaultGetCodeText,
    this.registerText = defaultRegisterText,
    this.emptyPhoneText = defaultEmptyPhoneText,
    this.codeSentText = defaultCodeSentText,
    this.confirmText = defaultConfirmText,
    this.resendText = defaultResendText,
    this.resendInText = defaultResendInText,
    this.wrongCodeText = defaultWrongCodeText,
    this.errorText = defaultErrorText,
    this.codeLabel = defaultCodeLabel,
    this.codeLength = defaultCodeLength,
    this.backLabel = 'Back',
    this.iconBuilder,
  }) : assert(codeLength > 0);

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Коды шлёт и проверяет хост; `null` — кнопка [getCodeText] недоступна.
  final PersonalizationAuthSource? source;

  /// Подставить код снаружи ([PersonalizationAuthController.fillCode]).
  final PersonalizationAuthController? controller;

  /// Код верный: покупатель с этим телефоном вошёл.
  final ValueChanged<String>? onSignedIn;

  /// Ссылка [registerText]; `null` — ссылки нет.
  final VoidCallback? onRegister;

  /// «Назад» заголовка на шаге телефона; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Хост ответил ошибкой ([PersonalizationAuthError]) или бросил исключение.
  final ValueChanged<Object>? onError;

  /// Проверка телефона хостом: текст ошибки или `null` — годится. Получает телефон без
  /// пробелов по краям. `null` — годится любой непустой.
  final String? Function(String phone)? validatePhone;

  /// Телефон для показа на шаге кода; `null` — как введён.
  final String Function(String phone)? formatPhone;

  /// Мелкая подпись под формой; `null` — без неё.
  final String? noteText;

  final String titleText;
  final String phoneLabel;
  final String? phonePlaceholder;
  final String getCodeText;
  final String registerText;
  final String emptyPhoneText;

  /// «Код отправлен на» телефон, как его показывает [formatPhone].
  final String Function(String phone) codeSentText;
  final String confirmText;
  final String resendText;

  /// Сколько секунд до повтора.
  final String Function(int seconds) resendInText;
  final String wrongCodeText;

  /// Тост, когда хост ответил ошибкой без сообщения.
  final String errorText;

  /// Подпись поля кода для скринридера.
  final String codeLabel;

  /// Сколько цифр в коде из SMS: столько ячеек у поля кода, «Confirm» включается и код
  /// уходит на проверку, когда набраны все; [PersonalizationAuthController.fillCode]
  /// обрезает до неё. По умолчанию — [defaultCodeLength].
  final int codeLength;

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
  static const String defaultScreenName = 'login';

  static const String defaultTitleText = 'Log in';
  static const String defaultPhoneLabel = AuthDefaults.phoneLabel;
  static const String defaultGetCodeText = 'Get code';
  static const String defaultRegisterText = 'Create an account';
  static const String defaultEmptyPhoneText = AuthDefaults.emptyPhoneText;
  static const String defaultConfirmText = AuthDefaults.confirmText;
  static const String defaultResendText = AuthDefaults.resendText;
  static const String defaultWrongCodeText = AuthDefaults.wrongCodeText;
  static const String defaultErrorText = AuthDefaults.errorText;
  static const String defaultCodeLabel = AuthDefaults.codeLabel;

  /// Цифр в коде по умолчанию: 6.
  static const int defaultCodeLength = PersonalizationCodeField.defaultLength;

  /// «We sent an SMS with a confirmation code to +7 …».
  static String defaultCodeSentText(String phone) =>
      AuthDefaults.codeSentText(phone);

  /// «Resend code in 29 s».
  static String defaultResendInText(int seconds) =>
      AuthDefaults.resendInText(seconds);

  @override
  State<PersonalizationLoginScreen> createState() =>
      _PersonalizationLoginScreenState();
}

class _PersonalizationLoginScreenState extends State<PersonalizationLoginScreen>
    with PersonalizationShowings<PersonalizationLoginScreen> {
  static const String _name = 'PersonalizationLoginScreen';

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);
  final TextEditingController _phone = TextEditingController();

  String? _phoneError;
  bool _sending = false;

  /// Телефон, на который ушёл код; `null` — шаг телефона.
  String? _sentTo;

  /// Номер отправки: шаг кода с новым номером — новый шаг (и новый таймер).
  int _sends = 0;
  bool _sourceWarned = false;

  @override
  void initState() {
    super.initState();
    _warnWithoutSource();
  }

  @override
  void didUpdateWidget(PersonalizationLoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
    _warnWithoutSource();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _warnWithoutSource() {
    if (widget.source != null || _sourceWarned) return;
    _sourceWarned = true;
    debugPrint(
      '$_name: no source, the code cannot be sent — "${widget.getCodeText}" '
      'stays off',
    );
  }

  @override
  void shown({required bool first}) => _reporter.report(
    sdk: widget.sdk,
    shopId: widget.shopId,
    screenName: widget.screenName,
  );

  @override
  void showingChanged() => setState(() {});

  Future<void> _getCode() async {
    final source = widget.source;
    if (source == null || _sending) return;
    final phone = _phone.text.trim();
    final error = authPhoneError(
      phone,
      widget.validatePhone,
      widget.emptyPhoneText,
    );
    if (error != null) {
      setState(() => _phoneError = error);
      return;
    }
    final send = ++_sends;
    setState(() {
      _phoneError = null;
      _sending = true;
    });
    final (result, failure) = await authAsk(
      () => source.sendCode(phone, PersonalizationAuthPurpose.login),
    );
    if (!mounted || send != _sends) return;
    setState(() => _sending = false);
    if (result is PersonalizationAuthOk) {
      setState(() => _sentTo = phone);
      return;
    }
    authFailed(
      context,
      _name,
      result,
      failure,
      widget.errorText,
      widget.onError,
    );
  }

  /// С шага кода — к телефону; ответ проверки, если он ещё придёт, не покажется.
  void _backToPhone() => setState(() {
    _sentTo = null;
    _sends++;
  });

  @override
  Widget build(BuildContext context) {
    // Источник забрали посреди шага кода — проверить код нечем: шаг телефона.
    final source = widget.source;
    final sentTo = source == null ? null : _sentTo;
    final active = showing;
    return PopScope<Object?>(
      // Не показан — «назад» не его: скрытая вкладка или страница под другой.
      canPop: !active || sentTo == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _sentTo != null) _backToPhone();
      },
      child: sentTo == null || source == null
          ? _phoneStep(context)
          : _codeStep(context, source, sentTo, active: active),
    );
  }

  Widget _title(VoidCallback? onBack) => authTitle(
    title: widget.titleText,
    onBack: onBack,
    backLabel: widget.backLabel,
    iconBuilder: widget.iconBuilder,
  );

  Widget _phoneStep(BuildContext context) {
    final error = _phoneError;
    final onRegister = widget.onRegister;
    final note = widget.noteText;
    return authScreen(
      context,
      title: _title(widget.onBack),
      children: <Widget>[
        PersonalizationInputField(
          controller: _phone,
          type: PersonalizationInputFieldType.input,
          label: widget.phoneLabel,
          placeholder: widget.phonePlaceholder,
          message: error == null || error.isEmpty ? null : error,
          danger: error != null,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.telephoneNumber],
          // Под полем — кнопка: клавиатура её не закрывает.
          scrollPadding: authScrollPadding(
            PersonalizationSpacing.xl4 + 48 + PersonalizationSpacing.xl,
          ),
          onChanged: (_) {
            if (_phoneError != null) setState(() => _phoneError = null);
          },
          onSubmitted: (_) => _getCode(),
          iconBuilder: widget.iconBuilder,
        ),
        const SizedBox(height: PersonalizationSpacing.xl4),
        authButton(
          label: widget.getCodeText,
          busy: _sending,
          onPressed: widget.source == null ? null : _getCode,
          iconBuilder: widget.iconBuilder,
        ),
        if (onRegister != null) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.xl),
          Center(
            child: PersonalizationLink(
              label: widget.registerText,
              // Пока код отправляется, экран не уводят: ответ пришёл бы на чужой.
              onTap: _sending ? null : onRegister,
            ),
          ),
        ],
        if (note != null && note.isNotEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.xl3),
          authNote(context, note),
        ],
      ],
    );
  }

  Widget _codeStep(
    BuildContext context,
    PersonalizationAuthSource source,
    String phone, {
    required bool active,
  }) {
    final note = widget.noteText;
    return authScreen(
      context,
      title: _title(_backToPhone),
      children: <Widget>[
        AuthCodeStep(
          key: ValueKey<int>(_sends),
          name: _name,
          phone: phone,
          phoneText: widget.formatPhone?.call(phone) ?? phone,
          purpose: PersonalizationAuthPurpose.login,
          source: source,
          texts: AuthCodeTexts(
            codeSentText: widget.codeSentText,
            confirmText: widget.confirmText,
            resendText: widget.resendText,
            resendInText: widget.resendInText,
            wrongCodeText: widget.wrongCodeText,
            errorText: widget.errorText,
            codeLabel: widget.codeLabel,
          ),
          codeLength: widget.codeLength,
          onVerified: () => widget.onSignedIn?.call(phone),
          active: active,
          controller: widget.controller,
          onError: widget.onError,
          iconBuilder: widget.iconBuilder,
        ),
        if (note != null && note.isNotEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.xl3),
          authNote(context, note),
        ],
      ],
    );
  }
}
