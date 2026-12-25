import 'package:flutter/services.dart'
    show AutofillHints, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_checkbox.dart';
import '../components/personalization_checkbox_with_label.dart';
import '../components/personalization_code_field.dart';
import '../components/personalization_input_field.dart';
import '../components/personalization_state.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_auth.dart';
import 'personalization_auth_steps.dart';
import 'personalization_order.dart' show OrderScreenReporter;
import 'personalization_showings.dart';

/// Регистрация по телефону и коду из SMS: анкета, шаг «код», успех.
///
/// Макет: Figma, страница PersonalAccount, «Registration / Form» (651:8252), «Form
/// error» (665:15879), кадры кода («Registration» 678:20330, «Submit code» 678:20467,
/// «Code error» 678:20547, «Code fill» 679:23558) и «Registration / Success»
/// (730:12511). Собран из компонентов кита: [PersonalizationPageTitle],
/// [PersonalizationInputField], [PersonalizationCheckboxWithLabel],
/// [PersonalizationButton], [PersonalizationCodeField], [PersonalizationState],
/// [PersonalizationToast]. Заголовок прокручивается вместе с экраном.
///
/// Анкета: поля [nameLabel], [phoneLabel] (телефонная клавиатура), [emailLabel]
/// (клавиатура почты), чекбоксы [consentText] — обязательный: без него кнопка
/// [signUpText] недоступна — и [newsletterText] — по желанию. Тексты чекбоксов
/// заменяемые; ссылкой текст согласия не бывает: чекбокс кита ссылок не умеет. По
/// кнопке анкета проверяется: пустое имя — [emptyNameText]; телефон — [validatePhone]
/// хоста или, без неё, [emptyPhoneText] для пустого; почта необязательна, а введённая
/// должна быть вида `x@y.z`, иначе [invalidEmailText]. Ошибки — под полями (Danger и
/// сообщение), как в «Form error»; ошибка поля уходит, когда его правят. Затем
/// `source.sendCode(phone, registration)`: пока он идёт, кнопка с загрузчиком; `ok` —
/// шаг «код», ошибка — тост сверху с сообщением хоста (или [errorText]) и [onError].
///
/// Шаг «код» — как у [PersonalizationLoginScreen]: телефон по [formatPhone], поле из
/// [codeLength] цифр (по умолчанию 6), [confirmText], таймер повтора с 30 секунд и
/// ссылка [resendText]. Проверка — `source.checkCode(phone, code, registration, form)`:
/// хост получает анкету вместе с кодом и может завести покупателя сразу. `wrongCode` —
/// ошибка поля; `error` — тост, [onError] и пустое поле; `ok` — шаг «успех». Код из
/// SMS, который хост получил сам, он подставляет через [controller]
/// ([PersonalizationAuthController.fillCode]).
///
/// Успех — по центру экрана, без заголовка, как в макете: иконка `check-rosette` 80×80
/// (Semantic/Success, как на шаге кода), [successText] и кнопка [continueText] — она отдаёт
/// анкету в [onRegistered]. Без [onRegistered] кнопки нет. В макете на успехе только
/// иконка; текст и кнопка — наши: без кнопки с экрана не уйти. [onRegistered] зовётся
/// один раз: повторное нажатие [continueText] и «назад» после него ничего не делают.
///
/// «Назад» заголовка на шаге кода, системная кнопка «назад» Android и жест «назад»
/// возвращают к анкете (введённое остаётся); на шаге успеха «назад» — то же, что
/// [continueText]. На iOS жест «назад» края экрана на этих шагах не работает
/// ([PopScope]): назад — кнопкой заголовка. «Назад» экран перехватывает, только пока он
/// показан — признак тот же, что у показов для попапов: скрытая вкладка `IndexedStack`
/// или страница под другой «назад» не забирают. Фокус в поле кода и клавиатура — тоже
/// только на показанном экране.
///
/// Без [source] анкета есть, а кнопка недоступна; в лог — предупреждение, один раз. Кит
/// ничего не хранит и сам в REES46 не ходит: сохранить покупателя (`sdk.profile.set`) —
/// дело хоста. Ответ хоста, пришедший после ухода с экрана или с шага, не
/// показывается. [noteText] — мелкая подпись хоста под анкетой и под шагом кода.
///
/// Попапы v3: при каждом показе экран сам сообщает `sdk.popups.screenOpened(screenName)`
/// ([defaultScreenName] — `registration`); `null` — не сообщать. Инстанс SDK — [sdk],
/// иначе [shopId] или единственный зарегистрированный; без него экран работает и ничего
/// не сообщает.
class PersonalizationRegistrationScreen extends StatefulWidget {
  const PersonalizationRegistrationScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.source,
    this.controller,
    this.onRegistered,
    this.onBack,
    this.onError,
    this.validatePhone,
    this.formatPhone,
    this.noteText,
    this.titleText = defaultTitleText,
    this.nameLabel = defaultNameLabel,
    this.phoneLabel = defaultPhoneLabel,
    this.emailLabel = defaultEmailLabel,
    this.namePlaceholder,
    this.phonePlaceholder,
    this.emailPlaceholder,
    this.consentText = defaultConsentText,
    this.newsletterText = defaultNewsletterText,
    this.signUpText = defaultSignUpText,
    this.emptyNameText = defaultEmptyNameText,
    this.emptyPhoneText = defaultEmptyPhoneText,
    this.invalidEmailText = defaultInvalidEmailText,
    this.codeSentText = defaultCodeSentText,
    this.confirmText = defaultConfirmText,
    this.resendText = defaultResendText,
    this.resendInText = defaultResendInText,
    this.wrongCodeText = defaultWrongCodeText,
    this.errorText = defaultErrorText,
    this.codeLabel = defaultCodeLabel,
    this.codeLength = defaultCodeLength,
    this.successText = defaultSuccessText,
    this.continueText = defaultContinueText,
    this.backLabel = 'Back',
    this.iconBuilder,
  }) : assert(codeLength > 0);

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Коды шлёт и проверяет хост; `null` — кнопка [signUpText] недоступна.
  final PersonalizationAuthSource? source;

  /// Подставить код снаружи ([PersonalizationAuthController.fillCode]).
  final PersonalizationAuthController? controller;

  /// Кнопка [continueText] на шаге успеха: анкета зарегистрированного покупателя.
  final ValueChanged<PersonalizationRegistrationForm>? onRegistered;

  /// «Назад» заголовка анкеты; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Хост ответил ошибкой ([PersonalizationAuthError]) или бросил исключение.
  final ValueChanged<Object>? onError;

  /// Проверка телефона хостом: текст ошибки или `null` — годится. Получает телефон без
  /// пробелов по краям. `null` — годится любой непустой.
  final String? Function(String phone)? validatePhone;

  /// Телефон для показа на шаге кода; `null` — как введён.
  final String Function(String phone)? formatPhone;

  /// Мелкая подпись под анкетой и шагом кода; `null` — без неё.
  final String? noteText;

  final String titleText;
  final String nameLabel;
  final String phoneLabel;
  final String emailLabel;
  final String? namePlaceholder;
  final String? phonePlaceholder;
  final String? emailPlaceholder;

  /// Обязательное согласие на обработку данных.
  final String consentText;

  /// Согласие на рассылки — по желанию.
  final String newsletterText;
  final String signUpText;
  final String emptyNameText;
  final String emptyPhoneText;
  final String invalidEmailText;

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

  final String successText;
  final String continueText;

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
  static const String defaultScreenName = 'registration';

  static const String defaultTitleText = 'Sign up';
  static const String defaultNameLabel = 'Name';
  static const String defaultPhoneLabel = AuthDefaults.phoneLabel;
  static const String defaultEmailLabel = 'E-mail';
  static const String defaultConsentText =
      'I agree to the processing of personal data';
  static const String defaultNewsletterText =
      'I want to receive news and offers';
  static const String defaultSignUpText = 'Sign up';
  static const String defaultEmptyNameText = 'Enter your name';
  static const String defaultEmptyPhoneText = AuthDefaults.emptyPhoneText;
  static const String defaultInvalidEmailText = 'Enter a valid e-mail';
  static const String defaultConfirmText = AuthDefaults.confirmText;
  static const String defaultResendText = AuthDefaults.resendText;
  static const String defaultWrongCodeText = AuthDefaults.wrongCodeText;
  static const String defaultErrorText = AuthDefaults.errorText;
  static const String defaultCodeLabel = AuthDefaults.codeLabel;

  /// Цифр в коде по умолчанию: 6.
  static const int defaultCodeLength = PersonalizationCodeField.defaultLength;

  static const String defaultSuccessText = 'You are registered';
  static const String defaultContinueText = 'Continue';

  /// «We sent an SMS with a confirmation code to +7 …».
  static String defaultCodeSentText(String phone) =>
      AuthDefaults.codeSentText(phone);

  /// «Resend code in 29 s».
  static String defaultResendInText(int seconds) =>
      AuthDefaults.resendInText(seconds);

  /// Почта вида `x@y.z`: что-то, `@`, что-то, точка, что-то, без пробелов.
  static bool isEmail(String email) => _email.hasMatch(email);

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  State<PersonalizationRegistrationScreen> createState() =>
      _PersonalizationRegistrationScreenState();
}

