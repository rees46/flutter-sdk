import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../personalization_sdk.dart';
import '../components/owned_route.dart';
import '../components/personalization_button.dart';
import '../components/personalization_dropdown.dart';
import '../components/personalization_field_label.dart';
import '../components/personalization_input_field.dart';
import '../components/personalization_page_title.dart';
import '../components/personalization_review_photo_viewer.dart';
import '../components/personalization_review_photos.dart';
import '../components/personalization_review_stars.dart';
import '../components/personalization_reviewed_product.dart';
import '../components/personalization_state.dart';
import '../components/personalization_toast.dart';
import '../components/personalization_touch_target.dart';
import '../personalization_icons.dart';
import '../personalization_spacing.dart';
import '../personalization_theme.dart';
import 'personalization_auth_steps.dart' show authButton;
import 'personalization_order.dart' show OrderScreenReporter;
import 'personalization_review.dart';
import 'personalization_showings.dart';

/// Форма отзыва о товаре: оценка, рекомендация, достоинства, недостатки, комментарий и
/// фото. Товаров несколько — форма листается между ними.
///
/// Макет: Figma, страница PersonalAccount, «PersonalAccount / Reviews / New review»
/// (727:9727 — первый товар, 730:12754 — средний). Собран из компонентов кита:
/// [PersonalizationPageTitle], [PersonalizationReviewedProduct],
/// [PersonalizationReviewStars] MD, поле Select MD с [PersonalizationDropdown], три
/// многострочных [PersonalizationInputField] MD, [PersonalizationReviewPhotos], кнопки
/// MD. Поля 16; кнопки прокручиваются вместе с формой, низ не уходит под нижнюю
/// безопасную зону.
///
/// Товары — [items] хоста, начинает экран со [startItemId], без него — с первого;
/// повторы по id убираются. [previousText] и [nextText] — к соседнему товару, форма с
/// начала прокрутки: у первого товара только «дальше», у последнего только «назад», у
/// единственного их нет. Введённое живёт по id товара, пока жив экран. Новые [items]:
/// текущий товар остаётся, а если его в них нет — ближайший к нему из оставшихся;
/// введённое по исчезнувшим выбрасывается. Пришедшие посреди отправки применяются после
/// ответа.
///
/// Обязательна только оценка: без неё [sendText] недоступна. Нажатие — [submit] с
/// товаром и [PersonalizationReviewForm]: тексты без пробелов по краям, рекомендация
/// `null`, если не выбрана. Отзыв (`reviews/create`) требует секрет магазина, поэтому
/// отправляет его хост. Пока идёт отправка, кнопка с загрузчиком, форма и переходы
/// неактивны, второго вызова нет, и поля не принимают того, что клавиатура досылает
/// после нажатия. `ok` — тост [sentText], [onSubmitted], товар уходит из формы, на экране
/// следующий по порядку, а если такого нет — предыдущий. Товаров не осталось —
/// [onFinished]: хост закрывает экран, а до этого на нём `star` и [finishedText].
/// `error` — тост с сообщением хоста или [errorText], введённое остаётся; исключение —
/// как `error` без сообщения, в лог — только его тип. Без [submit] кнопка недоступна.
///
/// Ответ, пришедший после ухода с экрана, не показывается. Сменились [sdk] или [shopId]
/// — форма снова активна, а поздний `ok` прежней отправки только убирает свой товар, без
/// тоста, [onSubmitted] и [onFinished].
///
/// Фото скрыты, пока хост не дал [onAddPhotos]: выбор снимков и доступ к ним — его дело,
/// кит разрешений не просит. Нажатие на пустую плитку зовёт его с числом свободных мест
/// ([maxPhotos] минус добавленные); пока он идёт, второй раз не зовётся; лишние фото
/// отбрасываются. Нажатие на фото — [PersonalizationReviewPhotoViewer] с удалением.
///
/// Клавиатура: поле в фокусе прокручивается на виду целиком, когда получило фокус и
/// когда она выросла, а прокрутка страницы пальцем и касание мимо полей её убирают. Это
/// держится на том, что хост уменьшает экран под клавиатуру
/// (`Scaffold.resizeToAvoidBottomInset`, по умолчанию `true`): с `false` до [sendText] под
/// ней не докрутить.
///
/// Без ограничения высоты (колонка, чужой скролл) — по содержимому.
///
/// Попапы v3: при каждом показе экран сам сообщает
/// `sdk.popups.screenOpened(screenName)` ([defaultScreenName] — `new_review`); `null` —
/// не сообщать. Инстанс SDK — [sdk], иначе [shopId] или единственный зарегистрированный;
/// без него экран работает и ничего не сообщает.
class PersonalizationNewReviewScreen extends StatefulWidget {
  const PersonalizationNewReviewScreen({
    super.key,
    required this.items,
    this.startItemId,
    this.submit,
    this.onSubmitted,
    this.onFinished,
    this.onAddPhotos,
    this.maxPhotos = 5,
    this.onBack,
    this.sdk,
    this.shopId,
    this.screenName = defaultScreenName,
    this.titleText = defaultTitleText,
    this.recommendPlaceholder = defaultRecommendPlaceholder,
    this.recommendText = defaultRecommendText,
    this.notRecommendText = defaultNotRecommendText,
    this.advantagesLabel = defaultAdvantagesLabel,
    this.disadvantagesLabel = defaultDisadvantagesLabel,
    this.commentLabel = defaultCommentLabel,
    this.photosLabel = defaultPhotosLabel,
    this.photosHintText = defaultPhotosHintText,
    this.sendText = defaultSendText,
    this.sentText = defaultSentText,
    this.errorText = defaultErrorText,
    this.previousText = defaultPreviousText,
    this.nextText = defaultNextText,
    this.finishedText = defaultFinishedText,
    this.ratingLabel = defaultRatingLabel,
    this.photoLabel = PersonalizationReviewPhotos.defaultPhotoLabel,
    this.removePhotoLabel = PersonalizationReviewPhotos.defaultRemoveLabel,
    this.removeOpenPhotoLabel = defaultRemoveOpenPhotoLabel,
    this.addPhotoLabel = defaultAddPhotoLabel,
    this.dismissLabel = defaultDismissLabel,
    this.backLabel = 'Back',
    this.iconBuilder,
  });

