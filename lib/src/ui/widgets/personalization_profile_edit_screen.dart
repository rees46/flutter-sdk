import 'package:flutter/services.dart'
    show AutofillHints, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/personalization_avatar.dart';
import '../components/personalization_button.dart';
import '../components/personalization_input_field.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_toast.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_account_screen.dart';
import 'personalization_auth_steps.dart'
    show AuthDefaults, authButton, authScrollPadding;
import 'personalization_order.dart' show OrderScreenReporter;
import 'personalization_registration_screen.dart';
import 'personalization_showings.dart';

/// Профиль покупателя на [PersonalizationProfileEditScreen]: что стоит в полях, когда
/// хост открывает экран, и что экран отдаёт хосту на сохранение. Пустая строка — поле
/// пустое.
@immutable
class PersonalizationProfileForm {
  const PersonalizationProfileForm({
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.email = '',
  });

  final String firstName;
  final String lastName;
  final String phone;
  final String email;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationProfileForm &&
      other.firstName == firstName &&
      other.lastName == lastName &&
      other.phone == phone &&
      other.email == email;

  @override
  int get hashCode => Object.hash(firstName, lastName, phone, email);

  @override
  String toString() =>
      'PersonalizationProfileForm(firstName: $firstName, lastName: $lastName, '
      'phone: $phone, email: $email)';
}

/// Ответ хоста на сохранение профиля ([PersonalizationProfileEditScreen.save]): [ok] или
/// [PersonalizationProfileSaveResult.error].
///
/// ```dart
/// switch (result) {
///   PersonalizationProfileSaveOk() => …,
///   PersonalizationProfileSaveError(:final message) => …,
/// }
/// ```
sealed class PersonalizationProfileSaveResult {
  const PersonalizationProfileSaveResult();

  /// Сохранено.
  static const PersonalizationProfileSaveResult ok =
      PersonalizationProfileSaveOk();

  /// Не вышло; [message] — что сказать покупателю, `null` — текст экрана по умолчанию.
  const factory PersonalizationProfileSaveResult.error([String? message]) =
      PersonalizationProfileSaveError;
}

/// [PersonalizationProfileSaveResult.ok].
final class PersonalizationProfileSaveOk
    extends PersonalizationProfileSaveResult {
  const PersonalizationProfileSaveOk();

  @override
  String toString() => 'PersonalizationProfileSaveResult.ok';
}

/// [PersonalizationProfileSaveResult.error].
final class PersonalizationProfileSaveError
    extends PersonalizationProfileSaveResult
    implements Exception {
  const PersonalizationProfileSaveError([this.message]);

  /// Что сказать покупателю; `null` — текст экрана по умолчанию.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is PersonalizationProfileSaveError && other.message == message;

  @override
  int get hashCode => Object.hash(PersonalizationProfileSaveError, message);

  @override
  String toString() => message == null
      ? 'PersonalizationProfileSaveResult.error'
      : 'PersonalizationProfileSaveResult.error($message)';
}

