import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../errors/sdk_error.dart';
import '../../models/subscription_models.dart';
import '../../multi_instance/rees46.dart';
import '../../personalization_sdk.dart';
import '../../popups_v3/popups_v3.dart';
import '../../subscriptions/manage_subscription_params.dart';
import '../components/personalization_alert_bar.dart';
import '../components/personalization_button.dart';
import '../components/personalization_empty_state.dart';
import '../components/personalization_link.dart';
import '../components/personalization_loader.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_section_title.dart';
import '../components/personalization_toast.dart';
import '../components/personalization_toggle.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import '../personalization_typography.dart';
import 'personalization_load_state.dart';
import 'personalization_results_screen_base.dart';
import 'personalization_showings.dart';

/// Секция экрана подписок, в конец которой встаёт своя строка хоста.
enum PersonalizationSubscriptionSection {
  /// «Service notifications» — о заказах, доставке, оплате. Участвует в предупреждении о
  /// последнем сервисном канале.
  service,

  /// «Promotional mailings».
  promo,

  /// «Other messages».
  other,
}

/// Своя строка хоста на [PersonalizationSubscriptionsScreen]: переключатель канала,
/// которого нет в API подписок (например, звонок курьера). Рисуется в своей [section]
/// после строк кита; изменённое значение уходит в
/// [PersonalizationSubscriptionsScreen.onSaveCustom] по кнопке сохранения. «Unsubscribe
/// from all mailings» выключает и строки хоста в секциях promo и other.
@immutable
class PersonalizationSubscriptionRow {
  const PersonalizationSubscriptionRow({
    required this.id,
    required this.section,
    required this.title,
    this.description,
    required this.value,
  });

  /// Ключ строки в изменениях [PersonalizationSubscriptionsScreen.onSaveCustom].
  final String id;
  final PersonalizationSubscriptionSection section;
  final String title;

  /// Подпись под заголовком; `null` — без неё.
  final String? description;

  /// Сохранённое значение. Новое значение от хоста сбрасывает несохранённое изменение
  /// строки.
  final bool value;
}

/// Ссылка на [PersonalizationSubscriptionsScreen]: правила рассылок, политика
/// конфиденциальности, согласие на рекламу.
@immutable
class PersonalizationSubscriptionLink {
  const PersonalizationSubscriptionLink({
    required this.title,
    required this.url,
  });

  final String title;
  final String url;
}

