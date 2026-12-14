import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../events/sdk_events.dart';
import '../../multi_instance/rees46.dart';
import '../../multi_instance/sdk_exceptions.dart';
import '../../personalization_sdk.dart';
import '../../stories/stories_response.dart';
import '../components/personalization_stories_bar.dart';
import '../components/personalization_story_saved_folder.dart';
import 'personalization_story_viewer.dart';
import 'stories_api_v3.dart';
import 'stories_avatar_video.dart';
import 'stories_playback.dart';
import 'stories_player_behavior.dart';
import 'stories_poll.dart';
import 'stories_polls_api.dart';
import 'stories_seen_store.dart';
import 'stories_share.dart';
import 'stories_slide_view.dart' show storyActionActiveColor;
import 'stories_support.dart';
import 'stories_v3_scope.dart';

part 'personalization_stories_v3.dart';

/// Программное управление блоком сторис: открыть сторис, пауза, продолжение, перезагрузка.
///
/// Передаётся в [PersonalizationStories.controller] или в [PersonalizationStories.show].
/// - [open] и [openStory] до загрузки блока ждут её и открывают сторис после; при уже
///   открытом просмотре листают на эту сторис внутри него. Future завершается, когда
///   просмотр закроют.
/// - [pause] и [resume] действуют только на открытый просмотр, без него ничего не
///   делают; при закрытии просмотра пауза снимается.
class PersonalizationStoriesController {
  _PersonalizationStoriesState? _bar;
  final ValueNotifier<bool> _paused = ValueNotifier<bool>(false);

  /// Открытый просмотр; `null` — закрыт.
  _StoriesSession? _session;

  /// Открытие, которое ждёт загрузки блока.
  _QueuedOpen? _queued;

  /// Открыть сторис номер [index] ленты — со стартового слайда по общим правилам. Блок
  /// ещё грузится — откроется после загрузки (новая просьба заменяет прежнюю); просмотр
  /// уже открыт — перелистнёт в нём. Нет такой сторис — ничего.
  Future<void> open(int index) => _request(index: index);

  /// Открыть сторис с id [storyId] — как [open]; нет такой — ничего.
  Future<void> openStory(String storyId) => _request(storyId: storyId);

  /// Сторис открытого просмотра на экране; `null` — просмотр закрыт или слайд ещё не
  /// показан.
  Story? get currentStory => _session?.current?.story;

  /// Реакция посетителя на сторис открытого просмотра ([currentStory]), как кнопки
  /// плеера веба: [StoryReaction.like], [StoryReaction.dislike] или `null` — снять.
  /// Меняет [Story.reaction] этой сторис сразу и отправляет `like` / `dislike` /
  /// `unlike` со слайдом на экране (на сервер — с лентой API v3; слушателям событий
  /// SDK — всегда). Future завершается, когда событие ушло; без просмотра — ничего.
  Future<void> setReaction(StoryReaction? reaction) =>
      _session?.react(reaction) ?? Future<void>.value();

  /// Добавить сторис открытого просмотра в избранное посетителя ([favorite] `true`) или
  /// убрать: меняет [Story.favorite] сразу и отправляет `favorite` / `unfavorite` со
  /// слайдом на экране, как [setReaction]; без просмотра — ничего.
  Future<void> setFavorite(bool favorite) =>
      _session?.save(favorite) ?? Future<void>.value();

  /// Остановить открытый просмотр; без него — ничего.
  void pause() {
    if (_session != null) _paused.value = true;
  }

  /// Продолжить после [pause]; без открытого просмотра — ничего.
  void resume() {
    if (_session != null) _paused.value = false;
  }

  /// Заново загрузить блок.
  Future<void> reload() => _bar?._load() ?? Future<void>.value();

  Future<void> _request({int? index, String? storyId}) {
    final session = _session;
    if (session != null) return session.turn(index: index, storyId: storyId);
    final bar = _bar;
    if (bar != null && !bar._loading) {
      return bar._openStory(index: index, storyId: storyId);
    }
    final previous = _queued;
    final queued = _queued = _QueuedOpen(index, storyId);
    previous?.done.complete();
    return queued.done.future;
  }

  /// Блок загрузился или не загрузился: отложенное открытие — сейчас.
  void _flush() {
    final queued = _queued;
    if (queued == null) return;
    _queued = null;
    queued.done.complete(
      _request(index: queued.index, storyId: queued.storyId),
    );
  }

  /// Блок ушёл из дерева: отложенное открытие не случится.
  void _drop() {
    final queued = _queued;
    _queued = null;
    queued?.done.complete();
  }

  _StoriesSession _begin(
    List<Story> stories, {
    PersonalizationSdk? sdk,
    String? host,
    String code = '',
    void Function(Story story, bool favorite)? onSaved,
  }) => _session = _StoriesSession(
    stories,
    sdk: sdk,
    host: host,
    code: code,
    onSaved: onSaved,
  );

  void _end(_StoriesSession session) {
    session.end();
    if (_session != session) return;
    _session = null;
    _paused.value = false;
  }
}

/// Открытие сторис, которое ждёт загрузки блока.
class _QueuedOpen {
  _QueuedOpen(this.index, this.storyId);

  final int? index;
  final String? storyId;
  final Completer<void> done = Completer<void>();
}

/// Открытый просмотр: его сторис, просьбы перелистнуть и конец.
class _StoriesSession {
  _StoriesSession(
    this.stories, {
    this.sdk,
    this.host,
    this.code = '',
    this.onSaved,
  });

  final List<Story> stories;

  /// Куда слать события реакций: SDK, хост API v3 (`null` — только слушателям) и блок.
  final PersonalizationSdk? sdk;
  final String? host;
  final String code;