  /// Товары, которые ждут отзыва.
  final List<PersonalizationReviewItem> items;

  /// С какого товара начать; `null` или нет такого — с первого.
  final String? startItemId;

  /// Отправить отзыв: [PersonalizationReviewSubmitResult.ok] или
  /// [PersonalizationReviewSubmitResult.error]. `null` — [sendText] недоступна.
  final Future<PersonalizationReviewSubmitResult> Function(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  )?
  submit;

  /// Отправлен ([submit] ответил `ok`): товар и то, что ушло.
  final void Function(
    PersonalizationReviewItem item,
    PersonalizationReviewForm form,
  )?
  onSubmitted;

  /// Отправлен отзыв на последний товар: экран пора закрыть.
  final VoidCallback? onFinished;

  /// Выбор фото хостом: [remaining] — сколько ещё можно. Пустой список — покупатель
  /// передумал. Пока ответа нет, отзыв не отправить; фото достаются товару, для которого
  /// их выбирали, даже если на экране уже другой. `null` — блока фото нет.
  final Future<List<ImageProvider>> Function(int remaining)? onAddPhotos;

  /// Сколько фото можно приложить.
  final int maxPhotos;

  /// «Назад» заголовка; `null` — без кнопки.
  final VoidCallback? onBack;

  final PersonalizationSdk? sdk;
  final String? shopId;

  /// Код экрана для попапов v3 (`target_screens`); `null` — не сообщать.
  final String? screenName;

  final String titleText;

  /// Поле рекомендации: пока не выбрано и два его варианта.
  final String recommendPlaceholder;
  final String recommendText;
  final String notRecommendText;

  final String advantagesLabel;
  final String disadvantagesLabel;
  final String commentLabel;

  /// Подпись блока фото и подсказка под ней по [maxPhotos].
  final String photosLabel;
  final String Function(int maxPhotos) photosHintText;