/// Экран подписок с данными SDK: какие сообщения получать по каким каналам. Целиком на
/// API подписок по устройству, без секрета и входа: `sdk.subscriptions.check()` при
/// показе и `sdk.subscriptions.manage(request)` по кнопке сохранения.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Subscriptions» (651:8257) и
/// «PersonalAccount / Subscriptions / Alert» (730:17598). Собран из компонентов кита:
/// [PersonalizationPageTitle], [PersonalizationSectionTitle], [PersonalizationToggle],
/// [PersonalizationLink], [PersonalizationButton], [PersonalizationAlertBar],
/// [PersonalizationToast], [PersonalizationLoader], [PersonalizationEmptyState].
/// Заголовок прокручивается вместе с экраном. Нижнюю безопасную зону экран учитывает сам:
/// предупреждение встаёт к нижнему краю и закрывает её фоном.
///
/// Инстанс SDK: [sdk] явно, иначе [shopId] или единственный зарегистрированный
/// (`REES46.getInstance`).
///
/// Переключатели и флаги API ([SubscriptionStatus] / [SubscriptionsUpdateRequest]):
/// - Service · Email — `emailTransactional`, SMS — `smsTransactional`, Push —
///   `mobilePushTransactional`;
/// - Promo · Receive mailings — `emailBulk`, `smsBulk`, `mobilePushBulk`;
///   Messengers — `telegramBulk`, `whatsappBulk`, `maxBulk`;
/// - Other · Triggered messages — `*Chain` email, SMS, mobile push, Telegram, WhatsApp,
///   Max.
///
/// Переключатель из нескольких флагов включён, если включён хоть один; выключение ставит
/// все его флаги в `false`, включение — в `true`. «Unsubscribe from all mailings» — не
/// переключатель, а действие: ставит в `false` все `*Bulk` и `*Chain` всех каналов, с web
/// push и wallet, и выключает строки хоста в секциях promo и other; сервисные не трогает.
///
/// Изменения локальные до кнопки [saveText]: она доступна, только когда состояние
/// отличается от загруженного, и шлёт в `manage` только флаги, чьё значение отличается от
/// загруженного (изменены только строки хоста — `manage` не зовётся). Пока запрос идёт,
/// кнопка недоступна, с загрузчиком на месте иконки; повторное нажатие второго запроса не
/// шлёт. Успех — новое состояние считается загруженным, тост [savedText]. Ошибка —
/// изменения остаются, [onError] и тост [saveErrorText]. Тосты — сверху экрана, чтобы не
/// закрывать кнопку сохранения и предупреждение внизу. Ушли назад, не сохранив, —
/// изменения теряются без вопроса; страница, открытая поверх экрана, их не сбрасывает.
///
/// Когда пользователь выключает последний включённый сервисный канал (Email, SMS, Push и
/// сервисные строки хоста), внизу экрана встаёт предупреждение [alertText] с крестиком.
/// Только предупреждение: ничего не блокирует и не откатывает; прячется крестиком или
/// когда сервисный канал снова включён.
///
/// Канал без контакта: `check()` отдаёт `false` и для «нет контакта», и для «отписан», и
/// экран их не различает. Email и SMS работают, только если приложение заранее записало
/// контакт в профиль (`sdk.profile.set`); экран ничего не блокирует.
///
/// Пока идёт `check()` — загрузчик; ошибка — [errorText] с кнопкой [retryText] (новый
/// `check()`), как у экранов выдачи, и [onError]. SDK, ещё не готовый к запросам, — та
/// же ошибка загрузки. `check()` идёт при первом показе; после неудачной загрузки — по
/// [retryText] и на следующем показе. Загруженное на показе не перечитывается, пока
/// покупатель тот же: экран помнит `sdk.deviceId`, для которого ушёл `check()`, и на
/// показе с другим (или без него — `deleteUserCredentials`) грузит заново, а
/// несохранённые изменения, и строк хоста тоже, теряются.
///
/// Покупатель, которого сервер ещё не знает (новое устройство), — не ошибка: на `check()`
/// сервер отвечает HTTP 400 `{"status":"error","message":"Client not found"}`, и экран
/// показывает все переключатели выключенными, а сохраняет как обычно. Тело ответа SDK до
/// Dart не доносит: [SdkException] несёт [SdkErrorHttp] с кодом 400 и пустым
/// `serverCode` (сервер машинного кода пока не шлёт) — по ним этот ответ и узнаётся,
/// как и по `serverCode` `Client not found`, если его передадут. 400 с другим
/// `serverCode` и любая другая ошибка — состояние ошибки.
///
/// Попапы v3: при каждом показе — первом и после возврата со страницы, открытой поверх, —
/// экран сам сообщает `sdk.popups.screenOpened(screenName)`; `null` — не сообщать.
/// Показ — экран снова виден после любой непрозрачной страницы (`MaterialPageRoute`,
/// `PageRouteBuilder`, `fullscreenDialog`, страница корневого навигатора); закрытый
/// диалог или шит — не показ, жест «назад», отпущенный на полпути, — тоже. Его
/// маршрут поэтому не называют кодом экрана для `PersonalizationScreenObserver`, иначе
/// экран будет сообщён дважды.
class PersonalizationSubscriptionsScreen extends StatefulWidget {
  const PersonalizationSubscriptionsScreen({
    super.key,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.links = const <PersonalizationSubscriptionLink>[],
    this.onLinkClick,
    this.contacts,
    this.onContactClick,
    this.customRows = const <PersonalizationSubscriptionRow>[],
    this.onSaveCustom,
    this.onBack,
    this.onError,
    this.titleText = defaultTitleText,
    this.subtitleText = defaultSubtitleText,
    this.serviceTitleText = defaultServiceTitleText,
    this.serviceDescriptionText = defaultServiceDescriptionText,
    this.emailText = defaultEmailText,
    this.smsText = defaultSmsText,
    this.pushText = defaultPushText,
    this.promoTitleText = defaultPromoTitleText,
    this.promoDescriptionText = defaultPromoDescriptionText,
    this.mailingsText = defaultMailingsText,
    this.messengersText = defaultMessengersText,
    this.otherTitleText = defaultOtherTitleText,
    this.triggeredText = defaultTriggeredText,
    this.triggeredDescriptionText = defaultTriggeredDescriptionText,
    this.unsubscribeTitleText = defaultUnsubscribeTitleText,
    this.unsubscribeAllText = defaultUnsubscribeAllText,
    this.contactsTitleText = defaultContactsTitleText,
    this.saveText = defaultSaveText,
    this.savedText = defaultSavedText,
    this.saveErrorText = defaultSaveErrorText,
    this.alertText = defaultAlertText,
    this.errorText = defaultErrorText,
    this.retryText = defaultRetryText,
    this.backLabel = 'Back',
    this.closeLabel = 'Close',
    this.iconBuilder,
  });

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  /// Строки ссылок с иконкой внешней ссылки; пустой список — блока нет.
  final List<PersonalizationSubscriptionLink> links;

  /// Нажата ссылка из [links]: её url. `null` — url открывает система
  /// (`sdk.openUrl`).
  final ValueChanged<String>? onLinkClick;

  /// Строка блока [contactsTitleText], например адрес поддержки; `null` или пустая
  /// строка — блока нет.
  final String? contacts;

  /// Нажат [contacts]; `null` — он не нажимается.
  final VoidCallback? onContactClick;

  /// Свои строки хоста; пустой список — их нет.
  final List<PersonalizationSubscriptionRow> customRows;