  /// Сохранение сторис поменялось — лента пересчитывает папку «Сохранённые».
  final void Function(Story story, bool favorite)? onSaved;

  /// Сторис и слайд на экране.
  ({Story story, StorySlide slide})? current;

  void shown(Story story, int slide) =>
      current = (story: story, slide: story.slides[slide]);

  Future<void> react(StoryReaction? reaction) {
    final shown = current;
    if (shown == null) return Future<void>.value();
    setStoryReaction(shown.story, reaction);
    return _report(switch (reaction) {
      StoryReaction.like => StoriesV3Event.like,
      StoryReaction.dislike => StoriesV3Event.dislike,
      null => StoriesV3Event.unlike,
    }, shown);
  }

  Future<void> save(bool favorite) {
    final shown = current;
    if (shown == null) return Future<void>.value();
    final changed = shown.story.favorite != favorite;
    setStoryFavorite(shown.story, favorite);
    if (changed) onSaved?.call(shown.story, favorite);
    return _report(
      favorite ? StoriesV3Event.favorite : StoriesV3Event.unfavorite,
      shown,
    );
  }

  Future<void> _report(
    StoriesV3Event event,
    ({Story story, StorySlide slide}) shown,
  ) => StoriesApiV3.report(
    sdk,
    host,
    code: code,
    event: event,
    storyId: shown.story.id,
    slideId: shown.slide.id,
  );

  /// Индексы сторис, на которые перелистнуть. Не broadcast: просьба до первой сборки
  /// просмотра ждёт его подписки.
  final StreamController<int> turns = StreamController<int>();
  final Completer<void> _closed = Completer<void>();

  /// Перелистнуть на сторис [index] или с id [storyId]; нет такой — ничего. Завершается,
  /// когда просмотр закроют.
  Future<void> turn({int? index, String? storyId}) {
    final target = storyId != null
        ? stories.indexWhere((story) => story.id == storyId)
        : index ?? -1;
    if (target < 0 || target >= stories.length || turns.isClosed) {
      return Future<void>.value();
    }
    turns.add(target);
    return _closed.future;
  }

  void end() {
    unawaited(turns.close());
    if (!_closed.isCompleted) _closed.complete();
  }
}

/// Блок сторис с данными SDK: лента превью, по нажатию — полноэкранный просмотр.
///
/// Паттерн «Блок сторис на странице» из Figma (страница Stories, 1:32), источник —
/// `stories/{code}`. Визуальный слой — [PersonalizationStoriesBar] и
/// [PersonalizationStoryViewer]. Без ленты сторис показывает [show].
///
/// Инстанс SDK: [sdk] явно, иначе [shopId] выбирает магазин при нескольких
/// зарегистрированных; без него берётся единственный (`REES46.getInstance`). Магазин ещё
/// не зарегистрирован — виджет ждёт регистрации до 15 с ([registrationTimeout]).
///
/// Пока блок грузится, в ленте заглушки. Пустой блок — виджет исчезает. Ошибка загрузки,
/// пустой [code], магазин не зарегистрирован за 15 с или неоднозначен, загрузка дольше
/// 15 с — виджет исчезает и зовёт [onError]; вечных заглушек нет. Сторис без слайдов
/// выпадают.
///
/// Просмотренные слайды хранятся на устройстве по магазину и переживают перезапуск:
/// сторис просмотрена, когда так говорит сервер или просмотрены все её слайды; дуги
/// кольца горят по просмотренным слайдам; сторис открывается с первого
/// непросмотренного. Тексты и колбэки уходят в просмотр как есть.
class PersonalizationStories extends StatefulWidget {
  const PersonalizationStories({
    super.key,
    required this.code,
    this.sdk,
    this.shopId,
    this.controller,
    this.onLinkClick,
    this.onProductClick,
    this.onPromoCopied,
    this.onError,
    this.promoCopiedText = 'Copied',
    this.promoCaption = 'Promo code',
    this.productButtonText = 'More info',
    this.showProductsText = 'Used products',
    this.hideProductsText = 'Hide products',
    this.retryText = 'Retry',
    this.closeLabel = 'Close',
    this.soundOnLabel = 'Sound on',
    this.soundOffLabel = 'Sound off',
    this.likeLabel = 'Like',
    this.dislikeLabel = 'Dislike',
    this.saveLabel = 'Save',
    this.savedText = 'Saved',
    this.padding = const EdgeInsets.all(16),
    this.imageProvider,
    this.iconBuilder,
  });

  /// Код блока сторис.
  final String code;

  /// Явный инстанс; иначе резолв по [shopId].
  final PersonalizationSdk? sdk;

  /// Магазин при нескольких зарегистрированных; без него — единственный.
  final String? shopId;

  /// Программное управление; см. [PersonalizationStoriesController].
  final PersonalizationStoriesController? controller;

  /// См. [PersonalizationStoryViewer.onLinkClick].
  final ValueChanged<String>? onLinkClick;

  /// См. [PersonalizationStoryViewer.onProductClick].
  final ValueChanged<StoryProduct>? onProductClick;
  final ValueChanged<String>? onPromoCopied;
  final ValueChanged<Object>? onError;

  /// Тексты просмотра — см. одноимённые у [PersonalizationStoryViewer].
  final String promoCopiedText;
  final String promoCaption;
  final String productButtonText;
  final String showProductsText;
  final String hideProductsText;
  final String retryText;
  final String closeLabel;
  final String soundOnLabel;
  final String soundOffLabel;

  /// Подписи кнопок плеера «Нравится», «Не нравится», «Сохранить» для скринридера —
  /// см. [PersonalizationStoryViewer.settings].
  final String likeLabel;
  final String dislikeLabel;
  final String saveLabel;