  final String sendText;

  /// Тост после `ok`.
  final String sentText;

  /// Тост, когда хост ответил ошибкой без сообщения.
  final String errorText;

  final String previousText;
  final String nextText;

  /// Все отзывы отправлены.
  final String finishedText;

  /// Подписи для скринридера: оценка, фото и его корзина (по номеру и числу), корзина в
  /// просмотре фото, пустая плитка, «закрыть меню рекомендации» и «назад».
  final String ratingLabel;
  final String Function(int number, int count) photoLabel;
  final String Function(int number, int count) removePhotoLabel;
  final String removeOpenPhotoLabel;
  final String addPhotoLabel;
  final String dismissLabel;
  final String backLabel;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Код экрана по умолчанию.
  static const String defaultScreenName = 'new_review';

  static const String defaultTitleText = 'New review';
  static const String defaultRecommendPlaceholder =
      'Would you recommend this product?';
  static const String defaultRecommendText = 'I recommend this product';
  static const String defaultNotRecommendText =
      'I do not recommend this product';
  static const String defaultAdvantagesLabel = 'Advantages';
  static const String defaultDisadvantagesLabel = 'Disadvantages';
  static const String defaultCommentLabel = 'Comment';
  static const String defaultPhotosLabel = 'Product photos';
  static const String defaultSendText = 'Send review';
  static const String defaultSentText = 'Thank you! Your review has been sent.';
  static const String defaultErrorText =
      'Could not send the review. Try again.';
  static const String defaultPreviousText = 'Previous';
  static const String defaultNextText = 'Next';
  static const String defaultFinishedText = 'You have reviewed everything.';
  static const String defaultRatingLabel = 'Rating';
  static const String defaultRemoveOpenPhotoLabel = 'Remove photo';
  static const String defaultAddPhotoLabel = 'Add photo';
  static const String defaultDismissLabel = 'Dismiss';

  /// Подсказка под подписью фото по умолчанию: «Up to 5 photos».
  static String defaultPhotosHintText(int maxPhotos) =>
      maxPhotos == 1 ? 'Up to 1 photo' : 'Up to $maxPhotos photos';

  @override
  State<PersonalizationNewReviewScreen> createState() =>
      _PersonalizationNewReviewScreenState();
}

/// Поле формы: его текст, фокус и место в прокрутке вместе с подписью.
class _DraftField {
  final TextEditingController controller = TextEditingController();
  final FocusNode focus = FocusNode();
  final GlobalKey block = GlobalKey();

  String get text => controller.text.trim();

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// Введённое по одному товару.
class _Draft {
  /// 0 — ещё не поставлена.
  int rating = 0;
  bool? recommended;
  final _DraftField advantages = _DraftField();
  final _DraftField disadvantages = _DraftField();
  final _DraftField comment = _DraftField();

  /// Их слушает и просмотр фото.
  final ValueNotifier<List<ImageProvider>> photos =
      ValueNotifier<List<ImageProvider>>(const <ImageProvider>[]);

  List<_DraftField> get fields => <_DraftField>[
    advantages,
    disadvantages,
    comment,
  ];

  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    photos.dispose();
  }
}