  /// Сохранение изменённых строк хоста: id → новое значение. Зовётся по кнопке
  /// сохранения вместе с `manage`, только когда строки хоста изменены. Ошибка (исключение
  /// или неудачный `Future`) — как ошибка `manage`: изменения остаются, [onError] и тост
  /// [saveErrorText]. `null` — изменения строк хоста считаются сохранёнными сразу.
  final FutureOr<void> Function(Map<String, bool> changes)? onSaveCustom;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  /// Не нашёлся инстанс SDK, не удались `check()`, `manage` или [onSaveCustom].
  final ValueChanged<Object>? onError;

  final String titleText;
  final String subtitleText;
  final String serviceTitleText;
  final String serviceDescriptionText;
  final String emailText;
  final String smsText;
  final String pushText;
  final String promoTitleText;
  final String promoDescriptionText;
  final String mailingsText;
  final String messengersText;
  final String otherTitleText;
  final String triggeredText;
  final String triggeredDescriptionText;
  final String unsubscribeTitleText;
  final String unsubscribeAllText;
  final String contactsTitleText;
  final String saveText;

  /// Тост после сохранения, сверху экрана.
  final String savedText;

  /// Тост, когда сохранить не удалось, сверху экрана.
  final String saveErrorText;

  /// Предупреждение, когда выключен последний сервисный канал.
  final String alertText;

  /// Текст вместо экрана, когда `check()` не удался.
  final String errorText;

  /// Кнопка повтора под [errorText].
  final String retryText;

  /// Подписи «назад» и крестика предупреждения для скринридера.
  final String backLabel;
  final String closeLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'subscriptions';

  static const String defaultTitleText = 'Subscriptions';
  static const String defaultSubtitleText = 'Choose which messages to receive:';
  static const String defaultServiceTitleText = 'Service notifications';
  static const String defaultServiceDescriptionText =
      'About orders, delivery, payment and returns.';
  static const String defaultEmailText = 'Email';
  static const String defaultSmsText = 'SMS';
  static const String defaultPushText = 'Push notifications';
  static const String defaultPromoTitleText = 'Promotional mailings';
  static const String defaultPromoDescriptionText =
      'Sales, discounts, new arrivals. Turning them off does not affect orders '
      'and bonuses';
  static const String defaultMailingsText = 'Receive mailings';
  static const String defaultMessengersText = 'Messengers (WhatsApp/Telegram)';
  static const String defaultOtherTitleText = 'Other messages';
  static const String defaultTriggeredText = 'Triggered messages';
  static const String defaultTriggeredDescriptionText =
      'Abandoned cart, bonus reminders';
  static const String defaultUnsubscribeTitleText = 'Unsubscribe';
  static const String defaultUnsubscribeAllText =
      'Unsubscribe from all mailings';
  static const String defaultContactsTitleText = 'Contacts:';
  static const String defaultSaveText = 'Save changes';
  static const String defaultSavedText = 'Saved';
  static const String defaultSaveErrorText =
      'Could not save the changes. Try again.';
  static const String defaultAlertText =
      'Keep at least one channel, or we will not be able to tell you about '
      'your delivery';
  static const String defaultErrorText =
      PersonalizationResultsScreenBase.defaultErrorText;
  static const String defaultRetryText =
      PersonalizationResultsScreenBase.defaultRetryText;

  @override
  State<PersonalizationSubscriptionsScreen> createState() =>
      _PersonalizationSubscriptionsScreenState();
}

/// Канал API подписок.
enum _Channel {
  email,
  sms,
  webPush,
  mobilePush,
  telegram,
  whatsapp,
  max,
  wallet,
}

/// Вид рассылки: массовые, цепочки (триггерные), сервисные.
enum _Kind { bulk, chain, transactional }

/// Флаг API: канал и вид рассылки.
typedef _Flag = (_Channel, _Kind);

/// Флаги переключателей кита — по таблице соответствия.
const List<_Flag> _serviceEmail = <_Flag>[
  (_Channel.email, _Kind.transactional),
];
const List<_Flag> _serviceSms = <_Flag>[(_Channel.sms, _Kind.transactional)];
const List<_Flag> _servicePush = <_Flag>[
  (_Channel.mobilePush, _Kind.transactional),
];
const List<_Flag> _promoMailings = <_Flag>[
  (_Channel.email, _Kind.bulk),
  (_Channel.sms, _Kind.bulk),
  (_Channel.mobilePush, _Kind.bulk),
];
const List<_Flag> _promoMessengers = <_Flag>[
  (_Channel.telegram, _Kind.bulk),
  (_Channel.whatsapp, _Kind.bulk),
  (_Channel.max, _Kind.bulk),
];
const List<_Flag> _otherTriggered = <_Flag>[
  (_Channel.email, _Kind.chain),
  (_Channel.sms, _Kind.chain),
  (_Channel.mobilePush, _Kind.chain),
  (_Channel.telegram, _Kind.chain),
  (_Channel.whatsapp, _Kind.chain),
  (_Channel.max, _Kind.chain),
];

/// «Unsubscribe from all»: массовые и цепочки всех каналов, с web push и wallet.
final List<_Flag> _unsubscribeAll = <_Flag>[
  for (final channel in _Channel.values) ...<_Flag>[
    (channel, _Kind.bulk),
    (channel, _Kind.chain),
  ],
];