  /// Подпись папки «Сохранённые» в конце ленты. Папка — только с лентой API v3: в теме
  /// блока включена кнопка «Сохранить» и у посетителя есть сохранённые кампании блока
  /// (`saved_count`). Нажатие открывает их (`GET .../saved`) в том же просмотре; кнопка
  /// «Сохранить» в просмотре пересчитывает папку сразу, без перезапроса ленты, а
  /// реакции, сохранения и просмотры из папки после её закрытия переходят в ленту.
  final String savedText;

  /// Поля ленты.
  final EdgeInsetsGeometry padding;

  /// Картинка по адресу; не задан — загрузчик SDK ([PersonalizationStoryImageProvider]).
  final PersonalizationStoryImageProvider? imageProvider;

  final Widget Function(
    BuildContext context,
    String asset,
    double size,
    Color color,
  )?
  iconBuilder;

  /// Сколько ждать блок, прежде чем сдаться и позвать [onError].
  static const Duration loadTimeout = Duration(seconds: 15);

  /// Сколько ждать регистрации SDK (`REES46.initialize` / `registerShops`), когда
  /// инстанс не передан явно, прежде чем сдаться и позвать [onError].
  static const Duration registrationTimeout = Duration(seconds: 15);

  /// Показать сторис блока [code] без ленты: загрузить блок и открыть просмотр — со
  /// сторис [startStoryId] (нет такой — с первой). Тексты, колбэки и [controller] — как
  /// у виджета. Ошибка (пустой код, магазин не зарегистрирован за 15 с или неоднозначен,
  /// загрузка не удалась или дольше 15 с, в блоке нет сторис) уходит в [onError],
  /// просмотр не открывается, Future завершается. Иначе Future завершается, когда
  /// просмотр закроют.
  static Future<void> show(
    BuildContext context, {
    required String code,
    PersonalizationSdk? sdk,
    String? shopId,
    String? startStoryId,
    PersonalizationStoriesController? controller,
    ValueChanged<String>? onLinkClick,
    ValueChanged<StoryProduct>? onProductClick,
    ValueChanged<String>? onPromoCopied,
    ValueChanged<Object>? onError,
    String promoCopiedText = 'Copied',
    String promoCaption = 'Promo code',
    String productButtonText = 'More info',
    String showProductsText = 'Used products',
    String hideProductsText = 'Hide products',
    String retryText = 'Retry',
    String closeLabel = 'Close',
    String soundOnLabel = 'Sound on',
    String soundOffLabel = 'Sound off',
    String likeLabel = 'Like',
    String dislikeLabel = 'Dislike',
    String saveLabel = 'Save',
    PersonalizationStoryImageProvider? imageProvider,
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    )?
    iconBuilder,
  }) async {
    // Носитель текстов и колбэков для просмотра; в дерево не вставляется.
    final config = PersonalizationStories(
      code: code,
      onLinkClick: onLinkClick,
      onProductClick: onProductClick,
      onPromoCopied: onPromoCopied,
      promoCopiedText: promoCopiedText,
      promoCaption: promoCaption,
      productButtonText: productButtonText,
      showProductsText: showProductsText,
      hideProductsText: hideProductsText,
      retryText: retryText,
      closeLabel: closeLabel,
      soundOnLabel: soundOnLabel,
      soundOffLabel: soundOffLabel,
      likeLabel: likeLabel,
      dislikeLabel: dislikeLabel,
      saveLabel: saveLabel,
      imageProvider: imageProvider,
      iconBuilder: iconBuilder,
    );
    // Режим v3 — как у блока: от PersonalizationStoriesV3 над контекстом.
    final v3 = StoriesV3Scope.peek(context);
    final PersonalizationSdk resolved;
    final StoriesBlock block;
    try {
      resolved = await _resolve(sdk, shopId);
      block = await _fetch(resolved, code, apiV3Domain: v3?.apiV3Domain);
      if (block.stories.isEmpty) {
        throw StateError('stories block "$code" has no stories');
      }
    } catch (error) {
      debugPrint('PersonalizationStories.show: $code — $error');
      onError?.call(error);
      return;
    }
    if (!context.mounted) return;
    // Кампании-ссылки открываются только тапом на превью ленты.
    final stories = <Story>[
      for (final story in block.stories)
        if (!isLinkCampaign(story)) story,
    ];
    if (stories.isEmpty) {
      onError?.call(StateError('stories block "$code" has no stories'));
      return;
    }
    final index = stories.indexWhere((story) => story.id == startStoryId);
    await _present(
      context,
      config: config,
      v3: v3,
      sdk: resolved,
      stories: stories,
      settings: block.settings,
      index: index < 0 ? 0 : index,
      controller: controller,
      previewClick: true,
    );
  }

  /// Хост API v3 по умолчанию — ЛК REES46; свой домен ЛК — вместо него.
  static const String defaultApiV3Domain = 'app.rees46.ru';

  /// Лента сторис API v3 для всего приложения: хост API v3 без схемы, например
  /// [defaultApiV3Domain] или свой домен ЛК. Задан — блоки, [show] и [handleLink] без
  /// своего хоста (`PersonalizationStoriesV3` над ними) берут ленту, кампании по ссылке и
  /// события с `https://{apiV3Domain}`, как веб-SDK с `api_version: 3`: работают правила
  /// блока, опросы слайдов, «Поделиться» и ссылки. `null` (по умолчанию) — старая лента
  /// `stories/{code}` и трекинг через нативный SDK, всё по-старому.
  static String? get apiV3Domain => StoriesApiV3.domain;
  static set apiV3Domain(String? value) => StoriesApiV3.domain = value;

  /// Открыть сторис по ссылке «Поделиться» [url]:
  /// `https://<сайт>/<путь>?r46_stories=<code>&r46_story=<id>[&r46_slide=<id>]` — из
  /// обработчика Universal Links / App Links приложения, и при холодном старте.
  ///
  /// `false` — не ссылка сторис или лента API v3 выключена (нет ни [apiV3Domain]
  /// параметра, ни глобального [PersonalizationStories.apiV3Domain]): ничего не делает.
  /// `true` — дальше асинхронно: дождаться SDK (как [show]), загрузить кампанию ссылки
  /// (`/story/{id}` API v3), закрыть открытый просмотр и открыть свой — с первой сторис
  /// ответа. Слайд ссылки (`r46_slide`), если он есть в ответе, иначе `start_position`, —
  /// только слайд её первого открытия: дальше она открывается, как любая сторис API v3, —
  /// где остановились; показать с него нечего — она досмотрена и открывается следующая, а
  /// пустой просмотр не открывается. Один раз — событие `shared_open` со слайдом, с
  /// которого её открыли (досмотрена сразу — с первым). Ошибка, 404, пустой ответ или
  /// дольше 15 с — [onError], ничего не показывается, событий нет. Та же ссылка, пока
  /// прежняя грузится или её просмотр открыт, — ничего, но `true`. Тексты, колбэки и
  /// [controller] — как у [show], остальное — как у `PersonalizationStoriesV3`.
  static bool handleLink(
    BuildContext context,
    String url, {
    PersonalizationSdk? sdk,
    String? shopId,
    PersonalizationStoriesController? controller,
    ValueChanged<String>? onLinkClick,
    ValueChanged<StoryProduct>? onProductClick,
    ValueChanged<String>? onPromoCopied,
    ValueChanged<Object>? onError,
    String promoCopiedText = 'Copied',
    String promoCaption = 'Promo code',
    String productButtonText = 'More info',
    String showProductsText = 'Used products',
    String hideProductsText = 'Hide products',
    String retryText = 'Retry',
    String closeLabel = 'Close',
    String shareLabel = 'Share',
    String soundOnLabel = 'Sound on',
    String soundOffLabel = 'Sound off',
    String likeLabel = 'Like',
    String dislikeLabel = 'Dislike',
    String saveLabel = 'Save',
    PersonalizationStoryImageProvider? imageProvider,
    Widget Function(
      BuildContext context,
      String asset,
      double size,
      Color color,
    )?
    iconBuilder,
    String Function(String url)? shareUrlTransform,
    StoryPollsTransport? pollsTransport,
    String pollReanswerText = 'Answer again',
    String pollSubmitText = 'Send',
    String pollErrorText = 'Failed to send the answer. Please try again',
    String? apiV3Domain,
  }) {
    final link = parseStoriesShareLink(url);
    if (link == null) return false;
    // Хост — сейчас: дальше ссылка идёт на него, даже если глобальный поменяют.
    final host = StoriesApiV3.host(apiV3Domain);
    if (host == null) {
      debugPrint('PersonalizationStories.handleLink: links need apiV3Domain');
      return false;
    }
    if (_linkBusy(link.key)) return true;
    _openLinks[link.key] = null;
    // Носитель текстов и колбэков для просмотра, как у show; в дерево не вставляется.
    final config = PersonalizationStories(
      code: link.code,
      onLinkClick: onLinkClick,
      onProductClick: onProductClick,
      onPromoCopied: onPromoCopied,
      promoCopiedText: promoCopiedText,
      promoCaption: promoCaption,
      productButtonText: productButtonText,
      showProductsText: showProductsText,
      hideProductsText: hideProductsText,
      retryText: retryText,
      closeLabel: closeLabel,
      soundOnLabel: soundOnLabel,
      soundOffLabel: soundOffLabel,
      likeLabel: likeLabel,
      dislikeLabel: dislikeLabel,
      saveLabel: saveLabel,
      imageProvider: imageProvider,
      iconBuilder: iconBuilder,
    );
    final v3 = StoriesV3Options(
      apiV3Domain: host,
      shareLabel: shareLabel,
      shareUrlTransform: shareUrlTransform,
      pollsTransport: pollsTransport,
      pollTexts: StoryPollTexts(
        reanswer: pollReanswerText,
        error: pollErrorText,
        submit: pollSubmitText,
      ),
    );
    unawaited(
      _openLink(
        context,
        link,
        config: config,
        v3: v3,
        sdk: sdk,
        shopId: shopId,
        controller: controller,
        onError: onError,
      ).whenComplete(() => _openLinks.remove(link.key)),
    );
    return true;
  }

  @override
  State<PersonalizationStories> createState() => _PersonalizationStoriesState();
}