/// «Персональные данные» кабинета: аватар, имя, фамилия, телефон, почта и «Save» в
/// закреплённой внизу панели.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Profile edit» (670:19919).
/// Собран из компонентов кита: [PersonalizationPageTitle], [PersonalizationAvatar] LG по
/// центру, [PersonalizationInputField] MD с подписью (68 с подписью), кнопка «Confirm
/// e-mail» — [PersonalizationButton] Secondary MD во всю ширину, «Save» — LG в панели
/// 80. Поля 16, между блоками 16. Поля «Пароль» и «Изменить пароль» из макета нет: вход и
/// регистрация в ките — только по коду из SMS.
///
/// Данные — от хоста: [profile] и признаки [phoneVerified], [emailVerified]. Имени и
/// телефона API без секрета не отдаёт, поэтому экран ничего не грузит. Телефон в поле —
/// по [formatPhone], как на шаге кода входа. Инициалы аватара — из имени и фамилии в
/// полях, тем же правилом, что у карточки главной
/// ([PersonalizationAccountScreen.initialsOf]); картинка — [avatarImage].
///
/// Рядом с телефоном — зелёная розетка «подтверждён» (`check-rosette-fill`, Semantic/
/// Success), если [phoneVerified] и телефон в поле тот, с которым экран открыт;
/// изменили — розетки нет. С почтой — так же по [emailVerified]. Кнопка [confirmEmailText]
/// — только с [onConfirmEmail], когда почта не пустая, вида `x@y.z` и не подтверждена
/// (или изменена); нажатие отдаёт хосту почту из поля. API подтверждения почты у REES46
/// нет — это действие хоста.
///
/// [saveText] доступна, только когда что-то изменено (без пробелов по краям). Нажатие:
/// имя обязательно ([emptyFirstNameText]), фамилия нет; телефон — пустой допустим, а
/// введённый проверяет [validatePhone] хоста (без неё — любой); почта — пустая или вида
/// `x@y.z` ([invalidEmailText]). Ошибки — под полями, как у регистрации, правка поля
/// снимает его ошибку; с ошибками ничего не уходит. Затем [save] с
/// [PersonalizationProfileForm] — значения полей без пробелов по краям, а телефон, если
/// его не трогали, — тот, что дал хост в [profile], а не его вид по [formatPhone]. Пока
/// идёт сохранение, кнопка с загрузчиком, поля и [confirmEmailText] недоступны, второго
/// вызова нет.
///
/// `ok` — тост [savedText], сохранённое становится исходным: кнопка снова недоступна,
/// розетки — у неизменённых значений, если они были подтверждены; затем [onSaved].
/// `error` — тост с сообщением хоста или [errorText], поля остаются как ввёл покупатель.
/// Исключение или неудачный `Future` у [save] — как `error` без сообщения; в лог — только
/// его тип. Ответ, пришедший после ухода с экрана, не показывается. Тосты — сверху: снизу
/// они закрыли бы кнопку. Без [save] поля есть, а кнопка недоступна; в лог —
/// предупреждение, один раз.
///
/// Новые данные хоста — [profile], [phoneVerified] или [emailVerified], не равные
/// прежним, — сразу заменяют поля, исходные значения, розетки и ошибки, сбрасывая
/// правки покупателя: это явное действие хоста. Пересборка с теми же данными ничего не
/// сбрасывает. Пришли посреди сохранения — загрузка и недоступные поля остаются до
/// ответа, второго [save] нет; `ok` — тост [savedText] и [onSaved] с отправленной
/// формой, но исходными и розетками остаются новые данные хоста, а не отправленное
/// (хост обычно сам обновляет данные до ответа `ok`); `error` или исключение — тост
/// ошибки. Ответ отбрасывается, только если экран ушёл.
///
/// Клавиатура: «Next» ведёт First name → Last name → Phone → E-mail, «Done» на почте
/// только убирает клавиатуру. «Назад» заголовка — [onBack]; без него кнопки нет. Диалога
/// о несохранённых правках нет.
///
/// Содержимое прокручивается над панелью, панель не уходит под нижнюю безопасную зону.
/// Без ограничения высоты (колонка, чужой скролл) — по содержимому.
///
/// Попапы v3: при каждом показе экран сам сообщает `sdk.popups.screenOpened(screenName)`
/// ([defaultScreenName] — `profile`); `null` — не сообщать. Инстанс SDK — [sdk], иначе
/// [shopId] или единственный зарегистрированный; без него экран работает и ничего не
/// сообщает.
class PersonalizationProfileEditScreen extends StatefulWidget {
  const PersonalizationProfileEditScreen({
    super.key,
    required this.profile,
    this.phoneVerified = false,
    this.emailVerified = false,
    this.save,
    this.onSaved,
    this.onConfirmEmail,
    this.onBack,
    this.validatePhone,
    this.formatPhone,
    this.avatarImage,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.titleText = defaultTitleText,
    this.firstNameLabel = defaultFirstNameLabel,
    this.lastNameLabel = defaultLastNameLabel,
    this.phoneLabel = defaultPhoneLabel,
    this.emailLabel = defaultEmailLabel,
    this.confirmEmailText = defaultConfirmEmailText,
    this.saveText = defaultSaveText,
    this.savedText = defaultSavedText,
    this.errorText = defaultErrorText,
    this.emptyFirstNameText = defaultEmptyFirstNameText,
    this.invalidEmailText = defaultInvalidEmailText,
    this.verifiedLabel = defaultVerifiedLabel,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  /// Что стоит в полях.
  final PersonalizationProfileForm profile;

  /// Телефон и почта [profile] подтверждены: розетка у поля, пока его не изменили.
  final bool phoneVerified;
  final bool emailVerified;

  /// Сохранить профиль: [PersonalizationProfileSaveResult.ok] или
  /// [PersonalizationProfileSaveResult.error]. `null` — [saveText] недоступна.
  final Future<PersonalizationProfileSaveResult> Function(
    PersonalizationProfileForm form,
  )?
  save;

  /// Сохранено ([save] ответил `ok`): то, что ушло в [save].
  final ValueChanged<PersonalizationProfileForm>? onSaved;

  /// [confirmEmailText] нажата: почта из поля, без пробелов по краям. `null` — кнопки
  /// нет.
  final ValueChanged<String>? onConfirmEmail;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Проверка непустого телефона хостом: текст ошибки или `null` — годится. Получает
  /// телефон из поля без пробелов по краям. `null` — годится любой.
  final String? Function(String phone)? validatePhone;

  /// Телефон [profile] в поле; `null` — как есть.
  final String Function(String phone)? formatPhone;

  /// Картинка аватара; пока её нет — инициалы.
  final ImageProvider? avatarImage;

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  final String titleText;
  final String firstNameLabel;
  final String lastNameLabel;
  final String phoneLabel;
  final String emailLabel;
  final String confirmEmailText;
  final String saveText;

  /// Тост после `ok`.
  final String savedText;

  /// Тост, когда хост ответил ошибкой без сообщения.
  final String errorText;
  final String emptyFirstNameText;
  final String invalidEmailText;

  /// Что скринридер читает за розеткой «подтверждено».
  final String verifiedLabel;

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
  static const String defaultScreenName = 'profile';

  static const String defaultTitleText = 'Personal info';
  static const String defaultFirstNameLabel = 'First name';
  static const String defaultLastNameLabel = 'Last name';
  static const String defaultPhoneLabel = AuthDefaults.phoneLabel;
  static const String defaultEmailLabel =
      PersonalizationRegistrationScreen.defaultEmailLabel;
  static const String defaultConfirmEmailText = 'Confirm e-mail';
  static const String defaultSaveText = 'Save';
  static const String defaultSavedText = 'Changes saved';
  static const String defaultErrorText =
      'Could not save the changes. Try again.';
  static const String defaultEmptyFirstNameText =
      PersonalizationRegistrationScreen.defaultEmptyNameText;
  static const String defaultInvalidEmailText =
      PersonalizationRegistrationScreen.defaultInvalidEmailText;
  static const String defaultVerifiedLabel = 'Verified';

  @override
  State<PersonalizationProfileEditScreen> createState() =>
      _PersonalizationProfileEditScreenState();
}

class _PersonalizationProfileEditScreenState
    extends State<PersonalizationProfileEditScreen>
    with PersonalizationShowings<PersonalizationProfileEditScreen> {
  static const String _name = 'PersonalizationProfileEditScreen';

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);
  final TextEditingController _firstName = TextEditingController();
  final TextEditingController _lastName = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();

  /// Что отдать хосту за поле, которого не трогали: телефон — как его дал хост.
  late PersonalizationProfileForm _initial;

  /// С чем сравнивать поля: их тексты без пробелов по краям, когда данные пришли или
  /// сохранились.
  late PersonalizationProfileForm _shown;
  late bool _phoneVerified;
  late bool _emailVerified;

  String? _firstNameError;
  String? _phoneError;
  String? _emailError;
  bool _saving = false;

  /// Номер данных хоста: пришли новые посреди сохранения — его `ok` исходных не меняет.
  int _generation = 0;
  bool _saveWarned = false;

  @override
  void initState() {
    super.initState();
    _reset();
    _warnWithoutSave();
  }

  @override
  void didUpdateWidget(PersonalizationProfileEditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
    }
    if (oldWidget.profile != widget.profile ||
        oldWidget.phoneVerified != widget.phoneVerified ||
        oldWidget.emailVerified != widget.emailVerified) {
      _reset();
    }
    _warnWithoutSave();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  /// Поля, исходные, розетки — по данным хоста; правки и ошибки — прочь. Идущее
  /// сохранение продолжается: загрузка — до его ответа.
  void _reset() {
    final profile = widget.profile;
    final phone = profile.phone.isEmpty
        ? ''
        : widget.formatPhone?.call(profile.phone) ?? profile.phone;
    _firstName.text = profile.firstName;
    _lastName.text = profile.lastName;
    _phone.text = phone;
    _email.text = profile.email;
    _initial = profile;
    _shown = _typed;
    _phoneVerified = widget.phoneVerified;
    _emailVerified = widget.emailVerified;
    _firstNameError = _phoneError = _emailError = null;
    _generation++;
  }

  void _warnWithoutSave() {
    if (widget.save != null || _saveWarned) return;
    _saveWarned = true;
    debugPrint(
      '$_name: no save, the profile cannot be saved — "${widget.saveText}" '
      'stays off',
    );
  }

  @override
  void shown({required bool first}) => _reporter.report(
    sdk: widget.sdk,
    shopId: widget.shopId,
    screenName: widget.screenName,
  );

  /// Поля как сейчас, без пробелов по краям.
  PersonalizationProfileForm get _typed => PersonalizationProfileForm(
    firstName: _firstName.text.trim(),
    lastName: _lastName.text.trim(),
    phone: _phone.text.trim(),
    email: _email.text.trim(),
  );

  bool _changed(PersonalizationProfileForm typed) => typed != _shown;

  bool _phoneMarked(PersonalizationProfileForm typed) =>
      _phoneVerified && typed.phone.isNotEmpty && typed.phone == _shown.phone;

  bool _emailMarked(PersonalizationProfileForm typed) =>
      _emailVerified && typed.email.isNotEmpty && typed.email == _shown.email;

  Future<void> _save() async {
    final save = widget.save;
    final typed = _typed;
    if (save == null || _saving || !_changed(typed)) return;
    final firstNameError = typed.firstName.isEmpty
        ? widget.emptyFirstNameText
        : null;
    final phoneError = typed.phone.isEmpty
        ? null
        : widget.validatePhone?.call(typed.phone);
    final emailError =
        typed.email.isNotEmpty &&
            !PersonalizationRegistrationScreen.isEmail(typed.email)
        ? widget.invalidEmailText
        : null;
    if (firstNameError != null || phoneError != null || emailError != null) {
      setState(() {
        _firstNameError = firstNameError;
        _phoneError = phoneError;
        _emailError = emailError;
      });
      return;
    }
    final phoneKept = typed.phone == _shown.phone;
    final emailKept = typed.email == _shown.email;
    final form = PersonalizationProfileForm(
      firstName: typed.firstName,
      lastName: typed.lastName,
      phone: phoneKept ? _initial.phone : typed.phone,
      email: typed.email,
    );
    final generation = _generation;
    setState(() {
      _firstNameError = _phoneError = _emailError = null;
      _saving = true;
    });
    PersonalizationProfileSaveResult result;
    Object? failure;
    try {
      result = await save(form);
    } catch (error) {
      result = const PersonalizationProfileSaveError();
      failure = error;
    }
    // Ушли с экрана — ответ уже никому не нужен.
    if (!mounted) return;
    switch (result) {
      case PersonalizationProfileSaveOk():
        setState(() {
          _saving = false;
          // Хост дал новые данные посреди сохранения: исходные — его, не отправленное.
          if (generation != _generation) return;
          _initial = form;
          _shown = typed;
          _phoneVerified = _phoneVerified && phoneKept;
          _emailVerified = _emailVerified && emailKept;
        });
        _toast(widget.savedText);
        widget.onSaved?.call(form);
      case PersonalizationProfileSaveError(:final message):
        setState(() => _saving = false);
        // Только тип: в исключении хоста могут быть телефон и почта.
        debugPrint(
          '$_name: the profile is not saved — '
          '${failure == null ? 'error' : failure.runtimeType}',
        );
        _toast(message == null || message.isEmpty ? widget.errorText : message);
    }
  }

  /// Сверху: снизу тост закрыл бы кнопку.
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

  /// Поле MD с подписью сверху и ошибкой под ним; [verified] — розетка справа.
  Widget _field({
    required TextEditingController controller,
    required String label,
    required String? error,
    required VoidCallback clearError,
    required TextInputType keyboardType,
    required Iterable<String> autofillHints,
    required TextInputAction action,
    bool verified = false,
    EdgeInsets scrollPadding = const EdgeInsets.all(20),
  }) => PersonalizationInputField(
    controller: controller,
    type: PersonalizationInputFieldType.input,
    size: PersonalizationInputFieldSize.md,
    label: label,
    message: error == null || error.isEmpty ? null : error,
    danger: error != null,
    enabled: !_saving,
    keyboardType: keyboardType,
    textInputAction: action,
    autofillHints: autofillHints,
    scrollPadding: scrollPadding,
    iconEnd: verified ? PersonalizationIcons.checkRosetteFill : null,
    iconEndColor: verified
        ? PersonalizationTheme.of(context).colors.semanticSuccess
        : null,
    iconEndLabel: verified ? widget.verifiedLabel : null,
    onChanged: (_) => setState(() {
      if (error != null) clearError();
    }),
    iconBuilder: widget.iconBuilder,
  );

  @override
  Widget build(BuildContext context) {
    final typed = _typed;
    final onConfirmEmail = widget.onConfirmEmail;
    final confirm =
        onConfirmEmail != null &&
        typed.email.isNotEmpty &&
        PersonalizationRegistrationScreen.isEmail(typed.email) &&
        !_emailMarked(typed);
    const side = EdgeInsets.symmetric(
      horizontal: PersonalizationSpacing.paddingX,
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: side,
          child: PersonalizationPageTitle(
            title: widget.titleText,
            onBack: widget.onBack,
            backLabel: widget.backLabel,
            iconBuilder: widget.iconBuilder,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(PersonalizationSpacing.paddingY),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: PersonalizationSpacing.xl,
            children: <Widget>[
              // Имя стоит рядом в полях: скринридеру аватар ничего не добавляет.
              Center(
                child: ExcludeSemantics(
                  child: PersonalizationAvatar(
                    size: PersonalizationAvatarSize.lg,
                    initials: PersonalizationAccountScreen.initialsOf(
                      '${typed.firstName} ${typed.lastName}',
                    ),
                    image: widget.avatarImage,
                  ),
                ),
              ),
              _field(
                controller: _firstName,
                label: widget.firstNameLabel,
                error: _firstNameError,
                clearError: () => _firstNameError = null,
                keyboardType: TextInputType.name,
                autofillHints: const <String>[AutofillHints.givenName],
                action: TextInputAction.next,
              ),
              _field(
                controller: _lastName,
                label: widget.lastNameLabel,
                error: null,
                clearError: () {},
                keyboardType: TextInputType.name,
                autofillHints: const <String>[AutofillHints.familyName],
                action: TextInputAction.next,
              ),
              _field(
                controller: _phone,
                label: widget.phoneLabel,
                error: _phoneError,
                clearError: () => _phoneError = null,
                keyboardType: TextInputType.phone,
                autofillHints: const <String>[AutofillHints.telephoneNumber],
                action: TextInputAction.next,
                verified: _phoneMarked(typed),
              ),
              _field(
                controller: _email,
                label: widget.emailLabel,
                error: _emailError,
                clearError: () => _emailError = null,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const <String>[AutofillHints.email],
                action: TextInputAction.done,
                verified: _emailMarked(typed),
                // Под почтой — кнопка подтверждения: клавиатура не закрывает и её.
                scrollPadding: confirm
                    ? authScrollPadding(
                        PersonalizationSpacing.xl + _confirmHeight,
                      )
                    : const EdgeInsets.all(20),
              ),
              if (confirm)
                PersonalizationButton(
                  label: widget.confirmEmailText,
                  size: PersonalizationButtonSize.md,
                  view: PersonalizationButtonView.secondary,
                  onPressed: _saving ? null : () => onConfirmEmail(typed.email),
                ),
            ],
          ),
        ),
      ],
    );
    final panel = Padding(
      padding: EdgeInsets.fromLTRB(
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY,
        PersonalizationSpacing.paddingX,
        PersonalizationSpacing.paddingY + MediaQuery.paddingOf(context).bottom,
      ),
      child: authButton(
        label: widget.saveText,
        busy: _saving,
        onPressed: widget.save != null && _changed(typed) ? _save : null,
        iconBuilder: widget.iconBuilder,
      ),
    );
    return ColoredBox(
      color: PersonalizationTheme.of(context).colors.backgroundGeneric,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Высота не ограничена (колонка, чужой скролл) — по содержимому.
          if (!constraints.hasBoundedHeight) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[content, panel],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: SingleChildScrollView(child: content)),
              panel,
            ],
          );
        },
      ),
    );
  }

  /// Высота кнопки подтверждения почты: Secondary MD.
  static const double _confirmHeight = 40;
}