enum _Step { form, code, success }

class _PersonalizationRegistrationScreenState
    extends State<PersonalizationRegistrationScreen>
    with PersonalizationShowings<PersonalizationRegistrationScreen> {
  static const String _name = 'PersonalizationRegistrationScreen';

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);
  final TextEditingController _nameText = TextEditingController();
  final TextEditingController _phoneText = TextEditingController();
  final TextEditingController _emailText = TextEditingController();

  bool _consent = false;
  bool _newsletter = false;
  String? _nameError;
  String? _phoneError;
  String? _emailError;
  bool _sending = false;

  _Step _step = _Step.form;

  /// Анкета, по которой ушёл код.
  PersonalizationRegistrationForm? _form;

  /// Номер отправки: шаг кода новой отправки — новый шаг (и новый таймер).
  int _sends = 0;
  bool _sourceWarned = false;

  /// [continueText] уже нажата: [PersonalizationRegistrationScreen.onRegistered] позван.
  bool _continued = false;

  @override
  void initState() {
    super.initState();
    _warnWithoutSource();
  }

  @override
  void didUpdateWidget(PersonalizationRegistrationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
    _warnWithoutSource();
  }

  @override
  void dispose() {
    _nameText.dispose();
    _phoneText.dispose();
    _emailText.dispose();
    super.dispose();
  }

  void _warnWithoutSource() {
    if (widget.source != null || _sourceWarned) return;
    _sourceWarned = true;
    debugPrint(
      '$_name: no source, the code cannot be sent — "${widget.signUpText}" '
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

  Future<void> _signUp() async {
    final source = widget.source;
    if (source == null || _sending || !_consent) return;
    final name = _nameText.text.trim();
    final phone = _phoneText.text.trim();
    final email = _emailText.text.trim();
    final nameError = name.isEmpty ? widget.emptyNameText : null;
    final phoneError = authPhoneError(
      phone,
      widget.validatePhone,
      widget.emptyPhoneText,
    );
    final emailError =
        email.isNotEmpty && !PersonalizationRegistrationScreen.isEmail(email)
        ? widget.invalidEmailText
        : null;
    if (nameError != null || phoneError != null || emailError != null) {
      setState(() {
        _nameError = nameError;
        _phoneError = phoneError;
        _emailError = emailError;
      });
      return;
    }
    final form = PersonalizationRegistrationForm(
      name: name,
      phone: phone,
      email: email.isEmpty ? null : email,
      newsletter: _newsletter,
    );
    final send = ++_sends;
    setState(() {
      _nameError = _phoneError = _emailError = null;
      _sending = true;
    });
    final (result, failure) = await authAsk(
      () => source.sendCode(phone, PersonalizationAuthPurpose.registration),
    );
    if (!mounted || send != _sends) return;
    setState(() => _sending = false);
    if (result is PersonalizationAuthOk) {
      setState(() {
        _form = form;
        _step = _Step.code;
      });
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

  /// С шага кода — к анкете; ответ проверки, если он ещё придёт, не покажется.
  void _backToForm() => setState(() {
    _step = _Step.form;
    _sends++;
  });

  /// Один раз: второе нажатие и «назад» после него — ничего.
  void _continue() {
    final form = _form;
    final onRegistered = widget.onRegistered;
    if (_continued || form == null || onRegistered == null) return;
    _continued = true;
    onRegistered(form);
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final form = _form;
    // Источник забрали посреди шага кода — проверить код нечем: анкета.
    final step = _step == _Step.code && (source == null || form == null)
        ? _Step.form
        : _step;
    final active = showing;
    return PopScope<Object?>(
      // Не показан — «назад» не его: скрытая вкладка или страница под другой.
      canPop:
          !active ||
          step == _Step.form ||
          (step == _Step.success && widget.onRegistered == null),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        switch (_step) {
          case _Step.code:
            _backToForm();
          case _Step.success:
            _continue();
          case _Step.form:
            break;
        }
      },
      child: switch (step) {
        _Step.form => _formStep(context),
        _Step.code => _codeStep(context, source!, form!, active: active),
        _Step.success => _successStep(context),
      },
    );
  }

  Widget _title(VoidCallback? onBack) => authTitle(
    title: widget.titleText,
    onBack: onBack,
    backLabel: widget.backLabel,
    iconBuilder: widget.iconBuilder,
  );

  /// Поле анкеты: LG, подпись сверху, ошибка под ним.
  Widget _field({
    required TextEditingController controller,
    required String label,
    required String? placeholder,
    required String? error,
    required VoidCallback clearError,
    required TextInputType keyboardType,
    required Iterable<String> autofillHints,
    required TextInputAction action,
    EdgeInsets scrollPadding = const EdgeInsets.all(20),
  }) => PersonalizationInputField(
    controller: controller,
    type: PersonalizationInputFieldType.input,
    label: label,
    placeholder: placeholder,
    message: error == null || error.isEmpty ? null : error,
    danger: error != null,
    keyboardType: keyboardType,
    textInputAction: action,
    autofillHints: autofillHints,
    scrollPadding: scrollPadding,
    onChanged: (_) {
      if (error != null) setState(clearError);
    },
    onSubmitted: action == TextInputAction.done ? (_) => _signUp() : null,
    iconBuilder: widget.iconBuilder,
  );

  Widget _formStep(BuildContext context) {
    final note = widget.noteText;
    PersonalizationCheckboxState state(bool on) => on
        ? PersonalizationCheckboxState.checked
        : PersonalizationCheckboxState.unchecked;
    bool checked(PersonalizationCheckboxState state) =>
        state == PersonalizationCheckboxState.checked;
    return authScreen(
      context,
      title: _title(widget.onBack),
      children: <Widget>[
        _field(
          controller: _nameText,
          label: widget.nameLabel,
          placeholder: widget.namePlaceholder,
          error: _nameError,
          clearError: () => _nameError = null,
          keyboardType: TextInputType.name,
          autofillHints: const <String>[AutofillHints.name],
          action: TextInputAction.next,
        ),
        const SizedBox(height: PersonalizationSpacing.xl),
        _field(
          controller: _phoneText,
          label: widget.phoneLabel,
          placeholder: widget.phonePlaceholder,
          error: _phoneError,
          clearError: () => _phoneError = null,
          keyboardType: TextInputType.phone,
          autofillHints: const <String>[AutofillHints.telephoneNumber],
          action: TextInputAction.next,
        ),
        const SizedBox(height: PersonalizationSpacing.xl),
        _field(
          controller: _emailText,
          label: widget.emailLabel,
          placeholder: widget.emailPlaceholder,
          error: _emailError,
          clearError: () => _emailError = null,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const <String>[AutofillHints.email],
          action: TextInputAction.done,
          // Под последним полем — чекбоксы и кнопка: клавиатура не закрывает и их.
          scrollPadding: authScrollPadding(
            PersonalizationSpacing.xl * 2 +
                _consentHeight +
                _newsletterHeight +
                PersonalizationSpacing.xl4 +
                48 +
                PersonalizationSpacing.xl,
          ),
        ),
        const SizedBox(height: PersonalizationSpacing.xl),
        PersonalizationCheckboxWithLabel(
          label: widget.consentText,
          state: state(_consent),
          onChanged: (value) => setState(() => _consent = checked(value)),
        ),
        const SizedBox(height: PersonalizationSpacing.xl),
        PersonalizationCheckboxWithLabel(
          label: widget.newsletterText,
          state: state(_newsletter),
          onChanged: (value) => setState(() => _newsletter = checked(value)),
        ),
        const SizedBox(height: PersonalizationSpacing.xl4),
        authButton(
          label: widget.signUpText,
          busy: _sending,
          onPressed: widget.source == null || !_consent ? null : _signUp,
          iconBuilder: widget.iconBuilder,
        ),
        if (note != null && note.isNotEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.xl3),
          authNote(context, note),
        ],
      ],
    );
  }

  /// Высота чекбоксов в две строки — для прокрутки к кнопке над клавиатурой.
  static const double _consentHeight = 40;
  static const double _newsletterHeight = 40;

  Widget _codeStep(
    BuildContext context,
    PersonalizationAuthSource source,
    PersonalizationRegistrationForm form, {
    required bool active,
  }) {
    final note = widget.noteText;
    return authScreen(
      context,
      title: _title(_backToForm),
      children: <Widget>[
        AuthCodeStep(
          key: ValueKey<int>(_sends),
          name: _name,
          phone: form.phone,
          phoneText: widget.formatPhone?.call(form.phone) ?? form.phone,
          purpose: PersonalizationAuthPurpose.registration,
          source: source,
          form: form,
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
          onVerified: () => setState(() => _step = _Step.success),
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

  Widget _successStep(BuildContext context) {
    final iconBuilder = widget.iconBuilder;
    final success = PersonalizationTheme.of(context).colors.semanticSuccess;
    return authScreen(
      context,
      center: true,
      children: <Widget>[
        PersonalizationState(
          icon: PersonalizationIcons.checkRosette,
          title: widget.successText,
          actionText: widget.onRegistered == null ? null : widget.continueText,
          onAction: _continue,
          // Иконка — Semantic/Success, как на шаге кода и розетка профиля.
          iconBuilder: iconBuilder == null
              ? null
              : (context, asset, size, _) =>
                    iconBuilder(context, asset, size, success),
        ),
      ],
    );
  }
}