/// Ссылки [PersonalizationStories.handleLink], которые грузятся (`null`) или открыты
/// (маршрут просмотра): повтор той же ссылки в это время ничего не делает.
final Map<String, Route<void>?> _openLinks = <String, Route<void>?>{};

/// Ссылка [key] грузится или её просмотр открыт. Маршрут, который ушёл без закрытия
/// (навигатор убран вместе с ним), ссылку не держит.
bool _linkBusy(String key) {
  if (!_openLinks.containsKey(key)) return false;
  final route = _openLinks[key];
  return route == null || route.isActive;
}

/// Открытый просмотр V2 — виджета, `show` или ссылки; `null` — нет.
Route<void>? _openViewer;

/// Закрыть открытый просмотр V2, если он есть: сверху — обычным закрытием, под другим
/// экраном — сразу.
void _closeOpenViewer() {
  final route = _openViewer;
  _openViewer = null;
  final navigator = route?.navigator;
  if (route == null || navigator == null || !route.isActive) return;
  if (route.isCurrent) {
    navigator.pop();
  } else {
    navigator.removeRoute(route);
  }
}

// Загрузить кампанию ссылки [link] с хоста API v3 режима [v3] и открыть её вместо
// открытого просмотра V2. Завершается, когда просмотр закроют или загрузка не удалась.
Future<void> _openLink(
  BuildContext context,
  StoriesShareLink link, {
  required PersonalizationStories config,
  required StoriesV3Options v3,
  PersonalizationSdk? sdk,
  String? shopId,
  PersonalizationStoriesController? controller,
  ValueChanged<Object>? onError,
}) async {
  final PersonalizationSdk resolved;
  final StoriesBlock block;
  try {
    resolved = await _resolve(sdk, shopId);
    block = await _fetch(
      resolved,
      link.code,
      link: link,
      apiV3Domain: v3.apiV3Domain,
    );
    if (block.stories.isEmpty) {
      throw StateError('stories link ${link.key} has no stories');
    }
  } catch (error) {
    debugPrint('PersonalizationStories.handleLink: ${link.key} — $error');
    onError?.call(error);
    return;
  }
  if (!context.mounted) return;
  final stories = block.stories;
  final story = stories.first;
  // Слайд ссылки, если он есть в ответе, — слайд первого открытия: `start_position`
  // сервер ставит только по своим слайдам, виртуальные слайды товарных кампаний (`39_2`)
  // он не знает. Дальше, как у любой сторис, — где остановились.
  final linked = link.slideId == null
      ? -1
      : story.slides.indexWhere((slide) => slide.id == link.slideId);
  var opened = false;
  // `shared_open` — один раз, после показа, как в вебе: кампания ссылки и слайд, с
  // которого её открыли (досмотрена сразу — с начала).
  void sharedOpen([StorySlide? shown]) {
    if (opened) return;
    opened = true;
    final slide = shown ?? story.slides[StoriesServerProgress.startOf(story)];
    emitSdkEvent(
      source: SdkEventSource.stories,
      type: storiesEventType('shared_open'),
      blockId: link.code,
      campaignId: story.id,
      slideId: slide.id,
    );
    unawaited(
      StoriesApiV3.track(
        resolved,
        v3.apiV3Domain!,
        code: link.code,
        event: StoriesV3Event.sharedOpen,
        storyId: story.id,
        slideId: slide.id,
      ),
    );
  }

  _closeOpenViewer();
  final shown = await _present(
    context,
    config: config,
    v3: v3,
    sdk: resolved,
    stories: stories,
    settings: block.settings,
    index: 0,
    initialSlide: linked >= 0 ? linked : null,
    controller: controller,
    onRoute: (route) => _openLinks[link.key] = route,
    onSlideShown: (shownStory, slide) => sharedOpen(
      identical(shownStory, story) ? shownStory.slides[slide] : null,
    ),
  );
  // Показать было нечего — просмотр не открывался, а кампанию всё равно открыли.
  if (!shown) sharedOpen();
}