/// Сервисные переключатели кита: по ним — предупреждение о последнем канале.
const List<List<_Flag>> _serviceToggles = <List<_Flag>>[
  _serviceEmail,
  _serviceSms,
  _servicePush,
];

class _PersonalizationSubscriptionsScreenState
    extends State<PersonalizationSubscriptionsScreen>
    with PersonalizationShowings<PersonalizationSubscriptionsScreen> {
  static const String _name = 'PersonalizationSubscriptionsScreen';

  /// Иконка кнопки сохранения, пока идёт запрос: вместо неё рисуется загрузчик кита.
  static const String _savingIcon = 'personalization:subscriptions-saving';

  PersonalizationSdk? _sdk;
  Object? _resolveError;

  final PersonalizationLoadController<SubscriptionStatus> _load =
      PersonalizationLoadController<SubscriptionStatus>(isEmpty: _never);

  /// Флаги, как их отдал сервер (и как их приняло последнее сохранение); `null` — ещё не
  /// загружены.
  Map<_Flag, bool>? _loaded;

  /// Устройство покупателя (`sdk.deviceId`), для которого ушёл последний `check()`.
  String? _loadedFor;

  /// Номер загрузки: сохранение, ответившее после новой загрузки, состояние не трогает.
  int _loads = 0;

  /// Флаги на экране.
  Map<_Flag, bool> _local = <_Flag, bool>{};

  /// Сохранённые значения строк хоста поверх [PersonalizationSubscriptionRow.value]
  /// и значения на экране.
  final Map<String, bool> _customSaved = <String, bool>{};
  final Map<String, bool> _customLocal = <String, bool>{};

  bool _saving = false;
  bool _alert = false;

  @override
  void initState() {
    super.initState();
    _load.addListener(_answered);
    _resolve();
    _request();
  }

  @override
  void didUpdateWidget(PersonalizationSubscriptionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _resolve();
      _request();
    }
    // Новое значение строки от хоста — её сохранённое состояние. Строка ушла из
    // списка — её сохранённое и несохранённое забыты: вернётся со значением хоста.
    final old = <String, bool>{
      for (final row in oldWidget.customRows) row.id: row.value,
    };
    final ids = <String>{};
    for (final row in widget.customRows) {
      ids.add(row.id);
      if (old.containsKey(row.id) && old[row.id] != row.value) {
        _customSaved.remove(row.id);
        _customLocal.remove(row.id);
      }
    }
    _customSaved.removeWhere((id, _) => !ids.contains(id));
    _customLocal.removeWhere((id, _) => !ids.contains(id));
  }

  @override
  void dispose() {
    _load
      ..removeListener(_answered)
      ..dispose();
    super.dispose();
  }

  void _resolve() {
    PersonalizationSdk? sdk = widget.sdk;
    _resolveError = null;
    if (sdk == null) {
      try {
        sdk = REES46.getInstance(widget.shopId);
      } catch (error) {
        debugPrint(
          '$_name: cannot resolve an SDK for shopId=${widget.shopId} — $error',
        );
        _resolveError = error;
      }
    }
    _sdk = sdk;
  }

  /// Новый `check()`: экран снова грузится, несохранённое теряется — и строк хоста:
  /// их значения снова от хоста.
  void _request() {
    final sdk = _sdk;
    _loads++;
    _loaded = null;
    _local = <_Flag, bool>{};
    _customSaved.clear();
    _customLocal.clear();
    _alert = false;
    _loadedFor = sdk?.deviceId;
    if (sdk == null) {
      final error = _resolveError ?? StateError('no SDK instance');
      _load.load(() => Future<SubscriptionStatus>.error(error));
      return;
    }
    _load.load(() => _check(sdk));
  }

  /// `check()`; покупатель, которого сервер ещё не знает, — все подписки выключены.
  static Future<SubscriptionStatus> _check(PersonalizationSdk sdk) async {
    try {
      return await sdk.subscriptions.check();
    } on SdkException catch (error) {
      if (!_unknownClient(error)) rethrow;
      debugPrint(
        '$_name: the server does not know the customer yet — every '
        'subscription is off',
      );
      return _nothing;
    }
  }

  /// Ответ сервера «Client not found» (HTTP 400) на `check()`: тела ответа SDK не
  /// отдаёт, в [SdkErrorHttp] только код и `serverCode`, которого сервер пока не шлёт.
  static bool _unknownClient(SdkException exception) =>
      switch (exception.error) {
        SdkErrorHttp(code: 400, :final serverCode) =>
          serverCode == null ||
              serverCode.isEmpty ||
              serverCode == _clientNotFound,
        _ => false,
      };

  static const String _clientNotFound = 'Client not found';

  /// Подписки покупателя, которого сервер не знает: ни одной.
  static const SubscriptionStatus _nothing = SubscriptionStatus(
    exists: false,
    emailBulk: false,
    emailChain: false,
    emailTransactional: false,
    smsBulk: false,
    smsChain: false,
    smsTransactional: false,
    webPushBulk: false,
    webPushChain: false,
    webPushTransactional: false,
    mobilePushBulk: false,
    mobilePushChain: false,
    mobilePushTransactional: false,
    telegramBulk: false,
    telegramChain: false,
    telegramTransactional: false,
    whatsappBulk: false,
    whatsappChain: false,
    whatsappTransactional: false,
    maxBulk: false,
    maxChain: false,
    maxTransactional: false,
    walletBulk: false,
    walletChain: false,
    walletTransactional: false,
    hasWebPush: false,
    hasMobilePush: false,
    emailInvalid: false,
    emailBlacklisted: false,
    emailBounced: false,
    emailSuppressed: false,
    emailConfirmed: false,
  );

  void _retry() {
    if (_sdk == null) _resolve();
    _request();
  }

  /// Ответ `check()`. Экран перерисовывает [ListenableBuilder] по тому же контроллеру:
  /// этот слушатель добавлен раньше и успевает разложить ответ по флагам.
  void _answered() {
    switch (_load.value) {
      case PersonalizationLoadContent<SubscriptionStatus>(:final data):
        final flags = _read(data);
        _loaded = flags;
        _local = Map<_Flag, bool>.of(flags);
      case PersonalizationLoadError<SubscriptionStatus>(:final error):
        debugPrint('$_name: subscriptions not loaded — $error');
        widget.onError?.call(error);
      case PersonalizationLoadIdle<SubscriptionStatus>() ||
          PersonalizationLoadLoading<SubscriptionStatus>() ||
          PersonalizationLoadEmpty<SubscriptionStatus>():
        break;
    }
  }

  /// Показ: попапам v3. Повторный ещё и грузит заново, если загрузка не удалась или
  /// покупатель сменился; иначе загруженное и несохранённое остаются.
  @override
  void shown({required bool first}) {
    _report();
    if (first) return;
    final failed = _load.value is PersonalizationLoadError<SubscriptionStatus>;
    final sdk = _sdk;
    final otherCustomer = sdk != null && sdk.deviceId != _loadedFor;
    if (failed || otherCustomer) _retry();
  }

  /// Экран показан — попапам v3.
  void _report() {
    final name = widget.screenName?.trim() ?? '';
    final sdk = _sdk;
    if (name.isEmpty || sdk == null) return;
    try {
      sdk.popups.screenOpened(name);
    } catch (error) {
      debugPrint('$_name: screen $name not reported — $error');
    }
  }

  // ── Состояние переключателей ─────────────────────────────────────────────

  bool _on(List<_Flag> flags) => flags.any((flag) => _local[flag] ?? false);

  bool _customSavedOf(PersonalizationSubscriptionRow row) =>
      _customSaved[row.id] ?? row.value;

  bool _customOf(PersonalizationSubscriptionRow row) =>
      _customLocal[row.id] ?? _customSavedOf(row);

  /// Включён ли хоть один сервисный канал: кита и строк хоста.
  bool get _anyService =>
      _serviceToggles.any(_on) ||
      widget.customRows.any(
        (row) =>
            row.section == PersonalizationSubscriptionSection.service &&
            _customOf(row),
      );

  void _set(List<_Flag> flags, bool value, {bool service = false}) {
    setState(() {
      for (final flag in flags) {
        _local[flag] = value;
      }
      _warn(service, value);
    });
  }

  void _setCustom(PersonalizationSubscriptionRow row, bool value) {
    setState(() {
      _customLocal[row.id] = value;
      _warn(row.section == PersonalizationSubscriptionSection.service, value);
    });
  }

  /// Выключен последний сервисный канал — предупреждение; включён — оно уходит.
  void _warn(bool service, bool value) {
    if (!service) return;
    _alert = !value && !_anyService;
  }

  /// «Unsubscribe from all»: массовые и цепочки всех каналов и строки хоста в promo и
  /// other; сервисные не трогает, поэтому и предупреждения не бывает.
  void _unsubscribe() => setState(() {
    for (final flag in _unsubscribeAll) {
      _local[flag] = false;
    }
    for (final row in widget.customRows) {
      if (row.section != PersonalizationSubscriptionSection.service) {
        _customLocal[row.id] = false;
      }
    }
  });

  /// Флаги, чьё значение на экране отличается от загруженного.
  Map<_Flag, bool> get _changes {
    final loaded = _loaded;
    if (loaded == null) return const <_Flag, bool>{};
    return <_Flag, bool>{
      for (final MapEntry(:key, :value) in _local.entries)
        if (loaded[key] != value) key: value,
    };
  }

  Map<String, bool> get _customChanges => <String, bool>{
    for (final row in widget.customRows)
      if (_customOf(row) != _customSavedOf(row)) row.id: _customOf(row),
  };

  bool get _dirty =>
      _loaded != null && (_changes.isNotEmpty || _customChanges.isNotEmpty);

  // ── Сохранение ───────────────────────────────────────────────────────────

  Future<void> _save() async {
    final sdk = _sdk;
    if (_saving || !_dirty || sdk == null) return;
    final changes = _changes;
    final custom = _customChanges;
    final onSaveCustom = widget.onSaveCustom;
    final load = _loads;
    setState(() => _saving = true);

    final failures = await Future.wait<Object?>(<Future<Object?>>[
      if (changes.isNotEmpty)
        _attempt(() => sdk.subscriptions.manage(_requestOf(changes)))
      else
        Future<Object?>.value(),
      if (custom.isNotEmpty && onSaveCustom != null)
        _attempt(() async => onSaveCustom(Map<String, bool>.of(custom)))
      else
        Future<Object?>.value(),
    ]);
    if (!mounted) return;
    final manageError = failures[0];
    final customError = failures[1];
    setState(() {
      _saving = false;
      // Загружено заново, пока шёл запрос (покупатель сменился), — это уже не его
      // состояние.
      if (load != _loads) return;
      // Сохранённое — новое загруженное; изменения, сделанные пока шёл запрос, остаются.
      final loaded = _loaded;
      if (manageError == null && loaded != null) {
        _loaded = <_Flag, bool>{...loaded, ...changes};
      }
      if (customError == null) _customSaved.addAll(custom);
    });
    for (final error in <Object?>[manageError, customError]) {
      if (error == null) continue;
      debugPrint('$_name: subscriptions not saved — $error');
      widget.onError?.call(error);
    }
    final ok = manageError == null && customError == null;
    _toast(ok ? widget.savedText : widget.saveErrorText);
  }

  static Future<Object?> _attempt(Future<void> Function() call) async {
    try {
      await call();
      return null;
    } catch (error) {
      return error;
    }
  }

  /// Тост сверху: снизу он закрыл бы кнопку сохранения и предупреждение.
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

  Future<void> _openLink(String url) async {
    final onLink = widget.onLinkClick;
    if (onLink != null) return onLink(url);
    final sdk = _sdk;
    if (sdk == null) return;
    try {
      await sdk.openUrl(url);
    } catch (error) {
      debugPrint('$_name: cannot open $url — $error');
    }
  }

  // ── Отрисовка ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PersonalizationTheme.of(context).colors.backgroundGeneric,
    child: ListenableBuilder(listenable: _load, builder: _screen),
  );

  Widget _screen(BuildContext context, Widget? _) {
    final theme = PersonalizationTheme.of(context);
    final title = PersonalizationPageTitle(
      title: widget.titleText,
      onBack: widget.onBack,
      backLabel: widget.backLabel,
      iconBuilder: widget.iconBuilder,
    );
    final List<Widget> children;
    if (_loaded != null) {
      children = _content(theme, title);
    } else if (_load.value is PersonalizationLoadError<SubscriptionStatus>) {
      children = <Widget>[title, _error()];
    } else {
      children = <Widget>[
        title,
        const SizedBox(height: PersonalizationSpacing.xl3),
        const PersonalizationLoader(),
      ];
    }
    final alert = _alert && _loaded != null
        ? PersonalizationAlertBar(
            text: widget.alertText,
            onClose: () => setState(() => _alert = false),
            closeLabel: widget.closeLabel,
            iconBuilder: widget.iconBuilder,
          )
        : null;
    // Нижнюю безопасную зону закрывает предупреждение, а без него низ ленты уходит над
    // ней. Над заголовком поля нет, как у экранов выдачи.
    final padding = EdgeInsets.fromLTRB(
      PersonalizationSpacing.paddingX,
      0,
      PersonalizationSpacing.paddingX,
      PersonalizationSpacing.paddingY +
          (alert == null ? MediaQuery.paddingOf(context).bottom : 0),
    );
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Высота не ограничена (колонка, чужой скролл) — по содержимому.
        if (!constraints.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(padding: padding, child: column),
              ?alert,
            ],
          );
        }
        // Предупреждение — под прокруткой, а не поверх: кнопку сохранения оно не
        // закрывает.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(padding: padding, child: column),
            ),
            ?alert,
          ],
        );
      },
    );
  }

  /// Ошибка `check()`: текст и «повторить», как у первой страницы выдачи.
  Widget _error() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PersonalizationEmptyState(message: widget.errorText),
      PersonalizationButton(
        label: widget.retryText,
        size: PersonalizationButtonSize.md,
        view: PersonalizationButtonView.secondary,
        iconStart: PersonalizationIcons.arrowRotateCw,
        iconBuilder: widget.iconBuilder,
        onPressed: _retry,
      ),
    ],
  );

  List<Widget> _content(PersonalizationTheme theme, Widget title) {
    final colors = theme.colors;
    final contacts = widget.contacts ?? '';
    final onContact = widget.onContactClick;
    final blocks = <Widget>[
      _section(
        title: widget.serviceTitleText,
        description: widget.serviceDescriptionText,
        rows: <Widget>[
          _toggle(widget.emailText, _serviceEmail, service: true),
          _toggle(widget.smsText, _serviceSms, service: true),
          _toggle(widget.pushText, _servicePush, service: true),
          ..._customRows(PersonalizationSubscriptionSection.service),
        ],
      ),
      _section(
        title: widget.promoTitleText,
        description: widget.promoDescriptionText,
        rows: <Widget>[
          _toggle(widget.mailingsText, _promoMailings),
          _toggle(widget.messengersText, _promoMessengers),
          ..._customRows(PersonalizationSubscriptionSection.promo),
        ],
      ),
      _section(
        title: widget.otherTitleText,
        rows: <Widget>[
          _toggle(
            widget.triggeredText,
            _otherTriggered,
            description: widget.triggeredDescriptionText,
          ),
          ..._customRows(PersonalizationSubscriptionSection.other),
        ],
      ),
      _section(
        title: widget.unsubscribeTitleText,
        rows: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              button: true,
              child: PersonalizationLink(
                label: widget.unsubscribeAllText,
                onTap: _unsubscribe,
              ),
            ),
          ),
        ],
      ),
      if (widget.links.isNotEmpty)
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: PersonalizationSpacing.lg,
          children: <Widget>[
            for (final link in widget.links)
              _SubscriptionLinkRow(
                title: link.title,
                onTap: () => _openLink(link.url),
                iconBuilder: widget.iconBuilder,
              ),
          ],
        ),
      if (contacts.isNotEmpty)
        Wrap(
          spacing: PersonalizationSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              widget.contactsTitleText,
              style: _style(
                theme,
                PersonalizationTypography.baseDefault,
                colors.textSecondary,
              ),
            ),
            if (onContact != null)
              Semantics(
                link: true,
                child: PersonalizationLink(label: contacts, onTap: onContact),
              )
            else
              Text(
                contacts,
                style: _style(
                  theme,
                  PersonalizationTypography.baseDefault,
                  colors.textPrimary,
                ),
              ),
          ],
        ),
      PersonalizationButton(
        label: widget.saveText,
        iconStart: _saving ? _savingIcon : null,
        iconBuilder: _buttonIcon,
        onPressed: _dirty && !_saving ? _save : null,
      ),
    ];
    return <Widget>[
      title,
      const SizedBox(height: PersonalizationSpacing.md),
      Text(
        widget.subtitleText,
        style: _style(
          theme,
          PersonalizationTypography.baseDefault,
          colors.textSecondary,
        ),
      ),
      for (final block in blocks) ...<Widget>[
        const SizedBox(height: PersonalizationSpacing.xl3),
        block,
      ],
    ];
  }

  /// Иконки кнопки сохранения: на время запроса — загрузчик кита.
  Widget _buttonIcon(
    BuildContext context,
    String asset,
    double size,
    Color color,
  ) {
    if (asset == _savingIcon) {
      return FittedBox(child: PersonalizationLoader(size: size));
    }
    return widget.iconBuilder?.call(context, asset, size, color) ??
        const SizedBox.shrink();
  }

  /// Секция: заголовок, описание и строки.
  Widget _section({
    required String title,
    String? description,
    required List<Widget> rows,
  }) {
    final theme = PersonalizationTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PersonalizationSectionTitle(title: title),
        if (description != null && description.isNotEmpty) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.sm),
          Text(
            description,
            style: _style(
              theme,
              PersonalizationTypography.smDefault,
              theme.colors.textHint,
            ),
          ),
        ],
        for (final row in rows) ...<Widget>[
          const SizedBox(height: PersonalizationSpacing.xl),
          row,
        ],
      ],
    );
  }

  Widget _toggle(
    String title,
    List<_Flag> flags, {
    String? description,
    bool service = false,
  }) => _SubscriptionToggleRow(
    title: title,
    description: description,
    value: _on(flags),
    onChanged: (value) => _set(flags, value, service: service),
  );

  Iterable<Widget> _customRows(PersonalizationSubscriptionSection section) =>
      <Widget>[
        for (final row in widget.customRows)
          if (row.section == section)
            _SubscriptionToggleRow(
              key: ValueKey<String>('custom:${row.id}'),
              title: row.title,
              description: row.description,
              value: _customOf(row),
              onChanged: (value) => _setCustom(row, value),
            ),
      ];

  // ── Флаги API ────────────────────────────────────────────────────────────

  static bool _never(SubscriptionStatus _) => false;

  static Map<_Flag, bool> _read(SubscriptionStatus status) => <_Flag, bool>{
    (_Channel.email, _Kind.bulk): status.emailBulk,
    (_Channel.email, _Kind.chain): status.emailChain,
    (_Channel.email, _Kind.transactional): status.emailTransactional,
    (_Channel.sms, _Kind.bulk): status.smsBulk,
    (_Channel.sms, _Kind.chain): status.smsChain,
    (_Channel.sms, _Kind.transactional): status.smsTransactional,
    (_Channel.webPush, _Kind.bulk): status.webPushBulk,
    (_Channel.webPush, _Kind.chain): status.webPushChain,
    (_Channel.webPush, _Kind.transactional): status.webPushTransactional,
    (_Channel.mobilePush, _Kind.bulk): status.mobilePushBulk,
    (_Channel.mobilePush, _Kind.chain): status.mobilePushChain,
    (_Channel.mobilePush, _Kind.transactional): status.mobilePushTransactional,
    (_Channel.telegram, _Kind.bulk): status.telegramBulk,
    (_Channel.telegram, _Kind.chain): status.telegramChain,
    (_Channel.telegram, _Kind.transactional): status.telegramTransactional,
    (_Channel.whatsapp, _Kind.bulk): status.whatsappBulk,
    (_Channel.whatsapp, _Kind.chain): status.whatsappChain,
    (_Channel.whatsapp, _Kind.transactional): status.whatsappTransactional,
    (_Channel.max, _Kind.bulk): status.maxBulk,
    (_Channel.max, _Kind.chain): status.maxChain,
    (_Channel.max, _Kind.transactional): status.maxTransactional,
    (_Channel.wallet, _Kind.bulk): status.walletBulk,
    (_Channel.wallet, _Kind.chain): status.walletChain,
    (_Channel.wallet, _Kind.transactional): status.walletTransactional,
  };

  /// Запрос `manage` только из [changes]; остальные флаги `null` — не трогать.
  static SubscriptionsUpdateRequest _requestOf(Map<_Flag, bool> changes) {
    bool? flag(_Channel channel, _Kind kind) => changes[(channel, kind)];
    return SubscriptionsUpdateRequest(
      emailBulk: flag(_Channel.email, _Kind.bulk),
      emailChain: flag(_Channel.email, _Kind.chain),
      emailTransactional: flag(_Channel.email, _Kind.transactional),
      smsBulk: flag(_Channel.sms, _Kind.bulk),
      smsChain: flag(_Channel.sms, _Kind.chain),
      smsTransactional: flag(_Channel.sms, _Kind.transactional),
      webPushBulk: flag(_Channel.webPush, _Kind.bulk),
      webPushChain: flag(_Channel.webPush, _Kind.chain),
      webPushTransactional: flag(_Channel.webPush, _Kind.transactional),
      mobilePushBulk: flag(_Channel.mobilePush, _Kind.bulk),
      mobilePushChain: flag(_Channel.mobilePush, _Kind.chain),
      mobilePushTransactional: flag(_Channel.mobilePush, _Kind.transactional),
      telegramBulk: flag(_Channel.telegram, _Kind.bulk),
      telegramChain: flag(_Channel.telegram, _Kind.chain),
      telegramTransactional: flag(_Channel.telegram, _Kind.transactional),
      whatsappBulk: flag(_Channel.whatsapp, _Kind.bulk),
      whatsappChain: flag(_Channel.whatsapp, _Kind.chain),
      whatsappTransactional: flag(_Channel.whatsapp, _Kind.transactional),
      maxBulk: flag(_Channel.max, _Kind.bulk),
      maxChain: flag(_Channel.max, _Kind.chain),
      maxTransactional: flag(_Channel.max, _Kind.transactional),
      walletBulk: flag(_Channel.wallet, _Kind.bulk),
      walletChain: flag(_Channel.wallet, _Kind.chain),
      walletTransactional: flag(_Channel.wallet, _Kind.transactional),
    );
  }
}

