import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../pigeon/personalization_api.g.dart' as pigeon;
import '../../stories/stories_response.dart';
import 'stories_playback.dart';

// Поведение плеера по теме блока API v3 (DEV-4951), как модуль `stories-player` веба:
// свайп закрытия, видео на медленной сети, порядок просмотренных кампаний.

/// Самый короткий вертикальный свайп, который закрывает плеер, — как в вебе.
const double storiesCloseSwipeLength = 100;

/// Закрывает ли плеер свайп пальца на [dx] вбок и [dy] по вертикали (вниз — больше
/// нуля): вертикальнее, чем вбок, длиннее [storiesCloseSwipeLength] и в направлении
/// темы (`close_swipe`: любое, вниз, вверх).
bool storiesClosesBySwipe(StoriesSettings settings, double dx, double dy) {
  if (dy.abs() <= storiesCloseSwipeLength || dx.abs() >= dy.abs()) return false;
  return switch (settings.closeSwipe) {
    StoriesCloseSwipe.any => true,
    StoriesCloseSwipe.down => dy > 0,
    StoriesCloseSwipe.up => dy < 0,
  };
}

/// Порядок ленты при `viewed_order: end`, как `orderViewed` веба: закреплённые первыми в
/// своём порядке, затем непросмотренные, затем просмотренные; внутри групп порядок
/// сохраняется. Кампании, просмотренные после прошлой перестановки (их нет в
/// [viewedBefore]), уходят в самый конец; без [viewedBefore] все просмотренные — старые.
/// [viewed] — просмотрена ли кампания. `keep` — тот же список.
List<Story> storiesOrderViewed(
  StoriesSettings settings,
  List<Story> stories, {
  required bool Function(Story story) viewed,
  Set<String>? viewedBefore,
}) {
  if (settings.viewedOrder != StoriesViewedOrder.end) return stories;
  int rank(Story story) {
    if (story.pinned) return 0;
    if (!viewed(story)) return 1;
    return viewedBefore == null || viewedBefore.contains(story.id) ? 2 : 3;
  }

  final indexed = stories.indexed.toList()
    ..sort((a, b) {
      final byRank = rank(a.$2) - rank(b.$2);
      return byRank != 0 ? byRank : a.$1 - b.$1;
    });
  return <Story>[for (final (_, story) in indexed) story];
}

/// Видео-слайд можно показать постером: тема это разрешает (`slow_network_video:
/// poster`), а постер (`preview`) задан.
bool storiesPosterAllowed(StoriesSettings settings, StorySlide slide) =>
    slide.type == StorySlideType.video &&
    slide.preview.trim().isNotEmpty &&
    settings.slowNetworkVideo == StoriesSlowNetworkVideo.poster;

/// Медленная сеть, о которой платформа знает заранее: для видео-слайдов ([isSlow]) —
/// экономия трафика или 2G (3G — нет), для видео-превью ленты ([isSlowForPreview]) — ещё и
/// 3G, как `effectiveType: 3g` веба. Спрашивает плагин; не ответил за [timeout] или
/// ошибка — сеть не медленная: ложная тревога отключила бы видео у всех.
abstract final class StoriesNetwork {
  /// Хост-API плагина. Тесты подменяют его.
  @visibleForTesting
  static pigeon.PersonalizationHostApi api = pigeon.PersonalizationHostApi();

  static const Duration timeout = Duration(seconds: 1);

  /// Для видео-слайдов (`slow_network_video`): экономия трафика или 2G.
  static Future<bool> isSlow() => _ask(api.storiesSlowNetwork);

  /// Для видео-превью ленты (`avatar_video`): экономия трафика, 2G или 3G.
  static Future<bool> isSlowForPreview() =>
      _ask(api.storiesSlowNetworkForPreview);

  static Future<bool> _ask(Future<bool> Function() question) async {
    try {
      return await question().timeout(timeout);
    } catch (error) {
      debugPrint('PersonalizationStories: network type — $error');
      return false;
    }
  }
}

/// Наблюдение за стартом видео-слайда, как `watchVideoStart` веба: данные видео (байты
/// загрузки, буфер плеера — [data]) не приходят [dataWait] — сеть его не везёт, `onGiveUp`
/// получает `true` (следующие видео — сразу постером); данные идут, но видео не готово
/// играть за [maxWait] (тяжёлый ролик, mp4 без faststart) — `false`, постером только этот
/// слайд. Видео готово — [stop]. Таймеры — [StoriesTimer]: пока плеера не видно, они
/// стоят ([freeze] / [resume]).
class StoriesVideoWatch {
  StoriesVideoWatch(
    this._onGiveUp, {
    StoriesTimer Function(Duration duration, void Function() onFire)? timer,
  }) : _timer = timer ?? StoriesTimer.new {
    _dataTimer = _timer(dataWait, () => _giveUp(true));
    _maxTimer = _timer(maxWait, () => _giveUp(false));
  }

  static const Duration dataWait = Duration(seconds: 3);
  static const Duration maxWait = Duration(seconds: 10);

  final void Function(bool noData) _onGiveUp;
  final StoriesTimer Function(Duration, void Function()) _timer;
  late StoriesTimer _dataTimer;
  late final StoriesTimer _maxTimer;
  bool _done = false;

  /// Наблюдение кончилось: видео готово, сдались или остановили.
  bool get done => _done;

  /// Пришли данные видео: отсчёт [dataWait] заново.
  void data() {
    if (_done) return;
    _dataTimer.cancel();
    _dataTimer = _timer(dataWait, () => _giveUp(true));
  }

  /// Видео готово играть или слайд ушёл: больше не следим.
  void stop() {
    _done = true;
    _dataTimer.cancel();
    _maxTimer.cancel();
  }

  void freeze() {
    if (_done) return;
    _dataTimer.freeze();
    _maxTimer.freeze();
  }

  void resume() {
    if (_done) return;
    _dataTimer.resume();
    _maxTimer.resume();
  }

  void _giveUp(bool noData) {
    if (_done) return;
    stop();
    _onGiveUp(noData);
  }
}