class _PersonalizationNewReviewScreenState
    extends State<PersonalizationNewReviewScreen>
    with
        PersonalizationShowings<PersonalizationNewReviewScreen>,
        WidgetsBindingObserver {
  static const String _name = 'PersonalizationNewReviewScreen';

  /// Сколько ждать, пока уедет клавиатура, прежде чем раскрыть меню.
  static const Duration _keyboardWait = Duration(milliseconds: 500);

  final OrderScreenReporter _reporter = OrderScreenReporter(_name);
  final ScrollController _scroll = ScrollController(keepScrollOffset: false);

  /// Товары формы: без повторов и без отправленных.
  List<PersonalizationReviewItem> _items = const <PersonalizationReviewItem>[];

  /// Товар на экране; `null` — товаров нет.
  String? _currentId;
  final Map<String, _Draft> _drafts = <String, _Draft>{};

  /// Отправленные: в форму не вернутся, даже если хост ещё отдаёт их в [items].
  final Set<String> _sent = <String>{};

  bool _sending = false;

  /// Какая по счёту форма: другой инстанс или магазин начинает её заново, а ответы
  /// прежней (отправка, выбор фото) экрану не нужны.
  int _generation = 0;

  /// Тексты полей на время отправки: всё, что клавиатура досылает после нажатия,
  /// возвращается к ним. `null` — отправки нет.
  Map<TextEditingController, String>? _locked;

  /// Хост выбирает фото; до его ответа отзыв не отправить — он ушёл бы без них.
  bool _adding = false;
  bool _submitWarned = false;
  bool _revealPending = false;

  /// Меню рекомендации, которое ждёт, пока уедет клавиатура.
  VoidCallback? _openMenu;
  Timer? _menuTimer;

  /// Просмотр фото текущего товара.
  final OwnedRoute _viewer = OwnedRoute();

  /// Клавиатура при прошлом изменении метрик: раскрываем поле, только когда она выросла.
  double? _lastBottomInset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyItems();
    _warnWithoutSubmit();
  }

  @override
  void didUpdateWidget(PersonalizationNewReviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk || oldWidget.shopId != widget.shopId) {
      _reporter.reset();
      _restart();
    }
    if (!_sending) _applyItems();
    _warnWithoutSubmit();
  }

  /// Форма другого магазина: ни черновиков, ни отправленных прежнего.
  /// Открытое над ней закроет [_applyItems]: товар на экране другой.
  void _restart() {
    _generation++;
    _sending = false;
    _adding = false;
    _locked = null;
    _items = const <PersonalizationReviewItem>[];
    _currentId = null;
    _sent.clear();
    _forget(_drafts.values.toList());
    _drafts.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastBottomInset ??= View.of(context).viewInsets.bottom;
    _viewer.check(context);
  }

  /// Ушли под другой экран: ждавшее меню уже не откроется.
  @override
  void showingChanged() {
    if (!showing) _forgetMenu();
  }

  void _forgetMenu() {
    _openMenu = null;
    _menuTimer?.cancel();
  }

  /// Меню и просмотр фото — только своего товара и до отправки. Раскрытое меню закрывает
  /// сам якорь: с другим товаром и с началом отправки он другой.
  void _dismiss() {
    _forgetMenu();
    _viewer.close();
  }

  @override
  void didChangeMetrics() {
    final bottom = View.of(context).viewInsets.bottom;
    final grown = bottom > (_lastBottomInset ?? bottom);
    _lastBottomInset = bottom;
    if (grown) _revealFocused();
    if (bottom == 0 && _openMenu != null) {
      // Меню встаёт по месту поля: сначала экран должен вырасти.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openMenuNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dismiss();
    _scroll.dispose();
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  @override
  void shown({required bool first}) => _reporter.report(
    sdk: widget.sdk,
    shopId: widget.shopId,
    screenName: widget.screenName,
  );

  void _warnWithoutSubmit() {
    if (widget.submit != null || _submitWarned) return;
    _submitWarned = true;
    debugPrint(
      '$_name: no submit, the review cannot be sent — "${widget.sendText}" '
      'stays off',
    );
  }

  /// Товары хоста — в форму. Текущий остаётся; пропал — ближайший к нему из прежних, а
  /// после отправки ([afterSent]) — следующий, затем предыдущий.
  void _applyItems({bool afterSent = false}) {
    final before = _items;
    final ids = <String>{};
    _items = <PersonalizationReviewItem>[
      for (final item in widget.items)
        if (!_sent.contains(item.id) && ids.add(item.id)) item,
    ];
    if (!ids.contains(_currentId)) {
      _dismiss();
      _currentId = _neighbour(before, ids, afterSent: afterSent);
    }
    _forget(<_Draft>[
      for (final id in _drafts.keys.toList())
        if (!ids.contains(id)) _drafts.remove(id)!,
    ]);
  }

  /// Освобождает черновики после кадра: до его конца их поля ещё на экране.
  static void _forget(List<_Draft> gone) {
    if (gone.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in gone) {
        draft.dispose();
      }
    });
  }

  /// Чем заменить пропавший текущий товар; [ids] — те, что есть теперь.
  String? _neighbour(
    List<PersonalizationReviewItem> before,
    Set<String> ids, {
    required bool afterSent,
  }) {
    if (_items.isEmpty) return null;
    final at = before.indexWhere((item) => item.id == _currentId);
    if (at < 0) {
      final start = widget.startItemId;
      return ids.contains(start) ? start : _items.first.id;
    }
    final order = afterSent
        ? <int>[
            for (var i = at + 1; i < before.length; i++) i,
            for (var i = at - 1; i >= 0; i--) i,
          ]
        : <int>[
            for (var by = 1; by < before.length; by++) ...<int>[
              at + by,
              at - by,
            ],
          ];
    for (final i in order) {
      if (i < 0 || i >= before.length) continue;
      if (ids.contains(before[i].id)) return before[i].id;
    }
    // Все товары другие: на том же месте.
    return _items[at < _items.length ? at : _items.length - 1].id;
  }

  _Draft _draftOf(String id) => _drafts.putIfAbsent(id, () {
    final draft = _Draft();
    for (final field in draft.fields) {
      field.controller.addListener(_keepLocked);
      field.focus.addListener(_revealFocused);
    }
    return draft;
  });

  _Draft? get _currentDraft {
    final id = _currentId;
    return id == null ? null : _drafts[id];
  }

  /// Пока идёт отправка, поля правок не принимают.
  void _keepLocked() {
    final locked = _locked;
    if (locked == null) return;
    for (final MapEntry(key: controller, value: text) in locked.entries) {
      if (controller.text != text) {
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  void _unfocus() {
    for (final field in _currentDraft?.fields ?? const <_DraftField>[]) {
      if (field.focus.hasFocus) field.focus.unfocus();
    }
  }

  /// После кадра: поле в фокусе с подписью — на виду целиком. Не помещается — его строку
  /// с курсором держит само поле ввода.
  void _revealFocused() {
    if (_revealPending) return;
    _revealPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealPending = false;
      if (!mounted) return;
      for (final field in _currentDraft?.fields ?? const <_DraftField>[]) {
        if (field.focus.hasFocus) _reveal(field.block);
      }
    });
  }

  static void _reveal(GlobalKey block) {
    final context = block.currentContext;
    if (context == null) return;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    if (context.size!.height > scrollable.position.viewportDimension) return;
    for (final policy in <ScrollPositionAlignmentPolicy>[
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: policy);
    }
  }

  /// К товару [id]: форма начинается с начала прокрутки.
  void _goTo(String id) {
    if (_sending) return;
    _unfocus();
    _dismiss();
    setState(() => _currentId = id);
  }

  /// Раскрывает меню рекомендации; с открытой клавиатурой — когда она уедет: поле под
  /// меню иначе сдвинулось бы вместе с экраном.
  void _select(VoidCallback open) {
    if (_sending) return;
    _unfocus();
    if (View.of(context).viewInsets.bottom == 0) {
      open();
      return;
    }
    _openMenu = open;
    _menuTimer?.cancel();
    _menuTimer = Timer(_keyboardWait, _openMenuNow);
  }

  void _openMenuNow() {
    final open = _openMenu;
    _forgetMenu();
    if (open != null && mounted) open();
  }

  Future<void> _addPhotos(_Draft draft) async {
    final onAddPhotos = widget.onAddPhotos;
    final remaining = widget.maxPhotos - draft.photos.value.length;
    if (onAddPhotos == null || _adding || _sending || remaining <= 0) return;
    final generation = _generation;
    setState(() => _adding = true);
    _unfocus();
    List<ImageProvider> added;
    try {
      added = await onAddPhotos(remaining);
    } catch (error) {
      debugPrint('$_name: photos not added — ${error.runtimeType}');
      added = const <ImageProvider>[];
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _adding = false;
      // Товар мог уйти из формы, пока выбирали.
      if (added.isEmpty || !_drafts.containsValue(draft)) return;
      draft.photos.value = List<ImageProvider>.unmodifiable(
        <ImageProvider>[...draft.photos.value, ...added].take(widget.maxPhotos),
      );
    });
  }

  void _removePhoto(_Draft draft, int index) {
    if (!mounted || !_drafts.containsValue(draft)) return;
    final photos = draft.photos.value;
    if (index < 0 || index >= photos.length) return;
    setState(() {
      draft.photos.value = List<ImageProvider>.unmodifiable(
        List<ImageProvider>.of(photos)..removeAt(index),
      );
    });
  }

  void _openPhoto(_Draft draft, int index) {
    if (_sending) return;
    _unfocus();
    unawaited(
      _viewer.push(
        Navigator.of(context, rootNavigator: true),
        reviewPhotoViewerRoute(
          photos: draft.photos,
          initialIndex: index,
          onRemove: (index) => _removePhoto(draft, index),
          photoLabel: widget.photoLabel,
          backLabel: widget.backLabel,
          removeLabel: widget.removeOpenPhotoLabel,
          iconBuilder: widget.iconBuilder,
          closesWhenCovered: true,
        ),
      ),
    );
  }

  Future<void> _send(PersonalizationReviewItem item, _Draft draft) async {
    final submit = widget.submit;
    if (submit == null || _sending || _adding || draft.rating == 0) return;
    final form = PersonalizationReviewForm(
      rating: draft.rating,
      recommended: draft.recommended,
      advantages: draft.advantages.text,
      disadvantages: draft.disadvantages.text,
      comment: draft.comment.text,
      photos: widget.onAddPhotos == null
          ? const <ImageProvider>[]
          : draft.photos.value,
    );
    final generation = _generation;
    setState(() {
      _sending = true;
      _locked = <TextEditingController, String>{
        for (final field in draft.fields)
          field.controller: field.controller.text,
      };
    });
    _unfocus();
    _dismiss();
    PersonalizationReviewSubmitResult result;
    Object? failure;
    try {
      result = await submit(item, form);
    } catch (error) {
      result = const PersonalizationReviewSubmitError();
      failure = error;
    }
    // Ушли с экрана или форма уже другая — ответ никому не нужен.
    if (!mounted || generation != _generation) return;
    _sending = false;
    _locked = null;
    switch (result) {
      case PersonalizationReviewSubmitOk():
        setState(() {
          _sent.add(item.id);
          _applyItems(afterSent: true);
        });
        final finished = _items.isEmpty;
        _toast(widget.sentText);
        // Те, что у экрана сейчас; брошенное хостом экран не роняет.
        _call('onSubmitted', () => widget.onSubmitted?.call(item, form));
        if (finished && mounted) {
          _call('onFinished', () => widget.onFinished?.call());
        }
      case PersonalizationReviewSubmitError(:final message):
        // Новый список, пришедший посреди отправки, — тоже.
        setState(_applyItems);
        // Только тип: в сообщении и исключении хоста могут быть данные покупателя.
        debugPrint(
          '$_name: the review is not sent — '
          '${failure == null ? 'error' : failure.runtimeType}',
        );
        _toast(message == null || message.isEmpty ? widget.errorText : message);
    }
  }

  /// Обработчик хоста; брошенное им — в лог только типом.
  void _call(String name, void Function() call) {
    try {
      call();
    } catch (error) {
      debugPrint('$_name: $name threw — ${error.runtimeType}');
    }
  }

  /// Сверху: снизу тост закрыл бы кнопки. Под другой страницей — не показывается.
  void _toast(String text) {
    if (text.isEmpty ||
        !onScreen ||
        Overlay.maybeOf(context, rootOverlay: true) == null) {
      return;
    }
    PersonalizationToast.show(
      context,
      text,
      position: PersonalizationToastPosition.top,
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PersonalizationTheme.of(context).colors.backgroundGeneric,
    child: LayoutBuilder(builder: _layout),
  );

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final bounded = constraints.hasBoundedHeight;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final title = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PersonalizationSpacing.paddingX,
      ),
      child: PersonalizationPageTitle(
        title: widget.titleText,
        onBack: widget.onBack,
        backLabel: widget.backLabel,
        iconBuilder: widget.iconBuilder,
      ),
    );
    final at = _items.indexWhere((item) => item.id == _currentId);
    if (at < 0) {
      final state = Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: PersonalizationState(
          icon: PersonalizationIcons.star,
          message: widget.finishedText,
          iconBuilder: widget.iconBuilder,
        ),
      );
      if (!bounded) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[title, state],
        );
      }
      return CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(child: title),
          SliverFillRemaining(hasScrollBody: false, child: state),
        ],
      );
    }

    final item = _items[at];
    // Другой товар или другая форма — другие поля и прокрутка с начала.
    final key = ValueKey<(int, String)>((_generation, item.id));
    final content = Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        title,
        Padding(
          padding: EdgeInsets.fromLTRB(
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY,
            PersonalizationSpacing.paddingX,
            PersonalizationSpacing.paddingY + bottom,
          ),
          child: _form(context, item, at),
        ),
      ],
    );
    final form = bounded
        ? NotificationListener<ScrollUpdateNotification>(
            onNotification: (notification) {
              // Только сама страница: длинный текст поля листается с клавиатурой.
              if (notification.depth == 0 && notification.dragDetails != null) {
                _unfocus();
              }
              return false;
            },
            child: SingleChildScrollView(
              key: key,
              controller: _scroll,
              child: content,
            ),
          )
        : content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _unfocus,
      child: form,
    );
  }

  Widget _form(BuildContext context, PersonalizationReviewItem item, int at) {
    final draft = _draftOf(item.id);
    const gap = SizedBox(height: PersonalizationSpacing.gapY);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Во время отправки форма не нажимается, но видна как была.
        IgnorePointer(
          ignoring: _sending,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PersonalizationReviewedProduct(
                image: reviewImage(item.image, item.imageUrl),
                brand: item.brand,
                name: item.name,
              ),
              const SizedBox(height: PersonalizationSpacing.gapY - _starsZone),
              Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: Padding(
                  // Место под зону касания звёзд: 44 по высоте.
                  padding: const EdgeInsets.symmetric(vertical: _starsZone),
                  child: PersonalizationReviewStars(
                    value: draft.rating.toDouble(),
                    semanticLabel: widget.ratingLabel,
                    iconBuilder: widget.iconBuilder,
                    onChanged: (rating) {
                      if (!_sending) setState(() => draft.rating = rating);
                    },
                  ),
                ),
              ),
              const SizedBox(height: PersonalizationSpacing.gapY - _starsZone),
              _recommendation(draft),
              gap,
              _field(widget.advantagesLabel, draft.advantages),
              gap,
              _field(widget.disadvantagesLabel, draft.disadvantages),
              gap,
              _field(widget.commentLabel, draft.comment),
              if (widget.onAddPhotos != null && widget.maxPhotos > 0) ...[
                gap,
                _photos(context, draft),
              ],
            ],
          ),
        ),
        const SizedBox(height: 2 * PersonalizationSpacing.gapY),
        authButton(
          label: widget.sendText,
          size: PersonalizationButtonSize.md,
          busy: _sending,
          onPressed: widget.submit == null || _adding || draft.rating == 0
              ? null
              : () => _send(item, draft),
          iconBuilder: widget.iconBuilder,
        ),
        if (_items.length > 1) ...<Widget>[
          gap,
          Row(
            spacing: PersonalizationSpacing.lg,
            children: <Widget>[
              if (at > 0)
                Expanded(
                  child: PersonalizationButton(
                    label: widget.previousText,
                    size: PersonalizationButtonSize.md,
                    view: PersonalizationButtonView.secondary,
                    iconStart: PersonalizationIcons.arrowLeft,
                    iconBuilder: widget.iconBuilder,
                    onPressed: _sending ? null : () => _goTo(_items[at - 1].id),
                  ),
                ),
              if (at < _items.length - 1)
                Expanded(
                  child: PersonalizationButton(
                    label: widget.nextText,
                    size: PersonalizationButtonSize.md,
                    view: PersonalizationButtonView.secondary,
                    iconEnd: PersonalizationIcons.arrowRight,
                    iconBuilder: widget.iconBuilder,
                    onPressed: _sending ? null : () => _goTo(_items[at + 1].id),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _recommendation(_Draft draft) {
    final recommended = draft.recommended;
    final options = <String>[widget.recommendText, widget.notRecommendText];
    final selected = recommended == null ? null : (recommended ? 0 : 1);
    return PersonalizationDropdown(
      // Началась отправка — раскрытое меню уходит вместе с прежним якорем.
      key: ValueKey<bool>(_sending),
      items: <PersonalizationDropdownItem>[
        for (final option in options)
          PersonalizationDropdownItem(label: option),
      ],
      selectedIndex: selected,
      onSelected: (index) {
        if (!mounted || _sending) return;
        setState(() => draft.recommended = index == 0);
      },
      dismissLabel: widget.dismissLabel,
      iconBuilder: widget.iconBuilder,
      builder: (context, open) => _SelectField(
        text: selected == null ? '' : options[selected],
        placeholder: widget.recommendPlaceholder,
        enabled: !_sending,
        onTap: () => _select(open),
        iconBuilder: widget.iconBuilder,
      ),
    );
  }

  Widget _field(String label, _DraftField field) => KeyedSubtree(
    key: field.block,
    child: PersonalizationInputField(
      controller: field.controller,
      focusNode: field.focus,
      type: PersonalizationInputFieldType.input,
      size: PersonalizationInputFieldSize.md,
      multiline: true,
      label: label,
      enabled: !_sending,
      iconBuilder: widget.iconBuilder,
    ),
  );

  Widget _photos(BuildContext context, _Draft draft) {
    final theme = PersonalizationTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.photosLabel,
          style: personalizationFieldTextStyle(
            theme,
            PersonalizationInputFieldSize.md,
            _sending
                ? PersonalizationFieldState.disabled
                : PersonalizationFieldState.normal,
            FontWeight.w500,
          ),
        ),
        const SizedBox(height: PersonalizationSpacing.sm),
        Text(
          widget.photosHintText(widget.maxPhotos),
          style: TextStyle(
            fontSize: 14,
            height: 20 / 14,
            letterSpacing: 0.05,
            fontWeight: FontWeight.w400,
            fontFamily: theme.fontFamily.familyFor(FontWeight.w400),
            package: theme.fontFamily.package,
            color: theme.colors.textHint,
          ),
        ),
        const SizedBox(height: PersonalizationSpacing.md),
        PersonalizationReviewPhotos(
          photos: draft.photos.value,
          maxPhotos: widget.maxPhotos,
          onPhotoTap: (index) => _openPhoto(draft, index),
          onRemove: (index) => _removePhoto(draft, index),
          onAdd: () => unawaited(_addPhotos(draft)),
          photoLabel: widget.photoLabel,
          removeLabel: widget.removePhotoLabel,
          addLabel: widget.addPhotoLabel,
          iconBuilder: widget.iconBuilder,
        ),
      ],
    );
  }

  /// Сколько зона касания звёзд MD (24) выступает сверху и снизу.
  static const double _starsZone = (PersonalizationTouchTarget.size - 24) / 2;
}

/// Поле Select, текст которого даёт экран, а не покупатель.
class _SelectField extends StatefulWidget {
  const _SelectField({
    required this.text,
    required this.placeholder,
    required this.enabled,
    required this.onTap,
    required this.iconBuilder,
  });

  final String text;
  final String placeholder;
  final bool enabled;
  final VoidCallback onTap;
  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  @override
  State<_SelectField> createState() => _SelectFieldState();
}

class _SelectFieldState extends State<_SelectField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );

  @override
  void didUpdateWidget(_SelectField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PersonalizationInputField(
    controller: _controller,
    type: PersonalizationInputFieldType.select,
    size: PersonalizationInputFieldSize.md,
    placeholder: widget.placeholder,
    enabled: widget.enabled,
    onSelectTap: widget.onTap,
    iconBuilder: widget.iconBuilder,
  );
}