TextStyle _style(PersonalizationTheme theme, TextStyle step, Color color) {
  final weight = step.fontWeight ?? FontWeight.w400;
  return step.copyWith(
    color: color,
    fontFamily: theme.fontFamily.familyFor(weight),
    package: theme.fontFamily.package,
  );
}

/// Строка с переключателем: заголовок, подпись под ним и [PersonalizationToggle] в конце.
/// Нажимается вся строка; скринридеру — один узел с подписью и состоянием.
class _SubscriptionToggleRow extends StatelessWidget {
  const _SubscriptionToggleRow({
    super.key,
    required this.title,
    this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final colors = theme.colors;
    final description = this.description;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Row(
          spacing: PersonalizationSpacing.xl,
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: PersonalizationSpacing.xs,
                children: <Widget>[
                  Text(
                    title,
                    style: _style(
                      theme,
                      PersonalizationTypography.baseDefault,
                      colors.textPrimary,
                    ),
                  ),
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      style: _style(
                        theme,
                        PersonalizationTypography.smDefault,
                        colors.textHint,
                      ),
                    ),
                ],
              ),
            ),
            PersonalizationToggle(checked: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Ссылка с иконкой внешней ссылки: текст [PersonalizationLink] и после него
/// arrow-out-up-right того же цвета. Нажимается целиком, под пальцем слегка гаснет, как
/// ссылка кита.
class _SubscriptionLinkRow extends StatefulWidget {
  const _SubscriptionLinkRow({
    required this.title,
    required this.onTap,
    required this.iconBuilder,
  });

  final String title;
  final VoidCallback onTap;
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<_SubscriptionLinkRow> createState() => _SubscriptionLinkRowState();
}

class _SubscriptionLinkRowState extends State<_SubscriptionLinkRow> {
  static const double _iconSize = 20;
  static const double _pressedOpacity = 0.6;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = PersonalizationTheme.of(context);
    final color = theme.colors.textLink;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        link: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: Opacity(
            opacity: _pressed ? _pressedOpacity : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: PersonalizationSpacing.sm,
              children: <Widget>[
                Flexible(
                  child: Text(
                    widget.title,
                    style: _style(
                      theme,
                      PersonalizationTypography.baseEmphasized,
                      color,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: _iconSize,
                    child: widget.iconBuilder?.call(
                      context,
                      PersonalizationIcons.arrowOutUpRight,
                      _iconSize,
                      color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