// Открыть просмотр [stories] со сторис [index] поверх корневого навигатора; тексты и
// колбэки — из [config], режим API v3 — из [v3] (`null` — его нет). Пока просмотр
// открыт, [controller] ставит его на паузу и листает. Завершается, когда просмотр
// закроют: `true`. Новая лента открывает сторис по правилам веба
// ([StoriesServerProgress.open]): [initialSlide] — слайд её первого открытия; открыть
// нечего (сторис с [index] досмотрены) — просмотр не открывается, `false`.
Future<bool> _present(
  BuildContext context, {
  required PersonalizationStories config,
  required StoriesV3Options? v3,
  required PersonalizationSdk? sdk,
  required List<Story> stories,
  StoriesSettings settings = const StoriesSettings(),
  required int index,
  int? initialSlide,
  PersonalizationStoriesController? controller,
  void Function(Story story, int slideIndex)? onSlideShown,
  void Function(Story story, bool favorite)? onSaved,
  ValueChanged<Route<void>>? onRoute,
  bool previewClick = false,
}) async {
  var start = index;
  var slide = initialSlide;
  final host = StoriesApiV3.host(v3?.apiV3Domain);
  if (host != null) {
    // Как в вебе: сторис, которую показать нечем, досмотрена — просмотрена, открывается
    // следующая; после последней пустой просмотр не открывается.
    final story = stories[index];
    if (slide != null) {
      StoriesServerProgress.showed(
        story,
        slide.clamp(0, story.slides.length - 1),
      );
      slide = null;
    }
    final opened = StoriesServerProgress.open(stories, index);
    if (opened == null) return false;
    start = opened;
  }
  final seen = sdk == null
      ? const <String, Set<String>>{}
      : StoriesSeenStore.instance.seen(sdk);
  if (previewClick && sdk != null) {
    // Кампанию открыли из ленты или программно: `preview_click` со слайда, с которого
    // она откроется, — до его `view`.
    final story = stories[start];
    final opening = host != null
        ? StoriesServerProgress.openingSlideOf(story) ?? 0
        : StoriesPlayback.startSlideOf(story, seen[story.id] ?? const {});
    unawaited(
      StoriesApiV3.report(
        sdk,
        host,
        code: config.code,
        event: StoriesV3Event.previewClick,
        storyId: story.id,
        slideId: story.slides[opening].id,
      ),
    );
  }
  final session = controller?._begin(
    stories,
    sdk: sdk,
    host: host,
    code: config.code,
    onSaved: onSaved,
  );
  Widget viewer = PersonalizationStoryViewer(
    stories: stories,
    initialStory: start,
    initialSlide: slide,
    seen: seen,
    code: config.code,
    sdk: sdk,
    paused: controller?._paused,
    storyRequests: session?.turns.stream,
    onSlideShown: (story, slide) {
      session?.shown(story, slide);
      onSlideShown?.call(story, slide);
    },
    onLinkClick: config.onLinkClick,
    onProductClick: config.onProductClick,
    onPromoCopied: config.onPromoCopied,
    productButtonText: config.productButtonText,
    promoCaption: config.promoCaption,
    promoCopiedText: config.promoCopiedText,
    showProductsText: config.showProductsText,
    hideProductsText: config.hideProductsText,
    retryText: config.retryText,
    closeLabel: config.closeLabel,
    soundOnLabel: config.soundOnLabel,
    soundOffLabel: config.soundOffLabel,
    imageProvider: config.imageProvider,
    iconBuilder: config.iconBuilder,
    settings: settings,
    likeLabel: config.likeLabel,
    dislikeLabel: config.dislikeLabel,
    saveLabel: config.saveLabel,
    onFavoriteChanged: onSaved,
  );
  if (v3 != null) {
    // Режим v3 едет с просмотром: тот открывается вне поддерева хоста. Опросы только с
    // API v3: в старой ленте их нет, свой транспорт их не включает.
    viewer = StoriesV3Scope(
      options: StoriesApiV3.host(v3.apiV3Domain) == null
          ? v3.withoutPollsTransport()
          : v3,
      child: viewer,
    );
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  // Тема едет с просмотром: хост мог задать её поддереву, а не приложению.
  final route = PersonalizationStoryViewer.route(
    InheritedTheme.capture(from: context, to: navigator.context).wrap(viewer),
  );
  _openViewer = route;
  onRoute?.call(route);
  try {
    await navigator.push(route);
  } finally {
    if (_openViewer == route) _openViewer = null;
    if (session != null) controller?._end(session);
  }
  return true;
}

/// SDK по [sdk] или [shopId]. Магазин ещё не зарегистрирован — ждём регистрации до
/// [PersonalizationStories.registrationTimeout], проверяя раз в 100 мс; не дождались —
/// [UnknownShopIdException]. Неоднозначный выбор ([AmbiguousShopException]) — сразу.
/// [alive] вернул `false` — ждать больше незачем, та же ошибка.
Future<PersonalizationSdk> _resolve(
  PersonalizationSdk? sdk,
  String? shopId, {
  bool Function()? alive,
}) async {
  if (sdk != null) return sdk;
  const poll = Duration(milliseconds: 100);
  for (var waited = Duration.zero; ; waited += poll) {
    try {
      return REES46.getInstance(shopId);
    } on UnknownShopIdException {
      final waiting = alive?.call() ?? true;
      if (!waiting || waited >= PersonalizationStories.registrationTimeout) {
        rethrow;
      }
    }
    await Future<void>.delayed(poll);
  }
}

// Блок [code] со сторис, у которых есть слайды (тема и `saved_count` — как пришли), и
// просмотренное магазина — не дольше
// [PersonalizationStories.loadTimeout]. С хостом API v3 ([apiV3Domain], без него —
// глобальный) — лента v3, а с [link] — кампания ссылки; без хоста — лента через мост.
Future<StoriesBlock> _fetch(
  PersonalizationSdk sdk,
  String code, {
  StoriesShareLink? link,
  String? apiV3Domain,
}) async {
  if (code.isEmpty) {
    throw ArgumentError.value(code, 'code', 'must be non-empty');
  }
  final host = StoriesApiV3.host(apiV3Domain);
  final Future<StoriesBlock> request;
  if (host != null && link != null) {
    request = StoriesApiV3.story(sdk, host, link);
  } else if (link != null) {
    throw StateError('stories links need API v3');
  } else if (host != null) {
    request = StoriesApiV3.feed(sdk, host, code);
  } else {
    request = sdk.getStories(code);
  }
  // Сохранённые ответы опросов открываются заранее, но ленту не держат: карточка,
  // показанная раньше, возьмёт их, когда хранилище откроется.
  if (host != null) unawaited(StoryPollStore.instance.load());
  // Просмотренное читается вместе с блоком; ошибка блока приходит как есть.
  final results = await Future.wait<Object>(<Future<Object>>[
    request,
    StoriesSeenStore.instance.load(sdk),
  ]).timeout(PersonalizationStories.loadTimeout);
  return _playable(results.first as StoriesBlock);
}

/// [block] со сторис, которые есть что показать ([playableStories]).
StoriesBlock _playable(StoriesBlock block) => StoriesBlock(
  id: block.id,
  stories: playableStories(block.stories),
  settings: block.settings,
  savedCount: block.savedCount,
);

class _PersonalizationStoriesState extends State<PersonalizationStories> {
  PersonalizationSdk? _sdk;
  List<Story> _stories = const <Story>[];

  /// Тема блока и сохранённые кампании (`saved_count`, после «Сохранить» — ±1) ленты API
  /// v3; у старой ленты — умолчания и 0.
  StoriesSettings _settings = const StoriesSettings();
  int _savedCount = 0;

  /// Кампании, просмотренные при прошлой перестановке ленты (`viewed_order: end`):
  /// просмотренные после неё уходят в самый конец.
  Set<String> _viewedBefore = const <String>{};

  static Set<String> _viewedIds(List<Story> stories) => <String>{
    for (final story in stories)
      if (StoriesServerProgress.viewedOf(story)) story.id,
  };

  /// Плеер закрыли: при `viewed_order: end` просмотренные уходят в конец ленты. Пока он
  /// открыт, порядок не меняется.
  void _reorderViewed() {
    final ordered = storiesOrderViewed(
      _settings,
      _stories,
      viewed: StoriesServerProgress.viewedOf,
      viewedBefore: _viewedBefore,
    );
    _viewedBefore = _viewedIds(ordered);
    _stories = ordered;
  }

  /// Видео-превью кампаний (`avatar_video`) можно играть: платформа ответила, что сеть не
  /// 2G/3G и экономии трафика нет ([StoriesNetwork.isSlowForPreview]). До ответа — картинки.
  bool _avatarVideos = false;

  /// Спросить сеть для видео-превью загрузки [seq], если в ленте [stories] они есть.
  Future<void> _checkAvatarVideos(int seq, List<Story> stories) async {
    if (!stories.any((story) => story.avatarVideo.isNotEmpty)) return;
    final slow = await StoriesNetwork.isSlowForPreview();
    if (!mounted || seq != _seq || _avatarVideos == !slow) return;
    setState(() => _avatarVideos = !slow);
  }

  /// Папка «Сохранённые» грузится: второе нажатие ничего не делает.
  bool _openingSaved = false;
  bool _loading = true;
  int _seq = 0;
  bool _presenting = false;

  // Режим API v3 от PersonalizationStoriesV3 над блоком; `null` — его нет.
  StoriesV3Options? _v3;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._bar = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Первая загрузка — здесь, а не в initState: ей нужен режим над блоком. Сменился его
    // хост — блок грузится заново; прочее (тексты, транспорт) берёт следующий просмотр.
    final v3 = StoriesV3Scope.of(context);
    final reload = !_loaded || v3?.apiV3Domain != _v3?.apiV3Domain;
    _v3 = v3;
    _loaded = true;
    if (reload) _load();
  }

  @override
  void didUpdateWidget(PersonalizationStories oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = oldWidget.controller != widget.controller;
    if (controllerChanged) {
      if (oldWidget.controller?._bar == this) oldWidget.controller?._bar = null;
      widget.controller?._bar = this;
    }
    if (oldWidget.sdk != widget.sdk ||
        oldWidget.shopId != widget.shopId ||
        oldWidget.code != widget.code) {
      _load();
    } else if (controllerChanged) {
      // Новый контроллер мог ждать загрузки, а блок уже загружен. После кадра: открытие
      // просмотра посреди сборки запрещено.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_loading) widget.controller?._flush();
      });
    }
  }

  @override
  void dispose() {
    final controller = widget.controller;
    if (controller?._bar == this) {
      controller?._bar = null;
      controller?._drop();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() => _loading = true);
    try {
      final sdk = await _resolve(
        widget.sdk,
        widget.shopId,
        alive: () => mounted && seq == _seq,
      );
      final block = await _fetch(
        sdk,
        widget.code,
        apiV3Domain: _v3?.apiV3Domain,
      );
      if (!mounted || seq != _seq) return;
      // `viewed_order: end` — просмотренные в конец уже при загрузке.
      final stories = storiesOrderViewed(
        block.settings,
        block.stories,
        viewed: StoriesServerProgress.viewedOf,
      );
      _viewedBefore = _viewedIds(stories);
      setState(() {
        _sdk = sdk;
        _loading = false;
        _stories = stories;
        _settings = block.settings;
        _savedCount = block.savedCount;
      });
      widget.controller?._flush();
      unawaited(_checkAvatarVideos(seq, stories));
    } catch (error) {
      if (!mounted || seq != _seq) return;
      debugPrint('PersonalizationStories: ${widget.code} — $error');
      setState(() {
        _loading = false;
        _stories = const <Story>[];
        _settings = const StoriesSettings();
        _savedCount = 0;
      });
      widget.controller?._flush();
      // После кадра: ошибка бывает и до первой сборки, а хост в ответ может, например,
      // показать снекбар — посреди сборки это запрещено.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onError?.call(error);
      });
    }
  }

  /// Открыть сторис номер [index] или с id [storyId]; нет такой — ничего.
  Future<void> _openStory({int? index, String? storyId}) => _open(
    storyId != null
        ? _stories.indexWhere((story) => story.id == storyId)
        : index ?? -1,
  );

  Future<void> _open(int index) async {
    final sdk = _sdk;
    if (_presenting || index < 0 || index >= _stories.length) return;
    _presenting = true;
    // Пока кампания-ссылка шлёт события перед переходом, второй тап не повторяет
    // ни события, ни переход.
    if (isLinkCampaign(_stories[index])) {
      try {
        return await _followLink(_stories[index]);
      } finally {
        _presenting = false;
      }
    }
    try {
      await _present(
        context,
        config: widget,
        v3: _v3,
        sdk: sdk,
        stories: _stories,
        settings: _settings,
        index: index,
        controller: widget.controller,
        previewClick: true,
        onSlideShown: (_, _) {
          if (mounted) setState(() {});
        },
        onSaved: _saved,
      );
    } finally {
      _presenting = false;
      // Кольца — по тому, чем просмотр кончился (у новой ленты сторис просмотрена, когда
      // её досмотрели), порядок — по теме.
      if (mounted) setState(_reorderViewed);
    }
  }

  /// Сколько тап на кампанию-ссылку ждёт отправки своих событий перед переходом.
  static const Duration _linkEventsWait = Duration(seconds: 2);

  /// Тап на превью кампании-ссылки, как в вебе: плеер не открывается; `preview_click`,
  /// `view` и `click` с виртуальным слайдом `{id}_0` на сервер (слушателям SDK — одно
  /// `link_open` со ссылкой), кампания сразу просмотрена, затем переход по ссылке
  /// платформы — [PersonalizationStories.onLinkClick], без него — системой.
  Future<void> _followLink(Story story) async {
    final link = storyCampaignLink(story);
    final sdk = _sdk;
    if (link.isEmpty || sdk == null) return;
    final slideId = storyLinkSlideId(story);
    StoriesServerProgress.leftForward(story);
    setState(() {});
    emitSdkEvent(
      source: SdkEventSource.stories,
      type: 'link_open',
      blockId: widget.code,
      campaignId: story.id,
      slideId: slideId,
      params: <String, Object?>{'url': link},
    );
    final host = StoriesApiV3.host(_v3?.apiV3Domain);
    if (host != null) {
      try {
        await Future.wait(<Future<void>>[
          for (final event in <StoriesV3Event>[
            StoriesV3Event.previewClick,
            StoriesV3Event.view,
            StoriesV3Event.click,
          ])
            StoriesApiV3.track(
              sdk,
              host,
              code: widget.code,
              event: event,
              storyId: story.id,
              slideId: slideId,
            ),
        ]).timeout(_linkEventsWait);
      } on TimeoutException {
        // Сеть не ответила — переход не ждёт дольше.
      }
    }
    final onLink = widget.onLinkClick;
    if (onLink != null) return onLink(link);
    try {
      await sdk.openUrl(link);
    } catch (error) {
      debugPrint('PersonalizationStories: cannot open $link — $error');
    }
  }

  /// «Сохранить» нажали или сняли: папка появляется или пропадает без перезапроса ленты.
  void _saved(Story story, bool favorite) {
    if (!mounted) return;
    setState(
      () => _savedCount = math.max(0, _savedCount + (favorite ? 1 : -1)),
    );
  }

  /// Папка «Сохранённые»: сохранённые кампании блока (`GET .../saved`) в том же
  /// просмотре, с первой. Пришла пустой — папка пропадает. После закрытия реакции,
  /// сохранения и просмотры из папки переходят в те же кампании ленты.
  Future<void> _openSaved() async {
    final sdk = _sdk;
    final host = StoriesApiV3.host(_v3?.apiV3Domain);
    if (sdk == null || host == null || _presenting || _openingSaved) return;
    _openingSaved = true;
    final StoriesBlock folder;
    try {
      folder = _playable(
        await StoriesApiV3.saved(
          sdk,
          host,
          widget.code,
        ).timeout(PersonalizationStories.loadTimeout),
      );
    } catch (error) {
      debugPrint('PersonalizationStories: saved ${widget.code} — $error');
      return;
    } finally {
      _openingSaved = false;
    }
    if (!mounted) return;
    if (folder.stories.isEmpty) {
      setState(() => _savedCount = 0);
      return;
    }
    _presenting = true;
    try {
      await _present(
        context,
        config: widget,
        v3: _v3,
        sdk: sdk,
        stories: folder.stories,
        settings: _settings,
        index: 0,
        controller: widget.controller,
        previewClick: true,
        onSaved: _saved,
      );
    } finally {
      _presenting = false;
      _takeFromFolder(folder.stories);
      if (mounted) setState(_reorderViewed);
    }
  }

  /// Реакция, сохранение и просмотр кампаний папки — в те же кампании ленты.
  void _takeFromFolder(List<Story> folder) {
    for (final story in _stories) {
      for (final saved in folder) {
        if (saved.id != story.id) continue;
        if (saved.reaction != story.reaction) {
          setStoryReaction(story, saved.reaction);
        }
        if (saved.favorite != story.favorite) {
          setStoryFavorite(story, saved.favorite);
        }
        if (StoriesServerProgress.viewedOf(saved) &&
            !StoriesServerProgress.viewedOf(story)) {
          StoriesServerProgress.leftForward(story);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return PersonalizationStoriesBar(loading: true, padding: widget.padding);
    }
    final stories = _stories;
    final sdk = _sdk;
    if (stories.isEmpty || sdk == null) return const SizedBox.shrink();
    final seen = StoriesSeenStore.instance.seen(sdk);
    final server = StoriesApiV3.host(_v3?.apiV3Domain) != null;
    return PersonalizationStoriesBar(
      padding: widget.padding,
      items: <PersonalizationStoryItem>[
        for (final story in stories)
          server
              ? _serverItem(story)
              : _item(story, seen[story.id] ?? const <String>{}),
      ],
      onItemTap: (item) =>
          _open(stories.indexWhere((story) => story.id == item.id)),
      iconBuilder: widget.iconBuilder,
      trailing: server && _settings.savedFolderShown(_savedCount)
          ? PersonalizationStorySavedFolder(
              key: const ValueKey<String>('stories-saved-folder'),
              label: widget.savedText,
              color:
                  parseStoryCssColor(_settings.actionActiveColor) ??
                  storyActionActiveColor,
              onTap: _openSaved,
              iconBuilder: widget.iconBuilder,
            )
          : null,
    );
  }

  /// Сторис новой ленты: просмотрена, как в вебе, по `viewed` сервера или когда с неё
  /// ушли вперёд. Дуги горят все у просмотренной, иначе ни одна: `start_position` — с
  /// чего её открыть, а не что видели. Есть `avatar_video` и сеть позволяет — видео-превью
  /// поверх картинки ([StoriesAvatarVideo]).
  PersonalizationStoryItem _serverItem(Story story) {
    final viewed = StoriesServerProgress.viewedOf(story);
    final video = story.avatarVideo;
    return PersonalizationStoryItem(
      id: story.id,
      label: story.name,
      image: storyImage(story.avatar, widget.imageProvider),
      video: _avatarVideos && video.isNotEmpty
          ? StoriesAvatarVideo(
              key: ValueKey<String>('avatar-video-${story.id}'),
              url: video,
            )
          : null,
      pinned: story.pinned,
      viewed: viewed,
      segments: story.slides.length,
      seenSegments: <int>{
        if (viewed)
          for (var i = 0; i < story.slides.length; i++) i,
      },
    );
  }

  PersonalizationStoryItem _item(Story story, Set<String> seen) =>
      PersonalizationStoryItem(
        id: story.id,
        label: story.name,
        image: storyImage(story.avatar, widget.imageProvider),
        pinned: story.pinned,
        viewed: StoriesPlayback.isViewed(story, seen),
        segments: story.slides.length,
        seenSegments: <int>{
          for (var i = 0; i < story.slides.length; i++)
            if (seen.contains(story.slides[i].id)) i,
        },
      );
}
